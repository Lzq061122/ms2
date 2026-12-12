"""Drive only the normal Windows window. Use an isolated Windows app-data directory for each campaign."""
from argparse import Namespace, ArgumentParser
from pathlib import Path
import time,os
from dev002_drive import Client,KEYS,click_panel
from flight002_drive import wheel
from flight003_window import middle

p=ArgumentParser()
p.add_argument("root",type=Path)
p.add_argument("name")
p.add_argument("--exe",action="store_true")
p.add_argument("--film",action="store_true")
p.add_argument("--profile",default='sandbox')
p.add_argument("--test",choices=["campaign","restart","regress","early","contact","failure"],default="campaign")
args=p.parse_args()
root=args.root.resolve()
out=root/args.name
appdata=root/args.profile
appdata.mkdir(exist_ok=True)
os.environ["APPDATA"]=str(appdata)
os.environ["LOCALAPPDATA"]=str(appdata)
KEYS["Home"]=36
def data():
    state=c.state()
    if not state["focused"]:c.foreground()
    return state["sortie"]
def wait(fn,timeout=12):
    limit=time.monotonic()+timeout
    while time.monotonic()<limit:
        a=data()
        if fn(a):return a
        time.sleep(.065)
    raise RuntimeError(("Timed out",data()))
def stage(name,sec=.28):
    a=wait(lambda s:s['phase']==name and s['seconds']>=sec and not s['busy'])
    print(name,a['runs'],a['ammo'],a['loaded'],flush=True)
    return a
def snap(name):
    c.foreground()
    return c.shot(name)
def key(*keys):
    c.foreground()
    c.key(*keys)
def start():
    global c
    c=Client(Namespace(out=out,width=1920,project=root/'project',exe=(root/'Windows/Regz-Strike.exe' if (root/'Windows/Regz-Strike.exe').exists() else root/'Windows/Regz-Sortie.exe') if args.exe else None,tour=args.film))
    c.foreground()
def depart():
    stage('bunks')
    snap('beds')
    key("Enter")
    stage("locker",.9)
    key('Right','C')
    time.sleep(.4)
    snap('flight suit')
    key("Enter")
    stage("brief",.98)
    snap('briefing')
    key("Enter")
    stage("reveal",1.9)
    snap('window')
    key("Enter")
    stage("fit",.2)
    snap("mounted")
    key("3")
    time.sleep(.49)
    snap('lifting')
    wait(lambda a:not a['busy'] and not a['loaded'][2])
    key("Enter")
    stage("board",1.7)
    snap("bridge")
    stage("panel",1.1)
    snap("board")
    key("M")
    time.sleep(.6)
    snap("monitor")
    key("Enter")
    stage("voyage",.91)
    snap("hull")
    stage("voyage",5.48)
    snap("arrival")
    stage("launch",3.6)
    snap("rail")
    stage("flight",3.2)
    snap("flight")
def recover(prefix,expected):
    if not data()['returning']:key("L")
    wait(lambda a:a['returning'])
    assert not data()['eligible']
    key('L')
    time.sleep(.4)
    assert data()['phase']=='flight'
    c.hold(["S"],4.26)
    wait(lambda a:a["eligible"] and a["gate"]["speed"]<.3,6)
    snap(prefix+' approach')
    key('L')
    stage('recover',3.2)
    snap(prefix+' recovery')
    a=stage('results',1.1)
    snap(prefix+' results')
    assert a['progress']['outcome']==expected,a
    return a

def combat():
    identify()
    wait(lambda a:c.state()['lock_id']=='SILT-2' and c.state()['ready'])
    c.click()
    wait(lambda a:a['progress']['hits'][0]>0)
    time.sleep(.37)
    snap("breach")
    key("7")
    time.sleep(.38)
    key("F3")
    time.sleep(.49)
    snap("fin deployment")
    time.sleep(.88)
    snap("fin group")
    wait(lambda a:a['progress']['fired'][2]==6)
    time.sleep(.52)
    snap("fin return")
    key("F3","6")
    wait(lambda a:a['active']==1 and not a['exchange'] and c.state()['ready'])
    snap("launcher")
    c.click()
    wait(lambda a:a['progress']['hits'][1]>0)
    wait(lambda a:all(unit=="架" for unit in a["fin"]))
    a=data()
    assert min(a['progress']['hits'])>0 and a['progress']['sections'],a
    snap("weapons complete")

def campaign():
    depart()
    assert data()['runs']==0 and data()['mission']==0 and not data()['loaded'][2]
    wait(lambda a:c.state()['speed']<.1)
    identify()
    c.click()
    wait(lambda a:a['ammo'][0]==35 and a["progress"]["hits"][0]>0)
    key('N')
    a=recover("free","完成")
    assert a['runs']==1 and a['ammo']==[35,6,12]
    key('Enter')
    assert stage("brief",1.)['mission']==1
    snap("test briefing")
    key("Enter")
    stage("reveal",1.9)
    key("Enter")
    a=stage('fit')
    assert a['loaded']==[True,True,False] and a['ammo']==[35,6,12]
    snap("restored loadout")
    key('Enter')
    stage("panel",1.1)
    key('R')
    wait(lambda a:a['ammo']==[36,6,12])
    snap("supply")
    key('Enter')
    stage("voyage",.65)
    key("Enter")
    stage("flight",4.32)
    key('N')
    combat()
    a=recover("test","完成")
    assert a['runs']==2 and a['ammo']==[35,5,6] and a['progress']['equipment']==[True,True,False]
    key('Esc')
    stage('bunks',.8)
    snap('two records')
    key("N")
    stage("overwrite")
    key("Esc")
    stage('bunks')
    key("Esc")
    wait(lambda a:a['quit'])
    snap('exit')
    key("Enter")
    c.proc.wait(timeout=12)

def restart():
    stage("bunks")
    snap('restart')
    key('Q')
    a=stage('panel',1.21)
    assert [a['pilot'],a['suit'],a['runs']]==[1,1,2] and a['loaded']==[True,True,False] and a['ammo']==[35,5,6],a
    snap('readback')
    key('Enter')
    stage('voyage')
    key('Enter')
    stage('flight',4.3)
    snap("relaunched")
    assert data()['ammo']==[35,5,6]
    recover('repeat','完成')

def identify():
    c.mouse("right",True)
    try:
        c.move_mouse(17,-38)
        time.sleep(.55)
        st=snap("sight")
        assert st['avionics']['sight_id']=="SILT-2",st['seat_camera']
        c.edge('Y',True)
        time.sleep(.51)
        assert snap('identity')['avionics']['preview']=="SILT-2"
        c.edge('Y',False)
        time.sleep(.23)
        assert snap('accepted')['reference_id']=="SILT-2"
    finally:c.mouse('right',False)
    time.sleep(.8)

def early():
    stage('bunks')
    key('Q')
    stage('panel')
    key('Esc')
    stage('fit')
    key('Esc')
    stage('brief')
    key('Right','Enter')
    stage('reveal')
    key('Enter')
    stage('fit')
    key('Enter')
    stage('panel')
    key('Enter')
    stage('voyage')
    key('Enter')
    stage('flight',4.6)
    identify()
    recover("early","提前返航")

def regression():
    stage('bunks')
    key('Right','Enter')
    a=stage('locker')
    assert a['bed']==1
    key('Esc')
    stage('bunks')
    key('N')
    stage('overwrite')
    key('Enter')
    stage('locker')
    key('Enter')
    stage('brief')
    key('Right','Enter')
    stage('reveal',1.8)
    snap("reveal")
    key('Enter')
    stage('fit')
    key('2')
    wait(lambda a:not a['busy'] and not a['loaded'][1])
    key('Enter')
    time.sleep(.4)
    assert data()['phase']=='fit'
    snap("incomplete kit")
    key('Esc')
    stage('brief')
    key('Left','Enter')
    stage('reveal')
    key('Enter')
    stage('fit')
    key('Enter')
    stage('panel')
    c.click()
    key('G','7','W','Enter')
    stage('voyage')
    key('Enter')
    stage('flight',4.4)
    key('6')
    time.sleep(.36)
    st=snap("no launcher")
    assert st['shots']==0 and not st['independent_aim'] and st['sortie']['active']==0 and not st['sortie']['loaded'][1]
    key('U')
    time.sleep(.92)
    assert snap("support")["two_handed"]
    key('U','M')
    time.sleep(.91)
    assert snap("precision")['weapon_mode']=='PRECISION'
    key('M','G')
    c.move_mouse(38,0)
    time.sleep(.7)
    st=snap("independent")
    assert st['independent_aim'] and abs(st['hull_forward'][0])<.01 and abs(st['muzzle_direction'][0])>.03,st['muzzle_direction']
    c.move_mouse(-38,0)
    time.sleep(.72)
    key('G')
    middle(c,True)
    time.sleep(.44)
    assert snap('focus')['zoom']>1.95
    c.mouse('right',True)
    c.move_mouse(0,-61)
    time.sleep(.39)
    st=snap('look')
    assert st['look'] and st['zoom']<1.1 and st['seat_camera']['basis'][2][1]<.12
    c.mouse('right',False)
    middle(c,False)
    time.sleep(.84)
    c.edge('V',True)
    assert snap('status loan')['avionics']['borrowed']
    c.edge('V',False)
    identify()
    c.edge('F',True)
    time.sleep(.25)
    assert snap('pointer')['avionics']['pointer_active']
    click_panel(c,1,.85,.92)
    time.sleep(.75)
    assert snap('touch')['avionics']['contact_count']>0
    c.edge('F',False)
    time.sleep(.41)
    key("F5","F6")
    time.sleep(.85)
    st=snap('faults')
    assert len(st['avionics']['alerts'])>=2 and st['thruster_fault'] and st['arm_fault']
    key('B')
    time.sleep(.15)
    assert any(x['acknowledged'] for x in snap('ack')['avionics']['alerts'])
    key("F7","F9")
    time.sleep(1.19)
    st=snap("lost")
    assert not st['arm_fault'] and not st['thruster_fault'] and st['contacts'][1]['state']=='LOST'
    key("F9","N")
    time.sleep(.6)
    assert snap('restored')['contacts'][1]['state']=='LIVE'
    key("7")
    time.sleep(.56)
    assert not all(x=="架" for x in snap("separation")["sortie"]["fin"])
    key("M")
    wait(lambda a:all(u in ["架","充"] for u in a['fin']))
    assert data()['progress']['fired'][2]==0
    key("M","Tab")
    wheel(c,-1)
    c.edge('Shift',True)
    try:
        c.edge('W',True)
        time.sleep(.58)
        st=snap("boost")
        assert st['boost_active'] and not st['coupled'] and st['speed_limit']==280,st['speed_limit']
        c.edge('W',False)
    finally:c.edge('Shift',False)
    time.sleep(.28)
    assert abs(snap('coast')['speed']-st['speed'])<4
    c.edge('X',True)
    time.sleep(.33)
    assert snap("brake")['brake_input']
    c.edge('X',False)
    key("Tab")
    time.sleep(.8)
    key('H')
    c.click()
    key("W","7")
    snap("card")
    key("Esc","Home","Home")
    a=stage("results")
    assert a["progress"]["outcome"]=="中止"
    snap("abort")

def contact():
    stage("bunks")
    key("Q")
    stage("panel")
    key("Enter")
    stage("voyage")
    key("Enter")
    stage("flight",4.35)
    c.edge("Shift",True)
    try:
        c.edge("W",True)
        wait(lambda a:a['progress']['damaged'],8)
        c.edge("W",False)
        snap("contact")
    finally:c.edge("Shift",False)

def failure():
    stage("bunks")
    key("Q")
    stage("panel")
    key("Enter")
    stage("voyage")
    key("Enter")
    stage("flight",.1)
    c.edge("Shift",True)
    try:
        c.edge("W",True)
        wait(lambda a:a["failure"],6)
    finally:
        c.edge("W",False)
        c.edge("Shift",False)
    snap("range failure")
    time.sleep(.9)
    for i in range(4):
        a=data()
        if a['eligible']:break
        direction='S' if a['gate']['offset'][2]>0 else 'W'
        deceleration=11.25 if direction=='S' else 3.35
        c.edge(direction,True)
        try:
            wait(lambda x:abs(x['gate']['offset'][2])<6+(x['gate']['speed']+.8)**2/(2*deceleration),12)
        finally:c.edge(direction,False)
        wait(lambda x:x['gate']['speed']<.3,8)
    assert data()["eligible"],data()
    snap("failure approach")
    key("L")
    a=stage("results",1)
    assert a['progress']['outcome']=='失败'
    snap('failure saved')

if __name__=="__main__":
    start()
    try:
        {"campaign":campaign,"restart":restart,"regress":regression,"early":early,"contact":contact,"failure":failure}[args.test]()
    finally:c.close()
