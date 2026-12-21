"""Contact sheet from the inventory renders: python3 -I tools/skulls/sheet.py <inv_dir> <out_prefix> [notes.json]
notes.json (optional): {"01_hoary_marmot": "mandible: yes; teeth: ..."}"""
import sys, json, os
from PIL import Image, ImageDraw, ImageFont
inv, out = sys.argv[1], sys.argv[2]
notes = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else {}
data = json.load(open(os.path.join(inv, "inventory.json")))
try:
    font = ImageFont.truetype("/usr/share/fonts/TTF/DejaVuSans.ttf", 15)
    big = ImageFont.truetype("/usr/share/fonts/TTF/DejaVuSans-Bold.ttf", 18)
except Exception:
    font = big = ImageFont.load_default()
W = 200; PER = 6
for page in range((len(data) + PER - 1) // PER):
    chunk = data[page * PER:(page + 1) * PER]
    sheet = Image.new("RGB", (2 * (4 * W + 10), 3 * (W + 56)), (24, 24, 26))
    d = ImageDraw.Draw(sheet)
    for k, e in enumerate(chunk):
        cx = (k % 2) * (4 * W + 10); cy = (k // 2) * (W + 56)
        d.text((cx + 6, cy + 4), e["name"], fill=(255, 235, 150), font=big)
        d.text((cx + 6, cy + 28), "%d tris   %s" % (e["tris"], notes.get(e["name"], "")), fill=(200, 200, 200), font=font)
        for v, view in enumerate(("side", "front", "below", "half")):
            im = Image.open(os.path.join(inv, "%s_%s.png" % (e["name"], view))).convert("RGB").resize((W, W))
            sheet.paste(im, (cx + v * W, cy + 52))
            d.text((cx + v * W + 4, cy + 54), view, fill=(160, 220, 255), font=font)
    sheet.convert("RGB").save("%s_%d.jpg" % (out, page + 1), quality=85)
print("pages", (len(data) + PER - 1) // PER)
