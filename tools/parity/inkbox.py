import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert('L')
x0,y0,x1,y1 = [int(float(v)*3) for v in sys.argv[2:6]]
th = int(sys.argv[6]) if len(sys.argv) > 6 else 140
ys=[];xs=[]
for y in range(y0,y1):
    for x in range(x0,x1):
        if im.getpixel((x,y)) < th: ys.append(y); xs.append(x)
print(f"ink y {min(ys)/3:.2f}-{(max(ys)+1)/3:.2f} x {min(xs)/3:.2f}-{(max(xs)+1)/3:.2f}" if ys else "none")
