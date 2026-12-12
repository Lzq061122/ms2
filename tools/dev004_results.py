"""Summarize release-only evidence, refuse to mark absent behavior as verified."""
from pathlib import Path
from collections import Counter
import json,hashlib,shutil,sys,wave
import numpy as np
root=Path(sys.argv[1])
def load(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def lines(f):return [json.loads(l) for l in f.read_bytes().splitlines()]
def records(label):
    return load(root/label/"Godot/app_userdata/Regz V2 - Carrier Sortie/sortie_03_0.json")
build=load(root/"Windows/BUILD.json")
check=load(root/"launcher.json")
assert sha(root/"Windows/Regz-Strike.exe")==build["sha256"]==check["binary"]
assert sha(root/"Regz-DEV004-Windows-x64.zip")==check["zip"] and check["responsive"] and not check["exit"]
result={"build":build,"launcher":check,"baseline":"8e08ab8745052890dedceddcdf1949bf2291bc8b","dispatch":"71e1cb661e415a00de3a168283672bcb4f3b420f","method":"Shipping EXE, keyboard and mouse messages on an isolated Windows desktop. In-game proof output observed read-only. Time intervals exclude initial presentation.","runs":{}}
pics=root/"Screenshots"
pics.mkdir(exist_ok=True)
for label in ("campaign","restart","melee","loss","training","idle","systems","systems-long","idle-repeat"):
    path=root/label
    if label in ("systems-long","idle-repeat") and not path.is_dir():continue
    events=lines(path/"events.jsonl")
    shots=load(path/"shots.json")
    def all_of(name):return [e for e in events if e["event"]==name]
    def checkpoint(name):
        return load(path/next(m["image"].replace(".png",".json") for m in shots if m["name"]==name))
    log=(path/"game.log").read_text(encoding="utf8")
    assert "ERROR" not in log and events[-1]["event"]=="end"
    frame=np.loadtxt(path/"frames-us.csv")[1:]/1000.
    data={**events[0],"ready_ms":all_of("deck_ready")[0]["ms"],"duration":events[-1]["wall"],"frames":len(frame),"fps":round(1000/frame.mean(),2),
          "p95_ms":round(float(np.percentile(frame,95)),2),"worst_ms":round(float(np.max(frame)),2),"focus_losses":len(all_of("focus_lost")),
          "phases":[e["phase"] for e in all_of("phase")],"ai":sorted(set(e["to"] for e in all_of("tactic"))),
          "salvos":dict(Counter(e["id"] for e in all_of("salvo"))),"enemy_hits":dict(Counter(e["id"] for e in all_of("salvo") if e["hit"])),
          "hits_by_part":dict(Counter(e["id"]+"/"+e["part"] for e in all_of("damage"))),"fins":dict(Counter(e["unit"] for e in all_of("fin_pulse"))),
          "docking":all_of("dock"),"objectives":all_of("objective"),"outcomes":all_of("result"),"screenshots":len(shots),"events_sha256":sha(path/"events.jsonl")}
    if (path/"mixer.wav").exists():
        with wave.open(str(path/"mixer.wav")) as f:
            pcm=np.frombuffer(f.readframes(f.getnframes()),dtype="<i2").astype(float)
            assert f.getnchannels()==2 and pcm.std()>20
            vid=root/(label.capitalize()+".mp4")
            data["capture"]={"rate_hz":f.getframerate(),"seconds":f.getnframes()/f.getframerate(),"peak":float(np.max(abs(pcm)))/32768,
                  "stereo":True,"frame_samples":len(list((path/"frames").glob("*.jpg"))),"video":vid.name,"sha256":sha(vid)}
    for shot in shots:
        shutil.copy2(path/shot["image"],pics/(label+"-"+shot["image"][:3]+"-"+shot["name"]+".png"))
    r=data["outcomes"][-1]
    if label=="campaign":
        assert r["outcome"]=="完成" and r["stage"]==4 and "CV-01" in r["kills"] and any(i.startswith("MS-") for i in r["kills"])
        assert len(data["fins"])==6 and max(data["fins"].values())>1 and min(r["hits"])>=1 and data["enemy_hits"]
        assert all_of("dock") and any(k.startswith("CV-01/T") for k in r["disabled"])
    if label=="restart":
        previous=result["runs"]["campaign"]["outcomes"][0]
        state=checkpoint("remaining")["sortie"]
        data["restored"]={k:state[k] for k in ["runs","ammo","pilot","suit","loaded"]}
        assert r["outcome"]=="提前返航" and state["ammo"]==previous["remaining"] and state["runs"]==1
    if label=="melee":
        data["blade"]=all_of("edge_contact")
        assert r["cuts"]>=1 and data["blade"] and r["swings"]>=r["cuts"]
    if label in ("idle","idle-repeat"):
        data["driver_timed_out"]="Timed out" in (root/(label+".log")).read_text(encoding="utf8")
        if label=="idle-repeat":assert not data["driver_timed_out"]
        states=lines(path/"states.jsonl")
        last=next(x["sortie"]["battle"] for x in reversed(states) if x["sortie"]["phase"]=="flight")
        data["idle_observation"]={"core":last["own"]["hp"]["core"],"escorts":[[e["mode"],sum(e["shots"])] for e in last["actors"][1:]],"reason":"player loss" if r["outcome"]=="失败" else "survived until trial closed"}
        assert len(data["salvos"])>=2 and all(n>20 for n in data["salvos"].values())
    if label=="loss":
        assert r["outcome"]=="失败" and r["own"]["core"][1]==0 and "retry" in [m["name"] for m in shots]
    if label in ("systems","systems-long"):
        assert {"CV-01/bridge","CV-01/drive"}.issubset(r["disabled"])
        e=checkpoint("disabled cruiser")["sortie"]["battle"]["actors"][0]
        assert e["mode"]=="失能" and e["hp"]["core"][1]>0 and np.linalg.norm(e["v"])>.05
        off=next(hit for hit in all_of("damage") if hit["id"]=="CV-01" and hit["part"]=="bridge" and hit["disabled"])
        assert not [u for u in all_of("salvo") if u["id"]=="CV-01" and u["wall"]>off["wall"]]
        data["disabled_cruiser"]=e
        data["observation_s"]=round(r["seconds"]-off["t"],2)
        if label=="systems-long":
            assert data["observation_s"]>=14 and data["salvos"].get("CV-01",0)>0
    if label=="training":
        assert [e["mission"] for e in data["outcomes"]]==["自由训练","武器测试"] and all(e["outcome"]=="完成" for e in data["outcomes"])
        assert r["hits"]==[1,1,6] and len(records("old-profile")["history"])==5
        data["restored_runs"]=checkpoint("DEV003 save restored")["sortie"]["runs"]
    result["runs"][label]=data
    print(label,data["fps"],data["p95_ms"],r["outcome"],r["hits"],r["kills"])
result["screenshots"]=len(list(pics.glob("*.png")))
result["saved_outcomes"]=[h["outcome"] for h in records("pilot")["history"]]
assert result["saved_outcomes"]==["完成","提前返航"]
result["blend_sha256"]={f.name:sha(f) for f in root.glob("*.blend")}
(root/"RESULTS.json").write_text(json.dumps(result,indent=2,ensure_ascii=False)+"\n",encoding="utf8")
