#!/usr/bin/env python3
"""The combat grid (CR-0; docs/briefs/cr0-gallery.md, docs/plans/combat-roles.md 5.3): every grid attack against every creature of the weakness table.

  python3 tools/combatgrid/grid.py                    all 38 columns, 20 seeds x 2 bots: writes docs/evidence/combat-grid/grid.json, grid.jpg, grid.md
  python3 tools/combatgrid/grid.py --columns a,b      only those creatures (the test uses 3)
  options: --seeds N  --jobs N  --out DIR  --bin PATH

One column = one creature, run by `build/fight_matrix --grid-column ID` (apps/fight_matrix.c) in its own process. The columns are merged in file order, so the
JSON is identical across runs. `CG_NO_TIME=1` leaves the run time out of grid.md. Python standard library plus PIL (matplotlib is not installed).

A cell: an attacker body with only that attack (plus dodge and guard) against the creature with its own card (its species AI), two bots (decent, skilled)
x N seeds. It records time to kill, the damage multiplier seen (the per-hit damage over the same attack against the neutral reference, a plain Garfio),
the rate of hp lost over that of the reference, win %, and the statuses landed.

Flags (plan 5.3):
  contradiction  a weak cell whose damage multiplier seen is not at least 1.4x the reference's; a resist or immune cell whose multiplier is above 1.10x;
                 an immune cell that landed a status of the attack (a cell with no hit at all has nothing to judge: it flags `no_hits`)
  unmodelled     the table gives a modifier and the multiplier seen is within 20 % of 1.0: the sim has no type row for it yet (CR-4)
  dead           no contact in 20 s (under half of the runs)
  one_hit        the median kill takes under 3 s
Today's C has no damage-type rows (CR-4 adds them), so every typed cell of the table is expected to flag as a contradiction: the number is the size of CR-4's
job, and CR-4's acceptance is zero on the built rows. A STAND-IN cell (a planned creature or a planned attack on today's move) is marked `si_` in its id and
hatched in the image.
"""
import argparse
import json
import math
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DATA = os.path.join(ROOT, "data", "combat-grid")
EVID = os.path.join(ROOT, "docs", "evidence", "combat-grid")
FORMAT = "primigenia.combat-grid/1"
SEEDS = 20
MODS = {"W": 1.5, "VW": 2.0, "R": 0.5, "I": 0.0}
WEAK_MIN = 1.4        # a weak cell must be at least this much faster than neutral (plan 5.3)
RESIST_MAX = 1.10     # a resist or immune cell may not be faster than neutral (a tenth of margin for the runs' noise)
UNMODELLED = 0.20     # the table gives a modifier and the multiplier seen is within this of 1.0: the sim does not model it yet
ONE_HIT_S = 3.0
STATUS_OF = {"bleed": "bleed", "slow": "slow", "stun": "stun", "knockdown": "stun", "fear": "fear", "burn": "burn"}


def load(name):
    with open(os.path.join(DATA, name)) as f:
        return json.load(f)


def expected_mult(attack, creature):
    """(multiplier, label) the weakness table gives this attack against this creature; (1.0, "") when it has no row for the type."""
    mods = creature.get("mods", {})
    for t in attack.get("types", []):
        if t in mods:
            return MODS[mods[t]], "%s %s" % (mods[t], t)
    if "resist_all" in creature:
        return float(creature["resist_all"]), "resist all x%.1f" % creature["resist_all"]
    return 1.0, ""


def attack_statuses(attack):
    """The status counters of the C run an attack is expected to land (empty for none)."""
    out = []
    for w in attack.get("status", "").replace(",", " ").replace(";", " ").split():
        k = STATUS_OF.get(w)
        if k and k not in out:
            out.append(k)
    return out


def judge(cell, ref, attack, creature):
    """Fills the derived fields of one cell from its raw numbers and the neutral reference's cell for the same attack."""
    mult, label = expected_mult(attack, creature)
    rate = cell["loss_per_s"]
    rrate = ref["loss_per_s"] if ref else 0.0
    cell["rate_ratio"] = round(rate / rrate, 3) if rrate > 0 else None
    cell["dmg_mult"] = round(cell["dmg_per_hit"] / ref["dmg_per_hit"], 3) if ref and ref["dmg_per_hit"] > 0 and cell["hits"] > 0 else None
    cell["ttk_rel"] = round(rrate / rate, 3) if rate > 0 and rrate > 0 else None
    cell["expected_mult"] = mult
    cell["expected_why"] = label
    flags = []
    detail = []
    ratio = cell["dmg_mult"]          # the damage multiplier seen (per hit): it does not depend on how the fight went
    if mult > 1.0:
        if ratio is not None and ratio < WEAK_MIN:
            flags.append("contradiction")
            detail.append("table: %s (x%.1f); the sim gives x%s" % (label, mult, "%.2f" % ratio if ratio is not None else "-"))
    elif mult < 1.0:
        if ratio is not None and ratio > RESIST_MAX:
            flags.append("contradiction")
            detail.append("table: %s (x%.1f); the sim gives x%.2f, faster than neutral" % (label, mult, ratio))
        if mult == 0.0:
            landed = [k for k in attack_statuses(attack) if cell["statuses"].get(k, 0) > 0]
            if landed:
                if "contradiction" not in flags:
                    flags.append("contradiction")
                detail.append("table: immune (%s); the sim landed %s" % (label, ", ".join(landed)))
    if mult != 1.0 and ratio is not None and abs(ratio - 1.0) <= UNMODELLED:
        flags.append("unmodelled")
        detail.append("table: %s (x%.1f); the sim gives x%.2f: no type row in C yet" % (label, mult, ratio))
    if cell["hits"] == 0 and cell["contact_pct"] >= 50.0:
        flags.append("no_hits")
        detail.append("in contact, but not one hit landed")
    if cell["contact_pct"] < 50.0:
        flags.append("dead")
        detail.append("contact in 20 s in %.0f%% of the runs" % cell["contact_pct"])
    if cell["ttk_kill_s"] is not None and cell["ttk_kill_s"] < ONE_HIT_S:
        flags.append("one_hit")
        detail.append("median kill %.1f s" % cell["ttk_kill_s"])
    cell["flags"] = flags
    cell["flag_detail"] = "; ".join(detail)
    return cell


def ttk_of(cell):
    return cell["ttk_kill_s"] if cell["ttk_kill_s"] is not None else cell["ttk_est_s"]


def run_column(binary, cid, seeds, tmp):
    out = os.path.join(tmp, "col_%s.json" % cid)
    cmd = ["nice", "-n", "10", binary, "--grid-column", cid, "--grid-seeds", str(seeds), "--grid-out", out]
    r = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        raise SystemExit("column %s failed: %s" % (cid, r.stderr.decode()))
    with open(out) as f:
        return json.load(f)


def build(columns, seeds, jobs, binary, tmp):
    attacks_all = load("attacks.json")["attacks"]
    creatures_all = load("creatures.json")
    grid_attacks = [a for a in attacks_all if a["grid"]]
    creatures = [c for c in creatures_all["creatures"] if not columns or c["id"] in columns]
    ids = [c["id"] for c in creatures] + ["_neutral"]
    with ThreadPoolExecutor(max_workers=jobs) as ex:
        futs = {cid: ex.submit(run_column, binary, cid, seeds, tmp) for cid in ids}
        cols = {cid: f.result() for cid, f in futs.items()}   # merged in file order, not in finishing order
    ref = {c["attack"]: c for c in cols["_neutral"]["cells"]}
    cells = []
    for a in grid_attacks:
        for c in creatures:
            raw = [x for x in cols[c["id"]]["cells"] if x["attack"] == a["id"]][0]
            cell = {"id": "", "attack": a["id"], "creature": c["id"], "si_attack": not a["built"], "si_creature": not c["real"]}
            cell["standin"] = cell["si_attack"] or cell["si_creature"]
            cell["id"] = ("si_" if cell["standin"] else "") + "gc_%s__%s" % (a["id"], c["id"])
            cell.update(raw)
            judge(cell, ref.get(a["id"]), a, c)
            cells.append(cell)
    # the heat map's colour: the time to kill over the median of the column's neutral cells (those the table gives no modifier), so a column reads as
    # "which attack works on this creature". Against the reference (ttk_rel) the numbers carry the engagement of the reference's own body.
    for c in creatures:
        mine = [x for x in cells if x["creature"] == c["id"]]
        vals = sorted(ttk_of(x) for x in mine if x["expected_mult"] == 1.0 and ttk_of(x) is not None)
        if not vals:
            vals = sorted(ttk_of(x) for x in mine if ttk_of(x) is not None)
        med = vals[len(vals) // 2] if vals else None
        for x in mine:
            t = ttk_of(x)
            x["ttk_col_rel"] = round(t / med, 3) if t is not None and med else None
    return {"format": FORMAT, "seeds_per_bot": seeds, "bots": ["decent", "skilled"], "reference": "_neutral",
            "weak_min_rate": WEAK_MIN, "resist_max_rate": RESIST_MAX,
            "attacks": [{k: a[k] for k in ("id", "label", "built", "type", "pierce", "status", "grid_move")} for a in grid_attacks],
            "creatures": [{"id": c["id"], "name": c["name"], "group": c["group"], "real": bool(c["real"]), "mods": c["mods"], "cond": c["cond"],
                           "hp": cols[c["id"]]["hp"], "radius_cm": cols[c["id"]]["radius_cm"]} for c in creatures],
            "reference_cells": cols["_neutral"]["cells"], "cells": cells}


def summary(g):
    cells = g["cells"]
    real = [c for c in cells if not c["standin"]]
    out = {"cells": len(cells), "real": len(real), "standin": len(cells) - len(real),
           "standin_attack_only": sum(1 for c in cells if c["si_attack"] and not c["si_creature"]),
           "standin_creature_only": sum(1 for c in cells if c["si_creature"] and not c["si_attack"]),
           "standin_both": sum(1 for c in cells if c["si_creature"] and c["si_attack"])}
    for fl in ("contradiction", "unmodelled", "dead", "one_hit", "no_hits"):
        out[fl] = sum(1 for c in cells if fl in c["flags"])
        out[fl + "_real"] = sum(1 for c in real if fl in c["flags"])
    out["no_kill"] = sum(1 for c in cells if c["kills"] == 0)
    out["fights"] = sum(c["runs"] for c in cells) + sum(c["runs"] for c in g["reference_cells"])
    return out


# ---- the heat map -------------------------------------------------------------------------------------------------------
def colour(ttk_rel):
    """Diverging by log2 of the time to kill against neutral: blue is faster than neutral, orange to red slower, grey no data."""
    if ttk_rel is None:
        return (70, 70, 74)
    v = max(-2.0, min(2.0, math.log2(ttk_rel)))
    if v <= 0:
        t = -v / 2.0
        return (int(235 - 170 * t), int(235 - 110 * t), int(235 - 20 * t))
    t = v / 2.0
    return (int(235 + 10 * t), int(235 - 150 * t), int(235 - 205 * t))


def draw(g, path):
    from PIL import Image, ImageDraw, ImageFont
    attacks, creatures, cells = g["attacks"], g["creatures"], g["cells"]
    cw, ch, left, top = 36, 22, 190, 170
    w = left + cw * len(creatures) + 20
    h = top + ch * len(attacks) + 90
    img = Image.new("RGB", (w, h), (250, 250, 247))
    d = ImageDraw.Draw(img)
    try:
        f = ImageFont.truetype("DejaVuSans.ttf", 10)
        fb = ImageFont.truetype("DejaVuSans-Bold.ttf", 12)
    except OSError:
        f = ImageFont.load_default()
        fb = f
    d.text((8, 8), "Combat grid (CR-0): %d attacks x %d creatures" % (len(attacks), len(creatures)), fill=(20, 20, 20), font=fb)
    d.text((8, 26), "colour: time to kill over the column's median for its neutral cells (blue faster, red slower, dark grey no damage). number: median kill s, or the estimate with ~.", fill=(60, 60, 60), font=f)
    d.text((8, 40), "hatched: a STAND-IN (planned creature or planned attack on today's move).  ring: flagged (red contradiction, black dead or one-hit).", fill=(60, 60, 60), font=f)
    by = {(c["attack"], c["creature"]): c for c in cells}
    for j, cr in enumerate(creatures):
        label = cr["name"] + ("" if cr["real"] else " *")
        tmp = Image.new("RGBA", (150, 14), (0, 0, 0, 0))
        ImageDraw.Draw(tmp).text((0, 0), label[:24], fill=(20, 20, 20) if cr["real"] else (110, 60, 20), font=f)
        tmp = tmp.rotate(60, expand=True)
        img.paste(tmp, (left + j * cw + 6, top - 4 - tmp.size[1]), tmp)
    for i, a in enumerate(attacks):
        y = top + i * ch
        d.text((8, y + 5), a["label"][:30] + ("" if a["built"] else " *"), fill=(20, 20, 20) if a["built"] else (110, 60, 20), font=f)
        for j, cr in enumerate(creatures):
            c = by[(a["id"], cr["id"])]
            x = left + j * cw
            d.rectangle([x, y, x + cw - 2, y + ch - 2], fill=colour(c["ttk_col_rel"]))
            if c["standin"]:
                for k in range(-ch, cw, 7):
                    d.line([x + max(k, 0), y + max(-k, 0), x + min(k + ch, cw - 2), y + min(ch - 2, cw - 2 - k)], fill=(255, 255, 255), width=1)
            ttk = c["ttk_kill_s"] if c["ttk_kill_s"] is not None else c["ttk_est_s"]
            if ttk is not None:
                txt = ("%d" if c["ttk_kill_s"] is not None else "~%d") % min(int(round(ttk)), 999)
                d.text((x + 3, y + 5), txt, fill=(10, 10, 10) if c["ttk_col_rel"] is not None and 0.4 < c["ttk_col_rel"] < 3.5 else (255, 255, 255), font=f)
            if "contradiction" in c["flags"]:
                d.rectangle([x, y, x + cw - 2, y + ch - 2], outline=(200, 20, 30), width=2)
            elif "dead" in c["flags"] or "one_hit" in c["flags"]:
                d.rectangle([x, y, x + cw - 2, y + ch - 2], outline=(0, 0, 0), width=2)
    ly = top + ch * len(attacks) + 16
    for k, v in enumerate((0.25, 0.5, 1.0, 2.0, 4.0)):
        d.rectangle([left + k * 70, ly, left + k * 70 + 66, ly + 14], fill=colour(v))
        d.text((left + k * 70 + 4, ly + 17), "x%.2f time" % v, fill=(20, 20, 20), font=f)
    d.text((8, ly + 40), "* a stand-in row or column. The numbers: docs/evidence/combat-grid/grid.json. Play a cell: godot --path godot -- --arena=grid:ATTACK:CREATURE", fill=(60, 60, 60), font=f)
    img.save(path, "JPEG", quality=88)


# ---- the report ---------------------------------------------------------------------------------------------------------
def cmd(c):
    return "godot --path godot -- --arena=grid:%s:%s" % (c["attack"], c["creature"])


def write_md(g, path, secs, jobs):
    s = summary(g)
    cells = g["cells"]
    L = []
    L.append("# Combat grid (CR-0)\n")
    L.append("Made by `make combat-grid` (tools/combatgrid/grid.py, apps/fight_matrix.c `--grid-column`). %d attacks x %d creatures = **%d cells**, 2 bots (decent, skilled) x %d seeds, %d fights%s. "
             "Numbers: `grid.json`; picture: `grid.jpg`.\n" % (len(g["attacks"]), len(g["creatures"]), s["cells"], g["seeds_per_bot"], s["fights"],
                                                                 "" if secs is None else " in %.0f s on %d parallel jobs" % (secs, jobs)))
    L.append("## Summary\n")
    L.append("- **Real cells: %d** (a built attack against a species that exists in C). **Stand-in cells: %d** (%d a planned attack on today's move against a real species, "
             "%d a real attack against a planned creature, %d both planned). Stand-ins carry `si_` in the id and are hatched in the image; they switch to the real thing "
             "when the brief that builds it merges (one row in `data/combat-grid/`)." % (s["real"], s["standin"], s["standin_attack_only"], s["standin_creature_only"], s["standin_both"]))
    L.append("- **Contradictions with the weakness table: %d** (%d on real cells): a weak cell not at least 1.4x faster than neutral, a resist or immune cell faster than neutral, an immune cell that lands its status." % (s["contradiction"], s["contradiction_real"]))
    L.append("- **Unmodelled: %d** (%d on real cells): the table gives a modifier (weak, very weak, resist, immune) and the sim's multiplier is within 20 %% of 1.0. Today's C has no damage-type rows (CR-4 adds them), "
             "so these are expected; the count is the size of CR-4's job, and CR-4's acceptance is zero flags on the built rows." % (s["unmodelled"], s["unmodelled_real"]))
    L.append("- **Dead cells** (no contact in 20 s): %d (%d real). **One-hit cells** (median kill under 3 s): %d (%d real). Cells with no kill at all: %d (a control move such as the roar is not meant to kill)." %
             (s["dead"], s["dead_real"], s["one_hit"], s["one_hit_real"], s["no_kill"]))
    L.append("- Team setups (the 300 pairwise teams of plan 5.3) need several foes in one fight: CR-1. Not in this grid.\n")
    L.append("## How to read a cell\n")
    L.append("- `dmg_mult`: damage per landed hit over the same attack's per-hit damage against the neutral reference (a plain Garfio). 1.0 is neutral.")
    L.append("- `rate_ratio`: hp lost per second of contact over the reference's; `ttk_rel` is its inverse. `ttk_col_rel`: the time to kill over the median of the column's neutral cells (those the table gives no modifier): the heat map's colour, below 1 is faster.")
    L.append("- `ttk_kill_s`: the median kill time of the runs that won; `ttk_est_s`: the foe's hp over the hp it lost per second (defined when nobody won).")
    L.append("- Flags use `dmg_mult`: a weak (x1.5) or very weak (x2) cell flags below x1.4; a resist or immune cell flags above x1.10; an immune cell flags when it lands a status.\n")
    L.append("## Play any cell\n")
    L.append("In the fight arena's matrix mode: `godot --path godot -- --arena=grid:ATTACK:CREATURE` opens that cell (Tab and Shift+Tab walk the grid in order, F jumps to the next flagged "
             "cell, G switches between the matrix, the gallery and the grid). N writes a note with the cell id. Example: `%s`.\n" % cmd(cells[0]))
    real_flag = [c for c in cells if not c["standin"] and c["flags"]]
    L.append("## Flagged real cells (%d)\n" % len(real_flag))
    if real_flag:
        L.append("| cell | flags | detail | open it |\n|---|---|---|---|")
        for c in real_flag:
            L.append("| %s | %s | %s | `%s` |" % (c["id"], ", ".join(c["flags"]), c["flag_detail"], cmd(c)))
    else:
        L.append("None.")
    st_flag = [c for c in cells if c["standin"] and c["flags"]]
    L.append("\n## Flagged stand-in cells (%d)\n" % len(st_flag))
    L.append("All of them are in `grid.json` (`flags`, `flag_detail`). Per creature:\n")
    L.append("| creature | contradictions | dead | one-hit |\n|---|---|---|---|")
    for cr in g["creatures"]:
        mine = [c for c in cells if c["creature"] == cr["id"]]
        L.append("| %s%s | %d | %d | %d |" % (cr["name"], "" if cr["real"] else " (stand-in)", sum("contradiction" in c["flags"] for c in mine),
                                              sum("dead" in c["flags"] for c in mine), sum("one_hit" in c["flags"] for c in mine)))
    dead = [c for c in cells if "dead" in c["flags"]]
    if dead:
        L.append("\n## Dead cells\n")
        for c in dead:
            L.append("- %s: %s" % (c["id"], c["flag_detail"]))
    with open(path, "w") as f:
        f.write("\n".join(L) + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--columns", default="")
    ap.add_argument("--seeds", type=int, default=SEEDS)
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 2))
    ap.add_argument("--out", default=EVID)
    ap.add_argument("--bin", default=os.path.join(ROOT, "build", "fight_matrix"))
    a = ap.parse_args()
    cols = [c for c in a.columns.split(",") if c]
    os.makedirs(a.out, exist_ok=True)
    t0 = time.time()
    g = build(cols, a.seeds, a.jobs, a.bin, a.out)
    secs = time.time() - t0
    with open(os.path.join(a.out, "grid.json"), "w") as f:
        json.dump(g, f, separators=(",", ":"))
        f.write("\n")
    draw(g, os.path.join(a.out, "grid.jpg"))
    write_md(g, os.path.join(a.out, "grid.md"), None if os.environ.get("CG_NO_TIME") else secs, a.jobs)
    for fn in os.listdir(a.out):
        if fn.startswith("col_"):
            os.remove(os.path.join(a.out, fn))
    s = summary(g)
    print("combat grid: %d cells (%d real, %d stand-in), %d contradictions (%d real), %d dead, %d one-hit, %d fights, %.1f s on %d jobs" %
          (s["cells"], s["real"], s["standin"], s["contradiction"], s["contradiction_real"], s["dead"], s["one_hit"], s["fights"], secs, a.jobs))


if __name__ == "__main__":
    main()
