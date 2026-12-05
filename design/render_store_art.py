"""Store art for Mission Control: hero 1440x720 and cover 500x500, built from the simulator screenshots."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "..", "mission", "store")
FONTS = os.path.join(HERE, "fonts")
TITLE = ImageFont.truetype(os.path.join(FONTS, "ChakraPetch-SemiBold.ttf"), 72)
MONO = lambda s: ImageFont.truetype(os.path.join(FONTS, "ShareTechMono-Regular.ttf"), s)
BLUE, DIMBLUE, WHITE = (64, 150, 255), (40, 70, 120), (236, 242, 255)


def starfield(w, h, n, seed=7):
    img = Image.new("RGB", (w, h), (4, 6, 10))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(seed)
    for _ in range(n):
        x, y = rng.integers(0, w), rng.integers(0, h)
        b = rng.random() ** 3
        c = tuple(int(v * (0.15 + 0.6 * b)) for v in (170, 200, 255))
        s = 1 if b > 0.7 else 0
        d.rectangle([x, y, x + s, y + s], fill=c)
    return img


def watch(img, shot, cx, cy, r, glow=BLUE):
    """Paste a round screenshot with a soft colour glow and a thin dark bezel."""
    halo = Image.new("RGB", img.size, (0, 0, 0))
    ImageDraw.Draw(halo).ellipse([cx - r, cy - r, cx + r, cy + r], fill=tuple(int(v * 0.35) for v in glow))
    halo = halo.filter(ImageFilter.GaussianBlur(r * 0.25))
    a = np.clip(np.asarray(img, np.int32) + np.asarray(halo, np.int32), 0, 255).astype(np.uint8)
    img.paste(Image.fromarray(a))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - r - 10, cy - r - 10, cx + r + 10, cy + r + 10], fill=(14, 16, 20), outline=(58, 62, 70), width=3)
    face = Image.open(os.path.join(STORE, shot)).convert("RGB").resize((2 * r, 2 * r), Image.LANCZOS)
    m = Image.new("L", (8 * r, 8 * r))
    ImageDraw.Draw(m).ellipse([0, 0, 8 * r - 1, 8 * r - 1], fill=255)
    img.paste(face, (cx - r, cy - r), m.resize((2 * r, 2 * r), Image.LANCZOS))


def spaced(d, xy, text, font, fill, track):
    x, y = xy
    for ch in text:
        d.text((x, y), ch, font=font, fill=fill)
        x += d.textlength(ch, font=font) + track
    return x


def hero():
    img = starfield(1440, 720, 500)
    watch(img, "02-red.png", 770, 380, 165, glow=(255, 70, 50))
    watch(img, "05-lifesupport-blue.png", 1260, 380, 165)
    watch(img, "01-blue.png", 1015, 360, 235)
    d = ImageDraw.Draw(img)
    d.text((80, 230), "// CONNECT IQ WATCH FACE", font=MONO(26), fill=BLUE)
    spaced(d, (76, 270), "MISSION", TITLE, WHITE, 6)
    spaced(d, (76, 350), "CONTROL", TITLE, WHITE, 6)
    d.line([(80, 452), (520, 452)], fill=DIMBLUE, width=2)
    for i, line in enumerate(["GIANT RETRO LCD TIME", "8 COLOURS  /  RED AT BEDTIME", "HOLD FOR LIFE SUPPORT"]):
        d.text((80, 474 + i * 38), line, font=MONO(26), fill=(150, 180, 225))
    out = os.path.join(STORE, "hero-1440x720.png")
    img.save(out, optimize=True)
    return out


def cover():
    img = starfield(500, 500, 160, seed=3)
    watch(img, "01-blue.png", 250, 226, 190)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(os.path.join(FONTS, "ChakraPetch-SemiBold.ttf"), 34)
    w = sum(d.textlength(ch, font=f) + 4 for ch in "MISSION CONTROL") - 4
    spaced(d, ((500 - w) / 2, 438), "MISSION CONTROL", f, WHITE, 4)
    out = os.path.join(STORE, "cover-500x500.png")
    img.save(out, optimize=True)
    return out


if __name__ == "__main__":
    for p in (hero(), cover()):
        print(p, os.path.getsize(p) // 1024, "KB")
