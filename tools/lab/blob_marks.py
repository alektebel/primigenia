#!/usr/bin/env python3
"""The blob lab's marks: `python3 tools/lab/blob_marks.py stats [--dir DIR] [--marks FILE] [--picks DIR]`.
Prints a table style x kit with good / off / cannot-tell counts, the reasons given for 'off', and the saved picks.
Default DIR: Godot's user folder of the project (~/.local/share/godot/app_userdata/<name>/blob_lab)."""
import argparse, collections, glob, json, os, re, sys


def default_dir():
    name = "Primigenia"
    try:
        txt = open(os.path.join(os.path.dirname(__file__), "..", "..", "godot", "project.godot"), encoding="utf-8").read()
        m = re.search(r'^config/name="([^"]*)"', txt, re.M)
        if m:
            name = m.group(1)
    except OSError:
        pass
    base = os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))
    return os.path.join(base, "godot", "app_userdata", name, "blob_lab")


def read_marks(path):
    out = []
    if not os.path.exists(path):
        return out
    for ln in open(path, encoding="utf-8"):
        ln = ln.strip()
        if not ln:
            continue
        try:
            out.append(json.loads(ln))
        except json.JSONDecodeError:
            print("skipped a broken line: %s" % ln[:60], file=sys.stderr)
    return out


def stats(marks, picks):
    cell = collections.defaultdict(lambda: collections.Counter())
    why = collections.defaultdict(collections.Counter)
    for m in marks:
        v = m.get("verdict")
        if v not in ("good", "off", "unsure"):
            continue
        key = (m.get("style", "?"), m.get("kit", "?"))
        cell[key][v] += 1
        for w in m.get("why", []):
            why[key][w] += 1
    lines = []
    lines.append("%-10s %-12s %5s %5s %5s  %s" % ("style", "kit", "good", "off", "?", "why (off)"))
    for key in sorted(cell):
        c = cell[key]
        w = ", ".join("%s x%d" % kv for kv in why[key].most_common())
        lines.append("%-10s %-12s %5d %5d %5d  %s" % (key[0], key[1], c["good"], c["off"], c["unsure"], w))
    if not cell:
        lines.append("(no marks yet)")
    bonds = collections.defaultdict(collections.Counter)
    bwhy = collections.defaultdict(collections.Counter)
    times = collections.defaultdict(list)
    for m in marks:
        b = m.get("bond")
        v = m.get("verdict")
        if not b or v not in ("good", "off", "unsure"):
            continue
        bonds[b][v] += 1
        for w in m.get("why", []):
            bwhy[b][w] += 1
        o = m.get("bond_outcome") or {}
        if o.get("bonded"):
            bonds[b]["bonded"] += 1
            if isinstance(o.get("seconds"), (int, float)):
                times[b].append(float(o["seconds"]))
        elif o.get("turned_hostile"):
            bonds[b]["hostile"] += 1
        elif o.get("gave_up"):
            bonds[b]["gave_up"] += 1
    if bonds:
        lines.append("")
        lines.append("%-10s %5s %5s %5s  %6s %6s %6s  %s  %s" % ("bond", "good", "off", "?", "bonded", "gaveup", "hostile", "mean s to bond", "why (off)"))
        for b in sorted(bonds):
            c = bonds[b]
            mean = ("%.1f" % (sum(times[b]) / len(times[b]))) if times[b] else "-"
            w = ", ".join("%s x%d" % kv for kv in bwhy[b].most_common())
            lines.append("%-10s %5d %5d %5d  %6d %6d %7d  %14s  %s" % (b, c["good"], c["off"], c["unsure"], c["bonded"], c["gave_up"], c["hostile"], mean, w))
    lines.append("")
    lines.append("saved picks: %d" % len(picks))
    for p in picks:
        lines.append("  " + os.path.basename(p))
    notes = [m for m in marks if m.get("text")]
    if notes:
        lines.append("")
        lines.append("notes:")
        for m in notes:
            lines.append("  [%s/%s] %s" % (m.get("style", "?"), m.get("kit", "?"), m["text"]))
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["stats"])
    ap.add_argument("--dir", default=None)
    ap.add_argument("--marks", default=None)
    ap.add_argument("--picks", default=None)
    a = ap.parse_args()
    d = a.dir or default_dir()
    marks = read_marks(a.marks or os.path.join(d, "marks.jsonl"))
    picks = sorted(glob.glob(os.path.join(a.picks or os.path.join(d, "picks"), "*.json")))
    print(stats(marks, picks))


if __name__ == "__main__":
    main()
