"""Dựng mặt người bằng công thức và chiếu sáng, để thử nhận diện thật mà không dùng ảnh của ai.

Ghi vào thư mục truyền vào: sample_faces.jpg (1500x2000, hai mặt) và raw.mp4 (6 giây, hai người đi ngang)."""
import sys
import numpy as np, cv2
def face(n=420, skin=(150,178,226), hair=(28,34,52), yaw=0.0, light=(-.4,-.5,.8)):
    y,x=np.mgrid[-1.25:1.25:n*1j,-1:1:int(n*.8)*1j]
    ex,ey=.72,.98
    r=1-(x/ex)**2-(y/ey)**2; z=np.sqrt(np.clip(r,0,None))*.75
    g=lambda cx,cy,sx,sy:np.exp(-((x-cx)/sx)**2-((y-cy)/sy)**2)
    z=z+.24*g(0,.12,.085,.16)+.13*g(0,-.08,.05,.22)+.08*g(-.09,.2,.05,.05)+.08*g(.09,.2,.05,.05)
    z-=.14*g(-.27,-.1,.15,.09)+.14*g(.27,-.1,.15,.09)
    z+=.07*g(-.27,-.1,.09,.06)+.07*g(.27,-.1,.09,.06)
    z+=.05*g(-.27,-.26,.17,.05)+.05*g(.27,-.26,.17,.05)+.06*g(-.38,.15,.17,.14)+.06*g(.38,.15,.17,.14)
    z+=.06*g(0,.42,.17,.035)+.07*g(0,.52,.15,.045)-.05*g(0,.465,.2,.018)+.07*g(0,.76,.16,.1)
    s=2/(n*.8); zy,zx=np.gradient(z,2.5/n,s)
    N=np.dstack([-zx,-zy,np.ones_like(z)]); N/=np.linalg.norm(N,axis=2,keepdims=True)
    L=np.array(light)/np.linalg.norm(light); d=np.clip(N@L,0,1); sh=.38+.68*d
    c=np.ones((*z.shape,3))*np.array(skin)
    def mix(m,col): 
        nonlocal c; c=c*(1-m[...,None])+np.array(col)*m[...,None]
    sg=lambda v,k=60:1/(1+np.exp(-np.clip(v*k,-40,40)))
    mix(.55*g(-.36,.2,.18,.12)+.55*g(.36,.2,.18,.12),(120,130,222))
    lip=np.maximum(sg(1-((x/.2)**2+((y-.44)/.05)**2),6),sg(1-((x/.17)**2+((y-.51)/.055)**2),6)); mix(lip*.8,(92,88,180)); mix(.8*g(0,.468,.19,.011),(40,36,84))
    for k in(-1,1):
        e=sg(1-(((x-k*.27)/.125)**2+((y+.1)/.052)**2),8); mix(e,(236,238,240))
        i=np.hypot(x-k*.27,(y+.1)); mix(e*sg(.052-i,120),(46,74,110)); mix(e*sg(.024-i,160),(10,10,12)); mix(e*sg(.011-np.hypot(x-k*.27+.02,y+.12),200),(255,255,255))
        mix(.85*np.exp(-((x-k*.27)/.13)**4-((y+.155+.9*(x-k*.27)**2*-1)/.012)**2),(30,30,40))
        mix(.85*np.exp(-((x-k*.28)/.17)**4-((y+.265-.7*(x-k*.28)**2)/.028)**2),hair)
        mix(.6*g(k*.055,.225,.026,.016),(50,56,90))
    c=c*sh[...,None]
    m=sg(r,40)
    h=sg(1-((x/.84)**2+((y+.17)/1.06)**2),30); hl=sg(-(y+.5-.42*x**2*-1-.0)+ -.12*np.cos(x*5),30)
    hc=np.array(hair)*(1+.55*np.sin(x*70+y*9)[...,None]*.35+.5*g(-.2,-.85,.3,.2)[...,None])
    hm=np.maximum(h*(1-m),h*hl); out=c*(1-hm[...,None])+hc*hm[...,None]; a=np.maximum(m,hm)
    neck=sg(.3-abs(x),60)*sg(y-.6,60)*(1-a); out=out*(1-neck[...,None])+np.array(skin)*.55*neck[...,None]; a=np.maximum(a,neck)
    out+=np.random.default_rng(1).normal(0,2.5,out.shape)
    return np.clip(out,0,255).astype('uint8'),a

def put(img, f, a, x, y):
    h, w = a.shape
    x0, x1 = max(0, x), min(img.shape[1], x + w); y0, y1 = max(0, y), min(img.shape[0], y + h)
    if x1 <= x0 or y1 <= y0: return
    k = a[y0 - y:y1 - y, x0 - x:x1 - x, None]
    img[y0:y1, x0:x1] = (img[y0:y1, x0:x1] * (1 - k) + f[y0 - y:y1 - y, x0 - x:x1 - x] * k).astype('uint8')

A = dict(skin=(150, 178, 226), hair=(28, 34, 52)); B = dict(skin=(84, 116, 168), hair=(14, 14, 16), light=(.4, -.5, .8))
out = sys.argv[1]
sky = cv2.resize(cv2.imread('tool/sample_photo.png')[:600], (1500, 2000))
put(sky, *face(700, **A), 120, 500); put(sky, *face(560, **B), 850, 900)
cv2.imwrite(out + '/sample_faces.jpg', sky)
bg = cv2.resize(cv2.imread('tool/sample_photo.png')[:850], (1280, 720)); fa, fb = face(360, **A), face(300, **B)
w = cv2.VideoWriter(out + '/raw.mp4', cv2.VideoWriter_fourcc(*'mp4v'), 30, (1280, 720))
for i in range(180):
    f = bg.copy(); put(f, *fa, int(40 + i * 5.2), 340)
    if i < 100: put(f, *fb, 900 - i, 20)
    w.write(f)
w.release()

# Biển số giả chạy ngang màn hình, phía trên có biển hiệu đứng yên.
w = cv2.VideoWriter(out + '/sample_plate.mp4', cv2.VideoWriter_fourcc(*'mp4v'), 30, (1280, 720))
for i in range(180):
    f = bg.copy(); x = int(60 + i * 4)
    cv2.rectangle(f, (500, 60), (900, 140), (60, 40, 30), -1)
    cv2.putText(f, 'Coffee shop', (530, 115), cv2.FONT_HERSHEY_DUPLEX, 1.6, (240, 240, 240), 2, cv2.LINE_AA)
    cv2.rectangle(f, (x - 60, 400), (x + 360, 620), (50, 50, 170), -1)
    cv2.rectangle(f, (x, 460), (x + 300, 540), (245, 245, 245), -1)
    cv2.rectangle(f, (x + 3, 463), (x + 297, 537), (20, 20, 20), 3)
    cv2.putText(f, 'KLM 4827', (x + 22, 520), cv2.FONT_HERSHEY_DUPLEX, 1.6, (20, 20, 20), 4, cv2.LINE_AA)
    w.write(f)
w.release()

# Chân dung để thử làm đẹp: một mặt lớn, có mụn, quầng thâm và lỗ chân lông.
rng = np.random.default_rng(5)
f, a = face(1100, **A); f = f.astype('float32')
yy, xx = np.mgrid[0:f.shape[0], 0:f.shape[1]]
at = lambda x, y: ((x + 1) / 2 * f.shape[1], (y + 1.25) / 2.5 * f.shape[0])
for x, y in [(-.35, .1), (-.42, .3), (.3, .28), (.45, .12), (-.1, .72), (.15, .78), (-.2, -.42), (.12, -.46), (-.5, .22), (.38, .4)]:
    cx, cy = at(x, y); r = rng.uniform(7, 13)
    f -= np.array([75, 80, 25]) * np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * r * r))[..., None]
for x in (-.27, .27):
    cx, cy = at(x, .02)
    f -= np.array([26, 38, 42]) * np.exp(-((xx - cx) / 62) ** 2 - ((yy - cy) / 20) ** 2)[..., None]
f += cv2.GaussianBlur(rng.normal(0, 14, f.shape[:2]).astype('float32'), (0, 0), 1.2)[..., None]
port = cv2.resize(cv2.imread('tool/sample_photo.png')[:600], (1500, 2000))
put(port, np.clip(f, 0, 255), a, 200, 330)
cv2.imwrite(out + '/sample_portrait.jpg', port, [cv2.IMWRITE_JPEG_QUALITY, 95])

# Ảnh nhóm để thử tách, xóa, ghép người: cô gái chính, một người lạ đứng riêng, một người lạ bị che một phần.
# sample_group_bg.jpg là nền thật phía sau, để đo phần lấp nền.
rng = np.random.default_rng(3)
def noise(h, w, s): return cv2.resize(cv2.GaussianBlur(rng.normal(0, 1, (h // s + 2, w // s + 2)).astype('f'), (0, 0), 1), (w, h), interpolation=cv2.INTER_CUBIC)
H, W = 2000, 1500
g = np.zeros((H, W, 3), 'f'); g[:] = (235, 190, 130); g += np.linspace(0, 60, H)[:, None, None]
g += 40 * np.clip(noise(H, W, 180) + .5 * noise(H, W, 70), 0, 2)[..., None]
t = np.array([50, 85, 55], 'f') + 30 * noise(H, W, 16)[..., None]
m = np.arange(H)[:, None] > H * .36 + 40 * noise(1, W, 110)[0]; g[m] = t[m]
l = np.array([60, 130, 95], 'f') + 22 * noise(H, W, 6)[..., None] + 14 * noise(H, W, 34)[..., None]; g[int(H * .52):] = l[int(H * .52):]
bgd = np.clip(g, 0, 255).astype('uint8'); cv2.imwrite(out + '/sample_group_bg.jpg', bgd, [cv2.IMWRITE_JPEG_QUALITY, 95])
def person(img, size, cx, top, shirt, tall=2.4, **k):
    f, a = face(size, **k); hh, ww = a.shape
    s = np.zeros(img.shape[:2], 'f'); y0 = top + int(hh * .93); y1 = y0 + int(size * tall)
    pts = np.array([[cx - ww * .2, y0], [cx - ww * .62, y0 + size * .14], [cx - ww * .78, y0 + size * .5], [cx - ww * .72, y1], [cx + ww * .72, y1], [cx + ww * .78, y0 + size * .5], [cx + ww * .62, y0 + size * .14], [cx + ww * .2, y0]])
    cv2.fillPoly(s, [pts.astype(int)], 1); s = cv2.GaussianBlur(s, (0, 0), 2)[..., None]
    x = (np.arange(img.shape[1])[None, :, None] - cx) / (ww * .8)
    body = np.array(shirt) * (1.05 - .35 * np.clip(x + .3, -1, 1) ** 2) + 5 * noise(*img.shape[:2], 24)[..., None]
    img[:] = np.clip(img * (1 - s) + body * s, 0, 255).astype('uint8')
    put(img, f, a, cx - ww // 2, top)
grp = bgd.copy()
person(grp, 260, 1250, 640, (60, 60, 190), 5, **B)
person(grp, 280, 330, 620, (190, 190, 70), 5, skin=(120, 150, 205), hair=(40, 70, 110))
person(grp, 640, 700, 520, (170, 120, 200), **A)
cv2.imwrite(out + '/sample_group.jpg', grp, [cv2.IMWRITE_JPEG_QUALITY, 95])
solo = cv2.resize(cv2.imread('tool/sample_photo.png')[:600], (1500, 2000))
person(solo, 700, 760, 420, (70, 50, 40), **B)
cv2.imwrite(out + '/sample_solo.jpg', solo, [cv2.IMWRITE_JPEG_QUALITY, 95])
