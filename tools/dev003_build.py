"""Stage a clean personal copy, restore the original joints and export the same source revision."""
from pathlib import Path
import argparse,subprocess,shutil,json,hashlib
root=Path(__file__).resolve().parents[1]
ap=argparse.ArgumentParser()
ap.add_argument('out',type=Path)
ap.add_argument('--base',type=Path,default=Path('E:/Agent/regz2/.local/flight003'))
ap.add_argument('--source',type=Path,default=Path('E:/Agent/regz2-asset-001/.local/asset001/rx93-santen-source/imported.blend'))
ap.add_argument('--rig',action='store_true')
ap.add_argument('--art',action='store_true')
ap.add_argument('--export',action='store_true')
a=ap.parse_args()
out=a.out.resolve()
project=out/'project'
steam=Path('E:/SteamLibrary/steamapps/common')
bl=steam/'Blender/blender.exe'
engine=steam/'Godot Engine/godot.windows.opt.tools.64.exe'
assert out!=a.base.resolve() and not (project/'.git').exists()
assert not project.exists() or (out/'sortie-rig.blend').exists(), "Use an empty DEV-003 output folder"
def run(args,log):
    with (out/log).open('w') as f:
        subprocess.run(args,stdout=f,stderr=subprocess.STDOUT,cwd=root,check=True,timeout=150)
    problems=[s for s in (out/log).read_text(errors='replace').splitlines() if 'ERROR:' in s or 'SCRIPT ERROR' in s]
    if problems: raise RuntimeError(problems[:12])
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
if not project.exists():
    shutil.copytree(a.base/'project',project,ignore=shutil.ignore_patterns('.godot','replay.gd*'))
private=project/'private_rx93'
if a.rig:
    run([bl,'-b','--factory-startup','--disable-autoexec','--python-exit-code','1','-P','tools/asset001_prepare_santen.py','--',a.source,private,'--sortie'],'rig.log')
assert (out/'sortie-rig.blend').exists()
assert sha(private/'profile.json')==sha(a.base/'project/private_rx93/profile.json')
(private/'sortie.json').write_text('{"rig":1}')
for f in (root/'game').rglob('*'):
    if f.suffix in ['.gd','.gdshader','.tscn','.godot','.uid'] and '.godot' not in f.parts:
        dst=project/f.relative_to(root/'game')
        dst.parent.mkdir(parents=True,exist_ok=True)
        if not dst.exists() or dst.read_bytes()!=f.read_bytes():shutil.copy2(f,dst)
if a.art:
    run([bl,'-b','--factory-startup','--python-exit-code','1','-P','tools/dev003_deck.py','--',out],'deck.log')
    run(['python','tools/dev003_audio.py',str(out)],'audio.log')
args=[engine,'--headless','--path',project]
run(args+['--import'],'import.log')
for script in (project/'integration/sortie').glob('*.gd'):
    run(args+['--script','res://integration/sortie/'+script.name,'--check-only'],script.stem+'-check.log')
for f in (project/'integration/sortie').glob('*.gd.uid'):
    shutil.copy2(f,root/'game/integration/sortie'/f.name)
if a.export:
    folder=out/'Windows'
    folder.mkdir(exist_ok=True)
    exe=folder/'Regz-Sortie.exe'
    run(args+['--export-release','Windows Desktop',exe],'export.log')
    shutil.copytree(a.base/'Windows/licenses',folder/'licenses',dirs_exist_ok=True)
    for filename in ['AUTHORS.md','COPYRIGHT.txt','LICENSE.txt','LOGO_LICENSE.txt']:
        shutil.copy2(engine.parent/filename,folder/'licenses'/('Godot-'+filename))
    (folder/'licenses/SOURCES.txt').write_text(
        'DEV-003 / Personal local prototype. Godot 4.8 stable (MIT) https://godotengine.org/license/\n'
        'RX-93 model by さんてん, adapted locally. See Santen-RX93-Original-Readme.txt (CP932). No public distribution.\n'
        'Barlow Condensed, SIL OFL 1.1 https://github.com/jpt/barlow (instrument panels)\n'
        'Kenney Sci-Fi Sounds 1.0, CC0 https://kenney.nl/assets/sci-fi-sounds (remixed sounds)\n',
        encoding='utf-8-sig')
    (folder/'启动出击.cmd').write_text('@echo off\nstart "" "%~dp0Regz-Sortie.exe" --resolution 1920x1080\n',encoding='ascii')
    guide=root/'communication docs/DEV-003/PLAY.md'
    if guide.exists(): (folder/'操作说明.txt').write_text(guide.read_text(encoding='utf-8'),encoding='utf-8-sig')
    build={'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),'sha256':sha(exe),'model':sha(private/'model.glb'),'profile':sha(private/'profile.json'),'deck':sha(private/'deck.glb')}
    (folder/'BUILD.json').write_text(json.dumps(build,indent=2))
    print(build)
