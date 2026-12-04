"""Check state, physical consistency, event timing and media for the real benches."""
from __future__ import annotations

import argparse
import json
import math
import statistics
from pathlib import Path


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def window(states: list[dict], first: float, last: float) -> list[dict]:
    return [row for row in states if first <= row["time"] <= last]


def closest(states: list[dict], second: float) -> dict:
    return min(states, key=lambda row: abs(row["time"] - second))


def speed(state: dict) -> float:
    return math.hypot(*state["velocity"])


def check_media(folder: Path, mode: str, seconds: float) -> dict:
    media = load(folder / f"{mode}-media.json")
    video = next(row for row in media["streams"] if row["codec_type"] == "video")
    audio = next(row for row in media["streams"] if row["codec_type"] == "audio")
    assert video["avg_frame_rate"] == "60/1", video["avg_frame_rate"]
    assert (video["width"], video["height"]) == (1280, 720)
    assert int(audio["channels"]) == 2
    assert abs(float(video["duration"]) - seconds) <= 0.05
    assert abs(float(audio["duration"]) - float(video["duration"])) < 0.06
    return {"width": video["width"], "height": video["height"], "seconds": float(video["duration"]), "audio_channels": audio["channels"]}


def cockpit_checks(states: list[dict], events: list[dict]) -> dict:
    palm = max(row["cockpit"]["grip_error_m"] for row in states)
    sole = max(row["cockpit"]["pedal_error_m"] for row in states)
    fingertip = max(row["cockpit"]["press_error_m"] for row in states)
    posture = max(row["cockpit"]["body_offset_m"] for row in states)
    click = [event for event in events if event["kind"] == "manual_click"]
    assert len(click) == 1 and click[0]["accepted"]
    taps = [event for event in events if event["kind"] == "cockpit_tap"]
    screen = [event for event in events if event["kind"] == "cockpit_screen"]
    assert len(taps) == 2 and len(screen) == 1
    assert 0.30 <= screen[0]["time"] - click[0]["time"] <= 0.95
    assert states[-1]["cockpit"]["reach_complete"] == 3
    assert {"grip", "reach", "press", "return"} <= {row["cockpit"]["phase"] for row in states}
    assert palm <= 0.010 and sole <= 0.010, (palm, sole)
    assert 0.0 <= fingertip <= 0.010, fingertip
    assert posture >= 0.035, posture
    return {"grip_max_mm": palm * 1000, "pedal_max_mm": sole * 1000,
            "press_max_mm": fingertip * 1000, "body_max_displacement_mm": posture * 1000,
            "automatic_reaches": len(taps), "manual_screen_actions": len(screen)}


def flight_checks(states: list[dict], events: list[dict]) -> dict:
    coast = window(states, 3.0, 3.80)
    coast_speeds = [speed(row) for row in coast]
    off_thrust = max(math.hypot(*row["thrust"]) for row in coast)
    braking = [row for row in window(states, 3.95, 5.3) if row["thrust"][2] > 0.5]
    lateral = window(states, 6.15, 6.90)
    coasting_peak = max(coast_speeds)
    assert coasting_peak >= 65.0 and max(coast_speeds) - min(coast_speeds) < 0.25
    assert off_thrust < 0.01 and all(not row["coupled"] for row in coast)
    assert len(braking) >= 10 and speed(braking[-1]) <= coasting_peak - 32.0
    assert all(row["mech"]["active_nozzles"] >= 2 for row in braking)
    assert min(row["nozzle_alignment_min_dot"] for row in braking) > 0.999
    assert max(row["velocity"][0] for row in lateral) > 20.0
    assert max(abs(row["yaw"]) for row in window(states, 7.5, 9.1)) > 0.45
    assert max(math.hypot(*row["accel"]) for row in states) >= 37.0
    assert min(row["mech"]["blender_poses"] for row in states) >= 7
    weapon = weapon_checks(states, events)
    return {**weapon, "coast_top_mps": coasting_peak, "coast_speed_span_mps": max(coast_speeds) - min(coast_speeds),
            "brake_speed_mps": speed(braking[-1]), "lateral_peak_mps": max(row["velocity"][0] for row in lateral),
            "yaw_peak_degrees": math.degrees(max(abs(row["yaw"]) for row in states))}


def weapon_checks(states: list[dict], events: list[dict]) -> dict:
    shots = [row for row in events if row["kind"] == "fire"]
    aim = [row for row in events if row["kind"] == "aim_start"]
    assert len(shots) == 2 and all(row["hit"] for row in shots), shots
    assert len(aim) == 1 and shots[0]["time"] - aim[0]["time"] >= 0.50
    supported = [row for row in states if row["mech"]["support_grip_weight"] >= 0.99]
    assert supported
    grip = max(row["mech"]["support_contact_m"] for row in supported)
    primary = max(row["mech"]["primary_contact_m"] for row in states)
    assert grip <= 0.010 and primary <= 0.01, (grip, primary)
    assert any(row["recoil"] > 0.70 for row in states)
    assert max(row["target_offset_m"] for row in shots) < 1.0
    for row in shots:
        muzzle, contact, direction = row["from"], row["to"], row["direction"]
        path = [end - start for start, end in zip(muzzle, contact)]
        assert sum(a * b for a, b in zip(path, direction)) / math.hypot(*path) > 0.999999
    assert states[-1]["aim"] == 0.0 and states[-1]["recoil"] == 0.0
    return {"shots": len(shots), "hits": sum(row["hit"] for row in shots),
            "target_axis_max_m": max(row["target_offset_m"] for row in shots),
            "max_full_support_gap_mm": grip * 1000, "max_primary_gap_mm": primary * 1000}


def sound_checks(states: list[dict], events: list[dict]) -> dict:
    shots = [row for row in events if row["kind"] == "fire"]
    switches = [row for row in events if row["kind"] == "view"]
    mix_before = closest(states, 5.9)["sound"]
    mix_external = closest(states, 11.3)["sound"]
    mix_after = closest(states, 14.0)["sound"]
    plays = states[-1]["sound"]["plays"]
    assert len(shots) == 2 and len(switches) == 2
    assert [closest(states, row["time"])["interior"] for row in shots] == [False, True]
    assert mix_before["cabin_mix"] > 0.95 and mix_after["cabin_mix"] > 0.95 and mix_external["cabin_mix"] < 0.10
    assert mix_before["structure_cutoff_hz"] < mix_external["structure_cutoff_hz"] * 0.5
    assert plays["ignition"] >= 2 and plays["brake"] >= 2
    assert plays["fire"] == plays["impact"] == 2 and plays["tap"] == 1 and plays["aim"] == 1
    for count, shot in enumerate(shots, 1):
        pre = closest(states, shot["time"] - 0.075)["sound"]["plays"]["fire"]
        post = closest(states, shot["time"] + 0.075)["sound"]["plays"]["fire"]
        assert (pre, post) == (count - 1, count)
    return {**weapon_checks(states, events), "sounds": plays,
            "cabin_filter_hz": mix_before["structure_cutoff_hz"], "exterior_filter_hz": mix_external["structure_cutoff_hz"]}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("--mode", choices=("record", "replay", "realtime"), default="record")
    parser.add_argument("--prototype", choices=("A", "B", "C", "All"), default="All")
    args = parser.parse_args()
    report = {}
    for case in "ABC" if args.prototype == "All" else args.prototype:
        trace = load(args.folder / f"{case}-{args.mode}.json")
        states, events = trace["states"], trace["events"]
        assert trace["physics"] == "Jolt Physics"
        assert len(states) >= 250
        test = {"A": cockpit_checks, "B": flight_checks, "C": sound_checks}[case]
        result = test(states, events)
        if args.mode == "record":
            assert trace["display"] == "Windows" and trace["gpu"] and trace["capture_clock"] == "fixed simulation"
            result["media"] = check_media(args.folder, case, trace["seconds"])
        if args.mode == "realtime":
            frames = [sample for sample in trace["frames_ms"][8:] if sample > 0.0]
            result["frame_ms_median"] = statistics.median(frames)
            result["frame_ms_p95"] = statistics.quantiles(frames, n=100)[94]
            result["wall_seconds"] = trace["wall_seconds"]
            assert abs(trace["wall_seconds"] - trace["seconds"]) < 1.5
        report[case] = result
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
