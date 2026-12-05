"""Encode uninterrupted, timestamped game viewport samples with the live stereo master bus."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import wave


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("capture",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--ffmpeg",default=shutil.which("ffmpeg"))
    args=parser.parse_args()
    ffmpeg=args.ffmpeg
    if not ffmpeg:
        import imageio_ffmpeg
        ffmpeg=imageio_ffmpeg.get_ffmpeg_exe()
    frames=sorted((args.capture/"frames").glob("*.jpg"))
    events=[json.loads(row) for row in (args.capture/"events.jsonl").read_text().splitlines()]
    times=[int(p.stem)/1000 for p in frames]
    end=next(row["wall"] for row in reversed(events) if row["event"]=="end")
    assert len(times)>1 and end>times[-1]
    durations=[b-a for a,b in zip(times,times[1:]+[end])]
    # 1ms time base avoids rounding every input duration to ffmpeg's image demuxer default.
    manifest=args.capture/"capture.ffconcat"
    entries=["ffconcat version 1.0"]
    for p,d in zip(frames,durations):
        entries.extend(["file 'frames/"+p.name+"'","option framerate 1000",f"duration {d:.3f}"])
    entries.extend(["file 'frames/"+frames[-1].name+"'","option framerate 1000"])
    manifest.write_text("\n".join(entries)+"\n",encoding="ascii")
    with wave.open(str(args.capture/"mixer.wav"),"rb") as pcm:
        print(f"{len(times)} GPU readbacks in {end:.3f}s; audio {pcm.getnframes()/pcm.getframerate():.3f}s at {pcm.getframerate()}Hz")
    args.output.parent.mkdir(exist_ok=True,parents=True)
    subprocess.run([ffmpeg,"-hide_banner","-loglevel","warning","-y","-f","concat","-safe","0","-i",str(manifest),
                    "-ss",str(times[0]),"-i",str(args.capture/"mixer.wav"),"-t",f"{end-times[0]:.3f}","-map","0:v","-map","1:a",
                    "-vf","fps=30","-c:v","libx264","-preset","fast","-crf","22","-maxrate","4800k","-bufsize","9600k",
                    "-pix_fmt","yuv420p","-af","apad","-c:a","aac","-b:a","144k","-movflags","+faststart",str(args.output)],check=True)

if __name__=="__main__":
    main()
