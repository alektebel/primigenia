#!/usr/bin/env python3
"""Offline unpack of already-credited ambientCG atlas. No invented 2K detail.
1K source tiles are retained at 1K; 0.4 repeats/m gives 409.6 actual px/m.
AH = colour/height; NR = DX normal/constant conservative roughness.
"""
from pathlib import Path
from PIL import Image, ImageOps
root = Path(__file__).resolve().parents[2]
src = root/'godot/game/textures/photo'
out = root/'godot/labs/forest_real/assets/biome'
out.mkdir(exist_ok=True)
a = Image.open(src/'rock_albedo.jpg').convert('RGB')
p = Image.open(src/'rock_pack.jpg').convert('RGB')
for name, index in [('strata', 1), ('talus', 5), ('sand', 7), ('gravel', 4)]:
    x, y = index % 4 * 1024, index // 4 * 1024
    box = (x,y,x+1024,y+1024)
    ah = a.crop(box); packed = p.crop(box)
    r,g,h = packed.split()
    ah.putalpha(h)
    # reconstruct +Z; negate GL Y for the lab's DX convention
    from math import sqrt
    b = Image.frombytes('L',r.size,bytes(int((sqrt(max(0,1-(x/127.5-1)**2-(y/127.5-1)**2))*.5+.5)*255) for x,y in zip(r.tobytes(),g.tobytes())))
    nr = Image.merge('RGBA',(r,ImageOps.invert(g),b,Image.new('L',r.size,224)))
    ah.save(out/f'{name}_ah.webp',quality=90,method=5)
    nr.save(out/f'{name}_nr.webp',quality=90,method=5)
