"""RX-93 cockpit layout parameters (V2-COCKPIT-001 / MiniMax M4).

Single source of truth for geometry. Blender builders and the Godot scene both
consume the JSON this module writes, so the eye point, MFD transforms and
control positions never drift between the two.

Coordinates (Blender authoring space):
    +X = pilot's right, +Y = forward (pilot facing), +Z = up, metres.
glTF/Godot conversion: Blender (x, y, z) -> Godot (x, z, -y), so pilot forward
becomes Godot -Z, which is the engine's forward convention.
"""
import json
import math

# ----------------------------------------------------------------- vectors ---


def vadd(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vmul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def vcross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def vlen(a):
    return math.sqrt(vdot(a, a))


def vnorm(a):
    length = vlen(a)
    return (a[0] / length, a[1] / length, a[2] / length)


def dir_az_el(az_deg, el_deg):
    """Unit direction from azimuth (0 = forward, + = pilot's right) and elevation."""
    az = math.radians(az_deg)
    el = math.radians(el_deg)
    return (math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el))


def round3(v):
    return [round(float(c), 5) for c in v]


# ------------------------------------------------------------ body proxy ----
# 50th-percentile adult in a flight suit. Used only for reach / clearance
# validation; the prototype ships it as a visible, toggleable proxy.
BODY = {
    "eye_along_spine": 0.76,
    "shoulder_along_spine": 0.58,
    "shoulder_half": 0.20,
    "hip_half": 0.10,
    "upper_arm": 0.30,
    "forearm": 0.26,
    "thigh": 0.43,
    "shin": 0.42,
    "thigh_elev_deg": 8.0,
    "shin_fwd_deg": 25.0,
    "head_half_width": 0.078,
    "head_half_depth": 0.098,
    "head_half_height": 0.115,
}

# --------------------------------------------------------------- camera -----
# Driver view camera. Fixed for every screenshot so normal / fault frames and
# candidate A / B comparisons share one camera.
CAMERA = {"fov_vertical_deg": 65.0, "pitch_down_deg": 12.0, "aspect": 16.0 / 9.0}

# ------------------------------------------------------- surround display ---
# Tangent-plane facets on a sphere of radius R around the eye point. Facets at
# 40 deg azimuth spacing meet exactly at the 20 deg midpoints, so the ring tiles
# without gaps and every seam is a real, visible bezel.
PANO = {
    "radius": 0.95,
    "el_min_deg": -6.0,
    "el_max_deg": 32.0,
    "az_half_deg": 20.0,
    "live_az_centers": [0.0, -40.0, 40.0, -80.0, 80.0],  # fed by the head camera
    "dead_az_centers": [-120.0, 120.0, -160.0, 160.0],  # physical equipment bays
}

# ------------------------------------------------------------ candidates ----
CANDIDATES = {
    # A: upright-ish seat, three MFDs in one low wrap arc under the forward view.
    # Each Arm Raker ball sits directly below its own side MFD (same azimuth), so
    # the hand never covers the screen it belongs to.
    "A": {
        "label": "A 低弧环抱",
        "recline_deg": 15.0,
        "h_point": (0.0, 0.0, 0.45),
        "ball": {"az": 32.0, "el": -32.0, "dist": 0.62, "radius": 0.055},
        "mfd_center": {"az": 0.0, "el": -23.0, "dist": 0.72, "w": 0.48, "h": 0.30},
        "mfd_side": {"az": 32.0, "el": -21.0, "dist": 0.70, "w": 0.34, "h": 0.24},
        "console_top_z": 0.66,
        "console_x": (0.24, 0.56),
    },
    # B: strongly reclined seat, centre MFD cantilevered high near the sight line,
    # side MFDs pushed outboard and low. Side azimuth is 40 deg rather than the
    # first-drafted 46 deg: at 46 deg the side screens were clipped 417 px by the
    # frame edge, which would have made the comparison unfairly bad.
    "B": {
        "label": "B 后仰悬臂",
        "recline_deg": 26.0,
        "h_point": (0.0, 0.0, 0.45),
        "ball": {"az": 34.0, "el": -34.0, "dist": 0.58, "radius": 0.055},
        "mfd_center": {"az": 0.0, "el": -13.0, "dist": 0.62, "w": 0.40, "h": 0.26},
        "mfd_side": {"az": 40.0, "el": -24.0, "dist": 0.72, "w": 0.30, "h": 0.20},
        "console_top_z": 0.62,
        "console_x": (0.24, 0.56),
    },
}


def screen_frame(center, eye, w, h):
    """Corners and axes of a screen facing the eye point.

    Returns dict with center, normal (toward eye), u (viewer's right), v (up),
    and the four corners ordered so UV (0,0) is the viewer's bottom-left.
    """
    n = vnorm(vsub(eye, center))
    d = vmul(n, -1.0)
    u = vnorm(vcross(d, (0.0, 0.0, 1.0)))
    v = vcross(u, d)
    hw, hh = w * 0.5, h * 0.5
    corners = [
        vadd(center, vadd(vmul(u, -hw), vmul(v, -hh))),
        vadd(center, vadd(vmul(u, hw), vmul(v, -hh))),
        vadd(center, vadd(vmul(u, hw), vmul(v, hh))),
        vadd(center, vadd(vmul(u, -hw), vmul(v, hh))),
    ]
    return {"center": center, "normal": n, "u": u, "v": v, "w": w, "h": h, "corners": corners}


def pano_facet(eye, radius, az_center, az_half, el_min, el_max):
    """Vertical tangent facet of the surround ring."""
    n = dir_az_el(az_center, 0.0)
    n = vmul(n, -1.0)  # toward the eye
    center = vadd(eye, vmul(dir_az_el(az_center, 0.0), radius))
    u = vnorm(vcross(vmul(n, -1.0), (0.0, 0.0, 1.0)))
    half_w = radius * math.tan(math.radians(az_half))
    z_lo = eye[2] + radius * math.tan(math.radians(el_min))
    z_hi = eye[2] + radius * math.tan(math.radians(el_max))
    corners = [
        (center[0] - u[0] * half_w, center[1] - u[1] * half_w, z_lo),
        (center[0] + u[0] * half_w, center[1] + u[1] * half_w, z_lo),
        (center[0] + u[0] * half_w, center[1] + u[1] * half_w, z_hi),
        (center[0] - u[0] * half_w, center[1] - u[1] * half_w, z_hi),
    ]
    return {
        "az_center": az_center,
        "center": ((corners[0][0] + corners[2][0]) * 0.5, (corners[0][1] + corners[2][1]) * 0.5, (z_lo + z_hi) * 0.5),
        "normal": n,
        "u": u,
        "w": half_w * 2.0,
        "h": z_hi - z_lo,
        "corners": corners,
    }


def elbow_angle(shoulder, hand):
    """Interior elbow angle in degrees for the given shoulder-to-wrist distance."""
    dist = vlen(vsub(hand, shoulder))
    ua, fa = BODY["upper_arm"], BODY["forearm"]
    cos_t = (ua * ua + fa * fa - dist * dist) / (2.0 * ua * fa)
    return math.degrees(math.acos(max(-1.0, min(1.0, cos_t)))), dist


def knee_angle():
    t = dir_az_el(0.0, BODY["thigh_elev_deg"])
    s = (0.0, math.sin(math.radians(BODY["shin_fwd_deg"])), -math.cos(math.radians(BODY["shin_fwd_deg"])))
    cos_k = vdot(vmul(t, -1.0), s)
    return math.degrees(math.acos(max(-1.0, min(1.0, cos_k))))


def build(key):
    p = CANDIDATES[key]
    rec = math.radians(p["recline_deg"])
    spine = (0.0, -math.sin(rec), math.cos(rec))
    hip = tuple(p["h_point"])
    eye = vadd(hip, vmul(spine, BODY["eye_along_spine"]))
    sh_c = vadd(hip, vmul(spine, BODY["shoulder_along_spine"]))

    out = {
        "key": key,
        "label": p["label"],
        "recline_deg": p["recline_deg"],
        "h_point": hip,
        "spine": spine,
        "eye": eye,
        "camera": dict(CAMERA),
        "pano": dict(PANO),
        "body": dict(BODY),
    }

    # --- body proxy joints (right side; left mirrors in X) ---
    thigh_dir = dir_az_el(0.0, BODY["thigh_elev_deg"])
    shin_dir = (0.0, math.sin(math.radians(BODY["shin_fwd_deg"])), -math.cos(math.radians(BODY["shin_fwd_deg"])))
    hip_r = vadd(hip, (BODY["hip_half"], 0.0, 0.0))
    knee_r = vadd(hip_r, vmul(thigh_dir, BODY["thigh"]))
    ankle_r = vadd(knee_r, vmul(shin_dir, BODY["shin"]))
    out["proxy"] = {
        "shoulder_r": vadd(sh_c, (BODY["shoulder_half"], 0.0, 0.0)),
        "hip_r": hip_r,
        "knee_r": knee_r,
        "ankle_r": ankle_r,
        "head_center": vadd(eye, vadd(vmul(spine, 0.02), (0.0, -0.02, 0.0))),
    }

    # --- Arm Raker ball ---
    b = p["ball"]
    ball_r = vadd(eye, vmul(dir_az_el(b["az"], b["el"]), b["dist"]))
    ang, reach = elbow_angle(out["proxy"]["shoulder_r"], ball_r)
    out["ball"] = {
        "right": ball_r,
        "left": (-ball_r[0], ball_r[1], ball_r[2]),
        "radius": b["radius"],
        "az": b["az"],
        "el": b["el"],
        "reach_from_shoulder": reach,
        "elbow_angle_deg": ang,
    }

    # --- MFDs ---
    def mfd(spec, name):
        c = vadd(eye, vmul(dir_az_el(spec["az"], spec["el"]), spec["dist"]))
        f = screen_frame(c, eye, spec["w"], spec["h"])
        f["name"] = name
        f["az"] = spec["az"]
        f["el"] = spec["el"]
        f["dist"] = spec["dist"]
        return f

    out["mfd"] = {
        "center": mfd(p["mfd_center"], "MFD_C"),
        "right": mfd(p["mfd_side"], "MFD_R"),
        "left": mfd({**p["mfd_side"], "az": -p["mfd_side"]["az"]}, "MFD_L"),
    }

    # --- pedals ---
    foot_dir = dir_az_el(0.0, 18.0)
    pedal_r = vadd(ankle_r, vadd(vmul(foot_dir, 0.10), (0.005, 0.0, -0.02)))
    out["pedal"] = {
        "right": pedal_r,
        "left": (-pedal_r[0], pedal_r[1], pedal_r[2]),
        "tilt_from_horizontal_deg": 38.0,
        "knee_angle_deg": knee_angle(),
    }

    out["console"] = {"top_z": p["console_top_z"], "x_range": list(p["console_x"])}

    # --- surround facets ---
    out["pano_facets"] = {
        "live": [pano_facet(eye, PANO["radius"], az, PANO["az_half_deg"], PANO["el_min_deg"], PANO["el_max_deg"])
                 for az in PANO["live_az_centers"]],
        "dead": [pano_facet(eye, PANO["radius"], az, PANO["az_half_deg"], PANO["el_min_deg"], PANO["el_max_deg"])
                 for az in PANO["dead_az_centers"]],
    }

    # --- derived metrics (angles only; pixel areas are measured from renders) ---
    fwd_clear_el = out["mfd"]["center"]["el"] + math.degrees(math.atan(
        (p["mfd_center"]["h"] * 0.5) / p["mfd_center"]["dist"]))
    out["metrics"] = {
        "forward_clear_elevation_deg": round(fwd_clear_el, 2),
        "forward_clear_band_deg": round(PANO["el_max_deg"] - fwd_clear_el, 2),
        "center_mfd_gaze_down_deg": abs(p["mfd_center"]["el"]),
        "side_mfd_gaze_down_deg": abs(p["mfd_side"]["el"]),
        "side_mfd_gaze_turn_deg": abs(p["mfd_side"]["az"]),
        "ball_reach_m": round(reach, 4),
        "ball_elbow_deg": round(ang, 2),
        "knee_angle_deg": round(out["pedal"]["knee_angle_deg"], 2),
    }
    return out


def to_json(obj):
    if isinstance(obj, dict):
        return {k: to_json(v) for k, v in obj.items()}
    if isinstance(obj, (list, tuple)):
        return [to_json(v) for v in obj]
    if isinstance(obj, float):
        return round(obj, 5)
    return obj


if __name__ == "__main__":
    import sys
    for k in ("A", "B"):
        d = build(k)
        print(k, d["label"], json.dumps(to_json(d["metrics"]), ensure_ascii=False))
        print("   eye", round3(d["eye"]), "ball_r", round3(d["ball"]["right"]))
        if len(sys.argv) > 1:
            with open(sys.argv[1].format(k), "w", encoding="utf-8") as fh:
                json.dump(to_json(d), fh, ensure_ascii=False, indent=1)
