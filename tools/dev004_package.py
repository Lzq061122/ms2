"""Verify the actual launcher in a copy extracted from the local Windows ZIP."""
from pathlib import Path
from ctypes import wintypes
import ctypes,hashlib,json,os,subprocess,sys,time,zipfile
import psutil

dest=Path(sys.argv[1]).resolve()
folder=dest/"Windows"
exe="Regz-Strike.exe"
archive=dest/"Regz-DEV004-Windows-x64.zip"
with zipfile.ZipFile(archive,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as package:
    for f in sorted(folder.rglob("*")):
        if f.is_file():package.write(f,f.relative_to(dest))
test=dest/"launcher-check"
test.mkdir()
with zipfile.ZipFile(archive) as package:
    assert package.testzip() is None
    package.extractall(test)
game=test/"Windows"/exe
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
assert sha(game)==sha(folder/exe)==json.loads((folder/"BUILD.json").read_text())["sha256"]
os.environ["APPDATA"]=os.environ["LOCALAPPDATA"]=str(test)
subprocess.run(["cmd.exe","/d","/c","启动舰船歼灭.cmd"],cwd=game.parent,check=True,creationflags=subprocess.CREATE_NO_WINDOW)
user=ctypes.windll.user32
enum=ctypes.WINFUNCTYPE(wintypes.BOOL,wintypes.HWND,wintypes.LPARAM)
windows=[]
@enum
def callback(hwnd,_):
    pid=wintypes.DWORD()
    user.GetWindowThreadProcessId(hwnd,ctypes.byref(pid))
    if pid.value==game_proc.pid and user.IsWindowVisible(hwnd) and user.GetWindowTextLengthW(hwnd):
        windows.append(hwnd)
    return True
for _ in range(100):
    time.sleep(.15)
    game_proc=next((p for p in psutil.process_iter(["name","exe"]) if p.info['name']==exe and Path(p.info['exe'])==game),None)
    if game_proc:
        user.EnumWindows(callback,0)
        if windows:break
assert windows,"No game window"
time.sleep(2.6)
handle=wintypes.HWND(windows[0])
title=ctypes.create_unicode_buffer(256)
user.GetWindowTextW(handle,title,256)
evidence={"title":title.value,"responsive":not user.IsHungAppWindow(handle),"binary":sha(Path(game_proc.exe())),"zip":sha(archive)}
user.PostMessageW(handle,0x10,0,0)
evidence["exit"]=game_proc.wait(15)
print(evidence)
assert evidence["responsive"] and evidence["exit"]==0
(dest/"launcher.json").write_text(json.dumps(evidence,indent=2))
