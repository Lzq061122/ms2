"""Black-box tests. Windows messages to the shipping window, observed via read-only proof samples."""
import sys,time,os
from pathlib import Path
from dev002_drive import KEYS
mode=sys.argv.pop(2)
import dev003_drive as base
from dev003_drive import stage,wait,data,snap,key
KEYS.update({"End":35,",":188,".":190,"/":191})
def launch():
    a=stage("bunks")
    snap("crew records")
    key("Enter")
    stage("locker")
    key("Enter")
    stage("brief",.92)
    key("Left")
    if mode=="loss":key("F","C")
    time.sleep(.38)
    snap("combat briefing")
    key("Enter")
    stage("reveal",1.63)
    key("Enter")
    stage("fit")
    snap("equipment")
    key("Enter")
    stage("panel",.93)
    if mode=="restart":
        before=snap("remaining")["sortie"]
        assert before["runs"]>=1 and before["ammo"]!=[36,6,12]
        print("readback",before["runs"],before["ammo"])
    key("R")
    time.sleep(.4)
    snap("preflight")
    key("Enter")
    if mode!="campaign":
        stage("voyage")
        key("Enter")
    else:
        stage("voyage",4.7)
        snap("arrival")
    stage("launch",4.36)
    snap("catapult")
    a=stage("flight",.56)
    assert a["mission"]==2
    snap("contacts")
def shot():
    c.foreground()
    c.click()
    time.sleep(.285)
def dock(expected):
    key('L')
    time.sleep(.31)
    key('End')
    wait(lambda a:a["returning"] and a["eligible"],80)
    snap("approach")
    key('L')
    stage("recover",3)
    snap("inbound")
    r=stage("results",1)
    snap("debrief")
    assert r["progress"]["outcome"]==expected,r["progress"]
    print(r["progress"],flush=True)
def lock(tag,timeout=24):
    wait(lambda a:c.state()["lock_id"]==tag and c.state()["ready"],timeout)
def run():
    key("End")
    lock("MS-01")
    time.sleep(3.0)
    key("7")
    time.sleep(.55)
    key("F3")
    time.sleep(.63)
    snap("six fins")
    key("F3")
    time.sleep(1.1)
    base.middle(c,True)
    time.sleep(.7)
    snap("escort approach")
    time.sleep(.66)
    snap("pincer")
    base.middle(c,False)
    time.sleep(1.2)
    snap("escort fire")
    for tag in ["MS-01","MS-02"]:
        for _ in range(13):
            if tag in data()['progress']['kills']:break
            if c.state()['lock_id']==tag:
                shot()
            else:time.sleep(.22)
        snap(tag+" aftermath")
    if data()['battle']['stage']<2:
        wait(lambda a:a['battle']['stage']>=2,22)
    if c.state()['reference_id']!="CV-01":key(",")
    key("6")
    lock("CV-01",48)
    snap("capital lock")
    key("/")
    time.sleep(.71)
    snap("turret")
    shot()
    time.sleep(3.76)
    snap("turret delta")
    for _ in range(5):
        lock("CV-01")
        shot()
        time.sleep(1.18)
        if data()['battle']['stage']>=3:break
    snap("salvo")
    key("5")
    time.sleep(1.24)
    for _ in range(24):
        if data()["battle"]['stage']>=3:break
        if c.state()['lock_id']=="CV-01":shot()
        else:time.sleep(.3)
    snap("destroyed")
    print(data()['progress'])
    dock("完成")
def systems():
    key("End")
    for tag in ["MS-01","MS-02"]:
        lock(tag)
        for _ in range(10):
            if tag in data()['progress']['kills']:break
            if c.state()['lock_id']==tag:shot()
            else:time.sleep(.19)
    wait(lambda a:a["battle"]["stage"]>=2,35)
    key(",")
    lock("CV-01",38)
    wait(lambda a:next(r for r in c.state()["contacts"] if r["id"]=="CV-01")["distance"]<680.,32)
    for part in ["drive","bridge"]:
        for _ in range(8):
            if data()["battle"]["part"]==part:break
            key("/")
            time.sleep(.17)
        assert data()["battle"]["part"]==part
        lock("CV-01")
        time.sleep(.42)
        snap(part+" lock")
        for _ in range(7):
            shot()
            if "CV-01/"+part in data()["progress"]["disabled"]:break
        time.sleep(.36)
        snap(part+" offline")
        assert "CV-01/"+part in data()["progress"]["disabled"]
    print(data()["progress"])
    time.sleep(14)
    snap("disabled cruiser")
    key("Home","Home")
    stage("results")
def melee():
    key("End")
    for tag in ["MS-01","MS-02"]:
        lock(tag)
        for _ in range(9):
            if tag in data()['progress']['kills']:break
            if c.state()['lock_id']==tag:shot()
            else:time.sleep(.24)
    snap('escort clearance')
    wait(lambda a:a["battle"]["stage"]>=2,35)
    key(",")
    lock("CV-01",38)
    key("9")
    time.sleep(2)
    snap('draw')
    def dist():
        return next(x['distance'] for x in c.state()['contacts'] if x["id"]=="CV-01") or 1e4
    for r in [360,160,82,46]:
        wait(lambda a:dist()<r,45)
        snap('approaching '+str(r))
    key("F3")
    for j in range(12):
        if data()["progress"]["cuts"]:break
        c.click()
        time.sleep(.22)
        snap("sweep")
        time.sleep(.84)
    snap('after cut')
    print(data()['progress'])
    assert data()["progress"]["cuts"]>0
    key("Home","Home")
    stage("results",.9)
def training():
    stage("bunks")
    key("Q")
    r=stage("panel",1.0)
    snap("DEV003 save restored")
    assert r["pilot"]==r["suit"]==1 and r['runs']==3 and r['loaded']==[True,True,False] and r['ammo']==[35,5,6],r
    key("Enter")
    stage("voyage")
    key("Enter")
    stage("flight",4.6)
    snap("free flight")
    lock("SILT-2")
    shot()
    assert data()["progress"]["hits"][0]==1
    base.recover("free","完成")
    key("Enter")
    assert stage("brief",1.)["mission"]==1
    key("Enter")
    stage("reveal")
    key("Enter")
    stage("fit")
    key("Enter")
    stage("panel",1)
    key("R")
    time.sleep(.43)
    key("Enter")
    stage("voyage")
    key("Enter")
    stage("flight",4.48)
    lock("SILT-2")
    shot()
    key("7")
    wait(lambda a:a["progress"]["fired"][2]==6)
    snap("training fins")
    key("6")
    wait(lambda a:a['active']==1 and not a['exchange'] and c.state()['ready'])
    shot()
    wait(lambda a:min(a["progress"]["hits"])>0)
    snap("practice complete")
    base.recover("weapons","完成")
    assert data()["runs"]==5
if os.getenv("REGZ_DESKTOP"):
    import dev002_drive
    def local(self):
        dev002_drive.USER.SetForegroundWindow(self.hwnd)
        if not self.state()['focused']:time.sleep(.09)
    dev002_drive.Client.foreground=local
base.start()
c=base.c
acquire=c.foreground
def retry():
    for _ in range(8):
        try:return acquire()
        except RuntimeError:time.sleep(.16)
    acquire()
c.foreground=retry
try:
    if mode=="training":training()
    else:launch()
    if mode=="campaign":run()
    elif mode=="melee":melee()
    elif mode=="systems":systems()
    elif mode=="restart":dock("提前返航")
    elif mode in ("loss","idle"):
        if mode=="loss":key("End")
        time.sleep(13)
        snap("under attack")
        def exhausted(a):
            return mode=="idle" and all(e["mode"]=="撤退" and sum(e["shots"])==54 for e in a["battle"]["actors"][1:])
        end=wait(lambda a:a['phase']=="results" or exhausted(a),130)
        if end["phase"]=="results":
            time.sleep(1.4)
            snap('loss')
            assert data()['progress']['outcome']=='失败'
            key("Q")
            stage("panel",1)
            snap("retry")
        else:
            snap("withdrawal")
            print("Escorts exhausted their magazines. Pilot survived.", end["battle"]["own"]["hp"]["core"])
    elif mode!="training":raise ValueError(mode)
finally:c.close()
