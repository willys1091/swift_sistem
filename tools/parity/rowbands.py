import sys
from PIL import Image, ImageChops
a = Image.open(sys.argv[1]).convert('L'); b = Image.open(sys.argv[2]).convert('L')
d = ImageChops.difference(a, b).point(lambda v: 255 if v > 40 else 0)
w, h = d.size
px = d.load()
rows = []
for y in range(h):
    c = sum(1 for x in range(0, w, 2) if px[x, y])
    rows.append(c)
bands = []
start = None
for y, c in enumerate(rows + [0]):
    if c > 3 and start is None: start = y
    if c <= 3 and start is not None:
        bands.append((start, y)); start = None
for s, e in bands:
    if e - s >= 2:
        print(f"{s/3:.1f}-{e/3:.1f}pt max {max(rows[s:e])}")
