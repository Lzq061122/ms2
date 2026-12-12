"""Stage a clean personal copy, restore the original joints and export the same source revision."""
from pathlib import Path
import argparse,subprocess,shutil,json,hashlib
root=Path(__file__).resolve().parents[1]
ap=argparse.ArgumentParser()
ap.add_argument('out',type=Path)
ap.add_argument('--base',type=Path,default=Path('E:/Agent/regz2/.local/dev003/delivery'))
ap.add_argument('--art',action='store_true')
ap.add_argument('--export',action='store_true')
a=ap.parse_args()
out=a.out.resolve()
project=out/'project'
steam=Path('E:/SteamLibrary/steamapps/common')
bl=steam/'Blender/blender.exe'
engine=steam/'Godot Engine/godot.windows.opt.tools.64.exe'
assert out!=a.base.resolve() and not (project/'.git').exists()
assert not project.exists() or (out/'sortie-rig.blend').exists(), "Use an empty DEV-004 output folder"
def run(args,log):
    with (out/log).open('w') as f:
        subprocess.run(args,stdout=f,stderr=subprocess.STDOUT,cwd=root,check=True,timeout=150)
    problems=[s for s in (out/log).read_text(errors='replace').splitlines() if 'ERROR:' in s or 'SCRIPT ERROR' in s]
    if problems: raise RuntimeError(problems[:12])
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
if not project.exists():
    shutil.copytree(a.base/'project',project,ignore=shutil.ignore_patterns('.godot','replay.gd*'))
private=project/'private_rx93'
# Use the exact delivered joints, six units and carrier.
for name in ['sortie-rig.blend','carrier.blend']:
    if not (out/name).exists():shutil.copy2(a.base/name,out/name)
for name,key in [('model.glb','model'),('deck.glb','deck'),('profile.json','profile')]:
    assert sha(private/name)==json.loads((a.base/'Windows/BUILD.json').read_text())[key]
assert (out/'sortie-rig.blend').exists()
assert sha(private/'profile.json')==sha(a.base/'project/private_rx93/profile.json')
(private/'sortie.json').write_text('{"rig":1}')
for f in (root/'game').rglob('*'):
    if f.suffix in ['.gd','.gdshader','.tscn','.godot','.uid'] and '.godot' not in f.parts:
        dst=project/f.relative_to(root/'game')
        dst.parent.mkdir(parents=True,exist_ok=True)
        if not dst.exists() or dst.read_bytes()!=f.read_bytes():shutil.copy2(f,dst)
if a.art:
    run([bl,'-b','--factory-startup','--python-exit-code','1','-P','tools/dev004_fleet.py','--',out],'fleet.log')
    run(['python','tools/dev004_audio.py',str(out)],'audio.log')
args=[engine,'--headless','--path',project]
run(args+['--import'],'import.log')
for script in (project/'integration/sortie').glob('*.gd'):
    run(args+['--script','res://integration/sortie/'+script.name,'--check-only'],script.stem+'-check.log')
for f in (project/'integration/sortie').glob('*.uid'):
    shutil.copy2(f,root/'game/integration/sortie'/f.name)
run(args+['--script',root/'tools/dev004_check.gd'],'scale-check.log')
if a.export:
    folder=out/'Windows'
    folder.mkdir(exist_ok=True)
    exe=folder/'Regz-Strike.exe'
    run(args+['--export-release','Windows Desktop',exe],'export.log')
    shutil.copytree(a.base/'Windows/licenses',folder/'licenses',dirs_exist_ok=True)
    for filename in ['AUTHORS.md','COPYRIGHT.txt','LICENSE.txt','LOGO_LICENSE.txt']:
        shutil.copy2(engine.parent/filename,folder/'licenses'/('Godot-'+filename))
    (folder/'licenses/SOURCES.txt').write_text(
        'DEV-004 / Personal local prototype. Godot 4.8 stable (MIT) https://godotengine.org/license/\n'
        'RX-93 model by さんてん, adapted locally. See Santen-RX93-Original-Readme.txt (CP932). No public distribution.\n'
        'Barlow Condensed, SIL OFL 1.1 https://github.com/jpt/barlow (instrument panels)\n'
        'Kenney Sci-Fi Sounds 1.0, CC0 https://kenney.nl/assets/sci-fi-sounds (remixed sounds)\n',
        encoding='utf-8-sig')
    (folder/'启动舰船歼灭.cmd').write_text('@echo off\nstart "" "%~dp0Regz-Strike.exe" --resolution 1920x1080\n',encoding='ascii')
    guide=root/'communication docs/DEV-004/PLAY.md'
    if guide.exists(): (folder/'操作说明.txt').write_text(guide.read_text(encoding='utf-8'),encoding='utf-8-sig')
    build={'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),'sha256':sha(exe),'model':sha(private/'model.glb'),'profile':sha(private/'profile.json'),'deck':sha(private/'deck.glb'),'escort':sha(private/'Escort.glb'),'cruiser':sha(private/'Cruiser.glb')}
    (folder/'BUILD.json').write_text(json.dumps(build,indent=2))
    print(build)
