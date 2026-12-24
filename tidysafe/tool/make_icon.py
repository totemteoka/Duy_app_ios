"""Vẽ icon và logo TidySafe: khiên (riêng tư) ôm một tấm ảnh, kèm tia sáng (sạch sẽ).
Chạy từ thư mục tidysafe: python tool/make_icon.py"""
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 2048


def gradient(a, b):
    """Chuyển màu chéo từ góc trên trái xuống góc dưới phải."""
    ramp = Image.new('L', (256, 256))
    ramp.putdata([(x + y) // 2 for y in range(256) for x in range(256)])
    return Image.composite(Image.new('RGB', (S, S), b), Image.new('RGB', (S, S), a), ramp.resize((S, S), Image.BICUBIC))


def bez(p0, p1, p2, p3, n=60):
    return [tuple((1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t*t*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3))
            for t in (i / n for i in range(n + 1))]


def shield(k):
    """Khiên trong hệ tọa độ 200x200, tâm (100, 100), phóng theo k."""
    half = (bez((100, 28), (118, 42), (140, 49), (160, 50)) + bez((160, 50), (164, 110), (146, 150), (100, 174)))
    pts = half + [(200 - x, y) for x, y in reversed(half)]
    return [(((x - 100) * k + 100) * S / 200, ((y - 100) * k + 100) * S / 200) for x, y in pts]


def mask(draw):
    m = Image.new('L', (S, S))
    draw(ImageDraw.Draw(m))
    return m


def spark(cx, cy, r):
    """Tia sáng bốn cánh, cạnh lõm."""
    out = []
    for i in range(4):
        a, b = math.pi / 2 * i - math.pi / 2, math.pi / 2 * (i + 1) - math.pi / 2
        p, q = (cx + r * math.cos(a), cy + r * math.sin(a)), (cx + r * math.cos(b), cy + r * math.sin(b))
        c = (cx + .3 * r * math.cos((a + b) / 2), cy + .3 * r * math.sin((a + b) / 2))
        out += bez(p, c, c, q, 30)
    return [(x * S / 200, y * S / 200) for x, y in out]


def emblem(im):
    P = lambda *v: [n * S / 200 for n in v]
    outer = mask(lambda d: d.polygon(shield(1), fill=255))
    inner = mask(lambda d: d.polygon(shield(.83), fill=255))
    shadow = ImageChops.offset(outer, 0, int(S * .02)).filter(ImageFilter.GaussianBlur(S * .02)).point(lambda v: v * 2 // 5)
    im.paste((8, 20, 60), mask=shadow)
    im.paste((255, 255, 255), mask=outer)
    im.paste(gradient((214, 240, 255), (150, 214, 255)), mask=inner)
    inside = lambda draw: ImageChops.multiply(mask(draw), inner)
    im.paste((255, 201, 60), mask=inside(lambda d: d.ellipse(P(66, 66, 90, 90), fill=255)))
    im.paste((45, 212, 191), mask=inside(lambda d: d.polygon(P(20, 160, 76, 98, 132, 160), fill=255)))
    im.paste((37, 99, 235), mask=inside(lambda d: d.polygon(P(66, 172, 118, 88, 176, 172), fill=255)))
    # Viền cùng màu trắng để tia sáng tách khỏi khiên.
    ring = mask(lambda d: d.polygon(spark(150, 54, 33), fill=255))
    im.paste((255, 255, 255), mask=ring)
    im.paste((255, 201, 60), mask=mask(lambda d: d.polygon(spark(150, 54, 24), fill=255)))
    return ImageChops.lighter(ImageChops.lighter(outer, ring), shadow)


icon = gradient((30, 64, 200), (20, 184, 190))
emblem(icon)
icon.resize((1024, 1024), Image.LANCZOS).save('assets/images/app_icon.png')

logo = Image.new('RGB', (S, S), (8, 20, 60))
alpha = emblem(logo)
logo.putalpha(alpha)
logo.resize((512, 512), Image.LANCZOS).save('assets/images/logo.png')

# Icon Android: nền chuyển màu và khiên nằm riêng, để máy tự cắt theo hình tròn hay vuông.
gradient((30, 64, 200), (20, 184, 190)).resize((1024, 1024), Image.LANCZOS).save('tool/icon_back.png')
