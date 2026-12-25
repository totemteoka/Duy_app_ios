"""Tự tạo nhạc nền và tiếng máy chiếu cho phim (không dùng nhạc của ai). Chạy: python tool/audio/make.py"""
import os, wave
import numpy as np
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'audio')
rng = np.random.default_rng(5)
N = {n: i for i, n in enumerate(['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'])}
def hz(note): return 440 * 2 ** ((N[note[:-1]] + 12 * (int(note[-1]) + 1) - 69) / 12)

def pluck(f, sec, bright=.5, damp=.996):
    """Dây gảy Karplus-Strong."""
    n = int(SR * sec); p = max(2, int(SR / f)); frac = SR / f - p
    buf = rng.uniform(-1, 1, p + 1); buf = bright * buf + (1 - bright) * np.convolve(buf, np.ones(5) / 5, 'same')
    out = np.zeros(n + p + 1); out[:p + 1] = buf
    for i in range(p + 1, n + p + 1):
        out[i] = damp * ((.5 + frac * .5) * out[i - p - 1] + (.5 - frac * .5) * out[i - p]) if p > 2 else 0
    e = np.ones(n); k = int(.03 * SR); e[-k:] = np.linspace(1, 0, k)
    return out[:n] * e

def bell(f, sec):
    t = np.arange(int(SR * sec)) / SR
    return (np.sin(2*np.pi*f*t) * np.exp(-t*2.6) + .35*np.sin(2*np.pi*f*3.01*t) * np.exp(-t*6) + .12*np.sin(2*np.pi*f*6.3*t) * np.exp(-t*12)) * np.minimum(1, t * 400)

def keys(f, sec):
    t = np.arange(int(SR * sec)) / SR
    trem = 1 + .18 * np.sin(2*np.pi*4.2*t)
    return (np.sin(2*np.pi*f*t + 1.1*np.exp(-t*5)*np.sin(2*np.pi*f*t)) * np.exp(-t*1.5)) * trem * np.minimum(1, t*200) * np.minimum(1, (sec - t) * 20)

def bass(f, sec):
    t = np.arange(int(SR * sec)) / SR
    return (np.sin(2*np.pi*f*t) + .25*np.sin(4*np.pi*f*t)) * np.exp(-t*2.2) * np.minimum(1, t*150) * np.minimum(1, (sec - t) * 20)

def shaker(sec=.09, tone=.5):
    n = int(SR * sec); x = rng.normal(0, 1, n); return np.diff(x, prepend=0) * np.exp(-np.arange(n) / SR * 55) * tone
def thump():
    t = np.arange(int(SR * .22)) / SR; return np.sin(2*np.pi*(95*np.exp(-t*18) + 46)*t) * np.exp(-t*16)

class Track:
    """Vòng lặp khít: đuôi nốt cuối vắt sang đầu."""
    def __init__(s, bars, bpm, beats=4): s.b = 60 / bpm; s.n = int(SR * bars * beats * s.b); s.a = np.zeros(s.n)
    def add(s, beat, x, v=1.0):
        i = (int(beat * s.b * SR) + np.arange(len(x))) % s.n; np.add.at(s.a, i, x * v)
    def save(s, name, level):
        a = s.a; echo = int(.11 * SR); a = a + .16 * np.roll(a, echo) + .09 * np.roll(a, int(.19 * SR))
        a = np.tanh(a / np.percentile(np.abs(a), 99.7) * .9) * level; write(name, a)
def write(name, a):
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(a, -1, 1) * 32767).astype('<i2').tobytes())
    print(name, round(len(a) / SR, 1), 's')

CH = {'C': ['G4', 'C4', 'E4', 'C5'], 'F': ['A4', 'C4', 'F4', 'A4'], 'G': ['G4', 'D4', 'G4', 'B4'], 'Am': ['A4', 'C4', 'E4', 'A4'], 'Dm': ['A4', 'D4', 'F4', 'A4'], 'Em': ['G4', 'E4', 'G4', 'B4']}

def beach():  # ukulele quạt chả, vui
    t = Track(8, 112)
    for bar, c in enumerate(['C', 'Am', 'F', 'G', 'C', 'Em', 'F', 'G']):
        o = bar * 4
        for beat, up, v in ((0, 0, 1), (1, 0, .7), (1.5, 1, .5), (2.5, 1, .55), (3, 0, .75), (3.5, 1, .5)):
            for i, nt in enumerate(CH[c][::-1] if up else CH[c]): t.add(o + beat + i * .022, pluck(hz(nt), .8, .6), .32 * v)
        t.add(o, bass(hz({'C': 'C3', 'Am': 'A2', 'F': 'F2', 'G': 'G2', 'Em': 'E2'}[c]), .8), .5); t.add(o + 2, bass(hz({'C': 'G2', 'Am': 'E2', 'F': 'C3', 'G': 'D3', 'Em': 'B2'}[c]), .6), .38)
        for k in range(8): t.add(o + k * .5, shaker(), .10 if k % 2 else .05)
    mel = [(0, 'E5', 1), (1, 'G5', .5), (1.5, 'E5', .5), (2.5, 'D5', .5), (3, 'C5', 1), (4, 'E5', 1.5), (6, 'A5', 1), (7, 'G5', 1), (8, 'A5', 1), (9, 'F5', .5), (9.5, 'A5', .5), (10.5, 'C6', 1), (12, 'B5', 1), (13, 'G5', 1), (14, 'D5', 1.5),
           (16, 'E5', 1), (17, 'G5', .5), (17.5, 'C6', .5), (18.5, 'B5', .5), (19, 'G5', 1), (20, 'G5', 1), (21, 'E5', 1), (22, 'B4', 1.5), (24, 'A4', .5), (24.5, 'C5', .5), (25, 'F5', 1), (26.5, 'E5', .5), (27, 'D5', 1), (28, 'D5', 1), (29, 'E5', .5), (29.5, 'D5', .5), (30, 'B4', 1.5)]
    for b, nt, l in mel: t.add(b, pluck(hz(nt), min(1.4, l * .54 + .6), .85, .997), .5)
    t.save('beach_walk', .55)

def dream():  # hộp nhạc chậm, hoài niệm
    t = Track(8, 78)
    prog = [('C3', ['C5', 'E5', 'G5', 'E5']), ('A2', ['C5', 'E5', 'A5', 'E5']), ('F2', ['C5', 'F5', 'A5', 'F5']), ('G2', ['B4', 'D5', 'G5', 'D5'])] * 2
    for bar, (b, arp) in enumerate(prog):
        o = bar * 4; t.add(o, bass(hz(b), 2.6), .35)
        for k in range(8): t.add(o + k * .5, bell(hz(arp[k % 4]), 1.6), .16)
    for b, nt in [(0, 'G5'), (1.5, 'A5'), (2, 'G5'), (4, 'E5'), (7, 'G5'), (8, 'A5'), (9.5, 'C6'), (10, 'A5'), (12, 'G5'), (14, 'D5'), (16, 'E6'), (17.5, 'D6'), (18, 'C6'), (20, 'A5'), (23, 'B5'), (24, 'C6'), (25.5, 'A5'), (26, 'F5'), (28, 'G5'), (30, 'B5')]:
        t.add(b, bell(hz(nt), 2.4), .42)
    t.save('music_box', .5)

def sunset():  # phím điện, trống nhẹ
    t = Track(8, 84)
    prog = [('F2', ['A3', 'C4', 'E4', 'G4']), ('E2', ['G3', 'B3', 'D4', 'F#4']), ('D3', ['F3', 'A3', 'C4', 'E4']), ('C3', ['E3', 'G3', 'B3', 'D4'])] * 2
    for bar, (b, ch) in enumerate(prog):
        o = bar * 4
        for i, nt in enumerate(ch):
            t.add(o + i * .03, keys(hz(nt), 1.9), .2); t.add(o + 2.5 + i * .03, keys(hz(nt), 1.0), .13)
        t.add(o, bass(hz(b), 1.4), .6); t.add(o + 2.5, bass(hz(b), .8), .42)
        for bt in (0, 2.5): t.add(o + bt, thump(), .7)
        for bt in (1, 3): t.add(o + bt, shaker(.16, .8), .16)
        for k in range(8): t.add(o + k * .5 + (.09 if k % 2 else 0), shaker(.05), .05)
    for b, nt, l in [(1, 'C5', 1), (2, 'E5', 1), (3.5, 'D5', .8), (5, 'B4', 1.5), (9, 'A4', 1), (10, 'C5', 1), (11.5, 'E5', .8), (13, 'D5', 2), (17, 'G5', 1), (18, 'E5', 1), (19.5, 'C5', .8), (21, 'D5', 1.5), (25, 'E5', .8), (26, 'C5', .8), (27, 'A4', .8), (29, 'B4', 2)]:
        t.add(b, keys(hz(nt), l + .6), .3)
    t.save('slow_sunset', .5)

def projector():  # lạch cạch 16 hình mỗi giây, nền rè
    n = SR * 4; a = np.convolve(rng.normal(0, 1, n), np.ones(24) / 24, 'same') * .09
    for k in range(64):
        i = int(k * SR / 16 + rng.normal(0, 25)) % n
        c = shaker(.022, 1) * rng.uniform(.6, 1) + .8 * np.sin(np.arange(int(SR*.022)) * .32) * np.exp(-np.arange(int(SR*.022)) / 90)
        idx = (i + np.arange(len(c))) % n; np.add.at(a, idx, c * (.2 if k % 2 else .3))
    write('projector', a / np.abs(a).max() * .2)

os.makedirs(OUT, exist_ok=True); beach(); dream(); sunset(); projector()
