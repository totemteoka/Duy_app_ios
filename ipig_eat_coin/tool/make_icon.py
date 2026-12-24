# Vẽ icon app cùng hình con heo trong lib/widgets/pig.dart. Chạy: python tool/make_icon.py
from PIL import Image, ImageDraw
S = 2048
im = Image.new('RGB', (S, S))
d = ImageDraw.Draw(im)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((0, 121, 107), (38, 166, 154))))
K = S / 200 * 0.92
P = lambda x, y: ((x - 100) * K + S / 2, (y - 108) * K + S / 2)
INK, PINK, DARK, SNOUT = '#4A2A35', '#F9A8BC', '#E77E99', '#FF7FA0'

def oval(cx, cy, w, h, c): d.ellipse([*P(cx - w / 2, cy - h / 2), *P(cx + w / 2, cy + h / 2)], fill=c)
def bez(p0, p1, p2, n=40):
    return [((1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0], (1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1]) for t in (i/n for i in range(n+1))]
def coin(cx, cy, r):
    oval(cx, cy, 2*r, 2*r, '#E39A12'); oval(cx, cy, 1.56*r, 1.56*r, '#FFD95A')
    d.rounded_rectangle([*P(cx - .13*r, cy - .4*r), *P(cx + .13*r, cy + .4*r)], radius=.1*r*K, fill='#E39A12')
def arc(cx, cy, w, h, a, b):
    d.arc([*P(cx - w/2 - 2.5, cy - h/2 - 2.5), *P(cx + w/2 + 2.5, cy + h/2 + 2.5)], a, b, fill=INK, width=int(5*K))

for x in (56, 118): d.rounded_rectangle([*P(x, 160), *P(x + 26, 188)], radius=10*K, fill=DARK)
coin(100, 40, 21)
for s in (-1, 1):
    d.polygon([P(*p) for p in bez((100+s*28, 56), (100+s*56, 22), (100+s*70, 36)) + bez((100+s*70, 36), (100+s*78, 60), (100+s*60, 82))], fill=DARK)
oval(100, 114, 152, 128, PINK)
oval(58, 82, 22, 12, '#FCD0DB')
d.rounded_rectangle([*P(77, 53.5), *P(123, 61)], radius=4*K, fill=INK)
for x in (68, 132):
    arc(x, 99, 18, 16, 180, 360); oval(x + (-12 if x < 100 else 12), 116, 20, 12, '#FB8AA6')
oval(100, 116, 48, 34, SNOUT)
for x in (91, 109): oval(x, 116, 8, 13, INK)
arc(100, 137, 34, 22, 17, 163)
im.resize((1024, 1024), Image.LANCZOS).save('assets/images/app_icon.png')
