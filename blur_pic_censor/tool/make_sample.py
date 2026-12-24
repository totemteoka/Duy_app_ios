"""Vẽ ảnh mẫu (tranh minh họa tự vẽ, không vướng bản quyền) cho test và ảnh chụp App Store."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import random, math
random.seed(4)
W, H = 1500, 2000
S = 2
im = Image.new('RGB', (W * S, H * S)); d = ImageDraw.Draw(im)
def P(*a): return [v * S for v in a]
for y in range(H * S):
    t = y / (H * S); d.line([0, y, W * S, y], fill=(int(120 + 135 * t), int(170 + 50 * t), int(225 - 45 * t)))
d.ellipse(P(1080, 150, 1290, 360), fill=(255, 240, 200))
def tower(x, w, h, c):
    d.rectangle(P(x, 1250 - h, x + w, 1300), fill=c)
    for yy in range(1250 - h + 24, 1230, 46):
        for xx in range(x + 18, x + w - 26, 40):
            d.rectangle(P(xx, yy, xx + 20, yy + 26), fill=random.choice([(255, 226, 150), (90, 110, 150), (110, 130, 170)]))
for x, w, h, c in [(0, 190, 620, (78, 92, 130)), (170, 160, 820, (62, 76, 116)), (330, 210, 540, (92, 104, 142)), (560, 150, 900, (70, 84, 124)),
                   (700, 220, 640, (84, 98, 138)), (930, 170, 780, (60, 74, 112)), (1100, 200, 560, (90, 102, 140)), (1290, 210, 860, (68, 82, 122))]: tower(x, w, h, c)
d.rectangle(P(0, 1260, W, H), fill=(96, 148, 92))
for _ in range(900):
    x, y = random.randint(0, W), random.randint(1230, H); r = random.randint(8, 34)
    d.ellipse(P(x - r, y - r, x + r, y + r), fill=random.choice([(84, 136, 80), (110, 166, 98), (72, 120, 76), (130, 180, 104)]))
im = im.filter(ImageFilter.GaussianBlur(5)); d = ImageDraw.Draw(im)
def person(cx, cy, k, skin, hair, shirt, long, glasses=False):
    def E(x0, y0, x1, y1, f): d.ellipse(P(cx + x0 * k, cy + y0 * k, cx + x1 * k, cy + y1 * k), fill=f)
    dark = tuple(int(c * .82) for c in skin)
    if long: d.rounded_rectangle(P(cx - 205 * k, cy - 150 * k, cx + 205 * k, cy + 420 * k), 150 * k * S, fill=hair)
    E(-220, -290, 220, 130, hair)
    d.rounded_rectangle(P(cx - 380 * k, cy + 330 * k, cx + 380 * k, cy + 1500 * k), 170 * k * S, fill=shirt)
    d.rounded_rectangle(P(cx - 75 * k, cy + 150 * k, cx + 75 * k, cy + 400 * k), 60 * k * S, fill=dark)
    E(-205, -30, -145, 60, skin); E(145, -30, 205, 60, skin)
    E(-170, -210, 170, 250, skin)
    d.pieslice(P(cx - 185 * k, cy - 270 * k, cx + 185 * k, cy + 60 * k), 180, 360, fill=hair)
    E(-150, -150, 175, 20, skin) if not long else E(-160, -170, 120, 20, skin)
    for s in (-1, 1):
        x = cx + s * 72 * k
        d.ellipse(P(x - 34 * k, cy - 12 * k, x + 34 * k, cy + 30 * k), fill='white')
        d.ellipse(P(x - 16 * k, cy - 8 * k, x + 16 * k, cy + 26 * k), fill=(50, 36, 30))
        d.arc(P(x - 48 * k, cy - 62 * k, x + 48 * k, cy + 10 * k), 200, 340, fill=hair, width=int(12 * k * S))
        d.ellipse(P(cx + s * 105 * k - 36 * k, cy + 70 * k, cx + s * 105 * k + 36 * k, cy + 120 * k), fill=tuple(min(255, int(a * b)) for a, b in zip(skin, (1.02, .86, .86))))
        if glasses: d.ellipse(P(x - 58 * k, cy - 46 * k, x + 58 * k, cy + 62 * k), outline=(40, 40, 50), width=int(9 * k * S))
    d.polygon(P(cx - 6 * k, cy + 20 * k, cx + 24 * k, cy + 90 * k, cx - 18 * k, cy + 90 * k), fill=dark)
    d.chord(P(cx - 74 * k, cy + 70 * k, cx + 74 * k, cy + 190 * k), 10, 170, fill=(150, 44, 56))
    d.chord(P(cx - 60 * k, cy + 82 * k, cx + 60 * k, cy + 160 * k), 14, 166, fill='white')
person(500, 900, 1.12, (238, 194, 160), (70, 42, 34), (204, 74, 96), True)
person(1010, 830, 1.12, (196, 142, 106), (34, 28, 30), (58, 108, 150), False, True)
f = lambda n: ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf', n * S)
c = Image.new('RGBA', (620 * S, 330 * S)); q = ImageDraw.Draw(c)
q.rounded_rectangle(P(0, 0, 620, 330), 34 * S, fill=(250, 250, 252)); q.rounded_rectangle(P(0, 0, 620, 86), 34 * S, fill=(40, 62, 120)); q.rectangle(P(0, 50, 620, 86), fill=(40, 62, 120))
q.text(P(34, 22), 'CONFERENCE PASS', font=f(38), fill='white')
q.text(P(34, 116), 'Anna Example', font=f(46), fill=(30, 30, 40))
q.text(P(34, 184), '555-0142-8890', font=f(40), fill=(70, 70, 90))
q.text(P(34, 246), 'anna@example.com', font=f(36), fill=(70, 70, 90))
im.paste(c, tuple(P(440, 1540)), c)
im.resize((W, H), Image.LANCZOS).save('tool/sample_photo.png')
