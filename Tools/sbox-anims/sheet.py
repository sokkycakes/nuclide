import sys
from PIL import Image, ImageDraw, ImageFont
# usage: sheet.py out.png "title" rowlabel:img1,img2,... rowlabel:...
out, title, rows = sys.argv[1], sys.argv[2], [r.split(':', 1) for r in sys.argv[3:]]
ims = [[Image.open(p).convert('RGB') for p in r[1].split(',')] for r in rows]
w, h = ims[0][0].size
cols = max(len(r) for r in ims)
lab = 170; top = 50
S = Image.new('RGB', (lab + cols * w, top + len(ims) * h), (24, 24, 28))
d = ImageDraw.Draw(S)
try:
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 22)
    fs = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 18)
except Exception:
    f = fs = ImageFont.load_default()
d.text((12, 12), title, fill=(235, 235, 235), font=f)
for i, (r, row) in enumerate(zip(rows, ims)):
    for j, im in enumerate(row):
        S.paste(im, (lab + j * w, top + i * h))
    y = top + i * h + h // 2 - 30
    for k, line in enumerate(r[0].split('|')):
        d.text((12, y + k * 24), line, fill=(235, 235, 235), font=fs)
S.save(out)
