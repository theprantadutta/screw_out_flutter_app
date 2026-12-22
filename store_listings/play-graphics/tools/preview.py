"""Before/after contact sheet: ../preview.png"""
import glob
from PIL import Image, ImageDraw, ImageFont
from art import HERE, ROOT
R = HERE.parent
f = ImageFont.truetype(str(ROOT / 'assets/fonts/SpaceGrotesk-Variable.ttf'), 34)
o = Image.new('RGB', (2200, 1590), 'white'); d = ImageDraw.Draw(o)
def icon(p, s, x, y):
    i = Image.open(p).convert('RGB').resize((s, s), Image.LANCZOS); m = Image.new('L', (s*4, s*4), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, s*4, s*4), s*.8, fill=255); o.paste(i, (x, y), m.resize((s, s)))
for k, (n, p) in enumerate([('Now', R/'options/previous-icon-512.png')] + [(str(j), R/f'options/icon-{j}-512.png') for j in (1, 2, 3)]):
    x = 20+k*270; d.text((x, 14), n, font=f, fill='black'); icon(p, 240, x, 64); icon(p, 72, x, 320); icon(p, 40, x+90, 336)
for k, (n, p) in enumerate([('Feature graphic now', ROOT/'assets/brand/feature-graphic-1024x500.png'), ('New', R/'options/feature-1024x500.png')]):
    x = 1110+k*545; d.text((x, 14), n, font=f, fill='black'); o.paste(Image.open(p).convert('RGB').resize((530, 259), Image.LANCZOS), (x, 64))
for r, (n, g) in enumerate([('Screenshots now', ROOT/'play-store-screenshots'), ('New screenshots', R/'screenshots')]):
    y = 430+r*580; d.text((20, y), n, font=f, fill='black')
    for k, p in enumerate(sorted(glob.glob(str(g/'*.png')))[:8]): o.paste(Image.open(p).convert('RGB').resize((264, 469), Image.LANCZOS), (20+k*272, y+50))
o.save(R/'preview.png')
