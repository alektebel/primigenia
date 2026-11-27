#!/usr/bin/env python3 -I
"""Measures forest_real stills: tiling score (tools/look/score.py tiling_score, ground strip) per preset, and the popping metric of a dolly
(fr_pop.gd frames: max per-frame change of the mean luminance of the frame centre, 0..1).
usage: measure.py tiling <dir with presetN.jpg> [ids...]      measure.py pop <dir with dolly frames f000.jpg ...>"""
import glob, importlib.util, os, sys
from PIL import Image, ImageStat

HERE = os.path.dirname(os.path.abspath(__file__))

def load_score():
    # score.py calls main() at import (no __main__ guard): load its source without that last call
    src = open(os.path.join(HERE, "..", "look", "score.py")).read().rstrip()
    if src.endswith("\nmain()"):
        src = src[:-len("main()")]
    ns = {"__name__": "look_score", "__file__": os.path.join(HERE, "..", "look", "score.py")}
    exec(compile(src, "score.py", "exec"), ns)
    class M: pass
    m = M(); m.tiling_score = ns["tiling_score"]
    return m

def main():
    mode, d = sys.argv[1], sys.argv[2]
    if mode == "tiling":
        sc = load_score()
        ids = sys.argv[3:] or ["1", "5", "7"]
        for i in ids:
            p = os.path.join(d, f"preset{i}.jpg")
            if os.path.exists(p):
                lum = Image.open(p).convert("L")
                print(f"preset {i}: tiling {sc.tiling_score(lum):.3f}")
    elif mode == "pop":
        files = sorted(glob.glob(os.path.join(d, "f*.jpg")))
        means = []
        for f in files:
            im = Image.open(f).convert("L")
            w, h = im.size
            means.append(ImageStat.Stat(im.crop((w // 4, h // 4, 3 * w // 4, 3 * h // 4))).mean[0] / 255.0)
        deltas = [abs(b - a) for a, b in zip(means, means[1:])]
        print(f"{len(files)} frames, max per-frame luminance change {max(deltas):.4f} at frame {deltas.index(max(deltas))}, mean {sum(deltas)/len(deltas):.4f}")

main()
