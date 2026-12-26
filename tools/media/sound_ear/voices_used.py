#!/usr/bin/env python3
"""How the 16 voices of the audio manager are shared out, from a recording's log: each sound asked for takes the first free voice; when none is free it takes voice 0 and cuts whatever
was there (audio_manager.gd _voice). Prints, for each stretch, how many sounds a second were asked for and how much of the sounds that matter was left before they were cut."""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from loudness import level

rows = [json.loads(l) for l in open(sys.argv[1])]
marks = [(r["f"], r["name"].split()[0]) for r in rows if r["k"] == "mark"]
lit = {r["f"] for r in rows if r["k"] == "frame"}            # only the stretches at the real pace: elsewhere the recorder runs the game 8 times faster
length = {}


def dur(n):
    if n not in length:
        length[n] = level(n)["len"]
    return length[n]


busy, got = [0.0] * 16, {}
plays = [r for r in rows if r["k"] == "play" and r["ok"] and r["name"] not in ("ui_click", "creator_click")]
on_zero = None
for p in plays:
    t = p["f"] / 30
    if p["f"] not in lit:
        busy = [0.0] * 16
        on_zero = None
        continue
    d = dur(p["name"]) / p["r"]
    free = next((i for i in range(16) if busy[i] <= t), None)
    entry = {"p": p, "want": d, "got": d, "full": free is None}
    v = 0 if free is None else free
    if v == 0:
        if on_zero is not None and on_zero["t"] + on_zero["got"] > t:
            on_zero["got"] = t - on_zero["t"]
        on_zero = entry
    entry["t"] = t
    busy[v] = t + d
    where = (["before control"] + [n for f, n in marks if f <= p["f"]])[-1]
    got.setdefault(where, []).append(entry)
print("| Stretch | Seconds | Sounds asked for a second | of them steps | asked when all 16 voices were busy | others than steps cut to under half |\n|---|---|---|---|---|---|")
for where, es in got.items():
    s = max(1 / 30, (es[-1]["p"]["f"] - es[0]["p"]["f"]) / 30)
    other = [e for e in es if not e["p"]["name"].startswith("step")]
    cut = [e for e in other if e["got"] < e["want"] / 2]
    print("| %s | %.1f | %.0f | %.0f%% | %.0f%% | %d of %d |" % (where, s, len(es) / s, 100 * (1 - len(other) / len(es)), 100 * sum(e["full"] for e in es) / len(es), len(cut), len(other)))
