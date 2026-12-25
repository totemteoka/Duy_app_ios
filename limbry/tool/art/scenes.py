"""Vẽ cảnh nền bằng code, không dùng ảnh của ai:  python tool/art/scenes.py [park street evening home]
Khung 1200x1200, mặt đất ở đáy ảnh để khớp với FigureView (sàn ở 97% chiều cao)."""
import math, os, random, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S, W, H = 2, 1200, 1200
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'images')
INK = (42, 20, 32)

def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) if isinstance(c, str) else c
def mix(a, b, t):
    a, b = hx(a), hx(b)
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

class Scene:
    def __init__(self, seed, night=False):
        self.r = random.Random(seed)
        self.night = night
        self.im = Image.new('RGB', (W * S, H * S))
        self.d = ImageDraw.Draw(self.im)

    # --- nét cơ bản, toạ độ theo khung 1200
    def poly(self, pts, fill, ink=3.2):
        q = [(x * S, y * S) for x, y in pts]
        self.d.polygon(q, fill=hx(fill))
        if ink:
            self.d.line(q + q[:2], fill=INK, width=int(ink * S), joint='curve')
    def rect(self, x, y, w, h, fill, ink=3.2):
        self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], fill, ink)
    def line(self, pts, fill, w):
        self.d.line([(x * S, y * S) for x, y in pts], fill=hx(fill), width=max(1, int(w * S)), joint='curve')
    def oval(self, x, y, rx, ry, fill, ink=0):
        self.d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=hx(fill), outline=INK if ink else None, width=int(ink * S))

    def grad(self, y0, y1, stops):
        a = np.array(self.im)
        ys = np.arange(int(y0 * S), int(y1 * S))
        t = (ys - y0 * S) / max(1, (y1 - y0) * S)
        cols = np.stack([np.interp(t, [s[0] for s in stops], [hx(s[1])[k] for s in stops]) for k in range(3)], 1)
        a[ys] = cols[:, None, :].astype('uint8')
        self.im = Image.fromarray(a); self.d = ImageDraw.Draw(self.im)

    def glow(self, x, y, rad, color, alpha):
        """Quầng sáng cộng thêm vào ảnh."""
        g = Image.new('L', (200, 200))
        yy, xx = np.mgrid[0:200, 0:200]
        v = np.clip(1 - np.hypot(xx - 100, yy - 100) / 100, 0, 1) ** 2 * 255 * alpha
        g = Image.fromarray(v.astype('uint8')).resize((int(rad * 2 * S),) * 2)
        layer = Image.new('RGB', self.im.size)
        layer.paste(Image.new('RGB', g.size, hx(color)), (int((x - rad) * S), int((y - rad) * S)), g)
        self.im = ImageChops.screen(self.im, layer); self.d = ImageDraw.Draw(self.im)

    # --- mây tích: nhiều cục chồng lên nhau, tối dưới sáng trên
    def cloud(self, x, y, w, h, tones):
        r = self.r
        puffs = []
        for i in range(int(w / 5.5)):
            u = r.uniform(-1, 1)
            top = (1 - abs(u) ** 1.7) * h * r.uniform(.45, 1)
            v = r.random() ** .7
            puffs.append((x + u * w / 2, y - top * v, r.uniform(.07, .19) * h * (1.15 - .6 * abs(u))))
        puffs.sort(key=lambda p: p[1])
        for k, (dx, dy, sc) in enumerate([(0, 0, 1), (-.16, -.16, .86), (-.3, -.3, .64), (-.4, -.42, .4)]):
            for px, py, pr in puffs:
                self.oval(px + dx * pr, py + dy * pr, pr * sc, pr * sc * .94, mix(tones[k], tones[0], max(0, min(.5, (py - y + h * .25) / h))))

    # --- cây: thân, rồi lá chấm nhiều lớp từ tối tới sáng
    def leaves(self, blobs, tones, size=7, dens=1.0):
        r = self.r
        lit = (-.55, -.83)
        for k, tone in enumerate(tones):
            for bx, by, br in blobs:
                n = int(br * br / (size * size) * (3.2 if k == 0 else 1.25) * dens)
                for _ in range(n):
                    a, q = r.uniform(0, 6.283), math.sqrt(r.random())
                    ox, oy = math.cos(a) * q, math.sin(a) * q * .86
                    light = ox * lit[0] + oy * lit[1]
                    if k and light < -.75 + k * .36 + r.uniform(-.25, .25):
                        continue
                    lx, ly = bx + ox * br, by + oy * br
                    s = size * r.uniform(.7, 1.35)
                    t = r.uniform(0, 3.14)
                    c, si = math.cos(t) * s, math.sin(t) * s
                    col = mix(tone, tones[max(0, k - 1)], r.uniform(0, .5))
                    self.d.polygon([((lx + c) * S, (ly + si) * S), ((lx - si * .5) * S, (ly + c * .5) * S), ((lx - c) * S, (ly - si) * S), ((lx + si * .5) * S, (ly - c * .5) * S)], fill=col)
        
    GREEN = ['#17342f', '#255138', '#3c7a3a', '#6fa83c', '#b9d351']
    def tree(self, x, base, h, w, tones=None, size=7):
        r = self.r
        tones = tones or self.GREEN
        tw = w * .055
        top = base - h * .5
        trunk = [(x - tw * 1.8, base), (x - tw * .9, base - h * .1), (x - tw * .8, top), (x + tw * .8, top), (x + tw * .9, base - h * .1), (x + tw * 2, base)]
        self.poly(trunk, '#6b4234')
        self.poly([(x + tw * .1, base), (x + tw * .1, top), (x + tw * .8, top), (x + tw * .9, base - h * .1), (x + tw * 1.9, base - 2)], '#3e2530', 0)
        for s in (-1, 1):
            self.line([(x, top + h * .06), (x + s * w * .2, top - h * .1)], INK, tw * 1.1)
            self.line([(x, top + h * .06), (x + s * w * .2, top - h * .1)], '#573430', tw * .7)
        blobs = []
        for _ in range(15):
            a = r.uniform(0, 6.283); q = r.uniform(.25, 1)
            blobs.append((x + math.cos(a) * q * w * .36, base - h * .67 + math.sin(a) * q * h * .22, w * r.uniform(.12, .2)))
        blobs.append((x, base - h * .68, w * .27))
        blobs.sort(key=lambda b: b[1])
        # từng cụm lá có sáng tối riêng nên tán có khối
        self.leaves(blobs, tones[:1], size, 1.1)
        for b in blobs:
            self.leaves([b], tones, size, .55)

    def bush(self, x, y, w, h, tones=None, size=6):
        r = self.r
        blobs = [(x + r.uniform(-.42, .42) * w, y - r.uniform(.2, .6) * h, h * r.uniform(.3, .46)) for _ in range(max(4, int(w / h * 3)))]
        self.leaves(blobs, tones or self.GREEN, size, .8)

    # --- nhà
    def house(self, x, base, w, h, wall, roof='#d9552e', floors=2, cols=3, tilt=.34, glow=0.0, door=False):
        r = self.r
        sh = mix(wall, '#4a2350', .3)
        self.rect(x, base - h, w, h, wall)
        self.poly([(x + w * .8, base - h), (x + w, base - h), (x + w, base), (x + w * .8, base)], sh, 0)
        for _ in range(int(w * h / 900)):  # vữa loang
            px, py = r.uniform(x + 5, x + w * .97), r.uniform(base - h + 8, base - 4)
            self.line([(px, py), (px + r.uniform(4, 13), py)], mix(wall, '#7a4030', .22), 2)
        self.poly([(x, base - h), (x + w, base - h), (x + w, base - h + 13), (x, base - h + 13)], mix(wall, '#4a2350', .42), 0)
        rh = w * tilt * .55
        rp = [(x - 13, base - h + 4), (x + w * .13, base - h - rh), (x + w * .87, base - h - rh), (x + w + 13, base - h + 4)]
        self.poly(rp, roof)
        n = max(5, int(w / 15))
        for i in range(n + 1):
            u = i / n
            a = (rp[0][0] + (rp[3][0] - rp[0][0]) * u, rp[0][1]); b = (rp[1][0] + (rp[2][0] - rp[1][0]) * u, rp[1][1])
            self.line([a, b], mix(roof, INK, .42), 2.2)
            if i < n:
                self.line([(a[0] + 5, a[1] - 2), (b[0] + 4, b[1] + 3)], mix(roof, '#ffd58a', .5), 2.4)
        for k in (.33, .66):
            self.line([(rp[0][0] + (rp[1][0] - rp[0][0]) * k, rp[0][1] - rh * k), (rp[3][0] + (rp[2][0] - rp[3][0]) * k, rp[0][1] - rh * k)], mix(roof, INK, .3), 1.8)
        self.line(rp + rp[:1], INK, 3.4)
        cx = x + w * .7
        self.rect(cx, base - h - rh - 26, 24, 38, mix(wall, '#b0503a', .5)); self.rect(cx - 4, base - h - rh - 31, 32, 9, roof)
        fh = h / floors
        for f in range(floors):
            if f == floors - 1 and door:
                continue
            for k in range(cols):
                ww, wh = min(w / cols * .32, 40), min(fh * .52, 66)
                wx = x + w * (k + .5) / cols - ww / 2; wy = base - h + fh * f + fh * .3
                on = r.random() < glow
                self.rect(wx, wy, ww, wh, '#ffd36b' if on else '#3a4a66', 3)
                if not on:
                    self.poly([(wx + 3, wy + 3), (wx + ww * .6, wy + 3), (wx + 3, wy + wh * .55)], '#7f9ab8', 0)
                self.line([(wx + ww / 2, wy), (wx + ww / 2, wy + wh)], INK, 2.4); self.line([(wx, wy + wh * .45), (wx + ww, wy + wh * .45)], INK, 2.4)
                sc = '#3f7d72' if x % 2 else '#2f6b8a'
                for sx in (wx - ww * .46, wx + ww + ww * .02):
                    self.rect(sx, wy - 2, ww * .44, wh + 4, sc, 2.6)
                    for q in range(1, 6):
                        self.line([(sx + 3, wy + wh * q / 6), (sx + ww * .44 - 3, wy + wh * q / 6)], mix(sc, INK, .45), 1.8)
                self.rect(wx - 5, wy + wh, ww + 10, 7, mix(wall, '#ffffff', .5), 2.4)
                if r.random() < .5:
                    self.bush(wx + ww / 2, wy + wh + 3, ww * 1.1, 17, size=3.6)
                    for _ in range(5):
                        self.oval(wx + r.uniform(0, ww), wy + wh - r.uniform(0, 12), 2.8, 2.8, r.choice(['#ff6b57', '#ffd34d', '#ff9ec0']))

    def shopfront(self, x, base, w, h, lit='#ffcf73', sign='#2c7a72', a='#e2452f', b='#fff3dc'):
        """Cửa hàng tầng trệt với mái hiên sọc."""
        r = self.r
        self.rect(x, base - h, w, h, '#5a3328')
        panes = max(3, int(w / 74)); pw = (w - 16) / panes
        for i in range(panes):
            px = x + 8 + i * pw
            self.rect(px + 4, base - h + 40, pw - 8, h - (44 if i == panes // 2 else 74), mix(lit, '#c2683a', .15 + .1 * (i % 2)), 3)
            for s in range(3):  # kệ hàng
                sy = base - h + 78 + s * 30
                if sy > base - 44: break
                self.line([(px + 6, sy), (px + pw - 6, sy)], '#7a4326', 3)
                for q in range(int(pw / 10)):
                    hh = r.uniform(7, 17)
                    self.d.rectangle([(px + 9 + q * 9) * S, (sy - hh) * S, (px + 15 + q * 9) * S, (sy - 1) * S], fill=hx(r.choice(['#c4502a', '#2c7a72', '#8c3b52', '#e9a13c', '#f6e2b8'])))
        ay, ah, out = base - h - 6, 62, 16
        n = max(6, int(w / 24)); sw = (w + 2 * out) / n
        for i in range(n):
            x0, x1 = x - out + i * sw, x - out + (i + 1) * sw
            tx0, tx1 = x - 4 + i * (w + 8) / n, x - 4 + (i + 1) * (w + 8) / n
            col = a if i % 2 == 0 else b
            self.poly([(tx0, ay), (tx1, ay), (x1, ay + ah * .72), (x0, ay + ah * .72)], col, 0)
            fl = mix(col, '#4a2350', .22)
            self.d.pieslice([x0 * S, (ay + ah * .4) * S, x1 * S, (ay + ah) * S], 0, 180, fill=fl, outline=INK, width=int(2.6 * S))
            self.poly([(tx0, ay), (tx1, ay), (x1, ay + ah * .7), (x0, ay + ah * .7)], col, 0)
            self.line([(tx0, ay), (x0, ay + ah * .7)], INK, 1.6)
        self.line([(x - 4, ay), (x + w + 4, ay), (x + w + out, ay + ah * .7)], INK, 3.4); self.line([(x - 4, ay), (x - out, ay + ah * .7)], INK, 3.4)

    def lamp(self, x, base, h, on=False):
        self.line([(x, base), (x, base - h)], INK, 13); self.line([(x - 1, base), (x - 1, base - h)], '#39505a', 6)
        self.rect(x - 13, base - 16, 26, 16, '#39505a')
        t = base - h
        self.poly([(x - 14, t - 40), (x + 14, t - 40), (x + 9, t), (x - 9, t)], '#ffe39a' if on else '#f3e2b4')
        self.poly([(x - 19, t - 38), (x, t - 58), (x + 19, t - 38)], '#39505a')
        self.line([(x, t - 38), (x, t)], INK, 2.4)

    def bench(self, x, y, k=1.0):
        for q in (14, 92):
            self.rect(x + q * k, y - 26 * k, 8 * k, 26 * k, '#39505a')
        for q in (66, 48):
            self.rect(x, y - q * k, 114 * k, 13 * k, '#c9803f')
        self.rect(x - 4 * k, y - 32 * k, 122 * k, 12 * k, '#e0a04f')

    # --- mặt đất
    def grass(self, y0, y1=H, tones=('#2f6b34', '#5f9a35', '#a3c746')):
        r = self.r
        self.grad(y0, y1, [(0, tones[1]), (.4, mix(tones[1], tones[0], .45)), (1, tones[0])])
        n = int((y1 - y0) * 26)
        for i in range(n):
            t = i / n; y = y0 + (y1 - y0) * t; x = r.uniform(-10, W + 10)
            h = 5 + 17 * t
            band = math.sin(x * .012 + y * .05) + math.sin(x * .031 - y * .09)
            c = tones[2] if band + r.uniform(-.9, .9) > .55 else tones[1] if r.random() < .6 else tones[0]
            lean = r.uniform(-.5, .5) * h
            self.d.polygon([((x - 1.6) * S, y * S), ((x + lean) * S, (y - h) * S), ((x + 1.8) * S, y * S)], fill=mix(c, tones[0], r.uniform(0, .35)))
        for _ in range(int((y1 - y0) * .35)):
            y = r.uniform(y0 + 14, y1); x = r.uniform(0, W); s = 1.6 + 2.6 * (y - y0) / (y1 - y0)
            for a in range(5):
                self.oval(x + math.cos(a * 1.257) * s, y + math.sin(a * 1.257) * s, s * .7, s * .7, r.choice(['#fff6e0', '#ffe27a']))
            self.oval(x, y, s * .6, s * .6, '#f2a02e')

    def paving(self, y0, y1=H, base='#c99a72'):
        r = self.r
        self.grad(y0, y1, [(0, mix(base, '#ffe2a8', .3)), (1, mix(base, '#5a3048', .35))])
        y, row = y0, 0
        while y < y1:
            h = 9 + 27 * (y - y0) / (y1 - y0)
            x = -r.uniform(0, 60); 
            while x < W:
                w = h * r.uniform(2.1, 3.4)
                self.poly([(x + 2, y + 2), (x + w - 2, y + 2), (x + w - 2, y + h - 2), (x + 2, y + h - 2)], mix(mix(base, r.choice(['#ffdca0', '#8c5560', '#e0b088']), r.uniform(.05, .4)), '#4a2c48', .4 * (y - y0) / (y1 - y0)), 0)
                self.line([(x + 4, y + 3), (x + w - 6, y + 3)], mix(base, '#fff0c4', .6), 1.6)
                x += w
            y += h; row += 1

    def dapple(self, y0, color, alpha, n=70, dark=False):
        """Đốm nắng lọt qua tán lá, hoặc bóng cây khi [dark]."""
        m = Image.new('L', self.im.size); d = ImageDraw.Draw(m); r = self.r
        for _ in range(n):
            y = r.uniform(y0, H); k = .4 + (y - y0) / (H - y0); x = r.uniform(-60, W + 60)
            for _ in range(r.randint(3, 8)):
                a, b = x + r.uniform(-50, 50) * k, y + r.uniform(-9, 9) * k
                rx, ry = r.uniform(12, 34) * k, r.uniform(3, 9) * k
                d.ellipse([(a - rx) * S, (b - ry) * S, (a + rx) * S, (b + ry) * S], fill=int(255 * alpha))
        m = m.filter(ImageFilter.GaussianBlur(5))
        lay = Image.new('RGB', self.im.size, hx(color))
        res = (ImageChops.multiply if dark else ImageChops.screen)(self.im, lay)
        self.im = Image.composite(res, self.im, m); self.d = ImageDraw.Draw(self.im)

    def rays(self, x, y, alpha=.16, color='#ffd98a'):
        m = Image.new('L', (W, H)); d = ImageDraw.Draw(m); r = self.r
        for _ in range(9):
            a = r.uniform(.35, 1.25); w = r.uniform(.02, .06)
            d.polygon([(x, y), (x + math.cos(a) * 1900, y + math.sin(a) * 1900), (x + math.cos(a + w) * 1900, y + math.sin(a + w) * 1900)], fill=int(255 * alpha * r.uniform(.4, 1)))
        m = m.filter(ImageFilter.GaussianBlur(12)).resize(self.im.size)
        self.im = Image.composite(ImageChops.screen(self.im, Image.new('RGB', self.im.size, hx(color))), self.im, m); self.d = ImageDraw.Draw(self.im)

    def finish(self, name, frame=True, warm='#ffb45e', warmth=.12):
        r = self.r
        if frame:  # tán lá gần ở hai góc trên, hơi nhoè
            back = self.im.copy()
            t = ['#10262a', '#173a30', '#28562f', '#4c8436'] if not self.night else ['#0d1626', '#14233a', '#1d3547', '#2f4f52']
            self.leaves([(r.uniform(-30, 230), r.uniform(-60, 90), r.uniform(50, 90)) for _ in range(9)] + [(r.uniform(960, 1230), r.uniform(-70, 60), r.uniform(45, 85)) for _ in range(8)], t, 15, 1)
            diff = ImageChops.difference(self.im, back).convert('L').point(lambda v: 255 if v else 0).filter(ImageFilter.GaussianBlur(2))
            self.im = Image.composite(self.im.filter(ImageFilter.GaussianBlur(2.5)), back, diff)
        im = self.im.resize((W, H), Image.LANCZOS)
        a = np.asarray(im).astype('float32') / 255
        yy, xx = np.mgrid[0:H, 0:W]
        sun = np.clip(1 - np.hypot((xx - W * .1) / W, (yy - H * .25) / H) / 1.1, 0, 1)[..., None]
        a = 1 - (1 - a) * (1 - np.array(hx(warm), 'float32') / 255 * sun * warmth * 1.6)
        vig = 1 - .34 * np.clip(np.hypot((xx - W / 2) / W, (yy - H * .52) / H) / .72, 0, 1)[..., None] ** 2.6
        a = np.clip(a * vig, 0, 1)
        a = a + (a - a.mean(2, keepdims=True)) * .1  # đậm màu hơn chút
        rng = np.random.default_rng(5)
        a += rng.normal(0, .008, a.shape[:2])[..., None]
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8'))
        os.makedirs(OUT, exist_ok=True)
        im.save(os.path.join(OUT, name + '.webp'), quality=84, method=6)
        return name

DAY = [(0, '#1f6fc9'), (.45, '#4fa3e3'), (.8, '#a9d8ec'), (1, '#ffe6b8')]
CLOUD = ['#8fa3c9', '#d9c3cd', '#ffdcb4', '#fff6df']

def park():
    s = Scene(11)
    s.grad(0, 860, DAY)
    s.cloud(300, 560, 760, 420, CLOUD); s.cloud(980, 520, 620, 340, CLOUD); s.cloud(640, 660, 900, 190, CLOUD)
    s.glow(80, 250, 520, '#ffd98a', .5)
    far = ['#3c6a5a', '#4f8560', '#7aa863', '#a9c76d', '#d3dd86']
    for x in range(-20, 1260, 95): s.bush(x, 800, 190, 130, far, 8)
    s.house(40, 850, 210, 190, '#f2cf8e', cols=3); s.house(250, 850, 170, 240, '#eeb27c', cols=2, floors=3)
    s.house(436, 850, 300, 250, '#f6dcaa', cols=4, floors=2, door=True); s.shopfront(448, 850, 276, 118)
    s.house(770, 850, 190, 210, '#e9a574', cols=2, roof='#c9472c'); s.house(975, 850, 230, 170, '#f7e3b6', cols=3)
    s.grass(840)
    s.poly([(0, 866), (1200, 858), (1200, 884), (0, 894)], '#d9b083', 0)
    s.dapple(858, '#ffe9b0', .35, 12)
    s.lamp(745, 890, 170); s.bench(330, 905, .8)
    s.tree(130, 930, 560, 480); s.tree(1010, 935, 600, 520, size=7.5)
    s.bush(60, 930, 220, 70); s.bush(1130, 935, 260, 80)
    s.dapple(930, '#2a5a48', .55, 46, True); s.dapple(945, '#fff0a0', .42, 40)
    s.rays(-60, 60)
    return s.finish('park')

def street():
    s = Scene(23)
    s.grad(0, 760, DAY)
    s.cloud(560, 470, 700, 360, CLOUD); s.cloud(1000, 380, 460, 220, CLOUD)
    s.glow(60, 260, 520, '#ffd98a', .5)
    far = ['#3c6a5a', '#4f8560', '#7aa863', '#a9c76d', '#d3dd86']
    for x in range(380, 900, 90): s.bush(x, 860, 190, 150, far, 8)
    s.house(470, 880, 200, 250, '#f0c288', cols=2, floors=3); s.house(660, 880, 170, 200, '#e89d6c', cols=2)
    s.paving(868)
    s.house(-60, 960, 500, 560, '#f3cd92', cols=4, floors=3, door=True, tilt=.2); s.shopfront(-40, 960, 450, 190)
    s.house(830, 960, 460, 480, '#e8a878', cols=3, floors=3, door=True, tilt=.24, roof='#c9472c'); s.shopfront(856, 960, 400, 176, a='#2c8a80')
    s.tree(640, 985, 420, 330)
    s.lamp(470, 1000, 250); s.lamp(800, 1000, 250)
    for x in (60, 330, 1100):  # chậu cây
        s.bush(x, 962, 80, 74, size=5); s.poly([(x - 26, 950), (x + 26, 950), (x + 19, 994), (x - 19, 994)], '#c95f36')
    s.dapple(1000, '#8a6480', .4, 42, True); s.dapple(1000, '#ffe2a0', .4, 40)
    s.rays(-60, 60)
    return s.finish('street')

def evening():
    s = Scene(37, night=True)
    s.grad(0, 890, [(0, '#1d2a63'), (.38, '#5b4a94'), (.68, '#d9708a'), (.88, '#ffae6b'), (1, '#ffe0a0')])
    for _ in range(90):
        s.oval(s.r.uniform(0, W), s.r.uniform(0, 380), *(2 * [s.r.uniform(.8, 2.2)]), '#fff3d0')
    s.cloud(840, 600, 760, 260, ['#54487f', '#8a5a94', '#d9788e', '#ffc394']); s.cloud(240, 520, 520, 170, ['#4c447c', '#7a5590', '#c86f8e', '#f5a98c'])
    s.glow(600, 800, 620, '#ff9a5a', .5)
    dk = ['#141d38', '#1c2f48', '#2a4a55', '#4a6a55', '#9c8a50']
    for x in range(-20, 1260, 100): s.bush(x, 820, 200, 120, dk, 8)
    s.paving(868, base='#8a6480')
    s.house(20, 880, 230, 240, '#a8717c', roof='#8a3646', glow=.75); s.house(262, 880, 190, 300, '#96637c', roof='#7c3044', cols=2, floors=3, glow=.7)
    s.house(470, 880, 320, 270, '#b87a78', roof='#8f3a44', cols=4, door=True, glow=.9); s.shopfront(486, 880, 288, 126, lit='#ffe08a', a='#b83a44', b='#f0cda8')
    s.house(810, 880, 170, 230, '#8f5f7c', roof='#7c3044', cols=2, glow=.8); s.house(990, 880, 240, 200, '#a8717c', roof='#8a3646', glow=.7)
    s.glow(630, 850, 330, '#ffb45a', .65)
    s.lamp(420, 925, 200, True); s.lamp(845, 925, 200, True)
    s.tree(70, 960, 600, 460, dk); s.tree(1140, 965, 620, 470, dk)
    # dây đèn
    for (x0, y0, x1, y1, sag) in [(150, 420, 640, 380, 120), (640, 380, 1100, 420, 120), (60, 300, 600, 250, 130), (600, 250, 1160, 300, 130)]:
        pts = [(x0 + (x1 - x0) * i / 24, y0 + (y1 - y0) * i / 24 + sag * 4 * (i / 24) * (1 - i / 24)) for i in range(25)]
        s.line(pts, INK, 3)
        for i in range(2, 24, 3):
            x, y = pts[i]
            s.glow(x, y + 13, 62, '#ffb550', .75); s.oval(x, y + 14, 9, 12, '#ffe9a6', 2.4)
    for x in (420, 845): s.glow(x, 705, 190, '#ffc060', .8)
    s.dapple(960, '#5a4478', .35, 40, True); s.dapple(930, '#ffb464', .34, 40)
    return s.finish('evening', warm='#ff8a5a', warmth=.05)

def home():
    s = Scene(41)
    s.grad(0, 1010, [(0, '#e9b27c'), (.5, '#f3cb93'), (1, '#e0a06e')])
    for i in range(0, W, 60):  # giấy dán tường kẻ sọc
        s.d.rectangle([i * S, 0, (i + 22) * S, 1010 * S], fill=mix('#f6d6a2', '#e9b27c', .35))
    # cửa sổ nhìn ra vườn
    v = Scene(5); v.grad(0, 1000, DAY); v.cloud(520, 620, 700, 340, CLOUD)
    for x in range(0, 1200, 130): v.bush(x, 900, 300, 240, size=9)
    v.house(700, 860, 260, 240, '#f2cf8e'); v.tree(330, 1040, 560, 470, size=9); v.grass(930)
    win = v.im.crop((140 * S, 260 * S, 960 * S, 1020 * S)).resize((470 * S, 440 * S), Image.LANCZOS)
    s.im.paste(win, (365 * S, 330 * S)); s.d = ImageDraw.Draw(s.im)
    for a, b, c, d in [(352, 316, 496, 20), (352, 764, 496, 24), (352, 316, 20, 470), (828, 316, 20, 470), (592, 330, 14, 440), (365, 520, 470, 12)]:
        s.rect(a, b, c, d, '#fff0d2')
    for side in (0, 1):  # rèm
        x = 300 if side == 0 else 800
        for k in range(5):
            cx = x + k * 20
            s.poly([(cx, 296), (cx + 21, 296), (cx + 21 + (6 if side else -6), 830), (cx + (6 if side else -6), 830)], '#2c8a80' if k % 2 else '#3aa69a', 2)
    s.line([(280, 294), (925, 294)], INK, 12); s.line([(280, 293), (925, 293)], '#a8653a', 6)
    # kệ sách
    s.rect(960, 420, 220, 590, '#a8653a')
    for k in range(4):
        y = 436 + k * 142
        s.rect(974, y, 192, 126, '#5d3428')
        x = 980
        while x < 1140:
            w, h = s.r.uniform(13, 24), s.r.uniform(70, 108)
            s.rect(x, y + 126 - h, w, h, s.r.choice(['#c4502a', '#2c7a72', '#e9a13c', '#f6e2b8', '#6a62c4', '#8c3b52']), 2.4); x += w + 1
    # tranh, chậu cây, tạ
    s.rect(70, 380, 150, 190, '#fff0d2'); s.rect(86, 396, 118, 158, '#7fc1d8', 2.4); s.poly([(86, 554), (130, 460), (160, 510), (180, 480), (204, 554)], '#3f7d52', 2.4); s.oval(172, 432, 14, 14, '#ffd34d', 2)
    s.poly([(60, 900), (190, 900), (172, 1024), (78, 1024)], '#c95f36')
    s.leaves([(125 + s.r.uniform(-75, 75), 820 + s.r.uniform(-120, 60), 52) for _ in range(9)], s.GREEN, 15, 1)
    # sàn gỗ
    s.grad(1006, H, [(0, '#c98a52'), (1, '#8f5038')])
    for i in range(8):
        y = 1006 + i * i * 3.4 + i * 4
        s.line([(0, y), (W, y)], '#6e3b30', 2.4)
        for _ in range(7):
            x = s.r.uniform(0, W); s.line([(x, y), (x, y + 6 + i * 6.6)], '#6e3b30', 2.2)
            x = s.r.uniform(0, W); s.line([(x, y + 6), (x + 90, y + 6)], '#dba066', 1.8)
    s.rect(0, 988, W, 20, '#fff0d2')
    # nắng qua cửa sổ đổ xuống sàn và tường
    m = Image.new('L', s.im.size); d = ImageDraw.Draw(m)
    for q in [[(560, 1020), (760, 1020), (900, 1200), (650, 1200)], [(780, 1020), (980, 1020), (1180, 1200), (930, 1200)], [(180, 0), (420, 0), (1200, 860), (1200, 1190)]]:
        d.polygon([(x * S, y * S) for x, y in q], fill=95 if q[0][1] else 34)
    m = m.filter(ImageFilter.GaussianBlur(9))
    s.im = Image.composite(ImageChops.screen(s.im, Image.new('RGB', s.im.size, hx('#ffc870'))), s.im, m); s.d = ImageDraw.Draw(s.im)
    return s.finish('home', frame=False)

ALL = {'park': park, 'street': street, 'evening': evening, 'home': home}
def run(n): return ALL[n]()
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex:
        print(list(ex.map(run, sys.argv[1:] or list(ALL))))
