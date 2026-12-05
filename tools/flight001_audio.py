"""Build the FT-01 training discharge from shipped CC0 textures and original oscillators."""
import argparse
import wave
from pathlib import Path

import numpy as np
from build_audio import RATE, band, db, decode, fade, level, noise, pulse, slice_at, timeline

OUT = Path(__file__).resolve().parents[1] / "game/integration/audio"


def write(name, signal, peak_db):
    samples = signal - signal.mean()
    samples *= db(peak_db) / np.max(np.abs(samples))
    with wave.open(str(OUT / (name + ".wav")), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(np.rint(samples * 32767).astype("<i2").tobytes())


def build(ffmpeg):
    laser = decode(ffmpeg,"laserLarge_003")
    mount = decode(ffmpeg,"impactMetal_004")
    t = timeline(1.06)
    # A short leading snap leaves space for the lower resonant discharge body.
    discharge = .27 * pulse(t, 365, 95, .14) + .34 * pulse(t, 112, 51, .24)
    discharge += .10 * pulse(t, 825, 235, .13)
    discharge += .30 * noise(t, 250, 1150, 216) * np.exp(-t/.23)
    discharge += .22 * noise(t, 850, 3300, 217) * np.exp(-t/.038)
    texture = level(slice_at(band(laser,185,2200),0,1.06),-19)
    discharge += .64 * texture * np.exp(-t/.48)
    write("pulse",fade(discharge,.004,.22),-6.3)

    t = timeline(.58)
    transfer = .27*pulse(t,148,69,.13) + .18*pulse(t,420,133,.090)
    transfer += .12*slice_at(band(mount,190,1750),0,.58)
    transfer += .19*noise(t,540,1620,218)*np.exp(-t/.06)
    write("pulse_mount",fade(transfer,.006,.11),-11.5)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    OUT.mkdir(parents=True,exist_ok=True)
    build(parser.parse_args().ffmpeg)
