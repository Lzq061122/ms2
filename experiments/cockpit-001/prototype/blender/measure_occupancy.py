"""Measure driver-view screen occupancy from the frozen layout (V2-COCKPIT-001).

Reports, for the 1920x1080 driver frame at the layout eye point and FOV:
  - the projected pixel rectangle and true pixel area of each MFD,
  - the same for the visible part of the surround display band,
  - the share of the frame each one takes.

    python measure_occupancy.py [layout.json]

The projection model is the one in projection.py, which was checked against
Camera3D.unproject_position on the real engine (see its docstring).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import layout  # noqa: E402
import projection  # noqa: E402

W, H = 1920, 1080
L = layout.build("A")
EYE = L["eye"]
CAM = layout.CAMERA
FRAME = W * H


def report(name, corners, note=""):
    r = projection.screen_rect(corners, EYE, width=W, height=H)
    area = projection.polygon_area_px(corners, EYE, width=W, height=H)
    print("%-22s bbox=%s size=%s area=%8.0f px  %5.2f%% of frame  in_frame=%s %s"
          % (name, r["bbox"], r["size"], area, area / FRAME * 100.0, r["in_frame"], note))


print("driver frame %dx%d, vertical fov %.1f deg, pitch down %.1f deg"
      % (W, H, CAM["fov_vertical_deg"], CAM["pitch_down_deg"]))
print("eye point (Blender x,y,z) = %s" % (EYE,))
print()

for key in ("center", "right", "left"):
    f = L["mfd"][key]
    report("MFD %s" % f["name"], f["corners"])

# Surround display: the part of the live band that is actually inside the frame.
# The band runs from the cowl edge up to the top of the frame.
print()
pano_bottom_y = projection.project(
    (EYE[0], EYE[1] + L["pano"]["radius"] * math.cos(math.radians(0.0)),
     EYE[2] + L["pano"]["radius"] * math.tan(math.radians(L["pano"]["el_min_deg"]))),
    EYE, width=W, height=H)[1]
print("forward facet bottom edge at y = %.1f px (cowl covers everything below)" % pano_bottom_y)
print("external picture therefore occupies y 0..%.0f = %.1f%% of the frame height"
      % (pano_bottom_y, pano_bottom_y / H * 100.0))

def clip_to_frame(pts):
    """Sutherland-Hodgman clip of a projected polygon to the 1920x1080 frame."""
    def clip(poly, axis, limit, keep_less):
        out = []
        for i in range(len(poly)):
            a = poly[i]
            b = poly[(i + 1) % len(poly)]
            ina = (a[axis] <= limit) if keep_less else (a[axis] >= limit)
            inb = (b[axis] <= limit) if keep_less else (b[axis] >= limit)
            if ina:
                out.append(a)
            if ina != inb:
                t = (limit - a[axis]) / (b[axis] - a[axis])
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        return out

    poly = list(pts)
    for axis, limit, keep_less in ((0, 0.0, False), (0, float(W), True),
                                   (1, 0.0, False), (1, float(H), True)):
        if not poly:
            break
        poly = clip(poly, axis, limit, keep_less)
    return poly


def area(poly):
    s = 0.0
    for i in range(len(poly)):
        j = (i + 1) % len(poly)
        s += poly[i][0] * poly[j][1] - poly[j][0] * poly[i][1]
    return abs(s) * 0.5


# Each live facet, clipped to the frame, as a share of the frame area.
total = 0.0
for f in L["pano_facets"]["live"]:
    pts = [projection.project(c, EYE, width=W, height=H)[:2] for c in f["corners"]]
    if any(math.isnan(p[0]) for p in pts):
        continue
    poly = clip_to_frame(pts)
    if len(poly) < 3:
        continue
    a = area(poly)
    if a < 1.0:
        continue
    total += a
    print("pano facet az %+5.0f  clipped area %8.0f px  %5.2f%%" % (f["az_center"], a, a / FRAME * 100.0))
print("live surround display, total %8.0f px  %5.2f%% of the frame" % (total, total / FRAME * 100.0))

print()
mfd_total = sum(projection.polygon_area_px(L["mfd"][k]["corners"], EYE, width=W, height=H)
                for k in ("center", "right", "left"))
print("three MFDs together %.2f%% of the frame" % (mfd_total / FRAME * 100.0))
