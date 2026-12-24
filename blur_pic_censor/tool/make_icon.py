"""Vẽ lại icon Blur Pic Censor (vòng tròn + 2 giọt nước, nền đỏ mận như bản 1.0) ở cỡ 1024."""
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

S = 2048
y, x = np.mgrid[0:S, 0:S] / S
def mix(a, b, t): return a + (b - a) * t[..., None]
top = mix(np.array([88, 26, 72.]), np.array([196, 66, 92.]), np.clip(x * .9 + .1 * y, 0, 1))
bot = mix(np.array([104, 36, 84.]), np.array([128, 28, 66.]), x)
bg = Image.fromarray(np.uint8(mix(top, bot, np.clip(y * 1.1 - .05, 0, 1)))).convert('RGBA')

def layer(): 
    i = Image.new('RGBA', (S, S)); return i, ImageDraw.Draw(i)
C = S // 2
def ring(d, r, w, c, a=0, b=360): d.arc([C - r, C - r, C + r, C + r], a, b, fill=c, width=w)

glow, g = layer(); ring(g, 740, 30, (255, 170, 190, 150)); bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
l, d = layer()
d.ellipse([C - 730] * 2 + [C + 730] * 2, fill=(150, 28, 66, 120)); ring(d, 736, 16, (255, 190, 205, 130)); bg.alpha_composite(l)
l, d = layer(); ring(d, 570, 88, (255, 255, 255, 48)); bg.alpha_composite(l)
l, d = layer(); ring(d, 570, 88, (255, 255, 255, 245), -90, 60)
import math
for a in (-90, 60):
    px, py = C + 526 * math.cos(math.radians(a)), C + 526 * math.sin(math.radians(a))
    d.ellipse([px - 44, py - 44, px + 44, py + 44], fill=(255, 255, 255, 245))
bg.alpha_composite(l)

def drop(cx, cy, r, tip):
    """Giọt nước: hình tròn bán kính r, đỉnh nhọn cao tip so với tâm."""
    a = math.acos(r / tip); pts = [(cx, cy - tip)]
    for k in range(101):
        t = -math.pi / 2 + a + (2 * math.pi - 2 * a) * k / 100
        pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return pts
m = Image.new('L', (S, S)); q = ImageDraw.Draw(m)
q.polygon(drop(C - 150, C - 60, 118, 300), fill=255)
q.polygon(drop(C + 70, C + 110, 236, 560), fill=0)
q.polygon(drop(C + 70, C + 110, 200, 480), fill=255)
q.arc([C - 60, C - 20, C + 200, C + 240], 80, 150, fill=0, width=34)
bg.paste((255, 255, 255, 255), mask=m)
bg.convert('RGB').resize((1024, 1024), Image.LANCZOS).save('assets/images/app_icon.png')
