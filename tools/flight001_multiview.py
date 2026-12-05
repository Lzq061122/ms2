"""Encode four simultaneous GPU views sampled after the same rendered frames."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess


def encode(capture, output):
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    names = sorted(p.name for p in (capture / "frames").glob("*.jpg"))
    times = [int(Path(n).stem) / 1000 for n in names]
    rows = [json.loads(line) for line in (capture / "events.jsonl").read_bytes().splitlines()]
    end = next(r["wall"] for r in reversed(rows) if r["event"] == "end")
    duration = end - times[0]
    inputs = []
    for view in ("frames","head","full","arm"):
        actual = sorted(p.name for p in (capture / view).glob("*.jpg"))
        if actual != names:
            raise ValueError(f"{view}: mismatched or missing frames")
        manifest = capture / (view + ".ffconcat")
        entries = ["ffconcat version 1.0"]
        for name, start, stop in zip(names, times, times[1:] + [end]):
            entries.extend([f"file '{view}/{name}'", "option framerate 1000", f"duration {stop-start:.3f}"])
        entries.extend([f"file '{view}/{names[-1]}'", "option framerate 1000"])
        manifest.write_text("\n".join(entries)+"\n", encoding="ascii")
        inputs.extend(["-f","concat","-safe","0","-i",str(manifest)])
    panes = [f"[{i}:v]fps=30,scale=960:540,setsar=1[v{i}]" for i in range(4)]
    stack = "[v0][v1][v2][v3]xstack=inputs=4:layout=0_0|960_0|0_540|960_540[out]"
    subprocess.run([ffmpeg,"-hide_banner","-loglevel","error","-y",*inputs,
                    "-ss",str(times[0]),"-i",str(capture/"mixer.wav"),
                    "-filter_complex",";".join(panes+[stack]),"-map","[out]","-map","4:a",
                    "-c:v","libx264","-crf","19","-preset","fast","-pix_fmt","yuv420p",
                    "-c:a","aac","-b:a","160k","-af","apad","-t",f"{duration:.3f}",
                    "-movflags","+faststart",str(output)],check=True)
    print(f"{len(names)} simultaneous four-view frames spanning {duration:.3f} s")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("capture", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    encode(args.capture,args.output)
