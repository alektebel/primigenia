#!/usr/bin/env python3 -I
"""Download CC0 PBR sets from Poly Haven (api.polyhaven.com, licence CC0) and pack them for Terrain3D:
   <name>_ah.webp = albedo RGB + height A, <name>_nr.webp = normal (DirectX, Y-) RGB + roughness A.
   usage: fetch_pbr.py <cache dir> <out dir> name[=alias] ...   (2K, lossy WebP q80 albedo / q62 normal keeps the repo small)"""
import io, json, os, sys, urllib.request
from PIL import Image

def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "cpore-lab-fetch/1.0"})
    return urllib.request.urlopen(req, timeout=120).read()

def fetch_map(cache, name, key, res="2k", fmt="jpg"):
    files = json.loads(get(f"https://api.polyhaven.com/files/{name}"))
    url = files[key][res][fmt]["url"]
    p = os.path.join(cache, os.path.basename(url))
    if not os.path.exists(p):
        open(p, "wb").write(get(url))
    return Image.open(p)

def main():
    cache, out = sys.argv[1], sys.argv[2]
    os.makedirs(cache, exist_ok=True); os.makedirs(out, exist_ok=True)
    for spec in sys.argv[3:]:
        name, _, alias = spec.partition("=")
        alias = alias or name
        diff = fetch_map(cache, name, "Diffuse").convert("RGB")
        disp = fetch_map(cache, name, "Displacement", fmt="png").convert("L").resize(diff.size)
        nor = fetch_map(cache, name, "nor_dx").convert("RGB")
        rough = fetch_map(cache, name, "Rough").convert("L").resize(nor.size)
        ah = diff.copy(); ah.putalpha(disp)
        nr = nor.copy(); nr.putalpha(rough)
        ah.save(os.path.join(out, alias + "_ah.webp"), quality=80, alpha_quality=80, method=5)
        nr.save(os.path.join(out, alias + "_nr.webp"), quality=62, alpha_quality=70, method=5)
        print("ok", name, "->", alias, diff.size)

main()
