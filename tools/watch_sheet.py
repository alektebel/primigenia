#!/usr/bin/env python3
"""watch_sheet.py <frames dir> <out prefix> [columns] [rows]: contact sheets (JPG) of the stills watch_run.gd kept, each with its tick and second."""
import glob, os, sys
from PIL import Image, ImageDraw
src, out = sys.argv[1:3]
cols, rows = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (6, 7)
files = sorted(glob.glob(src + "/t*.jpg"))
w, h = 320, 180
for n in range(0, len(files), cols * rows):
    part = files[n:n + cols * rows]
    im = Image.new("RGB", (cols * w, ((len(part) - 1) // cols + 1) * h))
    d = ImageDraw.Draw(im)
    for i, f in enumerate(part):
        x, y = i % cols * w, i // cols * h
        im.paste(Image.open(f).resize((w, h), Image.LANCZOS), (x, y))
        t = int(os.path.basename(f)[1:-4])
        d.rectangle([x, y + h - 12, x + 62, y + h], fill=(0, 0, 0))
        d.text((x + 2, y + h - 12), "%d:%04.1f" % (t // 600, t % 600 / 10), fill=(255, 255, 255))
    im.save("%s-%d.jpg" % (out, n // (cols * rows) + 1), quality=82)
print(len(files), "stills")
