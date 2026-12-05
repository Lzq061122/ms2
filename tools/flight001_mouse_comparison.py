"""Compare two recorded Windows runs at native speed, aligned on their first steering motion."""
import argparse
import bisect
import json
from pathlib import Path
import shutil
import subprocess
from PIL import Image, ImageDraw, ImageFont


def recorded_run(folder):
    events=[json.loads(line) for line in (folder/"events.jsonl").read_bytes().splitlines()]
    w=next(row["wall"] for row in events if row["event"]=="key" and row["key"]=="W" and row["down"])
    move=next(row["wall"] for row in events if row["wall"]>w and row["event"]=="motion" and any(row["relative"]))
    frames=sorted((folder/"frames").glob("*.jpg"))
    stamps=[int(f.stem)/1000 for f in frames]
    return frames,stamps,move-.60


def encode(left,right,output):
    ffmpeg=shutil.which("ffmpeg")
    if not ffmpeg:
        import imageio_ffmpeg
        ffmpeg=imageio_ffmpeg.get_ffmpeg_exe()
    runs=[recorded_run(left),recorded_run(right)]
    duration=min(stamps[-1]-start for _,stamps,start in runs)
    font=ImageFont.truetype(str(Path(__file__).resolve().parents[1]/"game/integration/avionics/art/BarlowCondensed-SemiBold.ttf"),28)
    cmd=[ffmpeg,"-hide_banner","-loglevel","error","-y","-f","rawvideo","-pix_fmt","rgb24","-s","1920x1080",
         "-framerate","30","-i","pipe:0","-ss",f"{runs[0][2]:.6f}","-i",str(left/"mixer.wav"),
         "-c:v","libx264","-crf","19","-preset","fast","-pix_fmt","yuv420p","-c:a","aac","-b:a","160k",
         "-t",f"{int(duration*30)/30:.6f}","-movflags","+faststart",str(output)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as proc:
        for frame in range(int(duration*30)):
            image=Image.new("RGB",(1920,1080))
            for column,(frames,stamps,start) in enumerate(runs):
                index=max(0,bisect.bisect_right(stamps,start+frame/30)-1)
                src=frames[index]
                for row,path in enumerate((src,src.parents[1]/"full"/src.name)):
                    with Image.open(path) as pane:
                        image.paste(pane.resize((960,540),Image.Resampling.LANCZOS),(960*column,540*row))
            draw=ImageDraw.Draw(image)
            for x,label in [(14,"FOLLOW"),(974,"INDEPENDENT GUN")]:
                draw.text((x,497),label,font=font,fill="white",stroke_width=3,stroke_fill="#15232c")
            proc.stdin.write(image.tobytes())
        proc.stdin.close()
        if proc.wait():
            raise RuntimeError("Failed to encode comparison")


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    for arg in ("follow","gun","output"):
        parser.add_argument(arg,type=Path)
    args=parser.parse_args()
    encode(args.follow,args.gun,args.output)
