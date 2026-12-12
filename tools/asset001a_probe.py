"""Reproduce the V2-ASSET-001A playtest feedback through the normal Windows client.

Real key and pointer messages go to the delivered player. The player's own proof
recorder writes input events, telemetry snapshots and the mixed audio track.
This script only schedules those inputs and annotates the phases; it never
drives the simulation directly.
"""
import argparse
import json
import math
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dev002_drive import Client  # noqa: E402

FIELDS = [
    "sim_time", "keys", "move_input", "turn_input", "brake_input", "look",
    "coupled", "braking", "auto_braking", "speed", "velocity", "position",
    "requested_velocity_world", "requested_acceleration_world",
    "requested_force_world", "actual_force_world", "requested_moment_local",
    "actual_moment_local", "desired_spin_local", "follow_command",
    "reference_forward", "attitude_goal_forward", "hull_forward", "angular_velocity",
    "aim_direction", "muzzle_direction", "pointer_request_world", "view_lead",
    "independent_aim", "aim_limited", "last_pointer_delta", "aim_input",
    "sensor", "world_camera", "seat_camera", "muzzle_position",
    "translation_authority", "rotation_authority", "focused", "pointer_mode",
    "thruster_fault", "arm_fault", "feed_enabled",
]


class Probe:
    def __init__(self, g, out):
        self.g = g
        self.out = out
        self.trace = out / "trace.jsonl"
        self.handle = self.trace.open("w", encoding="utf-8")
        self.phases = []

    def sample(self, label):
        s = self.g.state()
        row = {"label": label, "wall": s.get("wall")}
        for key in FIELDS:
            row[key] = s.get(key)
        row["plays"] = s.get("sound", {}).get("plays", {})
        row["alerts"] = s.get("avionics", {}).get("alert_tones")
        self.handle.write(json.dumps(row, ensure_ascii=False) + "\n")
        self.handle.flush()
        return row

    def watch(self, label, seconds, interval=0.21):
        end = time.monotonic() + seconds
        i = 0
        while time.monotonic() < end:
            self.sample(f"{label}-{i:03d}")
            i += 1
            remaining = end - time.monotonic()
            if remaining > 0:
                time.sleep(min(interval, remaining))

    def phase(self, name, fn):
        self.g.foreground()
        before = self.sample(name + ":begin")
        fn()
        after = self.sample(name + ":end")
        self.phases.append({"name": name, "wall": [before["wall"], after["wall"]],
                            "plays_before": before["plays"], "plays_after": after["plays"]})
        (self.out / "phases.json").write_text(json.dumps(self.phases, indent=2), encoding="utf-8")

    def close(self):
        self.handle.close()


def angle(a, b):
    if a is None or b is None:
        return None
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(y * y for y in b))
    return math.degrees(math.acos(max(-1.0, min(1.0, dot / (na * nb))))) if na and nb else 0.0


def baseline(p):
    g = p.g
    g.foreground()
    p.watch("idle-opening", 6.0)

    def w_short():
        g.edge("W", True)
        time.sleep(0.36)
        g.edge("W", False)
        p.watch("W-short-released", 4.0)
    p.phase("W-short", w_short)

    def w_long():
        g.edge("W", True)
        time.sleep(3.3)
        g.edge("W", False)
        p.watch("W-long-released", 5.0)
    p.phase("W-long", w_long)

    def reversals():
        g.edge("Shift", True)
        time.sleep(1.6)
        g.edge("Shift", False)
        p.watch("after-brake", 1.2)
        g.edge("W", True); time.sleep(0.35); g.edge("W", False)
        g.edge("S", True); time.sleep(0.35); g.edge("S", False)
        p.watch("W-S-reverse", 2.0)
        g.edge("A", True); time.sleep(0.35); g.edge("A", False)
        g.edge("D", True); time.sleep(0.35); g.edge("D", False)
        p.watch("A-D-reverse", 2.0)
        for k in ("W", "D", "Space"):
            g.edge(k, True)
        time.sleep(0.6)
        for k in ("W", "D", "Space"):
            g.edge(k, False)
        p.watch("combo-released", 3.0)
    p.phase("reversals", reversals)

    g.edge("Shift", True); time.sleep(1.8); g.edge("Shift", False)
    p.watch("reset", 1.0)

    def mouse_short():
        before = p.sample("mouse-before")
        g.move_mouse(-150, -24, steps=10, interval=0.02)
        p.watch("mouse-short-stopped", 3.2)
        _ = before
    p.phase("mouse-short", mouse_short)

    def mouse_large():
        g.move_mouse(330, 40, steps=30, interval=0.02)
        p.watch("mouse-large-stopped", 3.0)
    p.phase("mouse-large", mouse_large)

    def gmode():
        g.key("G")
        p.sample("G-on")
        g.move_mouse(-260, 20, steps=20, interval=0.02)
        p.watch("G-independent-stopped", 2.2)
        g.key("G")
        p.watch("G-off", 1.2)
    p.phase("G-independent", gmode)

    def look():
        g.mouse("right", True)
        g.move_mouse(180, -30, steps=12, interval=0.02)
        p.watch("right-look-stopped", 1.5)
        g.mouse("right", False)
        p.watch("right-released", 1.5)
    p.phase("right-look", look)

    def faults():
        g.key("F5", "F6")
        p.watch("two-faults", 2.0)
        g.key("B", "B")
        p.watch("acknowledged", 1.5)
        g.key("F7")
        p.watch("restored", 1.5)
    p.phase("faults", faults)

    def focus():
        import ctypes
        user = ctypes.windll.user32
        shell = user.FindWindowW("Shell_TrayWnd", None)
        user.SetForegroundWindow(shell)
        time.sleep(0.8)
        g.foreground()
        p.watch("focus-regained", 2.0)
    p.phase("focus", focus)

    p.watch("idle-closing", 6.0)


def transitions(p):
    g = p.g
    p.watch("initial", 1.0)
    g.key("Tab")
    g.edge("W", True)
    time.sleep(1.5)
    g.edge("W", False)
    p.watch("decoupled-released", 2.0)
    g.edge("Shift", True)
    p.watch("decoupled-active-brake", 2.0)
    g.edge("Shift", False)
    g.key("Tab")
    g.hold(["Ctrl"], 0.45)
    p.watch("down-released", 0.8)
    g.edge("F", True)
    time.sleep(0.7)
    g.edge("F", False)
    g.key("G")
    g.move_mouse(-490, 0, steps=20, interval=.025)
    p.watch("gun-at-limit", 0.5)
    g.move_mouse(11, 0, steps=1)
    p.watch("gun-first-reverse", 0.5)
    g.key("G")
    p.watch("gun-exited", 0.5)
    g.key("F5")
    g.hold(["W", "Left"], 1.0)
    p.watch("fault-turn-brake", 2.5)
    g.key("F7")
    p.watch("recover", 0.5)


def quiet(p):
    """No driver input at all: separate OS-level residual input from the harness."""
    p.g.foreground()
    p.watch("no-input", 22.0)


def visual(p):
    """Grip, muzzle and whole-body close-ups. Requires --multiview so the arm,
    head-monitor and full-body cameras save their own mark images on each shot."""
    g = p.g
    g.foreground()
    p.watch("idle", 1.2)
    g.shot("grip-idle")
    g.key("T"); time.sleep(0.9); g.shot("grip-stowed")
    g.key("T"); time.sleep(1.1); g.shot("grip-raised")
    g.key("G"); g.move_mouse(-170, 12, steps=14, interval=0.02)
    time.sleep(0.6); g.shot("grip-independent-aim")
    g.key("G")
    g.click(); time.sleep(0.35); g.shot("grip-firing")
    g.edge("W", True); time.sleep(1.1); g.shot("grip-thrust"); g.edge("W", False)
    g.edge("Shift", True); time.sleep(0.7); g.shot("grip-brake"); g.edge("Shift", False)
    g.key("F3"); time.sleep(0.6); g.shot("body-front")
    for i in range(4):
        g.mouse("right", True)
        g.move_mouse(170, -10, steps=12, interval=0.02)
        g.mouse("right", False)
        time.sleep(0.45); g.shot("body-orbit-%d" % (i + 1))
    g.key("F3")
    p.watch("visual-end", 1.0)


def grip(p):
    """Short grip-only close-up pass for iterating on the contact point."""
    g = p.g
    g.foreground()
    time.sleep(0.7)
    g.shot("grip-idle")
    g.key("G"); g.move_mouse(-170, 12, steps=12, interval=0.02)
    time.sleep(0.6); g.shot("grip-side-aim")
    g.key("G")
    g.click(); time.sleep(0.3); g.shot("grip-fire")
    g.edge("W", True); time.sleep(0.8); g.shot("grip-thrust"); g.edge("W", False)
    p.watch("grip-end", 0.5)


def audio60(p):
    """One continuous minute of ordinary piloting, with the real mixed audio track."""
    g = p.g
    g.foreground()
    p.sample("start")
    p.watch("idle-15s", 15.0)
    g.edge("W", True); time.sleep(2.0)
    g.move_mouse(-120, 10, steps=10, interval=0.025)
    time.sleep(1.0); g.edge("W", False)
    p.watch("after-thrust", 4.0)
    g.key("G"); time.sleep(1.0)
    g.move_mouse(140, -20, steps=12, interval=0.025)
    p.watch("independent", 3.0)
    g.key("G")
    g.key("Tab"); time.sleep(.5); g.key("Tab")
    g.edge("Shift", True); time.sleep(1.2); g.edge("Shift", False)
    g.key("F5", "F6"); time.sleep(1.5); g.key("B", "B"); time.sleep(1.0); g.key("F7")
    p.watch("fault-cycle", 4.0)
    g.edge("F", True); time.sleep(0.9); g.edge("F", False)
    g.key("F9"); time.sleep(1.2); g.key("F9")
    p.watch("idle-final", 26.0)
    p.sample("end")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("out", type=Path)
    ap.add_argument("--exe", type=Path, default=None)
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--fps", type=int, default=90)
    ap.add_argument("--mode", choices=["baseline", "audio60", "quiet", "visual", "grip", "transitions"], default="baseline")
    ap.add_argument("--film", action="store_true")
    ap.add_argument("--project", type=Path, default=None)
    ap.add_argument("--multiview", action="store_true")
    a = ap.parse_args()
    a.tour = a.film
    a.game_args = ["--control-trace"]
    if a.multiview:
        a.game_args.append("--multiview")
    g = Client(a)
    p = Probe(g, a.out)
    try:
        {"baseline": baseline, "audio60": audio60, "quiet": quiet,
         "visual": visual, "grip": grip, "transitions": transitions}[a.mode](p)
    finally:
        p.close()
        g.close()
    (a.out / "summary.json").write_text(json.dumps({
        "mode": a.mode, "phases": p.phases,
        "exe": str(a.exe.resolve()) if a.exe else None,
        "project": str(a.project.resolve()) if a.project else None,
        "fps": a.fps, "width": a.width, "multiview": a.multiview,
    }, indent=2), encoding="utf-8")
    print(json.dumps({"mode": a.mode, "out": str(a.out.resolve()), "phases": len(p.phases)}, indent=2))


if __name__ == "__main__":
    main()
