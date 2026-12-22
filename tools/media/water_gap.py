# Bed-to-deep luminance gap of the real valley pond (water-look): python3 tools/media/water_gap.py a b c d (stills from valley_shots.gd).
import sys, math
from PIL import Image
def sub(a,b): return [a[i]-b[i] for i in range(3)]
def dot(a,b): return sum(a[i]*b[i] for i in range(3))
def cross(a,b): return [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]
def norm(a): l=math.sqrt(dot(a,a)); return [x/l for x in a]
def proj(cam, tgt, p, fov=55.0, w=1280, h=720):
    f = norm(sub(tgt, cam)); r = norm(cross(f, [0,1,0])); u = cross(r, f); d = sub(p, cam)
    x, y, z = dot(d,r), dot(d,u), dot(d,f); t = math.tan(math.radians(fov)/2)
    return (w/2 + x/(z*t)*(h/2), h/2 - y/(z*t)*(h/2))
def lum(img, c, r=10):
    img = img.convert('RGB'); s=0; n=0
    for y in range(int(c[1])-r, int(c[1])+r+1):
        for x in range(int(c[0])-r, int(c[0])+r+1):
            p = img.getpixel((x,y)); s += 0.2126*p[0]+0.7152*p[1]+0.0722*p[2]; n += 1
    return s/n
cam, tgt = (3.0, 61.0, 52.0), (0.0, 44.8, 40.0)
deep = proj(cam, tgt, (0.0, 44.81, 40.0))
shallow = proj(cam, tgt, (4.0, 44.81, 39.5))
for v in sys.argv[1:]:
    img = Image.open(f'build/water/valley/{v}_arriba_mediodia.jpg')
    ld, ls = lum(img, deep), lum(img, shallow, 6)
    print(v, 'deep px', [round(c) for c in deep], 'shallow px', [round(c) for c in shallow], 'L deep %.1f shallow %.1f gap %.0f %%' % (ld, ls, (ls - ld) / ls * 100))
