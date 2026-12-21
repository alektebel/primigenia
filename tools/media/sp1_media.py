#!/usr/bin/env python3
"""SP-1 review media: old | new turntables (body and head), walking clips, then the page `build/parts-review/especies-nuevas/index.html`.
Software GL only (turntable.gd). Reuses the helpers of turntable_parts.py.
  python3 tools/media/sp1_media.py turn [--frames 60] [--only rondo ...]
  python3 tools/media/sp1_media.py walk <frames_root>      # encodes <root>/<id>-<walk|gallop>-<old|new>/ into mp4
  python3 tools/media/sp1_media.py page
"""
import argparse, html, shutil, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import turntable_parts as tp

REPO = tp.REPO
PAGE = REPO / "build/parts-review/especies-nuevas"
MEDIA = PAGE / "media"
tp.OUT = MEDIA
tp.FRAMES_DIR = REPO / "build/parts-review/_sp1_frames"
BASE = REPO.parent / "species-1-base"
IDS = ["rondo", "zanco", "espinodo", "garfio"]
NAMES = {"rondo": "Rondo", "zanco": "Zanco", "espinodo": "Espinodo", "garfio": "Garfio"}


def do_turn(args):
    MEDIA.mkdir(parents=True, exist_ok=True)
    size = (640, 360)
    for sid in args.only or IDS:
        framing = tp.FRAMES_DIR / f"framing-{sid}.json"
        framing.parent.mkdir(parents=True, exist_ok=True)
        if framing.exists():
            framing.unlink()
        if args.force:
            shutil.rmtree(tp.FRAMES_DIR / f"turn-{sid}-body", ignore_errors=True)
            shutil.rmtree(tp.FRAMES_DIR / f"turn-{sid}-head", ignore_errors=True)
        for view in ("body", "head"):
            fdir = tp.FRAMES_DIR / f"turn-{sid}-{view}"
            # body: the new side decides the camera and the old side reuses it. head: each side frames its own head (the heads sit at other heights).
            fnew = framing
            fold = framing if view == "body" else tp.FRAMES_DIR / f"framing-{sid}-old.json"
            if fold != framing and fold.exists():
                fold.unlink()
            pnew = [{"kind": "species", "id": sid, "view": view, "framing": str(fnew)}]
            pold = [{"kind": "species", "id": sid, "view": view, "framing": str(fold)}]
            tp.render(REPO, [(f"sp1-{sid}-{view}-new", fdir / "new", pnew, size)], args.frames)   # decides the framing
            tp.render(BASE, [(f"sp1-{sid}-{view}-old", fdir / "old", pold, size)], args.frames)
            out = MEDIA / f"turn-{sid}-{view}.mp4"
            tp.encode([str(fdir / "old/p0"), str(fdir / "new/p0")], ["ANTES (main)", "AHORA (SP-1)"],
                      f"{NAMES[sid]}: " + ("cuerpo" if view == "body" else "cabeza"), out, tp.FPS, size[0], size[1])
            print("done", out, f"{tp.mb(out):.2f} MB", flush=True)


def do_walk(args):
    root = Path(args.root)
    MEDIA.mkdir(parents=True, exist_ok=True)
    for sid in IDS:
        for gait in ("walk", "gallop"):
            o, n = root / f"{sid}-{gait}-old", root / f"{sid}-{gait}-new"
            if not (o.exists() and n.exists()):
                continue
            out = MEDIA / f"{gait}-{sid}.mp4"
            tp.encode([str(o), str(n)], ["ANTES (main)", "AHORA (SP-1)"], f"{NAMES[sid]}: " + ("camina" if gait == "walk" else "corre"),
                      out, tp.FPS, 640, 360)
            print("done", out, flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("what", choices=["turn", "walk"])
    ap.add_argument("root", nargs="?")
    ap.add_argument("--frames", type=int, default=60)
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    {"turn": do_turn, "walk": do_walk}[args.what](args)


if __name__ == "__main__":
    main()
