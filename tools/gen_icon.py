"""Generates the launcher icon: gold spade + crown on a dark-green card."""
import math, os
from PIL import Image, ImageDraw, ImageFilter
S = 1024
GOLD, GOLD_D, GOLD_L = (212, 175, 55), (150, 112, 24), (255, 230, 160)

def radial_bg():
    img = Image.new('RGB', (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - S * 0.5, y - S * 0.42) / (S * 0.75)
            t = min(1, d)
            px[x, y] = tuple(int(a + (b - a) * t) for a, b in zip((27, 107, 76), (4, 30, 21)))
    return img

def spade(draw, cx, cy, w, fill):
    # inverted heart curve + flared stem
    k = w / 34.0
    pts = []
    for i in range(240):
        t = 2 * math.pi * i / 240
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * k, cy - w * 0.02 + y * k))
    draw.polygon(pts, fill=fill)
    draw.polygon([(cx, cy + w * 0.1), (cx - w * 0.17, cy + w * 0.55), (cx + w * 0.17, cy + w * 0.55)], fill=fill)

def crown(draw, cx, cy, w, fill):
    h = w * 0.5
    pts = [(cx - w / 2, cy + h / 2), (cx - w / 2, cy - h * 0.1), (cx - w * 0.3, cy + h * 0.12), (cx - w * 0.16, cy - h * 0.45),
           (cx, cy + h * 0.05), (cx + w * 0.16, cy - h * 0.45), (cx + w * 0.3, cy + h * 0.12), (cx + w / 2, cy - h * 0.1), (cx + w / 2, cy + h / 2)]
    draw.polygon(pts, fill=fill)
    for px_ in (-w / 2, -w * 0.16, w * 0.16, w / 2):
        rr = w * 0.055
        yy = cy - h * 0.45 if abs(px_) < w * 0.3 else cy - h * 0.1
        draw.ellipse([cx + px_ - rr, yy - rr * 1.6, cx + px_ + rr, yy + rr * 0.4], fill=fill)

img = radial_bg().convert('RGBA')
# card
card = Image.new('RGBA', (S, S), (0, 0, 0, 0))
cd = ImageDraw.Draw(card)
box = [S * 0.2, S * 0.13, S * 0.8, S * 0.89]
shadow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle([box[0] + 18, box[1] + 26, box[2] + 18, box[3] + 26], 60, fill=(0, 0, 0, 150))
img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(22)))
cd.rounded_rectangle(box, 60, fill=(9, 52, 37, 255), outline=GOLD + (255,), width=16)
cd.rounded_rectangle([box[0] + 30, box[1] + 30, box[2] - 30, box[3] - 30], 40, outline=GOLD_D + (255,), width=5)
img = Image.alpha_composite(img, card)
d = ImageDraw.Draw(img)
# glow
glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
spade(ImageDraw.Draw(glow), S / 2, S * 0.56, S * 0.42, GOLD_L + (170,))
img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(28)))
d = ImageDraw.Draw(img)
spade(d, S / 2 + 6, S * 0.56 + 8, S * 0.42, GOLD_D)
spade(d, S / 2, S * 0.56, S * 0.42, GOLD)
crown(d, S / 2 + 4, S * 0.27 + 5, S * 0.26, GOLD_D)
crown(d, S / 2, S * 0.27, S * 0.26, GOLD_L)
here = os.path.dirname(os.path.abspath(__file__))
res = os.path.join(here, '..', 'android', 'app', 'src', 'main', 'res')
for name, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    img.resize((px, px), Image.LANCZOS).convert('RGB').save(os.path.join(res, f'mipmap-{name}', 'ic_launcher.png'))
img.convert('RGB').save(os.path.join(here, '..', 'assets', 'icon_1024.png'))
img.resize((512, 512), Image.LANCZOS).convert('RGB').save(os.path.join(here, '..', 'docs', 'icon.png'))
print('ok')
