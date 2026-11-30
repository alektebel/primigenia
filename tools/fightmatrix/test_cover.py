#!/usr/bin/env python3
"""MT1 (docs/briefs/loop-lab-2-matrix.md): every coverable pair is covered, the rules hold, the same seed gives the same file, the stand-ins are marked (MT5, data side)."""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cover  # noqa: E402


def main():
    fights, f_cov, f_combos = cover.fight_scenarios()
    socials, s_cov, s_combos = cover.social_scenarios()
    fa = {"teams": cover.TEAMS, "situation": cover.SITUATIONS, "size": cover.SIZES, "role": cover.ROLES, "attack": cover.ATTACKS}
    sa = {"species": cover.S_SPECIES, "approach": cover.S_APPROACH, "method": cover.S_METHOD, "slots": cover.S_SLOTS, "recruit": cover.S_RECRUIT}
    assert not cover.check_cover(f_combos, f_cov, fa), "every fight pair is covered"
    assert not cover.check_cover(s_combos, s_cov, sa), "every social pair is covered"
    assert 40 <= len(fights) <= 50, "40-50 fight scenarios, got %d" % len(fights)
    # the rules of plan 12.4
    for sc in fights:
        a = sc["axes"]
        if sc["owner_pick"]:
            continue
        assert cover.fight_valid(a), sc["id"]
        if a["size"] == "giant":
            assert a["teams"] in ("1v1", "pack_v_giant"), sc["id"] + ": a giant only with pack v giant or 1v1"
        if a["role"] == "ojal":
            assert a["situation"] == "ambush", sc["id"] + ": Ojal only as an ambush"
        if a["situation"] == "escape":
            assert a["size"] != "big_v_small", sc["id"] + ": an escape is from a foe at least as strong"
    for sc in socials:
        assert cover.social_valid(sc["axes"]), sc["id"]
    # the owner's picks are always there
    titles = [s["title"] for s in fights]
    for h in cover.HAND:
        assert h["title"] in titles, h["title"]
    # MT5 (data side): every id with a stand-in starts with si_, and only those
    for sc in fights:
        assert (sc["id"].startswith("si_")) == bool(sc["standins"]), sc["id"]
    # the same seed gives the same file
    with tempfile.TemporaryDirectory() as d:
        outs = []
        for i in range(2):
            p = os.path.join(d, "s%d.json" % i)
            subprocess.check_call([sys.executable, os.path.join(HERE, "cover.py")], stdout=subprocess.DEVNULL)
            outs.append(open(os.path.join(cover.DATA, "scenarios.json")).read())
        assert outs[0] == outs[1], "same seed, same file"
    assert json.loads(outs[0])["seed"] == cover.SEED
    # MT7: the intended vs felt table prints from labels
    import felt_table
    tiers = {s["id"]: s["tier"] for s in fights}
    easy = next(s["id"] for s in fights if s["tier"] == "easy")
    tbl = felt_table.table([{"id": easy, "felt": 1}, {"id": easy, "felt": 3}], tiers)
    assert "Easy" in tbl and "felt = intended: 1 of 2" in tbl, tbl
    print("PASS cover: %d fight and %d social scenarios, every pair covered, rules obeyed, owner picks present, stand-ins marked, same seed same file" % (len(fights), len(socials)))


if __name__ == "__main__":
    main()
