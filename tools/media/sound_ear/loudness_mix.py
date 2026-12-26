#!/usr/bin/env python3
"""What reaches the player: measures the movie of cues.gd, one row per cue, against the bed (birds, wind, rustle). Prints Markdown."""
import json, subprocess, sys, tempfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from loudness import level

avi, log = sys.argv[1:3]
rows = [json.loads(l) for l in open(log)]
got = {}
with tempfile.TemporaryDirectory(dir=Path(avi).parent) as d:
    for r in rows:
        cut = Path(d) / "cue.wav"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(r["f0"] / 30), "-t", str((r["f1"] - r["f0"]) / 30), "-i", avi, "-vn", str(cut)], check=True)
        got[r["name"]] = level(str(cut))
bed = got["the bed: birds, wind and rustle"]["integrated"]
print("| What sounds | Loudest 400 ms LUFS | True peak dBTP | Against the bed (%.1f LUFS) |\n|---|---|---|---|" % bed)
for n, v in got.items():
    d = v["loud"] - bed
    print("| %s | %s | %.1f | %s |" % (n, "%.1f" % v["loud"] if v["loud"] > -90 else "nothing", v["peak"], "%+.0f LU%s" % (d, " **" if abs(d) > 10 else "") if v["loud"] > -90 else "silent **"))
