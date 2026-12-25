"""Ghép icon và logo: python tool/art/icon.py <nhân vật nền trong.png>  (ảnh nhân vật vẽ bằng test/icon_art_test.dart)"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'images')
bg = Image.open(os.path.join(A, 'park.webp')).convert('RGB').crop((180, 380, 1000, 1200)).resize((1024, 1024), Image.LANCZOS).filter(ImageFilter.GaussianBlur(3))
# quầng nắng sau lưng
g = Image.new('L', (1024, 1024)); d = ImageDraw.Draw(g)
for i in range(20):
    a = i * math.pi / 10
    d.polygon([(512, 500), (512 + 1100 * math.cos(a), 500 + 1100 * math.sin(a)), (512 + 1100 * math.cos(a + .15), 500 + 1100 * math.sin(a + .15))], fill=150)
d.ellipse((212, 200, 812, 800), fill=225)
bg = Image.composite(Image.new('RGB', bg.size, (255, 214, 92)), bg, g.filter(ImageFilter.GaussianBlur(9)))
man = Image.open(sys.argv[1]).convert('RGBA')
edge = man.split()[3].filter(ImageFilter.MaxFilter(21)).filter(ImageFilter.GaussianBlur(2))
bg.paste(Image.new('RGB', bg.size, (255, 248, 228)), (0, 0), edge)
bg.paste(man, (0, 0), man)
bg.save(os.path.join(A, 'app_icon.png'))
m = Image.new('L', (1024, 1024)); ImageDraw.Draw(m).rounded_rectangle((0, 0, 1023, 1023), 230, fill=255)
logo = bg.convert('RGBA'); logo.putalpha(m); logo.resize((512, 512), Image.LANCZOS).save(os.path.join(A, 'logo.png'))
