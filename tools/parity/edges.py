import sys
from PIL import Image
def edges(path, x):
    im = Image.open(path).convert('L')
    w, h = im.size
    out = []
    prev = im.getpixel((x, 0))
    for y in range(1, h):
        p = im.getpixel((x, y))
        if abs(p - prev) >= 6:
            if not out or y - out[-1] > 2:
                out.append(y)
        prev = p
    return out
x = int(float(sys.argv[3]) * 3)
a = edges(sys.argv[1], x); b = edges(sys.argv[2], x)
print("swift  ", ' '.join(f"{v/3:.1f}" for v in a))
print("flutter", ' '.join(f"{v/3:.1f}" for v in b))
