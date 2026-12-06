"""RX-93 cockpit detailed builder (V2-COCKPIT-001 / MiniMax M4).

    blender -b --python build_cockpit.py -- <out.glb> <out_layout.json> <out.blend>

Everything is authored from layout.py so the eye point, screens and controls stay
consistent with the Godot scene. Screens are exported as separate UV-mapped quads
so Godot can swap in live SubViewport textures.

Naming conventions consumed by Godot:
    *_Screen   screen quads (MFD_C_Screen, Pano_0_Screen, ...)
    *_NODRV    hidden in the first-person view (head / torso proxy)
    Shell_*    hidden in exterior orthographic views
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402
import layout  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
OUT_GLB, OUT_JSON, OUT_BLEND = argv[0], argv[1], argv[2]
L = layout.build("A")

bpy.ops.wm.read_factory_settings(use_empty=True)

# ------------------------------------------------------------- palette ------
# Desaturated, low-chroma industrial palette. No saturated plastics.
PAL = {
    "panel_light": ((0.33, 0.325, 0.31), 0.05, 0.58),
    "panel_mid": ((0.20, 0.20, 0.196), 0.05, 0.62),
    "panel_dark": ((0.115, 0.12, 0.13), 0.15, 0.52),
    "console": ((0.075, 0.08, 0.09), 0.20, 0.46),
    "cushion": ((0.215, 0.205, 0.195), 0.0, 0.88),
    "cushion_dark": ((0.12, 0.115, 0.11), 0.0, 0.9),
    "metal": ((0.34, 0.35, 0.37), 0.90, 0.34),
    "metal_dark": ((0.09, 0.095, 0.105), 0.85, 0.42),
    "bezel": ((0.022, 0.024, 0.027), 0.10, 0.36),
    "rubber": ((0.028, 0.028, 0.03), 0.0, 0.78),
    "amber": ((0.72, 0.36, 0.05), 0.0, 0.5),
    "red": ((0.55, 0.05, 0.035), 0.0, 0.45),
    "label": ((0.52, 0.52, 0.49), 0.0, 0.6),
    "screen_off": ((0.01, 0.012, 0.016), 0.0, 0.25),
}
M = {k: geo.make_mat("M_" + k, *v) for k, v in PAL.items()}
M_PSYCHO = geo.make_mat("M_psycho_frame", (0.07, 0.085, 0.08), 0.85, 0.38)
M_PSYCHO_GLOW = geo.make_mat("M_psycho_glow", (0.02, 0.10, 0.05), 0.0, 0.4,
                             emission=(0.10, 0.95, 0.42), strength=1.1)
M_SCREEN = geo.make_mat("M_screen", (0.01, 0.012, 0.016), 0.0, 0.25,
                        emission=(0.02, 0.05, 0.09), strength=0.4)
M_ANNUN_OK = geo.make_mat("M_annun_ok", (0.02, 0.05, 0.03), 0.0, 0.4,
                          emission=(0.25, 0.85, 0.45), strength=1.0)
M_ANNUN_WARN = geo.make_mat("M_annun_warn", (0.08, 0.04, 0.01), 0.0, 0.4,
                            emission=(1.0, 0.55, 0.08), strength=1.0)
M_ANNUN_OFF = geo.make_mat("M_annun_off", (0.05, 0.05, 0.05), 0.0, 0.5)
M_PROXY = geo.make_mat("M_proxy_body", (0.24, 0.27, 0.30), 0.0, 0.7)
M_PROXY_HAND = geo.make_mat("M_proxy_hand", (0.30, 0.34, 0.38), 0.0, 0.7)

eye = Vector(L["eye"])
hip = Vector(L["h_point"])
spine = Vector(L["spine"])
SEAT_Y = Vector((0.0, spine.z, -spine.y))          # seat-local forward
SEAT_ROT = geo.rot_from_axes((1, 0, 0), SEAT_Y, spine)

R_PANO = L["pano"]["radius"]
AZ_HALF = L["pano"]["az_half_deg"]
HALF_W = R_PANO * math.tan(math.radians(AZ_HALF))
Z_LO = eye.z + R_PANO * math.tan(math.radians(L["pano"]["el_min_deg"]))
Z_HI = eye.z + R_PANO * math.tan(math.radians(L["pano"]["el_max_deg"]))
Z_CEIL = 1.95
R_VERT = R_PANO / math.cos(math.radians(AZ_HALF))
# 9 facets at 40 deg spacing. +/-180 is one seam, not two facets.
ALL_AZ = [-160.0, -120.0, -80.0, -40.0, 0.0, 40.0, 80.0, 120.0, 160.0]
SEAM_AZ = [-140.0, -100.0, -60.0, -20.0, 20.0, 60.0, 100.0, 140.0, 180.0]
LIVE_AZ = L["pano"]["live_az_centers"]


def facet(az):
    d = Vector(layout.dir_az_el(az, 0.0))
    n = -d
    c = eye + d * R_PANO
    u = Vector(layout.vnorm(layout.vcross(d, (0.0, 0.0, 1.0))))
    return c, n, u


def seat_local(x, y, z):
    """Seat-local point -> world."""
    return hip + Vector((x, 0, 0)) + SEAT_Y * y + spine * z


# =============================================================== shell ======
def build_shell():
    # One object per facet so the render harness can cut away the walls that face
    # the camera and produce true section views.
    ring = []
    for az in SEAM_AZ:
        p = eye + Vector(layout.dir_az_el(az, 0.0)) * R_VERT
        ring.append((p.x, p.y))
    fl = geo.Part("Shell_Floor")
    fl.prism(ring, 0.05, (0, 0, -0.025), M["panel_dark"], plane="XY")
    fl.finish()
    ce = geo.Part("Shell_Ceiling")
    ce.prism(ring, 0.05, (0, 0, Z_CEIL + 0.025), M["panel_mid"], plane="XY")
    ce.finish()

    for az in ALL_AZ:
        c, n, u = facet(az)
        rot = geo.rot_from_axes(u, -n, (0, 0, 1))
        live = az in LIVE_AZ
        tag = ("Az%d" % az).replace("-", "N")
        w = geo.Part("Shell_Wall_" + tag)
        h = Z_LO
        w.box((HALF_W * 2 + 0.02, 0.05, h), tuple(c - n * 0.045 + Vector((0, 0, h * 0.5 - eye.z))),
              M["panel_mid"], chamfer=0.008, rot=rot)
        h2 = Z_CEIL - Z_HI
        w.box((HALF_W * 2 + 0.02, 0.05, h2), tuple(c - n * 0.045 + Vector((0, 0, (Z_HI + Z_CEIL) * 0.5 - eye.z))),
              M["panel_mid"], chamfer=0.008, rot=rot)
        if not live:
            w.box((HALF_W * 2, 0.04, Z_HI - Z_LO),
                  tuple(Vector((c.x, c.y, (Z_LO + Z_HI) * 0.5)) - n * 0.06),
                  M["panel_dark"], chamfer=0.006, rot=rot)
        # recessed access panels on the lower wall so it is not a blank slab
        for sgn in (1, -1):
            w.box((HALF_W * 0.72, 0.012, 0.42),
                  tuple(c - n * 0.018 + u * (sgn * HALF_W * 0.5) + Vector((0, 0, 0.52 - eye.z))),
                  M["panel_dark"], chamfer=0.004, rot=rot)
        w.finish()

    # Psycho-frame ribs at every facet seam. Outside the display band they are
    # 100 mm structural ribs standing proud of the hull. Inside the band they
    # reduce to a 26 mm mullion that only fills the seam: a rib crossing the live
    # picture hides HUD elements, and in the fault state it cut the right-arm
    # focus ring and its label in half.
    ribs = geo.Part("PsychoFrame_Ribs")
    glow = geo.Part("PsychoFrame_Glow")
    for az in SEAM_AZ:
        d = Vector(layout.dir_az_el(az, 0.0))
        p = eye + d * 0.965
        rot = geo.rot_from_axes(d.cross(Vector((0, 0, 1))), -d, (0, 0, 1))
        for z0, z1 in ((0.0, Z_LO), (Z_HI, Z_CEIL)):
            zc = (z0 + z1) * 0.5
            ribs.box((0.10, 0.07, z1 - z0), (p.x, p.y, zc), M_PSYCHO, chamfer=0.012, rot=rot)
            ribs.box((0.045, 0.02, z1 - z0), tuple(p - d * 0.040 + Vector((0, 0, zc))),
                     M_PSYCHO, chamfer=0.005, rot=rot)
        q = eye + d * (R_VERT - 0.008 + 0.035)
        ribs.box((0.026, 0.07, Z_HI - Z_LO), (q.x, q.y, (Z_LO + Z_HI) * 0.5),
                 M_PSYCHO, chamfer=0.004, rot=rot)
        # Glow segments sit below the display and above it, never across it.
        for z0, z1 in ((0.70, 0.94), (1.72, 1.90)):
            glow.box((0.005, 0.006, z1 - z0), tuple(p - d * 0.051 + Vector((0, 0, (z0 + z1) * 0.5))),
                     M_PSYCHO_GLOW, rot=rot)
    ribs.finish()
    glow.finish()

    # floor rails for the linear seat
    rails = geo.Part("Shell_SeatRails")
    for s in (1, -1):
        rails.box((0.05, 1.15, 0.05), (s * 0.15, -0.20, 0.025), M["metal_dark"], chamfer=0.008)
        rails.box((0.09, 1.15, 0.012), (s * 0.15, -0.20, 0.006), M["metal"], chamfer=0.003)
    for y in (-0.72, -0.20, 0.32):
        rails.box((0.42, 0.06, 0.03), (0.0, y, 0.015), M["metal_dark"], chamfer=0.005)
    rails.finish()


# ================================================================ seat ======
def build_seat():
    fr = geo.Part("Seat_Frame")
    cu = geo.Part("Seat_Cushions")

    # carriage on the rails
    fr.box((0.40, 0.52, 0.12), (0.0, -0.02, 0.11), M["metal_dark"], chamfer=0.012)
    fr.box((0.30, 0.44, 0.06), (0.0, -0.02, 0.19), M["metal"], chamfer=0.01)
    # seat pan, tilted 6 deg nose-up
    pan_rot = Matrix.Rotation(math.radians(6.0), 4, "X")
    fr.box((0.46, 0.52, 0.05), tuple(seat_local(0.0, 0.15, -0.125)), M["metal_dark"], chamfer=0.012, rot=pan_rot)
    # back frame
    fr.box((0.44, 0.05, 0.66), tuple(seat_local(0.0, -0.155, 0.33)), M["metal_dark"], chamfer=0.012, rot=SEAT_ROT)
    for s in (1, -1):
        fr.box((0.035, 0.13, 0.60), tuple(seat_local(s * 0.235, -0.11, 0.33)), M["metal"], chamfer=0.008, rot=SEAT_ROT)

    # cushions: seat pan in two blocks, backrest in three
    cu.box((0.42, 0.24, 0.085), tuple(seat_local(0.0, 0.02, -0.075)), M["cushion"], chamfer=0.022, rot=pan_rot)
    cu.box((0.42, 0.24, 0.085), tuple(seat_local(0.0, 0.275, -0.045)), M["cushion"], chamfer=0.022, rot=pan_rot)
    for i, (z, h) in enumerate(((0.115, 0.20), (0.335, 0.20), (0.535, 0.17))):
        cu.box((0.40, 0.085, h), tuple(seat_local(0.0, -0.085, z)), M["cushion"], chamfer=0.022, rot=SEAT_ROT)
    # side bolsters on the backrest
    for s in (1, -1):
        cu.box((0.07, 0.11, 0.50), tuple(seat_local(s * 0.215, -0.055, 0.30)), M["cushion_dark"], chamfer=0.02, rot=SEAT_ROT)
    # headrest
    cu.box((0.20, 0.075, 0.24), tuple(seat_local(0.0, -0.095, 0.80)), M["cushion"], chamfer=0.024, rot=SEAT_ROT)

    # head protection hood. Faceted shell with a tapered front and a brow lip,
    # modelled on the RX-93 line art: side guards, canopy, rear plate.
    hood = geo.Part("Seat_HeadHood")
    side_pts = [(-0.28, 0.62), (-0.28, 0.98), (0.03, 0.98), (0.12, 0.90), (0.12, 0.71), (0.02, 0.62)]
    for s in (1, -1):
        hood.prism(side_pts, 0.034, tuple(seat_local(s * 0.205, 0.0, 0.0)), M["panel_dark"],
                   plane="YZ", rot=SEAT_ROT, chamfer=0.008)
        # raised outer doubler plate
        hood.prism([(-0.25, 0.66), (-0.25, 0.93), (0.00, 0.93), (0.07, 0.87), (0.07, 0.74), (-0.01, 0.66)],
                   0.008, tuple(seat_local(s * 0.224, 0.0, 0.0)), M["panel_mid"],
                   plane="YZ", rot=SEAT_ROT, chamfer=0.003)
        # recessed liner on the inner face
        hood.prism([(-0.24, 0.66), (-0.24, 0.94), (0.01, 0.94), (0.08, 0.88), (0.08, 0.73), (0.00, 0.66)],
                   0.010, tuple(seat_local(s * 0.186, 0.0, 0.0)), M["panel_dark"],
                   plane="YZ", rot=SEAT_ROT, chamfer=0.003)
        # sensor window on the outer face
        hood.box((0.006, 0.07, 0.035), tuple(seat_local(s * 0.224, -0.12, 0.86)), M["bezel"],
                 chamfer=0.002, rot=SEAT_ROT)
        hood.box((0.004, 0.05, 0.012), tuple(seat_local(s * 0.226, -0.12, 0.86)), M_PSYCHO_GLOW, rot=SEAT_ROT)
    canopy_pts = [(-0.225, -0.28), (0.225, -0.28), (0.225, 0.05), (0.155, 0.13), (-0.155, 0.13), (-0.225, 0.05)]
    hood.prism(canopy_pts, 0.034, tuple(seat_local(0.0, 0.0, 0.995)), M["panel_dark"],
               plane="XY", rot=SEAT_ROT, chamfer=0.008)
    hood.prism([(-0.18, -0.22), (0.18, -0.22), (0.18, 0.01), (0.12, 0.07), (-0.12, 0.07), (-0.18, 0.01)],
               0.008, tuple(seat_local(0.0, 0.0, 1.014)), M["panel_mid"], plane="XY", rot=SEAT_ROT, chamfer=0.003)
    hood.prism([(-0.19, -0.24), (0.19, -0.24), (0.19, 0.03), (0.13, 0.09), (-0.13, 0.09), (-0.19, 0.03)],
               0.010, tuple(seat_local(0.0, 0.0, 0.974)), M["panel_dark"], plane="XY", rot=SEAT_ROT, chamfer=0.003)
    # brow lip at the canopy front edge
    hood.box((0.31, 0.028, 0.045), tuple(seat_local(0.0, 0.115, 0.962)), M["panel_dark"], chamfer=0.008, rot=SEAT_ROT)
    hood.box((0.44, 0.034, 0.36), tuple(seat_local(0.0, -0.277, 0.80)), M["panel_dark"], chamfer=0.012, rot=SEAT_ROT)
    hood.box((0.34, 0.010, 0.26), tuple(seat_local(0.0, -0.296, 0.80)), M["panel_mid"], chamfer=0.004, rot=SEAT_ROT)
    hood.finish()

    # bellows neck seal between backrest and hood
    bel = geo.Part("Seat_NeckBellows")
    bel.bellows(tuple(seat_local(0.0, -0.135, 0.60)), tuple(seat_local(0.0, -0.135, 0.71)),
                0.105, 0.128, 5, M["rubber"], segs=28)
    bel.finish()

    # psycommu receiver behind the headrest
    psy = geo.Part("Seat_PsycommuReceiver")
    psy.box((0.22, 0.055, 0.20), tuple(seat_local(0.0, -0.215, 0.86)), M["metal_dark"], chamfer=0.01, rot=SEAT_ROT)
    for i in range(5):
        psy.box((0.18, 0.012, 0.012), tuple(seat_local(0.0, -0.246, 0.79 + i * 0.035)), M["metal"], chamfer=0.003, rot=SEAT_ROT)
    psy.box((0.16, 0.008, 0.018), tuple(seat_local(0.0, -0.186, 0.95)), M_PSYCHO_GLOW, rot=SEAT_ROT)
    psy.finish()

    fr.finish()
    cu.finish()


# ============================================================ consoles ======
def build_consoles():
    for s, tag in ((1, "R"), (-1, "L")):
        c = geo.Part("Console_" + tag)
        x0, x1 = L["console"]["x_range"]
        top = L["console"]["top_z"]
        cx = s * (x0 + x1) * 0.5
        w = x1 - x0
        # main body, chamfered, with a raised outboard section
        c.box((w, 0.92, top - 0.06), (cx, 0.03, (top - 0.06) * 0.5 + 0.03), M["console"], chamfer=0.018)
        c.box((w, 0.92, 0.06), (cx, 0.03, top - 0.03), M["panel_dark"], chamfer=0.012)
        c.box((w * 0.45, 0.92, 0.05), (s * (x1 - w * 0.225), 0.03, top + 0.02), M["console"], chamfer=0.012)
        # recessed vent bank on the pilot-facing side
        c.slot_row((s * (x0 + 0.004), -0.30, 0.30), (0, 1, 0), (0, 0, 1), (-s, 0, 0),
                   9, 0.045, 0.16, 0.012, 0.008, M["metal_dark"])
        # knee clearance cut: lower front block
        c.box((w * 0.9, 0.22, 0.20), (cx, 0.42, 0.13), M["panel_dark"], chamfer=0.014)
        # hand rest pad in front of the raker base
        c.box((w * 0.55, 0.13, 0.014), (s * (x0 + w * 0.30), 0.16, top + 0.007), M["rubber"], chamfer=0.004)
        # switch bank on the raised outboard section
        c.box((w * 0.34, 0.30, 0.012), (s * (x1 - w * 0.225), -0.22, top + 0.051), M["panel_mid"], chamfer=0.004)
        for i in range(4):
            for j in range(2):
                c.box((0.016, 0.016, 0.014), (s * (x1 - w * 0.225 - 0.045 + i * 0.03), -0.29 + j * 0.06, top + 0.062),
                      M["metal"], chamfer=0.003)
        # guarded switch
        c.box((0.03, 0.05, 0.03), (s * (x1 - w * 0.225), 0.10, top + 0.06), M["amber"], chamfer=0.005)
        # rotary selector
        c.cyl(0.026, 0.022, (s * (x1 - w * 0.225), 0.26, top + 0.056), M["metal"], axis="Z", segs=20, chamfer=0.004)
        c.box((0.006, 0.03, 0.006), (s * (x1 - w * 0.225), 0.272, top + 0.07), M["amber"])
        # label strip
        c.box((w * 0.34, 0.02, 0.002), (s * (x1 - w * 0.225), -0.05, top + 0.058), M["label"])
        c.finish()


# ============================================================== rakers ======
def raker_ik(base, target, l1, l2, bend_hint):
    """Two-link IK. Returns the elbow point."""
    d = target - base
    dist = d.length
    dist = min(dist, (l1 + l2) * 0.999)
    dirv = d.normalized()
    cos_a = (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)
    a = math.acos(max(-1.0, min(1.0, cos_a)))
    perp = bend_hint - dirv * bend_hint.dot(dirv)
    perp.normalize()
    return base + (dirv * math.cos(a) + perp * math.sin(a)) * l1


def build_rakers():
    out = {}
    for s, tag in ((1, "R"), (-1, "L")):
        ball = Vector(L["ball"]["right" if s > 0 else "left"])
        top = L["console"]["top_z"]
        x0, x1 = L["console"]["x_range"]
        base = Vector((s * (x0 + 0.10), 0.02, top + 0.085))
        l1, l2 = 0.20, 0.17
        # wrist sits behind the ball, on the base side
        wrist = ball + (base - ball).normalized() * 0.088
        elbow = raker_ik(base, wrist, l1, l2, Vector((s * 0.55, 0.0, 0.85)))

        b = geo.Part("Raker_%s_Base" % tag)
        b.cyl(0.058, 0.035, (base.x, base.y, top + 0.055), M["metal_dark"], axis="Z", segs=28, chamfer=0.006)
        b.cyl(0.040, 0.05, (base.x, base.y, top + 0.085), M["metal"], axis="Z", segs=24, chamfer=0.005)
        # yoke
        b.box((0.105, 0.045, 0.05), (base.x, base.y, base.z + 0.005), M["metal_dark"], chamfer=0.008)
        b.finish()

        a1 = geo.Part("Raker_%s_Arm1" % tag)
        a1.tube_between(tuple(base), tuple(elbow), 0.021, M["metal"], segs=18)
        a1.sphere(0.030, tuple(elbow), M["metal_dark"], segs=20, rings=12)
        a1.sphere(0.028, tuple(base), M["metal_dark"], segs=20, rings=12)
        # stiffening rib along the link
        mid = (base + elbow) * 0.5
        a1.box((0.012, 0.012, 0.11), tuple(mid), M["metal_dark"], chamfer=0.003,
               rot=Vector((0, 0, 1)).rotation_difference((elbow - base).normalized()).to_matrix().to_4x4())
        a1.finish()

        a2 = geo.Part("Raker_%s_Arm2" % tag)
        a2.tube_between(tuple(elbow), tuple(wrist), 0.018, M["metal"], segs=18)
        a2.sphere(0.026, tuple(wrist), M["metal_dark"], segs=20, rings=12)
        a2.finish()

        # socket ring + ball
        ax = (ball - wrist).normalized()
        sk = geo.Part("Raker_%s_Socket" % tag)
        rot = Vector((0, 0, 1)).rotation_difference(ax).to_matrix().to_4x4()
        sk.cyl(0.070, 0.022, tuple(wrist + ax * 0.030), M["metal_dark"], axis="Z", segs=28, chamfer=0.005, rot=rot)
        sk.cyl(0.058, 0.016, tuple(wrist + ax * 0.046), M["rubber"], axis="Z", segs=28, chamfer=0.003, rot=rot)
        sk.finish()

        bl = geo.Part("Raker_%s_Ball" % tag)
        bl.sphere(L["ball"]["radius"], tuple(ball), M["console"], segs=36, rings=20)
        # thumb cluster and index trigger on the ball surface
        side = Vector((s, 0, 0))
        up = Vector((0, 0, 1))
        fwd = Vector((0, 1, 0))
        bl.cyl(0.011, 0.012, tuple(ball + (up * 0.8 + side * 0.45).normalized() * 0.058), M["amber"],
               axis="Z", segs=14, chamfer=0.002)
        bl.cyl(0.009, 0.010, tuple(ball + (up * 0.55 + side * 0.75).normalized() * 0.057), M["metal"],
               axis="Z", segs=14, chamfer=0.002)
        bl.box((0.022, 0.014, 0.012), tuple(ball + (fwd * 0.92 + up * 0.25).normalized() * 0.058), M["red"], chamfer=0.003)
        bl.finish()
        out[tag] = {"base": base, "elbow": elbow, "wrist": wrist, "ball": ball}
    return out


# ============================================================== pedals ======
def build_pedals():
    st = geo.Part("Pedal_Struts")
    for s, tag in ((1, "R"), (-1, "L")):
        c = Vector(L["pedal"]["right" if s > 0 else "left"])
        tilt = math.radians(L["pedal"]["tilt_from_horizontal_deg"])
        rot = Matrix.Rotation(tilt, 4, "X")
        p = geo.Part("Pedal_" + tag)
        p.box((0.105, 0.25, 0.016), tuple(c), M["metal"], chamfer=0.005, rot=rot)
        # tread ribs
        for i in range(6):
            off = Vector((0, math.cos(tilt), math.sin(tilt))) * (-0.095 + i * 0.038)
            p.box((0.092, 0.010, 0.006), tuple(c + off + Vector((0, -math.sin(tilt), math.cos(tilt))) * 0.011),
                  M["rubber"], chamfer=0.002, rot=rot)
        # heel stop
        p.box((0.105, 0.02, 0.035), tuple(c + Vector((0, -math.cos(tilt) * 0.13, -math.sin(tilt) * 0.13))),
              M["metal_dark"], chamfer=0.004, rot=rot)
        p.finish()
        # strut from the seat carriage down to the pedal
        root = Vector((s * 0.16, 0.20, 0.20))
        st.tube_between(tuple(root), tuple(c + Vector((0, -0.06, -0.03))), 0.022, M["metal_dark"], segs=16)
        st.tube_between(tuple(root + Vector((s * 0.06, 0.0, 0.0))), tuple(c + Vector((s * 0.04, -0.06, -0.03))),
                        0.012, M["metal"], segs=12)
    st.finish()


# ================================================================ MFDs ======
def build_mfds():
    for key in ("center", "right", "left"):
        f = L["mfd"][key]
        name = f["name"]
        c = Vector(f["center"])
        n = Vector(f["normal"])
        u = Vector(f["u"])
        v = Vector(f["v"])
        rot = geo.rot_from_axes(u, v, n)
        w, h = f["w"], f["h"]

        hsg = geo.Part(name + "_Housing")
        # rear shell, deeper at the bottom
        hsg.box((w + 0.05, h + 0.05, 0.055), tuple(c - n * 0.032), M["panel_dark"], chamfer=0.012, rot=rot)
        # bezel frame: four bars around the screen, raised 6 mm
        bz = 0.014
        for sgn in (1, -1):
            hsg.box((w + 2 * bz, bz, 0.016), tuple(c + v * (sgn * (h * 0.5 + bz * 0.5)) - n * 0.004),
                    M["bezel"], chamfer=0.004, rot=rot)
            hsg.box((bz, h, 0.016), tuple(c + u * (sgn * (w * 0.5 + bz * 0.5)) - n * 0.004),
                    M["bezel"], chamfer=0.004, rot=rot)
        # cooling slots on the rear shell
        hsg.slot_row(tuple(c - n * 0.062 - v * 0.08 - u * (w * 0.3)), u, v, tuple(-n),
                     8, 0.035, 0.10, 0.008, 0.006, M["metal_dark"])
        # bottom soft-key row under the screen
        for i in range(5):
            hsg.box((0.03, 0.012, 0.008), tuple(c - v * (h * 0.5 + 0.032) + u * (-0.10 + i * 0.05) - n * 0.002),
                    M["metal"], chamfer=0.002, rot=rot)
        hsg.finish()

        scr = geo.Part(name + "_Screen")
        scr.quad([Vector(p) for p in f["corners"]], M_SCREEN)
        scr.finish()

        # mounting bracket: centre screen hangs from the cowl, side screens from the consoles
        br = geo.Part(name + "_Bracket")
        if key == "center":
            for sgn in (1, -1):
                p0 = c + u * (sgn * (w * 0.5 - 0.06)) - v * (h * 0.5 + 0.02) - n * 0.05
                p1 = Vector((p0.x, p0.y + 0.16, p0.z + 0.16))
                br.tube_between(tuple(p0), tuple(p1), 0.016, M["metal_dark"], segs=14)
        else:
            sgn = 1 if key == "right" else -1
            p0 = c - v * (h * 0.5 + 0.02) - n * 0.05
            p1 = Vector((sgn * (L["console"]["x_range"][1] - 0.06), p0.y - 0.05, L["console"]["top_z"] + 0.02))
            br.tube_between(tuple(p0), tuple(p1), 0.018, M["metal_dark"], segs=14)
            br.sphere(0.026, tuple(p1), M["metal_dark"], segs=18, rings=10)
        br.finish()


# ================================================================ pano ======
def build_pano():
    for i, f in enumerate(L["pano_facets"]["live"]):
        az = f["az_center"]
        tag = "%d" % (az + 180) if az else "180"
        tag = "F" if az == 0 else ("L%d" % abs(int(az)) if az < 0 else "R%d" % int(az))
        c = Vector(f["center"])
        n = Vector(f["normal"])
        u = Vector(f["u"])
        rot = geo.rot_from_axes(u, (0, 0, 1), n)
        w, h = f["w"], f["h"]

        fr = geo.Part("Pano_%s_Housing" % tag)
        bz = 0.018
        for sgn in (1, -1):
            fr.box((w + 2 * bz, bz, 0.02), tuple(c + Vector((0, 0, sgn * (h * 0.5 + bz * 0.5))) - n * 0.005),
                   M["bezel"], chamfer=0.005, rot=rot)
            fr.box((bz, h, 0.02), tuple(c + u * (sgn * (w * 0.5 + bz * 0.5)) - n * 0.005),
                   M["bezel"], chamfer=0.005, rot=rot)
        # seam cover strip, slightly proud, so each panel boundary reads as a joint
        fr.box((0.012, h + 2 * bz, 0.008), tuple(c + u * (w * 0.5 + bz) - n * 0.012), M["panel_light"],
               chamfer=0.003, rot=rot)
        fr.finish()

        sc = geo.Part("Pano_%s_Screen" % tag)
        sc.quad([Vector(p) for p in f["corners"]], M_SCREEN)
        sc.finish()


# ================================================================ cowl ======
def build_cowl():
    cw = geo.Part("Cowl_GlareShield")
    r_in = 0.78
    z_in = 1.045
    for az in LIVE_AZ:
        c, n, u = facet(az)
        d = Vector(layout.dir_az_el(az, 0.0))
        outer_lo = Vector((c.x, c.y, Z_LO)) - d * 0.01
        outer_hi = Vector((c.x, c.y, Z_LO)) + Vector((0, 0, 0.05)) - d * 0.01
        inner = eye + d * r_in
        inner_lo = Vector((inner.x, inner.y, z_in))
        inner_hi = Vector((inner.x, inner.y, z_in + 0.05))
        rot = geo.rot_from_axes(u, -d, (0, 0, 1))
        # sloped shelf
        mid = (outer_lo + inner_lo) * 0.5
        length = (outer_lo - inner_lo).length
        slope = math.atan2(outer_lo.z - inner_lo.z, (outer_lo - inner_lo).to_2d().length)
        cw.box((HALF_W * 2 + 0.02, length + 0.03, 0.022), tuple(mid + Vector((0, 0, -0.012))),
               M["panel_dark"], chamfer=0.006,
               rot=geo.rot_from_axes(u, (outer_lo - inner_lo).normalized(), u.cross((outer_lo - inner_lo).normalized())))
        # annunciator row on the shelf, facing the pilot. Mostly unlit so the lit
        # ones read as accents rather than a light bar.
        shelf_dir = (outer_lo - inner_lo).normalized()
        shelf_n = u.cross(shelf_dir)
        for i in range(9):
            pos = inner_lo + (outer_lo - inner_lo) * 0.20 + u * (-0.30 + i * 0.075) + Vector((0, 0, 0.004))
            mat = M_ANNUN_OK if i in (0, 4, 7) else (M_ANNUN_WARN if i == 2 else M_ANNUN_OFF)
            cw.box((0.034, 0.013, 0.006), tuple(pos), mat, chamfer=0.002,
                   rot=geo.rot_from_axes(u, shelf_dir, shelf_n))
    # HUD projector on the centre facet
    c, n, u = facet(0.0)
    d = Vector(layout.dir_az_el(0.0, 0.0))
    hp = eye + d * 0.83
    cw.box((0.16, 0.07, 0.05), (hp.x, hp.y, Z_LO + 0.035), M["console"], chamfer=0.01)
    cw.cyl(0.022, 0.03, (hp.x, hp.y - 0.04, Z_LO + 0.035), M["metal_dark"], axis="Y", segs=20, chamfer=0.004)
    cw.cyl(0.016, 0.006, (hp.x, hp.y - 0.058, Z_LO + 0.035), M_PSYCHO_GLOW, axis="Y", segs=20)
    cw.finish()


# =========================================================== equipment ======
def build_equipment():
    """Equipment bays. n from facet() points toward the eye, so modules are placed
    at c + n*offset to sit inside the hull."""
    # life support module, left rear bay
    c, n, u = facet(-120.0)
    rot = geo.rot_from_axes(u, -n, (0, 0, 1))
    base = Vector((c.x, c.y, 0.0)) + n * 0.06
    front = base + n * 0.10
    ls = geo.Part("Equip_LifeSupport")
    ls.box((0.50, 0.20, 0.62), tuple(base + Vector((0, 0, 0.36))), M["panel_dark"], chamfer=0.016, rot=rot)
    ls.box((0.46, 0.012, 0.56), tuple(base + n * 0.101 + Vector((0, 0, 0.36))), M["panel_mid"], chamfer=0.005, rot=rot)
    ls.box((0.44, 0.02, 0.18), tuple(front + Vector((0, 0, 0.53))), M["panel_dark"], chamfer=0.006, rot=rot)
    ls.slot_row(tuple(front + Vector((0, 0, 0.30)) - u * 0.17), u, (0, 0, 1), tuple(n),
                8, 0.048, 0.14, 0.014, 0.01, M["metal_dark"])
    ls.cyl(0.034, 0.03, tuple(front + Vector((0, 0, 0.53)) + u * 0.14), M["metal"], axis="Y",
           segs=20, chamfer=0.004, rot=rot)
    ls.box((0.10, 0.010, 0.028), tuple(front + Vector((0, 0, 0.53)) - u * 0.12), M_ANNUN_OK, chamfer=0.003, rot=rot)
    ls.box((0.20, 0.008, 0.022), tuple(front + Vector((0, 0, 0.13))), M["label"], chamfer=0.002, rot=rot)
    ls.finish()

    # comms panel, right rear bay
    c, n, u = facet(120.0)
    rot = geo.rot_from_axes(u, -n, (0, 0, 1))
    base = Vector((c.x, c.y, 0.0)) + n * 0.06
    front = base + n * 0.09
    cm = geo.Part("Equip_Comms")
    cm.box((0.50, 0.18, 0.56), tuple(base + Vector((0, 0, 0.34))), M["panel_dark"], chamfer=0.016, rot=rot)
    cm.box((0.46, 0.012, 0.50), tuple(base + n * 0.091 + Vector((0, 0, 0.34))), M["panel_mid"], chamfer=0.005, rot=rot)
    cm.box((0.30, 0.02, 0.16), tuple(front + Vector((0, 0, 0.48))), M["bezel"], chamfer=0.006, rot=rot)
    for i in range(4):
        cm.box((0.05, 0.02, 0.035), tuple(front + Vector((0, 0, 0.26)) + u * (-0.15 + i * 0.10)),
               M["panel_dark"], chamfer=0.005, rot=rot)
    cm.box((0.05, 0.03, 0.08), tuple(front + Vector((0, 0, 0.48)) + u * 0.19), M["amber"], chamfer=0.006, rot=rot)
    cm.box((0.20, 0.008, 0.022), tuple(front + Vector((0, 0, 0.13))), M["label"], chamfer=0.002, rot=rot)
    cm.finish()

    # stowage lockers on the two rear facets, either side of the 180 deg seam
    st = geo.Part("Equip_Stowage")
    for az in (-160.0, 160.0):
        c, n, u = facet(az)
        rot = geo.rot_from_axes(u, -n, (0, 0, 1))
        base = Vector((c.x, c.y, 0.0)) + n * 0.06
        front = base + n * 0.10
        for i in range(3):
            zc = 0.24 + i * 0.40
            st.box((0.42, 0.20, 0.36), tuple(base + Vector((0, 0, zc))), M["panel_dark"], chamfer=0.014, rot=rot)
            st.box((0.34, 0.012, 0.26), tuple(front + Vector((0, 0, zc))), M["panel_mid"], chamfer=0.005, rot=rot)
            st.box((0.12, 0.02, 0.028), tuple(front + Vector((0, 0, zc - 0.10))), M["metal"], chamfer=0.005, rot=rot)
            st.box((0.10, 0.006, 0.018), tuple(front + Vector((0, 0, zc + 0.10))), M["label"], chamfer=0.002, rot=rot)
    st.finish()

    # airmat (impact airbag) modules on the upper side walls
    am = geo.Part("Equip_Airmat")
    for az in (-80.0, 80.0):
        c, n, u = facet(az)
        rot = geo.rot_from_axes(u, -n, (0, 0, 1))
        pos = Vector((c.x, c.y, Z_HI + 0.09)) + n * 0.015
        am.box((0.52, 0.07, 0.12), tuple(pos), M["cushion_dark"], chamfer=0.014, rot=rot)
        am.box((0.16, 0.010, 0.03), tuple(pos + n * 0.036), M["label"], chamfer=0.003, rot=rot)
        am.box((0.035, 0.012, 0.035), tuple(pos + n * 0.036 + u * 0.21), M["amber"], chamfer=0.003, rot=rot)
    am.finish()

    # ejection handle between the knees
    ej = geo.Part("Equip_EjectHandle")
    root = Vector((0.0, 0.30, 0.24))
    ej.box((0.10, 0.10, 0.16), tuple(root), M["panel_dark"], chamfer=0.012)
    ej.tube_between(tuple(root + Vector((0, 0, 0.08))), tuple(root + Vector((0, 0.03, 0.20))), 0.012, M["metal"], segs=14)
    ej.box((0.13, 0.028, 0.028), tuple(root + Vector((0, 0.03, 0.21))), M["red"], chamfer=0.007)
    ej.box((0.06, 0.004, 0.02), tuple(root + Vector((0, 0.052, 0.05))), M["label"])
    ej.finish()

    # fire extinguisher on the right console outboard face
    fe = geo.Part("Equip_Extinguisher")
    x1 = L["console"]["x_range"][1]
    fe.cyl(0.045, 0.26, (x1 + 0.05, -0.18, 0.36), M["red"], axis="Z", segs=24, chamfer=0.008)
    fe.cyl(0.018, 0.05, (x1 + 0.05, -0.18, 0.51), M["metal"], axis="Z", segs=16, chamfer=0.004)
    fe.box((0.03, 0.09, 0.02), (x1 + 0.05, -0.15, 0.54), M["metal_dark"], chamfer=0.004)
    fe.finish()

    # overhead panel. Named Shell_* so exterior orthographic views hide it and the
    # top-down layout diagram is not covered.
    oh = geo.Part("Shell_Overhead")
    oh.box((0.90, 0.52, 0.04), (0.0, 0.42, Z_CEIL - 0.03), M["panel_dark"], chamfer=0.012)
    oh.box((0.52, 0.30, 0.012), (0.0, 0.46, Z_CEIL - 0.055), M["bezel"], chamfer=0.004)
    for i in range(6):
        oh.box((0.03, 0.02, 0.014), (-0.25 + i * 0.10, 0.22, Z_CEIL - 0.055), M["metal"], chamfer=0.003)
    oh.finish()


# =============================================================== proxy ======
def build_proxy():
    pr = L["proxy"]
    core = geo.Part("Proxy_Body_NODRV")
    hc = Vector(pr["head_center"])
    core.box((0.155, 0.195, 0.23), tuple(hc), M_PROXY, chamfer=0.045)
    core.tube_between(tuple(hip + spine * 0.06), tuple(hc - spine * 0.14), 0.145, M_PROXY, segs=20)
    core.box((0.36, 0.20, 0.16), tuple(seat_local(0.0, 0.0, 0.06)), M_PROXY, chamfer=0.05, rot=SEAT_ROT)
    core.finish()

    limbs = geo.Part("Proxy_Limbs")
    for s in (1, -1):
        sh = Vector(pr["shoulder_r"]) * Vector((s, 1, 1))
        ball = Vector(L["ball"]["right" if s > 0 else "left"])
        hp = Vector(pr["hip_r"]) * Vector((s, 1, 1))
        kn = Vector(pr["knee_r"]) * Vector((s, 1, 1))
        an = Vector(pr["ankle_r"]) * Vector((s, 1, 1))
        # arm: shoulder -> elbow -> wrist, elbow solved by the same IK as the raker
        elbow = raker_ik(sh, ball, L["body"]["upper_arm"], L["body"]["forearm"], Vector((s * 0.8, -0.2, -0.5)))
        limbs.tube_between(tuple(sh), tuple(elbow), 0.048, M_PROXY, segs=16)
        limbs.tube_between(tuple(elbow), tuple(ball), 0.040, M_PROXY, segs=16)
        limbs.sphere(0.052, tuple(sh), M_PROXY, segs=16, rings=10)
        limbs.sphere(0.045, tuple(elbow), M_PROXY, segs=16, rings=10)
        limbs.tube_between(tuple(hp), tuple(kn), 0.075, M_PROXY, segs=16)
        limbs.tube_between(tuple(kn), tuple(an), 0.052, M_PROXY, segs=16)
        limbs.sphere(0.055, tuple(kn), M_PROXY, segs=16, rings=10)
        foot_c = an + Vector((0, 0.10, 0.02))
        limbs.box((0.095, 0.26, 0.07), tuple(foot_c), M_PROXY, chamfer=0.02,
                  rot=Matrix.Rotation(math.radians(18.0), 4, "X"))
    limbs.finish()

    # hand proxies gripping the balls. Fingers are three short segments each,
    # following the ball surface, so the grip reads as a wrap rather than a rake.
    for s, tag in ((1, "R"), (-1, "L")):
        ball = Vector(L["ball"]["right" if s > 0 else "left"])
        r = L["ball"]["radius"]
        hd = geo.Part("Proxy_Hand_" + tag)
        ax = Vector((s * 0.55, -0.75, -0.35)).normalized()      # from ball toward the wrist
        up = Vector((0, 0, 1))
        side = ax.cross(up).normalized()
        upv = side.cross(ax).normalized()
        rot = geo.rot_from_axes(side, upv, ax)
        hd.box((0.088, 0.030, 0.085), tuple(ball + ax * (r + 0.020)), M_PROXY_HAND, chamfer=0.012, rot=rot)
        for i in range(4):
            off = side * (-0.034 + i * 0.0227)
            for ang in (-35.0, 5.0, 45.0):
                a = math.radians(ang)
                pos = ball + off + (upv * math.cos(a) - ax * math.sin(a)) * (r + 0.011)
                hd.box((0.019, 0.016, 0.030), tuple(pos), M_PROXY_HAND, chamfer=0.005,
                       rot=geo.rot_from_axes(side, (upv * math.sin(a) + ax * math.cos(a)),
                                             (upv * math.cos(a) - ax * math.sin(a))))
        for ang in (-20.0, 25.0):
            a = math.radians(ang)
            pos = ball - side * (s * (r + 0.010)) + (upv * math.cos(a) - ax * math.sin(a)) * (r * 0.55)
            hd.box((0.020, 0.018, 0.032), tuple(pos), M_PROXY_HAND, chamfer=0.005,
                   rot=geo.rot_from_axes(side, (upv * math.sin(a) + ax * math.cos(a)),
                                         (upv * math.cos(a) - ax * math.sin(a))))
        hd.finish()


build_shell()
build_seat()
build_consoles()
rakers = build_rakers()
build_pedals()
build_mfds()
build_pano()
build_cowl()
build_equipment()
build_proxy()

# record the raker joint positions so Godot can animate the arms
L["raker_joints"] = {
    tag: {k: list(v) for k, v in j.items()} for tag, j in rakers.items()
}

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
with open(OUT_JSON, "w", encoding="utf-8") as fh:
    json.dump(layout.to_json(L), fh, ensure_ascii=False, indent=1)

tris = 0
for ob in bpy.data.objects:
    if ob.type == "MESH":
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
print("COCKPIT_OK objects=%d tris=%d" % (len(bpy.data.objects), tris))
