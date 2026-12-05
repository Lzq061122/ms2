"""Compare two normal-client recordings aligned at the OS W-down event."""
import argparse
import json
import math
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def read(run):
    events = [json.loads(x) for x in (run/"events.jsonl").read_bytes().splitlines()]
    edges = [e for e in events if e["event"] == "key" and e["key"] == "W"]
    start, end = (e["wall"] for e in edges)
    states = [json.loads(x) for x in (run/"states.jsonl").read_bytes().splitlines()]
    rows = [s for s in states if start <= s["wall"] <= end]
    if any(any(s["turn_input"]) or any(s["aim_input"]) or s["look"] for s in rows):
        raise ValueError("Trial is not an isolated W input")
    cumulative = 0.
    last_t, last_speed = start, 0.
    samples = []
    for s in rows:
        angular = math.degrees(math.dist(s["angular_velocity"], (0,0,0)))
        cumulative += .5 * (last_speed + angular) * (s["wall"] - last_t)
        samples.append((s["wall"]-start, -s["position"][2], s["position"][1], angular, cumulative))
        last_t, last_speed = s["wall"], angular
    return samples


def plot(before, after, output):
    fig, axes = plt.subplots(1, 3, figsize=(11,3.5), layout="constrained")
    for label, run, color in [("DEV-002",before,"#ba573a"),("FLIGHT-001",after,"#187886")]:
        cols = list(zip(*read(run)))
        for ax, index in zip(axes, [1,2,3]):
            ax.plot(cols[0],cols[index],label=label,color=color,linewidth=2)
    for ax, title, unit in zip(axes,["Forward travel","Height relative to launch","Angular speed"],["metres","metres","degrees / second"]):
        ax.set_title(title,loc="left")
        ax.set(xlabel="seconds with W held", ylabel=unit)
        ax.grid(alpha=.25)
    axes[0].legend(frameon=False)
    fig.savefig(output,dpi=150)
    for run in [before, after]:
        series=read(run)
        for duration in [2.,7.]:
            # Interpolate between adjacent recorded physics snapshots, at the same elapsed wall time.
            for a,b in zip(series,series[1:]):
                if a[0]<=duration<=b[0]:
                    f=(duration-a[0])/(b[0]-a[0])
                    print(run.name,duration,*(round(x+(y-x)*f,3) for x,y in zip(a[1:],b[1:])))
                    break


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    a=parser.parse_args()
    plot(a.before,a.after,a.output)
