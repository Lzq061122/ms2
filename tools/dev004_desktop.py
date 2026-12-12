"""Run the normal window driver on a separate, non-interactive Windows desktop."""
import subprocess, sys, ctypes, os
from ctypes import wintypes
user=ctypes.windll.user32
user.CreateDesktopW.restype=wintypes.HANDLE
user.CloseDesktop.argtypes=[wintypes.HANDLE]
name="RegzVerification"+str(os.getpid())
desk=user.CreateDesktopW(name,None,None,0,0x1ff,None)
if not desk:raise ctypes.WinError()
try:
    # STARTUPINFO in Python does not expose lpDesktop. Launch the driver on that
    # desktop so its game and its window enumeration share an isolated surface.
    class Start(ctypes.Structure):
        _fields_=[("cb",wintypes.DWORD),("reserved",wintypes.LPWSTR),("desktop",wintypes.LPWSTR),("title",wintypes.LPWSTR),
                  ("pos",wintypes.DWORD*8),("padding",wintypes.LPVOID),("handles",wintypes.HANDLE*3)]
    class Process(ctypes.Structure):
        _fields_=[("process",wintypes.HANDLE),("thread",wintypes.HANDLE),("pid",wintypes.DWORD),("tid",wintypes.DWORD)]
    si=Start()
    si.cb=ctypes.sizeof(si)
    si.desktop=name
    pi=Process()
    from pathlib import Path
    dest=Path(sys.argv[2])/(sys.argv[4]+'.log')
    cmd=[sys.executable,"-u","-c","import sys,runpy;sys.stdout=sys.stderr=open(sys.argv.pop(1),'w',encoding='utf-8',buffering=1);sys.argv.pop(0);sys.path.insert(0,'tools');runpy.run_path(sys.argv[0],run_name='__main__')",str(dest),*sys.argv[1:]]
    line=ctypes.create_unicode_buffer(subprocess.list2cmdline(cmd))
    kernel=ctypes.windll.kernel32
    if not kernel.CreateProcessW(None,line,None,None,False,0x08000000,None,None,ctypes.byref(si),ctypes.byref(pi)):raise ctypes.WinError()
    kernel.WaitForSingleObject(wintypes.HANDLE(pi.process),-1)
    status=wintypes.DWORD()
    kernel.GetExitCodeProcess(wintypes.HANDLE(pi.process),ctypes.byref(status))
    print(dest.read_text(encoding="utf-8")[-1800:])
    sys.exit(status.value)
finally:
    user.CloseDesktop(desk)
