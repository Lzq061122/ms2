"""Rebuild the Regz V2 audio stems from the checked-in CC0 source samples."""

import argparse
import hashlib
import json
import subprocess
import wave
from pathlib import Path

import numpy as np
from scipy import signal


ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "assets/source/audio/kenney/Audio"
PROCESSED = ROOT / "assets/processed/audio"
GAME = ROOT / "game/content/audio"
RATE = 48000


def seconds(value):
    return round(value * RATE)


def timeline(duration):
    return np.arange(seconds(duration)) / RATE


def band(samples, low, high):
    coefficients = signal.butter(3, (low, high), fs=RATE, btype="bandpass", output="sos")
    return signal.sosfiltfilt(coefficients, samples)


def db(gain_db):
    return 10 ** (gain_db / 20)


def rms(samples):
    return np.sqrt(np.mean(np.square(samples)))


def level(samples, target_rms_db):
    return samples * (db(target_rms_db) / max(rms(samples), 1e-12))


def fade(samples, attack, release):
    samples = samples.copy()
    if attack:
        samples[:seconds(attack)] *= np.sin(np.linspace(0, np.pi / 2, seconds(attack))) ** 2
    if release:
        samples[-seconds(release):] *= np.cos(np.linspace(0, np.pi / 2, seconds(release))) ** 2
    return samples


def slice_at(samples, start, duration):
    result = np.zeros(seconds(duration))
    segment = samples[seconds(start):seconds(start) + result.size]
    result[:segment.size] = segment
    return result


def pulse(time, initial_hz, final_hz, falloff):
    return signal.chirp(time, initial_hz, time[-1], final_hz, method="logarithmic") * np.exp(-time / falloff)


def noise(time, low, high, seed):
    rng = np.random.default_rng(seed)
    return level(band(rng.standard_normal(time.size), low, high), -16)


def window(samples, at, duration, overlap):
    count = seconds(overlap)
    segment = slice_at(samples, at, duration + overlap)
    crossfade = np.sin(np.linspace(0, np.pi / 2, count)) ** 2
    result = segment[count:].copy()
    result[-count:] = result[-count:] * (1 - crossfade) + segment[:count] * crossfade
    return result


def decode(ffmpeg, name):
    source = SOURCES / (name + ".ogg")
    data = subprocess.check_output(
        [ffmpeg, "-nostdin", "-v", "error", "-i", str(source),
         "-f", "f32le", "-ac", "1", "-ar", str(RATE), "pipe:1"]
    )
    return np.frombuffer(data, dtype="<f4").astype(np.float64)


def write_track(name, samples, peak_db=None):
    samples = samples - np.mean(samples)
    peak = np.max(np.abs(samples))
    if peak_db is not None:
        samples *= db(peak_db) / max(peak, 1e-12)
    elif peak > 0.95:
        raise ValueError(f"{name}: loop peak above -0.45 dBFS ({peak:0.3f})")
    quantized = np.rint(samples * 32767).astype("<i2")
    output = GAME / (name + ".wav")
    with wave.open(str(output), "wb") as track:
        track.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        track.writeframes(quantized.tobytes())
    binary = output.read_bytes()
    (PROCESSED / output.name).write_bytes(binary)
    return {
        "duration_seconds": round(samples.size / RATE, 4),
        "peak_dbfs": round(20 * np.log10(np.max(np.abs(samples))), 2),
        "rms_dbfs": round(20 * np.log10(rms(samples)), 2),
        "sha256": hashlib.sha256(binary).hexdigest(),
    }


def build(ffmpeg):
    engine = decode(ffmpeg, "spaceEngineLarge_002")
    jet = decode(ffmpeg, "thrusterFire_003")
    counter_jet = decode(ffmpeg, "spaceEngineSmall_002")
    blower = decode(ffmpeg, "computerNoise_000")
    servo = decode(ffmpeg, "doorOpen_002")
    laser = decode(ffmpeg, "laserLarge_003")
    impact = decode(ffmpeg, "impactMetal_003")
    switch = decode(ffmpeg, "impactMetal_004")

    time = timeline(3.0)
    turbine = level(window(band(engine, 47, 950), 0.8, 3.0, 0.38), -17)
    turbine += 0.065 * np.sin(2 * np.pi * 76 * time + 0.24 * np.sin(2 * np.pi * time))
    turbine += 0.035 * np.sin(2 * np.pi * 152 * time + 0.31 * np.sin(2 * np.pi * 2 * time))
    shear = level(window(band(jet, 360, 2900), 0.9, 3.0, 0.34), -21)
    time = timeline(3.8)
    circulation = level(window(band(blower, 120, 560), 0.54, 3.8, 0.31), -26)
    circulation += 0.019 * np.sin(2 * np.pi * 95 * time + 0.55 * np.sin(2 * np.pi * time / 3.8))
    circulation += 0.013 * np.sin(2 * np.pi * 190 * time)

    time = timeline(0.57)
    ignite = 0.50 * level(slice_at(band(jet, 200, 3200), 0.08, 0.57), -13)
    ignite *= np.minimum(time / 0.075, 1) * np.exp(-time / 0.29)
    ignite += 0.42 * pulse(time, 134, 57, 0.11)
    ignite += 0.17 * noise(time, 1400, 3600, 626) * np.exp(-time / 0.055)
    ignite = fade(ignite, 0.009, 0.105)

    time = timeline(0.74)
    brake = 0.83 * level(slice_at(band(counter_jet, 230, 2800), 0.66, 0.74), -13)
    brake *= np.minimum(time / 0.021, 1) * np.exp(-time / 0.37)
    brake += 0.22 * pulse(time, 191, 62, 0.17)
    brake += 0.53 * noise(time, 980, 5000, 249) * np.exp(-time / 0.21)
    brake = fade(brake, 0.005, 0.13)

    time = timeline(0.91)
    beam = 0.55 * level(slice_at(band(laser, 235, 5630), 0.0, 0.91), -15)
    beam += 0.39 * pulse(time, 298, 55, 0.105)
    beam += 0.28 * pulse(time, 2230, 300, 0.09)
    beam += 0.18 * pulse(time, 1190, 381, 0.155)
    beam += 0.33 * noise(time, 1300, 7700, 417) * np.exp(-time / 0.028)
    beam += 0.11 * pulse(time, 811, 290, 0.177) * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * time))
    beam = fade(beam, 0.0018, 0.13)

    time = timeline(0.43)
    casing = 0.21 * pulse(time, 1370, 450, 0.075)
    casing += 0.31 * pulse(time, 239, 74, 0.089)
    casing += 0.21 * noise(time, 1170, 2800, 143) * np.exp(-time / 0.036)
    casing += 0.11 * slice_at(band(switch, 240, 2750), 0.0, 0.43)
    casing = fade(casing, 0.0028, 0.06)

    time = timeline(0.41)
    aim = slice_at(band(servo, 180, 3900), 0.022, 0.41)
    aim += 0.038 * pulse(time, 541, 292, 0.135)
    aim = fade(aim, 0.008, 0.08)

    time = timeline(0.25)
    tap = slice_at(band(switch, 360, 5600), 0.0, 0.25)
    tap += 0.17 * pulse(time, 907, 402, 0.034)
    tap += 0.23 * noise(time, 1880, 5700, 832) * np.exp(-time / 0.014)
    tap = fade(tap, 0.0014, 0.055)

    time = timeline(0.27)
    first = fade(np.sin(2 * np.pi * 737 * time) * np.exp(-time / 0.037), 0.003, 0.032)
    elapsed = np.maximum(time - 0.060, 0)
    second = np.sin(2 * np.pi * 1083 * elapsed) * np.exp(-elapsed / 0.053)
    second *= np.clip(elapsed / 0.005, 0, 1)
    confirm = fade(0.74 * first + 0.58 * second, 0.002, 0.05)

    time = timeline(0.34)
    mode = 0.75 * slice_at(band(switch, 230, 2600), 0.0, 0.34)
    elapsed = np.maximum(time - 0.06, 0)
    mode += 0.24 * np.sin(2 * np.pi * 494 * elapsed) * np.exp(-elapsed / 0.073) * np.clip(elapsed / 0.008, 0, 1)
    mode = fade(mode, 0.002, 0.07)

    time = timeline(0.70)
    hit = 0.61 * slice_at(band(impact, 140, 4500), 0.0, 0.70)
    hit += 0.37 * pulse(time, 167, 60, 0.103)
    hit += 0.22 * noise(time, 2800, 5700, 560) * np.exp(-time / 0.065)
    hit = fade(hit, 0.002, 0.11)

    tracks = {
        "thrust_core": (turbine, None),
        "thrust_shear": (shear, None),
        "cabin_air": (circulation, None),
        "thrust_ignite": (ignite, -7),
        "thrust_brake": (brake, -5.5),
        "beam_fire": (beam, -5),
        "beam_cabin": (casing, -9.5),
        "servo_aim": (aim, -9),
        "switch_tap": (tap, -9),
        "screen_confirm": (confirm, -11),
        "flight_mode": (mode, -11),
        "target_impact": (hit, -8),
    }
    for directory in (PROCESSED, GAME):
        directory.mkdir(parents=True, exist_ok=True)
    return {name: write_track(name, *recipe) for name, recipe in tracks.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", default="ffmpeg", help="FFmpeg path or executable name")
    arguments = parser.parse_args()
    manifest = build(arguments.ffmpeg)
    (PROCESSED / "tracks.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    for name, track in manifest.items():
        print(f"{name:16s} {track['duration_seconds']:4.2f}s peak {track['peak_dbfs']:6.2f} dBFS")


if __name__ == "__main__":
    main()
