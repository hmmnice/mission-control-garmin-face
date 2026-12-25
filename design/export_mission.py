"""Export fonts for the Mission watch face into ../mission/resources/fonts:
- lcd / lcdglow: dot-matrix 7-segment digits (+ blurred glow copy) as BMFont, so the watch can tint them per palette
- px13 / px39: Cozette pixel font at 1x and 3x for labels and values."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from render_lcd import seg_polys, SEGS, PIXEL

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mission", "resources", "fonts")

# LCD digit geometry (matches the mockup): digit 62 x 108, stroke 13, gap 12, colon 16, 4 px dot pitch
DW, DH, T, GAP, COLON, PITCH = 62, 108, 13, 12, 16, 4
GLOW_PAD, GLOW_BLUR, GLOW_K = 16, 6, 0.7


def write_bmfont(name, cells, line_h, base):
    """cells: list of (char, RGBA-or-L glyph image, xoffset, yoffset, xadvance). Packs an atlas and writes .fnt/.png."""
    atlas_w, pad = 1024, 2
    x = y = row_h = 0
    placed = []
    for ch, im, xo, yo, adv in cells:
        if x + im.width + pad > atlas_w:
            x, y, row_h = 0, y + row_h + pad, 0
        placed.append((ch, im, x, y, xo, yo, adv))
        x += im.width + pad
        row_h = max(row_h, im.height)
    atlas_h = 1
    while atlas_h < y + row_h + pad:
        atlas_h *= 2
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (255, 255, 255, 0))
    lines = [f'info face="{name}" size={line_h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 '
             f'padding=0,0,0,0 spacing=1,1 outline=0',
             f"common lineHeight={line_h} base={base} scaleW={atlas_w} scaleH={atlas_h} pages=1 packed=0 "
             f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
             f'page id=0 file="{name}_0.png"', f"chars count={len(placed)}"]
    for ch, im, px, py, xo, yo, adv in placed:
        a = im.split()[-1] if im.mode == "RGBA" else im
        glyph = Image.new("RGBA", im.size, (255, 255, 255, 0))
        glyph.putalpha(a)
        atlas.alpha_composite(glyph, (px, py))
        lines.append(f"char id={ord(ch)} x={px} y={py} width={im.width} height={im.height} xoffset={xo} "
                     f"yoffset={yo} xadvance={adv} page=0 chnl=15")
    os.makedirs(OUT, exist_ok=True)
    atlas.save(os.path.join(OUT, f"{name}_0.png"))
    with open(os.path.join(OUT, f"{name}.fnt"), "w") as f:
        f.write("\n".join(lines) + "\n")


def lcd_mask(ch):
    """Dot-matrix glyph mask for a digit or ':'."""
    if ch == ":":
        m = Image.new("L", (COLON, DH), 0)
        d = ImageDraw.Draw(m)
        for cy in (DH * 0.3, DH * 0.7):
            d.rectangle([COLON / 2 - T / 2, cy - T / 2, COLON / 2 + T / 2, cy + T / 2], fill=255)
    else:
        m = Image.new("L", (DW, DH), 0)
        d = ImageDraw.Draw(m)
        for s, p in seg_polys(0, 0, DW, DH, T).items():
            if s in SEGS[ch]:
                d.polygon(p, fill=255)
    yy, xx = np.mgrid[0:m.height, 0:m.width]
    grid = (xx % PITCH != PITCH - 1) & (yy % PITCH != PITCH - 1)
    return Image.fromarray((np.asarray(m) * grid).astype(np.uint8), "L")


def export_lcd():
    chars = "0123456789:"
    cells, glow = [], []
    for ch in chars:
        m = lcd_mask(ch)
        adv = (COLON if ch == ":" else DW) + GAP
        cells.append((ch, m, 0, 0, adv))
        g = Image.new("L", (m.width + 2 * GLOW_PAD, m.height + 2 * GLOW_PAD), 0)
        g.paste(m, (GLOW_PAD, GLOW_PAD))
        g = g.filter(ImageFilter.GaussianBlur(GLOW_BLUR))
        # dithered halo: hard on/off pixels (the watch renders binary alpha reliably), density follows the blur
        bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
        yy, xx = np.mgrid[0:g.height, 0:g.width]
        dens = np.asarray(g, np.float32) / 255 * 1.6
        g = Image.fromarray(((dens > bayer[yy % 4, xx % 4] + 0.03) * 255).astype(np.uint8), "L")
        glow.append((ch, g, -GLOW_PAD, -GLOW_PAD, adv))
    write_bmfont("lcd", cells, DH, DH)
    write_bmfont("lcdglow", glow, DH, DH)


def export_pixel(name, scale, glyphs):
    f = ImageFont.truetype(PIXEL, 13 * scale)
    ascent, descent = f.getmetrics()
    cells = []
    for ch in glyphs:
        l, t, r, b = f.getbbox(ch, anchor="ls")
        w, h = max(1, r - l), max(1, b - t)
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).text((-l, -t), ch, font=f, fill=255, anchor="ls")
        m = m.point(lambda v: 255 if v > 110 else 0)              # keep the pixel font hard-edged
        cells.append((ch, m, l, ascent + t, round(f.getlength(ch))))
    write_bmfont(name, cells, ascent + descent, ascent)


def export_big(k=1.0):
    """Big stacked digits (digits only), 120 x 150 / stroke 20 / 5 px dot pitch at 416 px, scaled by k,
    plus a dithered halo copy."""
    global DW, DH, T, PITCH, GLOW_PAD, GLOW_BLUR
    DW, DH, T = round(120 * k), round(150 * k), round(20 * k)
    PITCH, GLOW_PAD, GLOW_BLUR = max(3, round(5 * k)), round(22 * k), 8 * k
    adv = DW + round(16 * k)
    cells, glow = [], []
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    for ch in "0123456789":
        m = lcd_mask(ch)
        cells.append((ch, m, 0, 0, adv))
        g = Image.new("L", (m.width + 2 * GLOW_PAD, m.height + 2 * GLOW_PAD), 0)
        g.paste(m, (GLOW_PAD, GLOW_PAD))
        g = g.filter(ImageFilter.GaussianBlur(GLOW_BLUR))
        yy, xx = np.mgrid[0:g.height, 0:g.width]
        dens = np.asarray(g, np.float32) / 255 * 1.6
        g = Image.fromarray(((dens > bayer[yy % 4, xx % 4] + 0.03) * 255).astype(np.uint8), "L")
        glow.append((ch, g, -GLOW_PAD, -GLOW_PAD, adv))
    write_bmfont("big", cells, DH, DH)
    write_bmfont("bigglow", glow, DH, DH)


def export_small(k=1.0):
    """Small LCD digits for the Life Support readouts: 46 x 74, stroke 8, 3 px pitch at 416 px."""
    global DW, DH, T, PITCH
    DW, DH, T, PITCH = round(46 * k), round(74 * k), max(4, round(8 * k)), 3 if k > 0.7 else 2
    adv = DW + round(8 * k)
    write_bmfont("small", [(ch, lcd_mask(ch), 0, 0, adv) for ch in "0123456789"], DH, DH)


def export_mid(k=1.0):
    """Medium LCD digits for 3-4 digit Life Support values: 30 x 52, stroke 6, plus '-'."""
    global DW, DH, T, PITCH
    DW, DH, T, PITCH = round(30 * k), round(52 * k), max(3, round(6 * k)), 3 if k > 0.7 else 2
    SEGS.setdefault("-", "g")
    adv = DW + round(6 * k)
    write_bmfont("mid", [(ch, lcd_mask(ch), 0, 0, adv) for ch in "0123456789-"], DH, DH)


def export_tiny(k=1.0):
    """Slot numbers (top / bottom slots) in Tektur SemiBold, antialiased, cropped to the digit height."""
    f = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts", "Tektur[wdth,wght].ttf"), round(29 * k))
    f.set_variation_by_axes([100, 600])
    boxes = {ch: f.getbbox(ch, anchor="ls") for ch in "0123456789-"}
    top = min(boxes[c][1] for c in "0123456789"); bottom = max(boxes[c][3] for c in "0123456789")
    cells = []
    for ch, (l, t, r, b) in boxes.items():
        m = Image.new("L", (r - l, b - t), 0)
        ImageDraw.Draw(m).text((-l, -t), ch, font=f, fill=255, anchor="ls")
        cells.append((ch, m, l, t - top, round(f.getlength(ch))))
    write_bmfont("tiny", cells, bottom - top, bottom - top)


FONTS_XML = """<resources>
    <fonts>
        <font id="Big" filename="fonts/big.fnt" antialias="true"/>
        <font id="BigGlow" filename="fonts/bigglow.fnt" antialias="true"/>
        <font id="Small" filename="fonts/small.fnt" antialias="true"/>
        <font id="Mid" filename="fonts/mid.fnt" antialias="true"/>
        <font id="Tiny" filename="fonts/tiny.fnt" antialias="true"/>
    </fonts>
</resources>
"""

if __name__ == "__main__":
    import shutil
    base = os.path.normpath(os.path.join(OUT, "..", ".."))
    for w in (416, 360, 390, 454, 466, 218, 240, 260, 280):                        # 416 = base resources, others = qualifier folders
        res = os.path.join(base, "resources" if w == 416 else f"resources-round-{w}x{w}")
        OUT = os.path.join(res, "fonts")
        shutil.rmtree(OUT, ignore_errors=True)
        export_big(w / 416)
        export_small(w / 416)
        export_mid(w / 416)
        export_tiny(w / 416)
        if w == 416:                                           # pixel label font: same 13 px on every screen
            export_pixel("px13", 1, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -/%:.")
        if w != 416:
            with open(os.path.join(res, "fonts.xml"), "w") as f:
                f.write(FONTS_XML)
        print("fonts written to", OUT)
