"""Render cue layers from the project's licensed Kenney sources."""
from pathlib import Path
import subprocess,sys
import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter,sosfilt
import imageio_ffmpeg
out=Path(sys.argv[1])/'project/private_rx93'
files=Path('assets/source/audio/kenney/Audio')
def clip(name,pitch):
    src=next(files.glob(name+'*.ogg'))
    a=np.frombuffer(subprocess.check_output([imageio_ffmpeg.get_ffmpeg_exe(),'-v','error','-i',str(src),'-ac','1','-ar',str(round(44100/pitch)),'-f','f32le','-']),dtype='<f4')
    return a/max(.01,np.max(np.abs(a)))
def mix(name,length,parts):
    x=np.zeros(round(length*44100))
    for key,rate,gain,delay in parts:
        start=round(delay*44100)
        a=clip(key,rate)[:len(x)-start]
        x[start:start+len(a)]+=a*gain
    x=sosfilt(butter(2,[52,11600],fs=44100,btype='bandpass',output='sos'),x)
    x[-2205:]*=np.linspace(1,0,2205)
    x[:130]*=np.linspace(0,1,130)
    x=np.tanh(x*1.3)
    write(out/(name+'.wav'),44100,np.int16(x/np.max(np.abs(x))*22100))
a,b='impactMetal_003','impactMetal_004'
door='doorOpen'; jet='thrusterFire'; core='spaceEngineLarge'
mix('latch',.63,[(a,.66,.62,0),(b,1.02,.69,.089),(a,.39,.28,.12)])
mix('servo',1.31,[(door,.69,.66,0),('spaceEngineSmall',1.38,.19,.1),(b,.58,.36,.58),(door,1.2,.35,.73)])
mix('rail',3.92,[(b,.38,.85,0),(jet,.69,.73,.07),(core,.91,.45,.12)]+[(a,1+i*.04,.23,.39+i*.235) for i in range(12)])
mix('thump',1.29,[(a,.34,1,0),(jet,1.46,.91,.018),(door,1.84,.36,.13),(b,.62,.43,.59)])
mix('fin',.45,[('laserLarge',1.5,.72,0),('laserLarge',2.2,.44,.033),(a,1.45,.29,.02)])
mix('transit',3.11,[(core,1.34,.56,0),(jet,.55,.92,.84),(a,.28,.41,1.19)])
mix('steps',.29,[(a,1.53,.22,0),(b,.68,.65,.024)])
