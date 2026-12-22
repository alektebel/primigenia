#!/usr/bin/env python3
"""Owner page for the review follow-ups of 2026-12-22 (Acechalunas's lure, Espinodo's tail, Nudillos). Software GL only, one render at a time.

  python3 tools/media/review_followups.py stills [ace|esp|nud]   # renders into build/review-followups/img
  python3 tools/media/review_followups.py walk [ace|esp|nud]     # walk clips (frames deleted after encoding)
  python3 tools/media/review_followups.py page                   # JPGs to docs/evidence/review-followups, page to build/parts-review/repaso

"Before" = the genome files of BASE with the new looks switched off (godot/devtools/tools/review_shots.gd)."""
import json, shutil, subprocess, sys
from pathlib import Path

R = Path(__file__).resolve().parents[2]
BASE = "claude/v0.1-restore"
W = R / "build/review-followups"
EV = R / "docs/evidence/review-followups"
PAGE = R / "build/parts-review/repaso"
TAILS = {"07": (-1.44, .125, .098), "10": (-1.99, .135, .105), "13": (-2.54, .145, .11)}   # tip z, rump r, mid r
SCHEMES = {"plata": ("#453a31", "#2b241f", "#7d6a57"), "rojizo": ("#6b4429", "#2e1d12", "#a47c56"), "ceniza": ("#383736", "#1b1a19", "#6e6a64")}
ACE = {"target": [0, .95, .3], "dist": 5.0, "gdist": 7, "wdist": 5.6}
ACEH = {"target": [0, 1.22, 1.1], "dist": 2.4}
ESP = {"target": [0, .6, -.6], "dist": 6.6, "gdist": 8, "wdist": 7}
NUD = {"target": [0, .52, .1], "dist": 3.0, "gdist": 6, "wdist": 3.2}
NUDH = {"target": [0, .1, .4], "dist": .95}
V = ["side", "q3", "front", "game"]


def old(rel):
    return json.loads(subprocess.check_output(["git", "-C", str(R), "show", f"{BASE}:godot/game/data/{rel}.json"]))


def keep(name, data):
    p = W / "var" / f"{name}.json"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(data, ensure_ascii=False))
    return str(p)


def base(rel):
    return keep("base_" + rel.replace("/", "_"), old(rel))


def cur(rel):
    return str(R / f"godot/game/data/{rel}.json")


def tail(name, key):
    """The three tail lengths, built from the BASE file: two spine nodes behind node 0, part t moved so each part stays where it was."""
    g = old(name)
    end, rr, rm = TAILS[key]
    at = lambda idx: round((6 + 59 * idx / 8) / 71, 3)

    def remap(t):
        u = (t * 71 - 6) / 59
        return t if u <= 0 or t >= .9155 else round((6 + 59 * (2 + u * 6) / 8) / 71, 3)

    n0 = g["nodes"][0]
    g["nodes"] = [{"y": round(n0["y"] - .06, 3), "z": end, "r": .072},
                  {"y": round(n0["y"] - .045, 3), "z": round((end + n0["z"]) / 2, 3), "r": rm},
                  dict(n0, r=rr)] + g["nodes"][1:]
    for p in g["parts"]:
        if p["type"] != "tail_hammer":
            p["t"] = remap(p["t"])
    g["parts"] += [{"type": "pua", "t": at(1.45), "ang": 0, "size": .4, "len": .22},
                   {"type": "pua", "t": at(1.95), "ang": .75, "size": .45, "len": .28},
                   {"type": "pua", "t": at(2.45), "ang": 0, "size": .45, "len": .26}]
    return keep(f"{name}_{key}", g)


def godot(panels, out, size=(960, 640), tag="job", timeout=900):
    j = W / f"{tag}.json"
    W.mkdir(parents=True, exist_ok=True)
    j.write_text(json.dumps({"out": str(out), "size": list(size), "panels": panels}))
    log = W / f"{tag}.log"
    cmd = (f"LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout {timeout} xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy "
           f"--path '{R}/godot' --script res://devtools/tools/review_shots.gd -- '{j}' 2>&1 | head -c 2000000 > '{log}'")
    subprocess.run(["bash", "-c", cmd], check=False)
    bad = [l for l in log.read_text(errors="replace").splitlines() if "SCRIPT ERROR" in l or "SHADER ERROR" in l or "Parse Error" in l]
    if bad:
        sys.exit("\n".join(bad))


def panel(name, genome, cam, views, **kw):
    return dict(name=name, genome=genome, cam=cam, views=views, **kw)


def stills(which):
    P = []
    if which == "ace":
        P.append(panel("ace_before", base("acechalunas"), ACE, V, lure_off=True))
        P.append(panel("ace_headbefore", base("acechalunas"), ACEH, ["side", "q3", "front"], lure_off=True))
        for b in (50, 65, 80):
            P.append(panel(f"ace_{b}", cur("acechalunas"), ACE, V, lure_bulb=b / 100))
            P.append(panel(f"ace_head{b}", cur("acechalunas"), ACEH, ["side", "q3", "front"], lure_bulb=b / 100))
        P.append(panel("ace_night", cur("acechalunas"), ACE, ["q3", "game"], night=True))
        P.append(panel("ace_nightbefore", base("acechalunas"), ACE, ["q3", "game"], night=True, lure_off=True))
    if which == "esp":
        P.append(panel("esp_before", base("espinodo"), ESP, V + ["rear"]))
        for k in TAILS:
            P.append(panel(f"esp_{k}", tail("espinodo", k), ESP, V + ["rear"]))
        P.append(panel("espj_before", base("espinodo_jabali"), ESP, ["side", "q3"]))
        P.append(panel("espj_after", cur("espinodo_jabali"), ESP, ["side", "q3"]))
        P.append(panel("esp_roarbefore", base("espinodo"), ESP, ["side", "q3"], pose="roar", pose_at=.7))
        P.append(panel("esp_roar", cur("espinodo"), ESP, ["side", "q3"], pose="roar", pose_at=.7))
    if which == "nud":
        P.append(panel("nud_before", base("starters/d_knuckle"), NUD, V, hand_off=True))
        P.append(panel("nud_handbefore", base("starters/d_knuckle"), NUDH, ["side", "q3", "low"], hand_off=True))
        P.append(panel("nud_handafter", cur("starters/d_knuckle"), NUDH, ["side", "q3", "low"]))
        g = json.loads(Path(cur("starters/d_knuckle")).read_text())
        for sc, cols in SCHEMES.items():
            g["skin"].update(zip(("cA", "cB", "cC"), cols))
            P.append(panel(f"nud_{sc}", keep(f"nud_{sc}", g), NUD, V))
    godot(P, W / "img", tag=which)


def walks(only=()):
    def w(name, genome, cam, view, **kw):
        return panel(name, genome, cam, [], walk=90, walk_view=view, **kw)
    P = [w("ace_before", base("acechalunas"), ACE, "side", lure_off=True), w("ace_after", cur("acechalunas"), ACE, "side"),
         w("esp_before", base("espinodo"), ESP, "q3"), w("esp_after", cur("espinodo"), ESP, "q3"),
         w("nud_before", base("starters/d_knuckle"), NUD, "side", hand_off=True), w("nud_after", cur("starters/d_knuckle"), NUD, "side")]
    out = W / "walk"
    for p in P:
        if only and p["name"][:3] not in only:
            continue
        godot([p], out, (640, 360), "w_" + p["name"])
        d = out / (p["name"] + "_walk")
        n = len(list(d.glob("*.jpg")))
        subprocess.run(["nice", "-n", "10", "ffmpeg", "-y", "-loglevel", "error", "-framerate", "30", "-i", str(d / "%04d.jpg"), "-c:v", "libx264",
                        "-pix_fmt", "yuv420p", "-crf", "26", str(out / (p["name"] + ".mp4"))], check=True)
        shutil.copy(d / "0030.jpg", out / (p["name"] + "_poster.jpg"))
        shutil.rmtree(d)
        print(p["name"], n, "frames", flush=True)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "stills":
        for k in (sys.argv[2:] or ["ace", "esp", "nud"]):
            stills(k)
    elif cmd == "walk":
        walks(sys.argv[2:])
    elif cmd == "page":
        sys.path.insert(0, str(Path(__file__).parent))
        import review_followups_page
        review_followups_page.build(W, EV, PAGE)
