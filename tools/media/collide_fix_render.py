#!/usr/bin/env python3
"""Stills of a whole creature at one sample of a checker motion, software GL (COLL-1 fixes: before | after).

  python3 tools/media/collide_fix_render.py <body spec> <motion> <sample> <out_dir> <name> [--size 800x520] [--dist 2.4] [--angles 1.57,0.7] [--focus x,y,z]
angles: "yaw[:body_alpha],..." (alpha < 1 sees through the body when the pair involves it).
Writes <out_dir>/<name>_<k>_<sample>.jpg for each angle. The ground is a see-through plane. Same body, motion and sample = comparable before and after.
"""
import argparse, json, os, shutil, subprocess
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "godot"

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("body"); ap.add_argument("motion"); ap.add_argument("sample", type=int); ap.add_argument("out"); ap.add_argument("name")
    ap.add_argument("--size", default="800x520"); ap.add_argument("--dist", type=float, default=0.0)
    ap.add_argument("--angles", default="1.57,0.7"); ap.add_argument("--focus", default="0,0.5,0"); ap.add_argument("--pitch", type=float, default=0.18); ap.add_argument("--a", default="ground"); ap.add_argument("--b", default="ground"); ap.add_argument("--all", action="store_true", help="show the whole creature, not only the pair")
    a = ap.parse_args()
    w, h = (int(x) for x in a.size.split("x"))
    out = Path(a.out).resolve(); out.mkdir(parents=True, exist_ok=True)
    job = {"body": a.body, "new_mouth": True, "motion": a.motion, "a": a.a, "b": a.b, "at": [float(x) for x in a.focus.split(",")], "out": str(out), "name": a.name,
           "frames": [a.sample], "size": [w, h], "angles": [[float(x.split(":")[0]), float(x.split(":")[1]) if ":" in x else 1.0] for x in a.angles.split(",")], "pitch": a.pitch, "show_all": a.all or (a.a == "ground")}
    if a.dist:
        job["dist"] = a.dist
    jp = REPO / f"build/eval-collide/render_{a.name}.json"
    jp.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = f"nice -n 10 timeout 900 xvfb-run -a {GODOT} --rendering-driver opengl3 --audio-driver Dummy --path {REPO/'godot'} --script res://devtools/collide/render_fault.gd -- {jp} 2>&1 | head -c 20000000 >/dev/null"
    subprocess.run(cmd, shell=True, env=env)

main()
