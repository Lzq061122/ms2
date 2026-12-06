"""Driver-view projection model (V2-COCKPIT-001).

Mirrors the Godot camera exactly so layout numbers can be predicted in Python
and then checked against the real render. Verified against
Camera3D.unproject_position for the candidate A graybox:

    predicted MFD_C centre  (960.0, 704.8)   actual (960.0, 704.76)
    predicted pano bottom   y = 451          actual 450.9

Godot camera for the driver view: perspective, KEEP_HEIGHT, fov = vertical,
viewport 1920x1080, pitched down by CAMERA["pitch_down_deg"] about +X.
"""
import math

from layout import CAMERA, vadd, vdot, vmul, vsub


def to_godot(p):
    """Blender (x, y, z) -> Godot (x, z, -y)."""
    return (p[0], p[2], -p[1])


def camera_basis(pitch_down_deg):
    """Camera axes in Godot coordinates, matching Basis(RIGHT, -pitch)."""
    a = math.radians(pitch_down_deg)
    # Rotating the identity basis about +X by -a:
    #   X stays, Y = (0, cos a, -sin a), Z = (0, sin a, cos a)
    return ((1.0, 0.0, 0.0), (0.0, math.cos(a), -math.sin(a)), (0.0, math.sin(a), math.cos(a)))


def project(p_blender, eye_blender, width=1920, height=1080, pitch_down_deg=None, fov_deg=None):
    """Project a Blender-space point to pixel coordinates. Returns (x, y, depth)."""
    if pitch_down_deg is None:
        pitch_down_deg = CAMERA["pitch_down_deg"]
    if fov_deg is None:
        fov_deg = CAMERA["fov_vertical_deg"]
    ax, ay, az = camera_basis(pitch_down_deg)
    rel = vsub(to_godot(p_blender), to_godot(eye_blender))
    xc = vdot(rel, ax)
    yc = vdot(rel, ay)
    depth = -vdot(rel, az)
    if depth <= 1e-6:
        return (float("nan"), float("nan"), depth)
    f = (height * 0.5) / math.tan(math.radians(fov_deg) * 0.5)
    return (width * 0.5 + (xc / depth) * f, height * 0.5 - (yc / depth) * f, depth)


def screen_rect(corners_blender, eye_blender, **kw):
    """Pixel bounding box of a screen quad, plus whether it is fully in frame."""
    pts = [project(c, eye_blender, **kw) for c in corners_blender]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    w = kw.get("width", 1920)
    h = kw.get("height", 1080)
    box = (min(xs), min(ys), max(xs), max(ys))
    return {
        "bbox": [round(v, 1) for v in box],
        "size": [round(box[2] - box[0], 1), round(box[3] - box[1], 1)],
        "area_px": round((box[2] - box[0]) * (box[3] - box[1]), 0),
        "in_frame": bool(box[0] >= 0 and box[1] >= 0 and box[2] <= w and box[3] <= h),
        "clipped_px": round(max(0.0, -box[0]) + max(0.0, -box[1]) + max(0.0, box[2] - w) + max(0.0, box[3] - h), 1),
    }


def polygon_area_px(corners_blender, eye_blender, **kw):
    """Shoelace area of the projected quad (true on-screen area, not bbox)."""
    pts = [project(c, eye_blender, **kw) for c in corners_blender]
    if any(math.isnan(p[0]) for p in pts):
        return float("nan")
    s = 0.0
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        s += pts[i][0] * pts[j][1] - pts[j][0] * pts[i][1]
    return abs(s) * 0.5
