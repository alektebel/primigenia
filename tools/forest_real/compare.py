#!/usr/bin/env python3 -I
"""Side-by-side of lab stills against reference frames (refs stay in ~/Desarrollo/cpore-refs, never in the repo).
usage: compare.py <out dir> ours.jpg:ref.jpg [ours.jpg:ref.jpg ...]"""
import sys, os
from PIL import Image, ImageDraw
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
for pair in sys.argv[2:]:
    a, b = pair.split(":")
    ia, ib = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
    h = 450
    ia = ia.resize((int(ia.width * h / ia.height), h))
    ib = ib.resize((int(ib.width * h / ib.height), h))
    s = Image.new("RGB", (ia.width + ib.width + 6, h + 22), (20, 20, 20))
    s.paste(ia, (0, 22)); s.paste(ib, (ia.width + 6, 22))
    d = ImageDraw.Draw(s)
    d.text((6, 5), "ours: " + os.path.basename(a), fill=(255, 255, 0))
    d.text((ia.width + 12, 5), "reference: " + os.path.basename(b), fill=(255, 255, 0))
    name = os.path.splitext(os.path.basename(a))[0] + "_vs_" + os.path.splitext(os.path.basename(b))[0] + ".jpg"
    s.save(os.path.join(out, name), quality=88)
    print(name)
