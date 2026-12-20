#!/usr/bin/env python3
"""The blob lab's marks: `python3 tools/lab/blob_marks.py stats [--dir DIR] [--marks FILE] [--picks DIR]`; `python3 tools/lab/blob_marks.py fights [--dir DIR] [--fights FILE] [--marks FILE]`
prints one row per experience from the result cards (fights.jsonl), joined with the owner's marks made under it.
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
    # stage 2: your movement mode x the foe's mode x style (a mark without them was made before stage 2: mode ground, foe ground)
    mcell = collections.defaultdict(lambda: collections.Counter())
    for m in marks:
        v = m.get("verdict")
        if v not in ("good", "off", "unsure"):
            continue
        mcell[(m.get("mode", "ground"), m.get("foe_mode", "ground"), m.get("style", "?"))][v] += 1
    lines.append("")
    lines.append("%-8s %-8s %-10s %5s %5s %5s" % ("mode", "foe mode", "style", "good", "off", "?"))
    for key in sorted(mcell):
        c = mcell[key]
        lines.append("%-8s %-8s %-10s %5d %5d %5d" % (key[0], key[1], key[2], c["good"], c["off"], c["unsure"]))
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
    # merged: bond style x your mode x the foes' mode (bonded counts from bond_outcome)
    bm = collections.defaultdict(collections.Counter)
    for m in marks:
        b = m.get("bond")
        v = m.get("verdict")
        if not b or v not in ("good", "off", "unsure"):
            continue
        c = bm[(b, m.get("mode", "ground"), m.get("foe_mode", "ground"))]
        c[v] += 1
        if (m.get("bond_outcome") or {}).get("bonded"):
            c["bonded"] += 1
    if bm:
        lines.append("")
        lines.append("%-10s %-8s %-8s %5s %5s %5s %6s" % ("bond", "mode", "foe mode", "good", "off", "?", "bonded"))
        for key in sorted(bm):
            c = bm[key]
            lines.append("%-10s %-8s %-8s %5d %5d %5d %6d" % (key[0], key[1], key[2], c["good"], c["off"], c["unsure"], c["bonded"]))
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


def read_jsonl(path):
    return read_marks(path)


def _mean(xs):
    return sum(xs) / len(xs) if xs else 0.0


def fights(cards, marks):
    """One table per experience: the result cards (fights.jsonl) with means, the rule counters, and the owner's marks for the same experience.
    A mark joins the experience it was made under (`experience`); a mark with a `card` also counts that fight's numbers once if fights.jsonl lacks it."""
    by = collections.defaultdict(list)
    for c in cards:
        by[c.get("experience", "none")].append(c)
    mk = collections.defaultdict(collections.Counter)
    why = collections.defaultdict(collections.Counter)
    for m in marks:
        e = m.get("experience")
        v = m.get("verdict")
        if not e or v not in ("good", "off", "unsure"):
            continue
        mk[e][v] += 1
        for w in m.get("why", []):
            why[e][w] += 1
    names = sorted(set(by) | set(mk))
    lines = []
    lines.append("%-12s %6s %5s %6s %9s %9s %7s %7s %6s %6s %6s %6s  %5s %5s %5s" % ("experience", "fights", "won%", "secs", "hits g/t", "dmg g/t", "avoid.", "avoided", "idle s", "sprint", "dist", "dry s", "good", "off", "?"))
    for e in names:
        cs = by.get(e, [])
        n = len(cs)
        if n:
            won = 100.0 * sum(1 for c in cs if c.get("won")) / n
            row = "%-12s %6d %5.0f %6.1f %4.1f/%4.1f %4.0f/%4.0f %7.1f %7.1f %6.1f %6.1f %6.0f %6.1f  " % (
                e, n, won, _mean([float(c.get("seconds", 0)) for c in cs]),
                _mean([float(c.get("hits_given", 0)) for c in cs]), _mean([float(c.get("hits_taken", 0)) for c in cs]),
                _mean([float(c.get("dmg_given", 0)) for c in cs]), _mean([float(c.get("dmg_taken", 0)) for c in cs]),
                _mean([float(c.get("avoidable", 0)) for c in cs]), _mean([float(c.get("avoided", 0)) for c in cs]),
                _mean([float(c.get("idle_s", 0)) for c in cs]), _mean([float(c.get("sprint_s", 0)) for c in cs]),
                _mean([float(c.get("distance", 0)) for c in cs]), _mean([float(c.get("longest_dry_s", 0)) for c in cs]))
        else:
            row = "%-12s %6d %s  " % (e, 0, " " * 85)
        c2 = mk.get(e, collections.Counter())
        lines.append(row + "%5d %5d %5d" % (c2["good"], c2["off"], c2["unsure"]))
    lines.append("(hits g/t = hits given / taken, dmg g/t = damage given / taken, avoid. = avoidable foe attacks, avoided = of those avoided, dry s = longest time between two of your hits)")
    for e in names:
        cs = by.get(e, [])
        rules = collections.defaultdict(list)
        for c in cs:
            for k, v in (c.get("rules") or {}).items():
                if isinstance(v, (int, float)):
                    rules[k].append(float(v))
        if rules:
            lines.append("")
            lines.append("%s rule counters (mean per fight): %s" % (e, ", ".join("%s %.1f" % (k, _mean(v)) for k, v in sorted(rules.items()))))
        if why.get(e):
            lines.append("%s why (off): %s" % (e, ", ".join("%s x%d" % kv for kv in why[e].most_common())))
    if not names:
        lines.append("(no fights yet)")
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["stats", "fights"])
    ap.add_argument("--fights", default=None)
    ap.add_argument("--dir", default=None)
    ap.add_argument("--marks", default=None)
    ap.add_argument("--picks", default=None)
    a = ap.parse_args()
    d = a.dir or default_dir()
    marks = read_marks(a.marks or os.path.join(d, "marks.jsonl"))
    if a.cmd == "fights":
        print(fights(read_jsonl(a.fights or os.path.join(d, "fights.jsonl")), marks))
        return
    picks = sorted(glob.glob(os.path.join(a.picks or os.path.join(d, "picks"), "*.json")))
    print(stats(marks, picks))


if __name__ == "__main__":
    main()
