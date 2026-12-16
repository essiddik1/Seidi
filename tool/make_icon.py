# يرسم أيقونة برنامج "سيدي" (1024x1024) في assets/icon/
# التشغيل: python tool/make_icon.py
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

S = 1024
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out_dir = os.path.join(root, 'assets', 'icon')
os.makedirs(out_dir, exist_ok=True)
font_path = os.path.join(root, 'assets', 'fonts', 'Amiri-Bold.ttf')

GREEN_D = (16, 84, 58)
GREEN_L = (46, 158, 110)
GOLD = (242, 178, 51)


def background(size, radius):
    grad = Image.new('RGB', (size, size))
    d = ImageDraw.Draw(grad)
    for y in range(size):
        t = y / size
        c = tuple(int(GREEN_L[i] * (1 - t) + GREEN_D[i] * t) for i in range(3))
        d.line([(0, y), (size, y)], fill=c)
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    img.paste(grad, (0, 0), mask)
    return img


def sheet(img, full_bleed=False):
    d = ImageDraw.Draw(img)
    # ظل الورقة
    x0, y0, x1, y1 = 262, 170, 762, 860
    shadow = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x0 + 18, y0 + 26, x1 + 18, y1 + 26], radius=46, fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    img.alpha_composite(shadow)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([x0, y0, x1, y1], radius=46, fill=(255, 255, 255))
    # حرف السين
    f = ImageFont.truetype(font_path, 330)
    txt = 'س'
    bb = d.textbbox((0, 0), txt, font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    d.text(((x0 + x1) / 2 - w / 2 - bb[0], 205 - bb[1] + (190 - h) / 2), txt, font=f, fill=GREEN_D)
    # أسطر الكشف
    for i, yy in enumerate([520, 610, 700]):
        d.rounded_rectangle([x0 + 70, yy, x0 + 300, yy + 36], radius=18, fill=(205, 222, 214))
        d.rounded_rectangle([x0 + 330, yy, x1 - 70, yy + 36], radius=18, fill=GREEN_L if i != 1 else GOLD)
    # شارة النجاح
    cx, cy, r = 742, 812, 118
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GOLD, outline=(255, 255, 255), width=18)
    d.line([(cx - 52, cy + 2), (cx - 14, cy + 42), (cx + 56, cy - 40)], fill=(255, 255, 255), width=30, joint='curve')
    return img


icon = sheet(background(S, 210))
icon.save(os.path.join(out_dir, 'icon.png'))

# نسخة للأيقونة التكيفية في أندرويد (الخلفية منفصلة والرسم داخل المنطقة الآمنة)
fg = Image.new('RGBA', (S, S), (0, 0, 0, 0))
fg = sheet(fg)
fg = fg.resize((int(S * 0.72), int(S * 0.72)), Image.LANCZOS)
canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
canvas.alpha_composite(fg, ((S - fg.width) // 2, (S - fg.height) // 2))
canvas.save(os.path.join(out_dir, 'icon_foreground.png'))
print('ok')
