"""Mockup of an original retro-LCD x NASA-punk face for the Forerunner 265 (416 x 416).

LCD genre cues: segmented digits over unlit 'ghost 8s', dot-grid texture, pixel font, bordered tiles,
segmented side gauges. NASA-punk cues: chamfered console panels on deep navy, retro stripe palette
(red / orange / amber / cream / blue) as the per-stat colour code, mission wording."""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

W = 416
HERE = os.path.dirname(os.path.abspath(__file__))
PIXEL = os.path.expanduser("~/.local/share/fonts/CozetteVector.ttf")   # pixel font, crisp at multiples of 13

CREAM = (238, 228, 200)
RED = (214, 60, 54)
ORANGE = (238, 114, 48)
AMBER = (246, 182, 58)
BLUE = (70, 140, 224)
DIM = (96, 102, 118)
OFF = (36, 42, 56)           # unlit gauge block
PANEL = (13, 19, 33)
STRIPES = [RED, ORANGE, AMBER, CREAM, BLUE]

# demo data
H, M, SEC = 10, 9, 36
DAY, DATE, SOL, WEEK = "FRI", "04 DEC", 338, 49
TEMP, COND, HI, LO = 68, "PARTLY CLOUDY", 72, 55
HR, STRESS, BB, STEPS, GOAL, BATT, SPO2, MSGS = 72, 24, 83, 8462, 10000, 78, 97, 3


def pfont(scale):
    return ImageFont.truetype(PIXEL, 13 * scale)


def ptext(d, x, y, s, scale, fill, anchor="lt"):
    d.text((x, y), s, font=pfont(scale), fill=fill, anchor=anchor)


def chamfer(d, x0, y0, x1, y1, c, outline, fill=PANEL, width=2):
    """Console panel with cut corners."""
    pts = [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]
    d.polygon(pts, fill=fill, outline=outline, width=width)


# ---------------------------------------------------------------- 7-segment digits on an LCD dot grid
SEGS = {"0": "abcdef", "1": "bc", "2": "abdeg", "3": "abcdg", "4": "bcfg", "5": "acdfg",
        "6": "acdefg", "7": "abc", "8": "abcdefg", "9": "abcdfg"}


def seg_polys(x, y, w, h, t):
    """Hexagonal segments a-g for a digit with top-left (x, y), size w x h, thickness t."""
    g = 1.5                       # gap between segments
    m = y + h / 2
    def hseg(cy):
        return [(x + g + t / 2, cy), (x + g + t, cy - t / 2), (x + w - g - t, cy - t / 2),
                (x + w - g - t / 2, cy), (x + w - g - t, cy + t / 2), (x + g + t, cy + t / 2)]
    def vseg(cx, y0, y1):
        return [(cx, y0 + g + t / 2), (cx + t / 2, y0 + g + t), (cx + t / 2, y1 - g - t),
                (cx, y1 - g - t / 2), (cx - t / 2, y1 - g - t), (cx - t / 2, y0 + g + t)]
    return {"a": hseg(y + t / 2), "g": hseg(m), "d": hseg(y + h - t / 2),
            "f": vseg(x + t / 2, y, m + t / 2), "b": vseg(x + w - t / 2, y, m + t / 2),
            "e": vseg(x + t / 2, m - t / 2, y + h), "c": vseg(x + w - t / 2, m - t / 2, y + h)}


def lcd_digits(img, x, y, text, w, h, t, color, ghost=0.13, gap=10, colon_w=14, pitch=4, ghost_color=None):
    """Draw digits (and ':') as an LCD: unlit '8' ghost under lit segments, both through a dot grid."""
    lit = Image.new("L", img.size, 0)
    off = Image.new("L", img.size, 0)
    dl, do = ImageDraw.Draw(lit), ImageDraw.Draw(off)
    cx = x
    for ch in text:
        if ch == ":":
            for cy in (y + h * 0.3, y + h * 0.7):
                dl.rectangle([cx + colon_w / 2 - t / 2, cy - t / 2, cx + colon_w / 2 + t / 2, cy + t / 2], fill=255)
            cx += colon_w + gap
            continue
        polys = seg_polys(cx, y, w, h, t)
        for s, p in polys.items():
            do.polygon(p, fill=255)
            if s in SEGS[ch]:
                dl.polygon(p, fill=255)
        cx += w + gap
    # dot grid: 3 px dots, 1 px gaps
    yy, xx = np.mgrid[0:img.size[1], 0:img.size[0]]
    grid = ((xx % pitch != pitch - 1) & (yy % pitch != pitch - 1)).astype(np.float32) if pitch > 1 else 1.0
    a_off = np.asarray(off, np.float32) / 255 * grid * ghost
    a_lit = np.asarray(lit, np.float32) / 255 * grid
    base = np.asarray(img.convert("RGB"), np.float32)
    col = np.array(color, np.float32)
    gcol = np.array(ghost_color if ghost_color else color, np.float32)
    out = base * (1 - a_off[..., None]) + gcol * a_off[..., None]          # unlit segments
    out = out * (1 - a_lit[..., None]) + col * a_lit[..., None]            # lit segments on top
    img.paste(Image.fromarray(out.astype(np.uint8)))
    return cx - gap


# ---------------------------------------------------------------- pixel icons (drawn small, scaled up nearest)
def pixel_icon(img, x, y, size, scale, draw_fn):
    ic = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(ic))
    ic = ic.resize((size * scale, size * scale), Image.NEAREST)
    img.alpha_composite(ic, (int(x), int(y)))


def sun_cloud(d):
    d.ellipse([3, 3, 11, 11], fill=AMBER)
    for a in range(0, 360, 45):
        r0, r1 = 6.5, 8.5
        cx, cy = 7, 7
        d.line([cx + r0 * math.cos(math.radians(a)), cy + r0 * math.sin(math.radians(a)),
                cx + r1 * math.cos(math.radians(a)), cy + r1 * math.sin(math.radians(a))], fill=AMBER)
    for bx in ((6, 9, 12, 15), (9, 6, 16, 13), (13, 8, 19, 14)):
        d.ellipse(bx, fill=BLUE)
    d.rectangle([7, 12, 18, 15], fill=BLUE)


def heart_px(d):
    for r, row in enumerate(["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]):
        for c, v in enumerate(row):
            if v == "1":
                d.point((c, r), fill=RED)


def drop_px(d):
    for r, row in enumerate(["0001000", "0011100", "0011100", "0111110", "0111110", "0111110", "0011100"]):
        for c, v in enumerate(row):
            if v == "1":
                d.point((c, r), fill=BLUE)


def shoe_px(d):
    for r, row in enumerate(["0000000", "0110000", "0111000", "0111110", "1111111", "0111111"]):
        for c, v in enumerate(row):
            if v == "1":
                d.point((c, r), fill=AMBER)


def calm_px(d):
    for r, row in enumerate(["0001000", "0011100", "0001000", "0111110", "1011101", "0011100", "0110110"]):
        for c, v in enumerate(row):
            if v == "1":
                d.point((c, r), fill=ORANGE)


def batt_px(d):
    d.rectangle([0, 1, 10, 6], outline=CREAM)
    d.rectangle([11, 3, 11, 4], fill=CREAM)
    d.rectangle([2, 3, 2 + int(7 * BATT / 100), 4], fill=CREAM)


# ---------------------------------------------------------------- side gauges
def block_gauge(d, a0, a1, n, frac, color, r0=186, r1=200, reverse=False):
    """Segmented arc of n blocks from clock angle a0 to a1; lights the first frac of them."""
    span = (a1 - a0) / n
    lit = round(n * frac)
    for i in range(n):
        k = (n - 1 - i) if reverse else i
        b0, b1 = a0 + span * i + span * 0.14, a0 + span * (i + 1) - span * 0.14
        pts = []
        for a, r in ((b0, r0), (b1, r0), (b1, r1), (b0, r1)):
            t = math.radians(a)
            pts.append((208 + r * math.sin(t), 208 - r * math.cos(t)))
        d.polygon(pts, fill=color if k < lit else OFF)


def face():
    img = Image.new("RGBA", (W, W), (0, 0, 0, 255))
    # deep navy console glow, black at the edge
    yy, xx = np.mgrid[0:W, 0:W]
    r = np.hypot(xx - 208, yy - 208) / 208
    bg = np.clip(1 - r ** 2.2, 0, 1)[..., None] * np.array([16, 24, 42]) + np.array([4, 6, 10])
    img = Image.fromarray(np.dstack([bg, np.full((W, W), 255)]).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)

    # ---- header: mission title, stripe insignia, sol / week
    ptext(d, 208, 30, "MISSION TIME", 2, AMBER, anchor="mt")
    d.line([(118, 63), (176, 63)], fill=DIM, width=1)
    d.line([(240, 63), (298, 63)], fill=DIM, width=1)
    for i, c in enumerate(STRIPES):                         # stripe insignia between the rules
        d.rectangle([184 + i * 10, 60, 191 + i * 10, 66], fill=c)
    ptext(d, 118, 58, f"SOL {SOL}", 1, DIM, anchor="lb")
    ptext(d, 298, 58, f"WK {WEEK}", 1, DIM, anchor="rb")

    # ---- top panels: conditions, high / low
    chamfer(d, 78, 74, 262, 134, 7, BLUE)
    pixel_icon(img, 86, 84, 20, 2, sun_cloud)
    ptext(d, 132, 80, f"{TEMP}°F", 3, CREAM)
    ptext(d, 134, 116, COND, 1, DIM)
    chamfer(d, 268, 74, 340, 134, 7, ORANGE)
    ptext(d, 304, 92, f"H {HI}°", 2, ORANGE, anchor="mm")
    for x in range(276, 334, 4):
        d.point((x, 105), fill=DIM)
    ptext(d, 304, 119, f"L {LO}°", 2, BLUE, anchor="mm")

    # ---- main time panel
    chamfer(d, 48, 142, 368, 250, 9, (52, 60, 80), fill=(9, 13, 24), width=2)
    end = lcd_digits(img, 62, 154, f"{H:02d}:{M:02d}", 50, 84, 10, CREAM)
    d = ImageDraw.Draw(img)
    d.line([(end + 10, 156), (end + 10, 238)], fill=(52, 60, 80), width=2)
    rx = end + 18
    ptext(d, rx + 22, 154, DAY, 2, AMBER, anchor="mt")
    ptext(d, rx + 22, 179, DATE, 1, CREAM, anchor="mt")
    d.line([(rx + 6, 194), (rx + 38, 194)], fill=DIM, width=2)
    ptext(d, rx + 22, 220, f"{SEC:02d}", 3, AMBER, anchor="mm")
    d = ImageDraw.Draw(img)

    # ---- stat tiles, one stripe colour each
    tiles = [("HR", f"{HR}", RED, heart_px), ("STRESS", f"{STRESS}", ORANGE, calm_px),
             ("BODY", f"{BB}", BLUE, drop_px), ("STEPS", f"{STEPS:,}", AMBER, shoe_px)]
    tw, gap, x0 = 70, 6, 58
    for i, (label, val, col, icon) in enumerate(tiles):
        x = x0 + i * (tw + gap)
        chamfer(d, x, 258, x + tw, 314, 5, col)
        ptext(d, x + 7, 264, label, 1, col)
        pixel_icon(img, x + 6, 285, 7, 2, icon)
        ptext(d, x + tw - 6, 300, val, 2, CREAM, anchor="rm")

    # ---- systems bar: watch battery, SpO2, messages
    bar = [(104, 322), (312, 322), (298, 348), (118, 348)]
    d.polygon(bar, fill=PANEL, outline=(52, 60, 80), width=2)
    pixel_icon(img, 126, 328, 12, 2, batt_px)
    ptext(d, 154, 336, f"{BATT}%", 2, CREAM, anchor="lm")
    d.line([(204, 328), (204, 342)], fill=DIM, width=2)
    ptext(d, 214, 336, "O2", 1, BLUE, anchor="lm")
    ptext(d, 232, 336, f"{SPO2}", 2, CREAM, anchor="lm")
    d.line([(266, 328), (266, 342)], fill=DIM, width=2)
    ptext(d, 274, 336, "M", 1, ORANGE, anchor="lm")
    ptext(d, 284, 336, f"{MSGS}", 2, CREAM, anchor="lm")

    # ---- footer
    ptext(d, 208, 366, "- ALL SYSTEMS NOMINAL -", 1, DIM, anchor="mt")

    # ---- side gauges: steps (left, amber) and body battery (right, blue), filling bottom -> top
    block_gauge(d, 208, 312, 13, STEPS / GOAL, AMBER, reverse=False)
    block_gauge(d, 48, 152, 13, BB / 100, BLUE, reverse=True)
    ptext(d, *_xy(204, 190), "0", 1, DIM, anchor="mm")
    ptext(d, *_xy(318, 191), "10K", 1, DIM, anchor="mm")
    ptext(d, *_xy(42, 191), "100", 1, DIM, anchor="mm")

    mask = Image.new("L", (W * 4, W * 4))
    ImageDraw.Draw(mask).ellipse([0, 0, W * 4 - 1, W * 4 - 1], fill=255)
    img.putalpha(mask.resize((W, W), Image.LANCZOS))
    return img


def _xy(a, r):
    t = math.radians(a)
    return 208 + r * math.sin(t), 208 - r * math.cos(t)


if __name__ == "__main__":
    pad = 48
    canvas = Image.new("RGBA", (W + pad * 2, W + pad * 2), (22, 24, 28, 255))
    ImageDraw.Draw(canvas).ellipse([pad - 14, pad - 14, pad + W + 14, pad + W + 14], fill=(8, 9, 11), outline=(70, 74, 82), width=3)
    canvas.alpha_composite(face(), (pad, pad))
    out = os.path.join(HERE, "lcd_preview.png")
    canvas.convert("RGB").save(out)
    print(out)
