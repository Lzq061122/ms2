"""Check the waveform recorded by tests/audio_smoke.gd."""

import argparse
import json

import numpy as np
from scipy import signal
from scipy.io import wavfile


def rms_db(samples):
    rms = np.sqrt(np.mean(np.square(samples)))
    return float(20 * np.log10(max(rms, 1e-10)))


def measure(path):
    rate, pcm = wavfile.read(path)
    if rate != 48000 or pcm.dtype != np.int16 or pcm.ndim != 2 or pcm.shape[1] != 2:
        raise ValueError("Expected Godot 48 kHz stereo 16-bit PCM capture.")
    samples = pcm.astype(np.float64) / 32768
    if not 12.48 < len(samples) / rate < 12.56:
        raise ValueError("Unexpected duration. Use the 60 FPS audio smoke replay.")

    def part(start, end):
        return samples[round(start * rate):round(end * rate)]

    def band_db(start, end, low, high):
        filters = signal.butter(3, (low, high), btype="bandpass", fs=rate, output="sos")
        return rms_db(signal.sosfilt(filters, part(start, end), axis=0))

    low_power = rms_db(part(1.33, 1.80))
    high_power = rms_db(part(2.70, 3.32))
    exterior_fire = rms_db(part(5.26, 5.40))
    cabin_fire = rms_db(part(6.43, 6.57))
    outside_shot_brightness = band_db(5.26, 5.40, 2750, 6200)
    cabin_shot_brightness = band_db(6.43, 6.57, 2750, 6200)
    pre_fire_mid = band_db(10.36, 10.51, 950, 2750)
    full_thrust_fire_mid = band_db(10.594, 10.71, 950, 2750)
    peak = float(20 * np.log10(max(np.abs(samples).max(), 1e-10)))
    checks = {
        "high_thrust_at_least_6dB_above_low_thrust": high_power - low_power >= 6.0,
        "structure_mix_dampens_external_high_frequency_detail": cabin_shot_brightness < outside_shot_brightness - 14.0,
        "cabin_discharge_midrange_at_least_10dB_above_prior_thruster_mix": full_thrust_fire_mid - pre_fire_mid >= 10.0,
        "signal_present_with_at_least_1dB_peak_headroom": -12.0 < peak < -1.0,
    }
    return {
        "peak_dbfs": round(peak, 2),
        "low_power_rms_dbfs": round(low_power, 2),
        "high_power_rms_dbfs": round(high_power, 2),
        "exterior_shot_rms_dbfs": round(exterior_fire, 2),
        "cabin_shot_rms_dbfs": round(cabin_fire, 2),
        "exterior_shot_2750_to_6200_hz_dbfs": round(outside_shot_brightness, 2),
        "cabin_shot_2750_to_6200_hz_dbfs": round(cabin_shot_brightness, 2),
        "pre_fire_950_to_2750_hz_dbfs": round(pre_fire_mid, 2),
        "under_thrust_shot_950_to_2750_hz_dbfs": round(full_thrust_fire_mid, 2),
        "checks": checks,
        "pass": all(checks.values()),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", help="Stereo PCM extracted from Godot's audio smoke movie")
    args = parser.parse_args()
    result = measure(args.capture)
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["pass"] else 1)


if __name__ == "__main__":
    main()
