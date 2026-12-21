#!/usr/bin/env python3
"""Export every creature of the review roster (tools/media/criaturas.py ROSTER) as GLB for Blender.

  python3 tools/blender-mcp/criaturas_export.py [outdir]     # default build/parts-review/blender/glb

One godot --headless run (godot/devtools/tools/criaturas_glb.gd): size heuristic, skull mouths ON, high detail, rest pose.
Writes NN-slug-como.glb (and NN-slug-craneo.glb for the nine two-version creatures) plus manifest.json for criaturas_blend.py.
Headless Godot only, `nice`, `timeout`, no GPU, no process killed by name.
"""
import json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "tools/media"))
import criaturas  # noqa: E402  (the roster lives there; importing it renders nothing)

GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
out = Path(sys.argv[1]) if len(sys.argv) > 1 else REPO / "build/parts-review/blender/glb"
out.mkdir(parents=True, exist_ok=True)
items, manifest = [], []
for e in criaturas.entries():
    vers = []
    for label, swap, _look in e["versions"]:
        key = "como" if swap == "" else "craneo"
        f = f"{e['n']:02d}-{e['slug']}-{key}"
        items.append({"id": e["gid"], "swap": swap, "file": f})
        vers.append({"label": label, "swap": swap, "file": f + ".glb"})
    manifest.append({"n": e["n"], "name": e["name"], "slug": e["slug"], "versions": vers})
job = out / "job.json"
job.write_text(json.dumps({"out": str(out), "items": items}))
(out / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1))
cmd = ["nice", "-n", "10", "timeout", "900", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
       "--script", "res://devtools/tools/criaturas_glb.gd", "--", str(job)]
p = subprocess.Popen(cmd)
rc = p.wait()
missing = [i["file"] for i in items if not (out / (i["file"] + ".glb")).exists()]
print(f"exported {len(items) - len(missing)}/{len(items)} GLB to {out}")
sys.exit(rc or (1 if missing else 0))
