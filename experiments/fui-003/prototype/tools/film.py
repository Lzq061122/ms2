"""Encode full Godot viewport samples on their own timestamps; use the captured mixer track."""
import argparse
import subprocess
import tempfile
from pathlib import Path
import imageio_ffmpeg

def encode(directory,output):
    frames=sorted((directory/"frames").glob("*.jpg"))
    assert len(frames)>2
    records=["ffconcat version 1.0"]
    def add_frame(path):
        records.append("file '"+path.resolve().as_posix().replace("'","'\\''")+"'")
        records.append("option framerate 1000")
    for i,frame in enumerate(frames):
        add_frame(frame)
        if i+1<len(frames):
            elapsed=(frames[i+1].stat().st_mtime_ns-frame.stat().st_mtime_ns)/1e9
            if elapsed<=0:raise ValueError("Capture write timestamps must be in acquisition order")
            records.append("duration %.6f"%elapsed)
    output.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        inputs=Path(temp)/"frames.ffconcat"
        inputs.write_text("\n".join(records)+"\n",encoding="utf8")
        cmd=[imageio_ffmpeg.get_ffmpeg_exe(),"-y","-v","error","-f","concat","-safe","0","-i",str(inputs)]
        audio=directory/"mixer.wav"
        if audio.exists():
            cmd+=["-ss","%.3f"%(int(frames[0].stem)*.001),"-i",str(audio),"-map","0:v","-map","1:a","-c:a","aac","-b:a","128k"]
        cmd+=["-vf","fps=30,scale=trunc(iw/2)*2:trunc(ih/2)*2","-pix_fmt","yuv420p","-c:v","libx264","-preset","fast","-crf","22","-movflags","+faststart",str(output)]
        subprocess.run(cmd,check=True)
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("capture",type=Path)
    p.add_argument("output",type=Path)
    a=p.parse_args()
    encode(a.capture,a.output)

