"""Contact sheet of the measured mandibles (JPG), captions from jaw-measured.json. python3 -I tools/eval/jaw_sheet.py TILES_DIR MEASURED.json OUT.jpg"""
import sys, json, os
from PIL import Image, ImageDraw
tiles, meas, out = sys.argv[1:4]
data = json.load(open(meas))["specimens"]
data = [d for d in data if os.path.exists(os.path.join(tiles, d["id"] + ".png"))]
cols = 3
ims = [Image.open(os.path.join(tiles, d["id"] + ".png")).convert("RGB") for d in data]
w, h = ims[0].size
rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cols * w, rows * (h + 54)), (18, 18, 18))
dr = ImageDraw.Draw(sheet)
for i, (im, d) in enumerate(zip(ims, data)):
    x, y = (i % cols) * w, (i // cols) * (h + 54)
    sheet.paste(im, (x, y + 54))
    n = d["numbers"]
    dr.text((x + 6, y + 4), "%s | %s | %s" % (d["id"], d["animal"], d["licence"]), fill=(255, 255, 255))
    dr.text((x + 6, y + 18), "depth mid %.2f  chin/mid %.2f  ramus h %.2f  ramus angle %s  coronoid %.2f  condyle %.2f" % (n["depth_mid_over_length"], n["depth_chin_over_mid"], n["ramus_height_over_length"], n["ramus_angle_deg"], n["coronoid_above_row_over_length"], n["condyle_above_row_over_length"]), fill=(200, 200, 200))
    dr.text((x + 6, y + 32), "grey=silhouette blue=tooth-row line yellow=base red=coronoid green=condyle magenta=ramus width/symphysis orange=posterior border", fill=(150, 150, 150))
sheet.save(out, quality=88)
