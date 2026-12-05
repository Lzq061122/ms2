"""Collect named checkpoints from completed native runs and retain full state and input traces."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image

EXP = Path(__file__).resolve().parents[2]

def read_run(source):
    shots={}
    for line in (source/"shots.tsv").read_text().splitlines():
        num,name=line.split("\t")
        shots[name]=source/f"{num}.png"
    return shots

def archive_run(source,name,output):
    dest=output/"runs"/name
    dest.mkdir(parents=True,exist_ok=True)
    shots=read_run(source)
    state={k:json.loads(p.with_suffix(".json").read_text()) for k,p in shots.items()}
    (dest/"checkpoints.json").write_text(json.dumps(state,indent=2)+"\n")
    for item in ["inputs.jsonl","metrics.json","runtime.log"]:
        shutil.copyfile(source/item,dest/item)
    return shots

def publish(source,kind):
    result=EXP/"evidence"
    shots=archive_run(source,kind,result)
    if kind in ["assisted","direct"]:
        names=(["normal","limited","split-fault","fault-proof","restored","identity-preview","identity-confirmed","prediction","single-loss","stale-row-rejected","reassignment-ready","manual-reassignment","left-context-before","steer-during-loan","left-context-returned","instrument-close","pale-layout"] if kind=="assisted" else ["split-fault","arm-proof","remote-proof"])
        target=result/("seat" if kind=="assisted" else "direct-glass")
    else:
        names=list(shots)
        target=result/"size"/kind
    target.mkdir(parents=True,exist_ok=True)
    for name in names:
        shutil.copyfile(shots[name],target/(name+".png"))

def main():
    ap=argparse.ArgumentParser()
    for name in ["assisted","direct","480","720","focus","film","directfilm","exe"]:
        ap.add_argument("--"+name,required=True,type=Path)
    args=vars(ap.parse_args())
    for mode in ["assisted","direct","480","720"]:
        publish(args[mode],mode)
    archive_run(args["focus"],"focus",EXP/"evidence")
    manifest={"engine":"Godot 4.7.2 stable ed1daf0bf, Windows x86_64","executable_sha256":hashlib.sha256(args["exe"].read_bytes()).hexdigest(),"movies":{}}
    for mode,name in [("film","flight.mp4"),("directfilm","direct.mp4")]:
        directory=args[mode]
        archive_run(directory,mode,EXP/"evidence")
        frames=sorted((directory/"frames").glob("*.jpg"))
        wav=directory/"mixer.wav"
        import wave
        with wave.open(str(wav)) as sound:
            assert sound.getnchannels()==2
            seconds=sound.getnframes()/sound.getframerate()
        marks={k:round((p.stat().st_mtime_ns-frames[0].stat().st_mtime_ns)/1e9,2) for k,p in read_run(directory).items()}
        movie=EXP/"evidence"/name
        manifest["movies"][name]={"source_frames":len(frames),"viewport":list(Image.open(frames[0]).size),"first_frame_ms":int(frames[0].stem),"last_frame_ms":int(frames[-1].stem),"mixer_seconds":round(seconds,3),"sha256":hashlib.sha256(movie.read_bytes()).hexdigest(),"checkpoints_seconds":marks}
    (EXP/"evidence"/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
if __name__=="__main__":main()

