#!/usr/bin/env python3
"""CPU-only height diagnostics. These are NOT Godot captures or material/look evidence."""
from array import array
import gzip
import json
import math
from pathlib import Path
import sys
from PIL import Image, ImageDraw

root=Path(__file__).resolve().parents[2]
out=Path(sys.argv[1]) if len(sys.argv)>1 else root/'docs/evidence/biome-look/mesa-1'
rows=json.loads((out/'headless.json').read_text())['presets']
for name in ('canyon','mesa'):
    folder=root/'godot/labs/forest_real/data/crops'/name
    panels=[]
    for field,label in [('sim','Sim triangle surface'),('height','Refined (budget clamped)')]:
        heights=array('f',gzip.decompress((folder/(field+'.r32.gz')).read_bytes()))
        im=Image.new('RGB',(1025,1065));pixels=im.load()
        ceiling=160 if name=='canyon' else 510
        for z in range(1025):
            for x in range(1025):
                k=z*1025+x;h=heights[k]
                gx=(heights[k+1]-heights[k-1])*.5 if 0<x<1024 else 0
                gz=(heights[k+1025]-heights[k-1025])*.5 if 0<z<1024 else 0
                light=.48+.52*max(0,(-gx*.45-gz*.35+1)/(math.sqrt(gx*gx+gz*gz+1)*1.15))
                v=max(0,min(h/ceiling,1));color=(80+160*v,65+145*v,45+125*v)
                if h%20<.75: color=tuple(c*.68 for c in color)
                pixels[x,z+40]=tuple(int(c*light) for c in color)
        d=ImageDraw.Draw(im)
        d.text((12,8),f'{name}: {label} | CPU height only, NOT rendered look | north up; 20 m contours',fill='white')
        for row in rows:
            if row['crop']!=name: continue
            x,_,z=row['camera_local'];x+=512;z+=552
            d.ellipse((x-5,z-5,x+5,z+5),fill='#ff8060')
            d.text((x+8,z),str(row['preset']),fill='white')
        panels.append(im)
        if field=='height':im.save(out/(name+'-height.jpg'),quality=92)
    pair=Image.new('RGB',(2050,1065));pair.paste(panels[0],(0,0));pair.paste(panels[1],(1025,0))
    pair.save(out/(name+'-shape-cpu.jpg'),quality=92)
