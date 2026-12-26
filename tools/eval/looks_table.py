#!/usr/bin/env python3
"""Before | after table of two eval_looks runs (build/eval-looks/<family>-<tag>.json): markdown on stdout, HTML in build/parts-review/dientes/rules-table.html.
  python3 tools/eval/looks_table.py teeth baseline now
"""
import json, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
fam, a, b = sys.argv[1:4]
spec = json.loads((REPO / "tools/eval/looks" / f"{fam}.json").read_text())
ra = json.loads((REPO / f"build/eval-looks/{fam}-{a}.json").read_text())
rb = json.loads((REPO / f"build/eval-looks/{fam}-{b}.json").read_text())
LOOKS = ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear"]


def cell(rows, rid):
    rs = [x for x in rows if x["rule"] == rid]
    if not rs:
        return "—"
    bad = sorted({x["look"] for x in rs if not x["ok"]})
    nbad = sum(1 for x in rs if not x["ok"])
    return "ok" if not bad else "FALLA %d/%d (%s)" % (nbad, len(rs), ", ".join(bad))


lines = ["| regla | qué mide | antes | ahora |", "|---|---|---|---|"]
html = ["<table><tr><th>regla</th><th>qué mide</th><th>antes</th><th>ahora</th></tr>"]
for r in spec["rules"]:
    ca, cb = cell(ra, r["id"]), cell(rb, r["id"])
    lines.append("| %s | %s | %s | %s |" % (r["id"], r["statement"], ca, cb))
    cls = lambda c: ' style="color:#e88"' if c.startswith("FALLA") else ' style="color:#8c8"'
    html.append("<tr><td>%s</td><td>%s</td><td%s>%s</td><td%s>%s</td></tr>" % (r["id"], r["statement"], cls(ca), ca, cls(cb), cb))
html.append("</table>")
print("\n".join(lines))
out = REPO / "build/parts-review/dientes/rules-table.html"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join(html))
