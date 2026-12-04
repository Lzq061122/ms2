"""Record one Rive engine session. The pointer and simulated time run in the actual renderer."""
import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent
evidence = root.parents[1] / "evidence/A"
parser = argparse.ArgumentParser()
parser.add_argument("--rive", default="rive")
parser.add_argument("--ffmpeg", default="ffmpeg")
args=parser.parse_args()
subprocess.run([sys.executable,root/"prepare.py"],check=True)
events={12:(757,928),25:(330,804),37:(523,804),49:(913,928),61:(120,803),73:(1083,928),84:(602,928),88:(120,920)}
with tempfile.TemporaryDirectory(prefix="fui-station-") as temp:
    folder=Path(temp)
    commands=[]
    for i in range(142):
        if i in events:
            x,y=events[i]
            commands.append(f"pointer click@{x},{y}")
        commands.extend(["advance 5",f"screenshot {i:04}.png"])
    commands.append("quit")
    (folder/"commands.txt").write_text("\n".join(commands), encoding="utf8")
    run=subprocess.run([args.rive,str(root/".preview"),"--commands=commands.txt"],cwd=folder,capture_output=True,text=True,encoding="utf8",errors="replace")
    lines=(run.stdout+run.stderr).splitlines()
    failures=[line for line in lines if line.startswith("err ") or "[error]" in line]
    if run.returncode or failures or not (folder/"0141.png").exists():
        raise RuntimeError("\n".join(lines[-20:]+failures[:5]))
    subprocess.run([args.ffmpeg,"-y","-loglevel","error","-framerate","12","-i",str(folder/"%04d.png"),"-c:v","libx264","-crf","19","-pix_fmt","yuv420p","-movflags","+faststart",str(evidence/"station-replay.mp4")],check=True)
    print(f"142 engine captures at 12 samples/s. Input events {events}.")
