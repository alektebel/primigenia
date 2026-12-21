#!/usr/bin/env python3
"""SP-1 silhouette lineup: old row from a worktree of main (its own look tables), new row from this branch, merged by taking the darker pixel.
  python3 tools/media/sp1_lineup.py <outdir> [ids]
"""
import os, subprocess, sys, shutil
from pathlib import Path
from PIL import Image, ImageChops

REPO = Path(__file__).resolve().parents[2]
BASE = REPO.parent / "species-1-base"
out = Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True)
ids = sys.argv[2] if len(sys.argv) > 2 else ""
tool = "creature/tools/silhouette_lineup.gd"
shutil.copy(REPO / "godot" / tool, BASE / "godot" / tool)
env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
tmp = out / "_tmp"
for name, proj, rows, gen in (("old", BASE, "old", str(BASE / "godot/game/data")), ("new", REPO, "new", str(REPO / "godot/game/data"))):
    subprocess.run(["nice", "-n", "10", "timeout", "600", "xvfb-run", "-a", "-s", "-screen 0 1280x720x24", "godot", "--rendering-driver", "opengl3",
                    "--audio-driver", "Dummy", "--path", str(proj / "godot"), "--script", "res://" + tool, "--", str(tmp / name), gen, "1920", ids, rows],
                   env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
for v in ("side", "front"):
    a = Image.open(tmp / "old" / f"lineup-{v}.jpg").convert("L")
    b = Image.open(tmp / "new" / f"lineup-{v}.jpg").convert("L")
    ImageChops.darker(a, b).convert("RGB").save(out / f"lineup-{v}.jpg", quality=92)
shutil.rmtree(tmp)
print("ok", out)
