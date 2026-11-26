#!/usr/bin/env python3 -I
"""Download CC0 Poly Haven models (glTF 1k) into a cache dir: fetch_models.py <cache dir> name ...
   Then godot/labs/forest_real/tools/bake_models.gd decimates them into small .res meshes for the repo."""
import json, os, sys, urllib.request

def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "cpore-lab-fetch/1.0"})
    return urllib.request.urlopen(req, timeout=300).read()

cache = sys.argv[1]
for name in sys.argv[2:]:
    d = json.loads(get(f"https://api.polyhaven.com/files/{name}"))["gltf"]
    res = "1k" if "1k" in d else sorted(d)[0]
    g = d[res]["gltf"]
    out = os.path.join(cache, name); os.makedirs(out, exist_ok=True)
    open(os.path.join(out, os.path.basename(g["url"])), "wb").write(get(g["url"]))
    for rel, inc in g.get("include", {}).items():
        p = os.path.join(out, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
        if not os.path.exists(p):
            open(p, "wb").write(get(inc["url"]))
    print("ok", name, res)
