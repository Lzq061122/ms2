"""Compute force mixtures for the measured RX-93 outlets. Run with Python and SciPy."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.optimize import linprog

CENTER = [-.16, 1.0, .28]
MASS = 63000.0
INERTIA = [2550000, 900000, 2490000]
GIMBAL_DEGREES = (35, 24, 28)


def optimize(outlets, health):
    columns, owner, force_vectors = [], [], []
    for index, outlet in enumerate(outlets):
        forward = np.array(outlet["force"], dtype=float)
        forward /= np.linalg.norm(forward)
        right = np.cross(forward, [0, 1, 0])
        if np.linalg.norm(right) < .001:
            right = np.cross(forward, [1, 0, 0])
        right /= np.linalg.norm(right)
        up = np.cross(forward, right)
        tilt = np.deg2rad(GIMBAL_DEGREES[0 if index < 4 else 1 if index < 8 else 2])
        outlets[index]["gimbal_degrees"] = float(np.rad2deg(tilt))
        directions = [forward]
        for azimuth in np.linspace(0, 2*np.pi, 8, endpoint=False):
            directions.append(np.cos(tilt)*forward + np.sin(tilt)*(np.cos(azimuth)*right + np.sin(azimuth)*up))
        arm = np.array(outlet["origin"]) - CENTER
        for vector in directions:
            columns.append([*vector, *np.cross(arm, vector)])
            owner.append(index)
            force_vectors.append(vector)
    wrench = np.array(columns).T
    envelope = np.equal.outer(np.arange(len(outlets)), owner).astype(float)
    capacity = np.array([outlet["rated"] for outlet in outlets]) / 1000
    capacity[0] *= health
    table = []
    for axis in range(6):
        pair = []
        for sign in [-1, 1]:
            objective = -sign * wrench[axis]
            other_axes = np.delete(wrench, axis, axis=0)
            maximum = linprog(objective, A_ub=envelope, b_ub=capacity,
                              A_eq=other_axes, b_eq=np.zeros(5), method="highs")
            if not maximum.success or -maximum.fun < 1:
                raise RuntimeError(f"Insufficient balanced authority along axis {axis}, sign {sign}")
            # Keep margin for compound commands and favor mixtures with lower expenditure.
            magnitude = -maximum.fun * .8
            economical = linprog(np.ones(len(columns)), A_ub=envelope, b_ub=capacity,
                                 A_eq=wrench, b_eq=np.eye(6)[axis]*magnitude*sign, method="highs")
            if not economical.success:
                raise RuntimeError(economical.message)
            result = np.zeros((len(outlets), 3))
            for i, vector in enumerate(force_vectors):
                result[owner[i]] += vector * economical.x[i] * 1000
            pair.append({"max": magnitude*1000, "mix": result.tolist()})
        table.append(pair)
    return table


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path)
    args = parser.parse_args()
    data = json.loads(args.profile.read_text(encoding="utf-8"))
    data.update(center=CENTER, mass=MASS, inertia=INERTIA,
                healthy=optimize(data["outlets"], 1.0), damaged=optimize(data["outlets"], .18))
    args.profile.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
