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

mix('slash',.82,[('laserLarge',.68,.68,0),(jet,1.8,.88,.085),(core,2.3,.26,.03),(a,.47,.45,.26)])
mix('breach',2.32,[(jet,.45,.8,.06),(core,.59,.7,.1),(b,.28,.97,0),(a,.35,.67,.24),(a,.23,.61,.68),(b,.41,.46,.81)])
mix('incoming',.67,[('laserLarge',.81,.89,0),(b,.72,.53,.05),(jet,2.36,.54,.04)])
mix('arc',.68,[(door,1.87,.46,.012),('laserLarge',.42,.45,0),(core,2.7,.37,.052)])
mix('shards',.85,[(a,.66,.68,0),(b,.44,.59,.025),(b,1.44,.5,.133),(a,1.02,.41,.182),(a,1.55,.32,.27)])
