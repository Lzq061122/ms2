"""Measure region occupancy from a graybox driver render (V2-COCKPIT-001).

Classifies pixels by the flat graybox colours and reports area, share and
bounding box per region. Used to confirm the analytic projection predictions
against the real render instead of eyeballing a downscaled preview.

    python analyze_graybox.py <driver.png> [more.png ...]
"""
import sys

from PIL import Image

# name -> (r, g, b) as authored in build_graybox.py
REGIONS = {
    "pano": (0.05, 0.16, 0.55),
    "mfd": (0.05, 0.55, 0.16),
    "seat": (0.55, 0.50, 0.20),
    "ctrl": (0.85, 0.35, 0.05),
    "pedal": (0.10, 0.55, 0.60),
    "body": (0.55, 0.12, 0.45),
    "shell": (0.30, 0.31, 0.33),
}
# Rendered colours are lit and tonemapped, so match by hue rather than exact RGB.
HUES = {
    "pano": (215, 60, 40),
    "mfd": (140, 60, 40),
    "seat": (52, 55, 45),
    "ctrl": (25, 85, 55),
    "pedal": (185, 65, 40),
    "body": (305, 65, 40),
}


def classify(rgb):
    r, g, b = rgb
    mx, mn = max(rgb), min(rgb)
    if mx < 26:
        return "background"
    if mx - mn < 14:
        return "shell"
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h *= 360.0
    s *= 100.0
    v *= 100.0
    best, score = None, 1e9
    for name, (hh, ss, vv) in HUES.items():
        dh = min(abs(h - hh), 360 - abs(h - hh))
        if dh > 40:
            continue
        d = dh + abs(s - ss) * 0.4
        if d < score:
            best, score = name, d
    return best or "other"


def analyse(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    counts = {}
    boxes = {}
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            c = classify(px[x, y])
            counts[c] = counts.get(c, 0) + 1
            if c not in boxes:
                boxes[c] = [x, y, x, y]
            else:
                bb = boxes[c]
                bb[0] = min(bb[0], x); bb[1] = min(bb[1], y)
                bb[2] = max(bb[2], x); bb[3] = max(bb[3], y)
    total = sum(counts.values())
    print("=" * 78)
    print(path, "%dx%d" % (w, h))
    for name in ("pano", "mfd", "ctrl", "pedal", "body", "seat", "shell", "background", "other"):
        n = counts.get(name, 0)
        if not n:
            continue
        bb = boxes[name]
        print("  %-10s %6.2f%%  bbox=(%4d,%4d)-(%4d,%4d)" % (name, n / total * 100.0, bb[0], bb[1], bb[2], bb[3]))
    if "pano" in boxes:
        print("  -> external picture visible down to y=%d (%.0f%% of frame height)" % (boxes["pano"][3], boxes["pano"][3] / h * 100.0))
    if "ctrl" in boxes:
        print("  -> Arm Raker ball lowest y=%d, margin to frame bottom=%d px" % (boxes["ctrl"][3], h - boxes["ctrl"][3]))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        analyse(p)
