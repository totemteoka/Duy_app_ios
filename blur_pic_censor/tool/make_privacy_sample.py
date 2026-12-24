"""Ảnh mẫu có giấy tờ, số thẻ, điện thoại, email, mã QR và biển số (đều bịa), kèm GPS trong EXIF."""
from PIL import Image, ImageDraw, ImageFont, TiffImagePlugin
import cv2, random
random.seed(7)
W, H = 1500, 2000
im = Image.new('RGB', (W, H), (150, 112, 82)); d = ImageDraw.Draw(im)
for y in range(0, H, 5):
    c = random.randint(-9, 9); d.rectangle([0, y, W, y + 4], fill=(150 + c, 112 + c, 82 + c))
f = lambda n, b=True: ImageFont.truetype('C:/Windows/Fonts/%s.ttf' % ('arialbd' if b else 'arial'), n)
def card(x, y, w, h, fill, r=36):
    d.rounded_rectangle([x + 10, y + 14, x + w + 10, y + h + 14], r, fill=(92, 66, 48)); d.rounded_rectangle([x, y, x + w, y + h], r, fill=fill)
# Thẻ căn cước mẫu
card(110, 90, 1000, 610, (232, 240, 248)); d.rounded_rectangle([110, 90, 1110, 200], 36, fill=(46, 84, 150)); d.rectangle([110, 160, 1110, 200], fill=(46, 84, 150))
d.text((150, 112), 'IDENTITY CARD', font=f(58), fill='white')
face = Image.open('tool/sample_photo.png').crop((250, 540, 750, 1190)).resize((290, 377)); im.paste(face, (150, 250))
for i, (a, b) in enumerate([('Name', 'ANNA EXAMPLE'), ('Date of birth', '14/05/1994'), ('Card No.', 'X 0482 7719')]):
    d.text((490, 250 + i * 135), a, font=f(32, False), fill=(90, 100, 120)); d.text((490, 290 + i * 135), b, font=f(54), fill=(24, 30, 46))
# Thẻ thanh toán: số thử công khai của các cổng thanh toán
card(560, 780, 840, 500, (52, 40, 92)); d.rounded_rectangle([620, 890, 740, 980], 14, fill=(224, 190, 110))
d.text((620, 1020), '4111 1111 1111 1111', font=f(66), fill='white'); d.text((620, 1160), 'ANNA EXAMPLE', font=f(40), fill=(214, 206, 236))
# Giấy ghi chú
card(90, 800, 420, 480, (255, 240, 150), 8)
for i, t in enumerate(['Call me:', '+1 555 014 2889', 'anna@example.com']): d.text((120, 850 + i * 110), t, font=f(40), fill=(60, 50, 20))
# Biển số
card(90, 1400, 760, 300, 'white', 30); d.rounded_rectangle([106, 1416, 834, 1684], 22, outline=(20, 20, 24), width=8)
d.text((150, 1465), 'KLM 4827', font=f(150), fill=(20, 20, 24))
# Mã QR
q = cv2.QRCodeEncoder.create().encode('https://example.com/ticket/8842'); q = cv2.copyMakeBorder(q, 3, 3, 3, 3, cv2.BORDER_CONSTANT, value=255)
im.paste(Image.fromarray(cv2.resize(q, (440, 440), interpolation=cv2.INTER_NEAREST)), (950, 1380))
e = im.getexif(); e[0x010F] = 'Example'; e[0x0110] = 'Phone 1'; e[0x0132] = '2026:12:20 09:41:00'
R = TiffImagePlugin.IFDRational
g = e.get_ifd(0x8825); g[1] = 'N'; g[2] = (R(10), R(46), R(3684, 100)); g[3] = 'E'; g[4] = (R(106), R(42), R(324, 100))
im.save('tool/sample_privacy.jpg', quality=92, exif=e)
