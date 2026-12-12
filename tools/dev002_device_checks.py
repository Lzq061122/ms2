"""Exercise production avionics from the Windows client. All assertions use the game's observer."""
import argparse
import ctypes
import json
import math
import time
import tkinter
from pathlib import Path

from dev002_drive import Client, USER, click_panel


def await_state(game, predicate, title, timeout=5):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        sample = game.state()
        if predicate(sample):
            return sample
        time.sleep(.045)
    raise AssertionError(f"{title}: {game.state()['avionics']}")


def event_rows(game):
    return [json.loads(line) for line in (game.out / "events.jsonl").read_bytes().splitlines()]


def action_count(rows):
    return sum(row.get("down", False) and
               (row["event"] == "button" or row["event"] == "key" and row["key"] != "F12")
               for row in rows)


def screen_task(s):
    a = s["avionics"]
    return [a[k] for k in ("pages", "rows", "detail", "focus")]


def align_view(game, target_id):
    for _ in range(10):
        s = game.state()
        track = next(t for t in s["contacts"] if t["id"] == target_id)
        assert track["state"] == "LIVE"
        cam = s.get("sight_basis",s["world_camera"])
        diff = [a-b for a, b in zip(track["position"], cam["origin"])]
        x, y, back = [sum(a*b for a, b in zip(axis, diff)) for axis in cam["basis"]]
        yaw, pitch = math.atan2(x, -back), math.atan2(y, math.hypot(x, back))
        if max(abs(yaw), abs(pitch)) < .045 and s["avionics"]["sight_id"] == target_id:
            return
        err, minus, plus = (yaw, "J", "L") if abs(yaw) >= abs(pitch) else (pitch, "K", "I")
        rate = .62 * s.get("performance", 1.0)
        game.hold([plus if err > 0 else minus], min(.68, max(.005, abs(err)/rate-.05)))
        time.sleep(.24)
    raise AssertionError(f"Could not place real optical axis on {target_id}")


def lose_focus(game):
    # Shift foreground between two test-owned windows; the game continues rendering in the background.
    other = tkinter.Tk()
    other.withdraw()
    other.title("Regz input focus check")
    other.geometry("140x38+45+45")
    other.update()
    game.foreground()
    time.sleep(.14)
    before = USER.GetForegroundWindow()
    if before != game.hwnd:
        raise RuntimeError("The operating system did not grant this test the foreground")
    n = len(event_rows(game))
    try:
        other.deiconify()
        other.lift()
        other.focus_force()
        other.update()
        helper = USER.GetAncestor(other.winfo_id(), 2)
        game_thread = USER.GetWindowThreadProcessId(game.hwnd, None)
        caller = ctypes.windll.kernel32.GetCurrentThreadId()
        USER.AttachThreadInput(caller, game_thread, True)
        try:
            USER.BringWindowToTop(helper)
            USER.SetForegroundWindow(helper)
            USER.SetFocus(helper)
        finally:
            USER.AttachThreadInput(caller, game_thread, False)
        other.update()
        time.sleep(.32)
        after = USER.GetForegroundWindow()
        assert after != before and after != 0, "Foreground did not transfer to another window"
        assert any(row["event"] == "focus_lost" for row in event_rows(game)[n:]), "Game did not receive the OS focus transition"
    finally:
        other.destroy()
        USER.SetForegroundWindow(game.hwnd)
        time.sleep(.3)
    return {"left_game_window": True, "observed_focus_lost": True}


def run(a):
    g = Client(a)
    report = {"evidence": "normal client; Win32 key and mouse messages; real OS focus transitions", "cases": {}}
    cases = report["cases"]
    saved = g.out / "device-checks.json"

    def record(title, value=True):
        cases[title] = value
        saved.write_text(json.dumps(report, indent=2), encoding="utf-8")

    def avcheck(fn, title):
        return await_state(g, lambda s: fn(s["avionics"]), title)

    def pulse(key, seconds=.50):
        g.edge(key, True)
        time.sleep(seconds)
        g.edge(key, False)

    try:
        base_shots = g.shot("normal")["shots"]
        center_key = "0" if "boost_input" in g.state() else "X"
        g.key("Z", "1", "Down", "Enter", center_key, "F5", "F6")
        s = await_state(g, lambda s: s["arm_fault"] and s["thruster_fault"] and s["avionics"]["detail"][0], "fault setup")
        before = screen_task(s)
        start = len(event_rows(g))
        g.key("Down", "Enter")
        g.shot("port-jet-detail")
        g.key("Back", "Down", "Enter")
        g.shot("arm-detail")
        g.key("Back", "Up", "Up")
        await_state(g, lambda s: screen_task(s) == before, "ordinary task restored")
        usual_count = action_count(event_rows(g)[start:])
        start = len(event_rows(g))
        g.edge("V", True)
        g.shot("dual-fault-receipt")
        avcheck(lambda a: a["loan_type"]=="FAULTS", "dual loan")
        g.edge("V", False)
        await_state(g, lambda s: not s["avionics"]["borrowed"] and screen_task(s)==before, "borrow returns local history")
        record("inspect_two_faults_and_restore", {"normal_press_count":usual_count, "hold_press_count":action_count(event_rows(g)[start:]), "context":before})
        g.key("F7")
        g.edge("V", True)
        avcheck(lambda a: a["loan_type"]=="STATUS", "nonfault loan")
        g.key("Y","4")
        g.click()
        record("loan_conflict_and_focus_loss", lose_focus(g))
        g.edge("V", False)
        await_state(g, lambda s: not s["avionics"]["borrowed"] and screen_task(s)==before, "conflicting keys left task intact")
        g.key("Z","2",center_key)
        g.key("R")
        s = avcheck(lambda a: a["contact_count"]>0 and a["pages"][1]==1, "basic reaches page")
        n = s["avionics"]["contact_count"]
        g.shot("duplicate-plot-focus")
        time.sleep(.8)
        g.edge("F", True)
        click_panel(g,2,.875,.92)
        g.edge("F", False)
        time.sleep(.63)
        s=g.state()
        assert s["avionics"]["contact_count"]==n and s["avionics"]["pages"][2]==2
        record("early_F_release_cancels_before_contact")
        g.edge("F", True)
        click_panel(g,2,.875,.92)
        s=avcheck(lambda a:a["contact_count"]==n+1 and a["pages"][2]==3 and a["focus"]==2,"right-screen physical contact")
        g.shot("right-screen-touch")
        assert s["shots"]==base_shots and s["avionics"]["last_touch_slot"]==2
        record("real_right_screen_touch_uv",s["avionics"]["last_touch_uv"])
        record("F_focus_loss",lose_focus(g))
        g.edge("F",False)
        avcheck(lambda a: not a["pointer_active"],"lost F clears cursor")
        g.key("Z","2","Down","Enter")
        await_state(g,lambda s:s["reference_id"]=="KITE-7","ordinary selection")
        g.mouse("right",True)
        align_view(g,"SILT-2")
        pulse("Y",.02)
        time.sleep(.26)
        assert g.state()["reference_id"]=="KITE-7"
        record("short_Y_does_not_replace_reference")
        g.edge("Y",True)
        avcheck(lambda a:a["preview"]=="SILT-2" and a["preview_age"]>.30,"Y ready")
        g.shot("Y-ready")
        g.click()
        g.edge("Y",False)
        s=await_state(g,lambda s:s["reference_id"]=="SILT-2","Y changed identity")
        assert s["shots"]==base_shots
        record("Y_accept_selects_without_shooting",s["reference_id"])
        align_view(g,"KITE-7")
        g.edge("Y",True)
        avcheck(lambda a:a["preview"]=="KITE-7","start second candidate")
        align_view(g,"SILT-2")
        avcheck(lambda a:a["id_held"] and not a["preview"],"move outside cancels preview")
        g.edge("Y",False)
        assert g.state()["reference_id"]=="SILT-2"
        record("turning_away_cancels_identity")
        align_view(g,"KITE-7")
        g.edge("Y",True)
        avcheck(lambda a:a["preview"]=="KITE-7","second preview")
        g.key("F9")
        avcheck(lambda a: not a["preview"],"prediction cancels Y")
        g.edge("Y",False)
        g.mouse("right",False)
        s=await_state(g,lambda s:any(t["id"]=="KITE-7" and t["state"]=="LOST" for t in s["contacts"]),"track expired")
        stale = next(t for t in s["contacts"] if t["id"]=="KITE-7")
        assert stale["position"] is None and stale["distance"] is None
        g.key("Enter")
        avcheck(lambda a:"REJECTED" in a["message"] and "KITE-7" in a["message"],"expired row rejected")
        record("feed_loss_rejects_Y_and_stale_list_with_identity_preserved",g.state()["reference_id"])
        g.shot("expired-row-rejected")
        g.key("F9")
        await_state(g,lambda s:any(t["id"]=="KITE-7" and t["state"]=="LIVE" for t in s["contacts"]),"feed restored")
        g.mouse("right",True)
        align_view(g,"KITE-7")
        g.edge("Y",True)
        avcheck(lambda a:a["preview"]=="KITE-7","preview before window focus change")
        record("Y_focus_loss",lose_focus(g))
        g.edge("Y",False)
        g.mouse("right",False)
        s=await_state(g,lambda s:not s["avionics"]["id_held"] and not s["avionics"]["preview"] and not s["look"],"window focus released Y")
        assert s["reference_id"]=="SILT-2" and s["shots"]==base_shots
        g.key("F8")
        g.edge("V",True)
        time.sleep(.22)
        assert not g.state()["avionics"]["borrowed"]
        g.edge("V",False)
        record("optional_shortcuts_off_and_no_unintended_shots",{"shots_before":base_shots,"shots_after":s["shots"]})
    finally:
        g.close()
    print(json.dumps(report,indent=2))


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("out",type=Path)
    parser.add_argument("--width",type=int,default=1920)
    parser.add_argument("--exe",type=Path)
    parser.set_defaults(tour=False)
    run(parser.parse_args())
