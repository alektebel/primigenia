#!/usr/bin/env python3
"""make combat-grid-test (CR-0): the data of the grid, the flag rules on built cells, and the determinism of a three-column grid (CG-2: two runs, the same bytes)."""
import filecmp
import json
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grid  # noqa: E402

ROOT = grid.ROOT
CORE_MOVES = ["guard", "bite", "claw_swipe", "peck", "pounce", "charge", "tail_strike", "stomp", "roar", "spit", "quill_volley", "spine_volley", "flame"]
FAILS = []


def check(cond, msg):
    if not cond:
        FAILS.append(msg)
        print("FAIL", msg)


def cell(**kw):
    c = {"loss_per_s": 1.0, "dmg_per_hit": 10.0, "hits": 30, "contact_pct": 100.0, "ttk_kill_s": 20.0, "statuses": {}}
    c.update(kw)
    return c


def flags(attack, creature, **kw):
    ref = {"loss_per_s": 1.0, "dmg_per_hit": 10.0}
    return grid.judge(cell(**kw), ref, attack, creature)["flags"]


def test_data():
    A = grid.load("attacks.json")["attacks"]
    C = grid.load("creatures.json")
    ga = [a for a in A if a["grid"]]
    check(len(ga) == 25, "25 grid attacks, got %d" % len(ga))
    check(len([a for a in A if a["gallery"]]) >= 45, "about 45 gallery cards")
    check(len(C["creatures"]) == 38, "38 creatures")
    check(sum(1 for a in ga if a["built"]) == 13, "13 built grid attacks (today's moves)")
    check(sum(1 for c in C["creatures"] if c["real"]) == 8, "8 real creatures (species 0..7)")
    for a in A:
        if a["grid"] or a["gallery"]:
            check(a["built"] == (a["move"] is not None), "%s: built means a move" % a["id"])
            if a["built"]:
                check(a["move"] in CORE_MOVES, "%s: move %s is a CP_COMBAT_MOVES row" % (a["id"], a["move"]))
        if a["grid"]:
            check(a["grid_move"] in CORE_MOVES and a["body"], "%s: the grid runs a body with a move" % a["id"])
        check(a["foe_b"] in [c["id"] for c in C["creatures"]], "%s: foe_b exists" % a["id"])
    ids = [c["id"] for c in C["creatures"]]
    check(len(set(ids)) == 38, "creature ids are unique")
    check(set(h["id"] for h in C["helpers"]) == {"_dummy", "_neutral"}, "the two helper bodies")


def test_flags():
    weak = {"mods": {"acid": "W"}}
    resist = {"mods": {"physical": "R"}}
    immune = {"mods": {"venom": "I"}}
    acid = {"types": ["acid"], "status": "slow"}
    bite = {"types": ["physical"], "status": "bleed"}
    check("contradiction" in flags(acid, weak, dmg_per_hit=10.0), "a weak cell at x1.0 is a contradiction")
    check("contradiction" not in flags(acid, weak, dmg_per_hit=15.0), "a weak cell at x1.5 is clean")
    check("unmodelled" in flags(acid, weak, dmg_per_hit=10.5), "a weak cell at x1.05 is unmodelled")
    check("contradiction" in flags(bite, resist, dmg_per_hit=12.0), "a resist cell faster than neutral is a contradiction")
    check(flags(bite, resist, dmg_per_hit=5.0) == [], "a resist cell at x0.5 is clean")
    check("contradiction" in flags({"types": ["venom"], "status": "bleed"}, immune, dmg_per_hit=0.5, statuses={"bleed": 3}), "an immune cell that lands a status is a contradiction")
    check("dead" in flags(bite, {}, contact_pct=10.0), "no contact is a dead cell")
    check("one_hit" in flags(bite, {}, ttk_kill_s=2.0), "a kill under 3 s is a one-hit cell")
    check("no_hits" in flags(bite, {}, hits=0, dmg_per_hit=0.0), "contact without a hit is flagged")
    check(flags(bite, {}) == [], "a plain cell has no flag")
    check(grid.expected_mult({"types": ["physical", "pierce"]}, {"mods": {"pierce": "W", "physical": "R"}})[0] == 0.5, "the first listed type with a row wins")
    check(grid.expected_mult({"types": ["fire"]}, {"mods": {}, "resist_all": 0.3})[0] == 0.3, "resist_all")


def test_determinism():
    env = dict(os.environ, CG_NO_TIME="1")
    outs = []
    with tempfile.TemporaryDirectory() as t1, tempfile.TemporaryDirectory() as t2:
        for t in (t1, t2):
            r = subprocess.run([sys.executable, os.path.join(ROOT, "tools/combatgrid/grid.py"), "--columns", "babosa,espinodo,ojal", "--seeds", "4", "--jobs", "4", "--out", t],
                               cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            check(r.returncode == 0, "grid.py ran: %s" % r.stdout.decode()[-300:])
        for fn in ("grid.json", "grid.jpg", "grid.md"):
            check(filecmp.cmp(os.path.join(t1, fn), os.path.join(t2, fn), shallow=False), "%s is the same bytes twice" % fn)
        with open(os.path.join(t1, "grid.json")) as f:
            g = json.load(f)
        check(len(g["cells"]) == 25 * 3, "three columns make 75 cells, got %d" % len(g["cells"]))
        real = [c for c in g["cells"] if not c["standin"]]
        check(len(real) == 13 * 2, "two real columns of 13 built attacks")
        check(all(c["id"].startswith("si_") for c in g["cells"] if c["standin"]), "stand-in cells carry si_")
        check(not any("dead" in c["flags"] for c in real), "zero dead cells among the built attacks")
        check(all(c["kills"] >= 0 and c["runs"] == 8 for c in g["cells"]), "each cell ran 2 bots x 4 seeds")
        outs.append(len(g["cells"]))


if __name__ == "__main__":
    test_data()
    test_flags()
    test_determinism()
    if FAILS:
        print("%d checks failed" % len(FAILS))
        sys.exit(1)
    print("PASS combat grid: the data, the flag rules on built cells, and two three-column runs give the same bytes")
