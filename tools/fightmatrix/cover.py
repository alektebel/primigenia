#!/usr/bin/env python3
"""Fight matrix cover (docs/briefs/loop-lab-2-matrix.md, docs/plans/loop-lab.md 12.4, DESIGN A193 and A194).

Builds data/fight-matrix/scenarios.json: a greedy pairwise covering set over the fight axes and over the social axes, plus the owner's
hand-picked scenarios. Python standard library only; the output is a pure function of the seed, the axes and the rules below.

  python3 tools/fightmatrix/cover.py            write data/fight-matrix/scenarios.json
  python3 tools/fightmatrix/cover.py --check    print the counts and verify that every coverable pair is covered
"""
import itertools
import json
import os
import random
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DATA = os.path.join(ROOT, "data", "fight-matrix")
SEED = 20261128
FORMAT = "primigenia.fight-matrix/1"
FIGHT_SEEDS = 40
SOCIAL_SEEDS = 10

# ---- fight axes (plan 12.1) -------------------------------------------------------------------------------------------
TEAMS = ["1v1", "pack_v_1", "1_v_pack", "pack_v_pack", "pack_v_giant"]
SITUATIONS = ["face-off", "chase-down", "escape", "ambush"]
SIZES = ["small_v_big", "equal", "big_v_small", "giant"]
ROLES = ["melee", "spitter", "thrower", "support", "defender", "ojal"]
ATTACKS = ["starter", "horn", "spit", "volley", "roar", "flame"]
SIZE_SCALE = {"small_v_big": 2.0, "equal": 1.0, "big_v_small": 0.5, "giant": 1.0}
SITUATION_Z = {"face-off": 14.0, "chase-down": 6.0, "escape": 8.0, "ambush": -5.0}
TIERS = ["easy", "fair", "hard", "must_flee"]
AGGRESSIVE_ROLES = ["melee", "ojal", "giant", "scout"]   # roles whose species starts the fight itself (Garfio is aggressive)
FLEEING_ROLES = ["spitter", "support", "runner"]          # timid species: a player who closes in makes them run (chase-down)

# ---- social axes (the song arena) ---------------------------------------------------------------------------------------
S_SPECIES = ["Rondo", "Zanco", "Espinodo", "Garfio", "Babosa", "Corona"]
S_SPECIES_ID = {"Rondo": 0, "Zanco": 1, "Espinodo": 2, "Garfio": 3, "Acechalunas": 4, "Babosa": 5, "Brujula": 6, "Corona": 7}
S_TEMPERAMENT = {"Rondo": "timid", "Zanco": "timid", "Espinodo": "territorial", "Garfio": "aggressive", "Babosa": "timid", "Corona": "timid"}
S_GIFT_ITEM = {"Rondo": 1, "Zanco": 1, "Babosa": 0, "Espinodo": 2, "Garfio": 2, "Corona": 2}   # CP_ITEM_*: plant 0, fruit 1, meat 2, bone 3 (stage_social.c PREF)
S_APPROACH = ["walk", "run", "bite"]
S_METHOD = ["echo", "gift"]
S_SLOTS = ["free", "full"]
S_RECRUIT = ["kin", "bonded_nonkin", "send_home"]


# ---- pairwise greedy ----------------------------------------------------------------------------------------------------
def pairs_of(combo, names):
    return [((names[i], combo[names[i]]), (names[j], combo[names[j]])) for i in range(len(names)) for j in range(i + 1, len(names))]


def pairwise(axes, valid, seed, preset=()):
    """Greedy pairwise covering set. `preset` combos are taken first (their pairs count as covered). Returns (chosen, coverable_pairs)."""
    names = list(axes)
    pool = [dict(zip(names, v)) for v in itertools.product(*[axes[n] for n in names])]
    pool = [c for c in pool if valid(c)]
    rng = random.Random(seed)
    rng.shuffle(pool)
    coverable = set()
    for c in pool:
        coverable.update(pairs_of(c, names))
    covered = set()
    chosen = []
    for c in preset:
        full = {n: c[n] for n in names if n in c}
        if len(full) == len(names):
            covered.update(pairs_of(full, names))
    while covered < coverable:
        best, best_gain = None, 0
        for c in pool:
            g = sum(1 for p in pairs_of(c, names) if p not in covered)
            if g > best_gain:
                best, best_gain = c, g
        chosen.append(best)
        covered.update(pairs_of(best, names))
    return chosen, coverable


# ---- fight rules (plan 12.4) --------------------------------------------------------------------------------------------
def fight_valid(c):
    t, s, z, r, a = c["teams"], c["situation"], c["size"], c["role"], c["attack"]
    if z == "giant" and t not in ("1v1", "pack_v_giant"):        # a giant only with pack v giant or 1v1
        return False
    if t == "pack_v_giant" and z != "giant":
        return False
    if z == "giant" and r != "melee":                            # the giant is its own stand-in body: the role slot is not free
        return False
    if r == "ojal" and s != "ambush":                            # Ojal only as an ambush
        return False
    if s == "ambush" and r not in AGGRESSIVE_ROLES:              # an ambusher starts the fight itself
        return False
    if s == "chase-down" and r not in FLEEING_ROLES:             # only a timid foe runs from you
        return False
    if s == "escape" and (z == "big_v_small" or r in ("spitter", "support")):   # an escape is from a foe at least as strong as you
        return False
    if s == "chase-down" and z == "giant":
        return False
    if s == "escape" and t == "pack_v_giant":
        return False
    return True


def foe_for(role, size_name):
    return "giant" if size_name == "giant" else role


def tier_of(c, allies):
    """The intended tier from a rule (plan 12.3): a score of difficulty, then four bands. The owner changes this and the hand edits."""
    s = 0
    s -= min(allies, 2)
    s += {"small_v_big": 1, "equal": 0, "big_v_small": -1, "giant": 3}[c["size"]]
    s += {"melee": 0, "spitter": -1, "thrower": 1, "support": -1, "defender": 1, "ojal": 1}.get(c["role"], 0)
    s += {"face-off": 0, "chase-down": -1, "escape": 3, "ambush": 1}[c["situation"]]
    if c["teams"] in ("1_v_pack", "pack_v_pack"):
        s += 2
    if c["size"] == "giant" and allies >= 2:
        s -= 1                                                   # a pack takes a giant down to hard, a lone body must flee
    if s <= -1:
        return "easy"
    if s <= 1:
        return "fair"
    if s <= 3:
        return "hard"
    return "must_flee"


def build_fight(c, hand=None):
    """One fight scenario from a combo (and the hand-picked overrides)."""
    standins = json.load(open(os.path.join(DATA, "standins.json")))
    t, s, z = c["teams"], c["situation"], c["size"]
    role = hand["role"] if hand and "role" in hand else foe_for(c["role"], z)
    allies = {"1v1": 0, "pack_v_1": 2, "1_v_pack": 0, "pack_v_pack": 2, "pack_v_giant": 2}[t]
    n_foes = {"1v1": 1, "pack_v_1": 1, "1_v_pack": 3, "pack_v_pack": 2, "pack_v_giant": 1}[t]
    friend = False
    if hand:
        allies = hand.get("allies", allies)
        friend = bool(hand.get("friend", False))
    rdef = standins["roles"][role]
    x_sign = 1.0
    foes = []
    for k in range(n_foes if rdef.get("bodies", 1) == 1 else rdef["bodies"]):
        foes.append({
            "label": rdef["label"], "role": role, "species": rdef["species"], "bot": -1,
            "size_scale": SIZE_SCALE[z], "x": round((k - (n_foes - 1) / 2.0) * 4.0 * x_sign, 2), "z": SITUATION_Z[s],
            "flees": bool(rdef.get("flees", False)) and s == "chase-down",
            "ambush": s == "ambush", "standin": bool(rdef["standin"]),
        })
    used_standins = sorted({f["role"] for f in foes if f["standin"]})
    if friend:
        used_standins.append("friend")
    needs_c = ""
    if n_foes > 4:   # CR-1: the C fight takes up to 4 wild fighters at once (setup.multi, core/src/stage_fight.c)
        needs_c = "needs C: %d wild fighters at once (the C fight takes 4 wild fighters, stage_world.c fight())" % n_foes
    if rdef.get("needs_c"):
        needs_c = "needs C: " + rdef["needs_c"].replace("needs C: ", "")
    tier = hand["tier"] if hand and "tier" in hand else tier_of({"size": z, "role": c["role"], "situation": s, "teams": t}, allies)
    return {
        "kind": "fight", "axes": dict(c), "tier": tier, "tier_by": "hand" if hand and "tier" in hand else "rule",
        "standins": used_standins, "needs_c": needs_c,
        "player": {"attack": c["attack"], "hp_share": 0.4 if s == "escape" else 1.0},
        "allies": {"siblings": allies, "friend_standin": friend},
        "foes": foes, "situation": s, "seeds": FIGHT_SEEDS,
        "title": hand["title"] if hand and "title" in hand else "%s, %s, %s, %s, %s" % (t.replace("_", " "), s, z.replace("_", " "), role, c["attack"]),
        "owner_pick": bool(hand), "notes": hand.get("notes", "") if hand else "",
    }


# The owner's must-have scenarios (plan 12.3 prologue table and "big v small chase-down"). Always added.
HAND = [
    {"c": {"teams": "pack_v_1", "situation": "face-off", "size": "equal", "role": "melee", "attack": "starter"}, "role": "scout", "tier": "easy",
     "title": "Prologue: raider scout with your 2 siblings", "notes": "A167 step 1: Easy, decent bot wins 85-95 %."},
    {"c": {"teams": "1v1", "situation": "face-off", "size": "equal", "role": "melee", "attack": "starter"}, "tier": "hard",
     "title": "Prologue: Garfio alone", "notes": "A188: starter alone about 50 %; Hard / techy."},
    {"c": {"teams": "pack_v_1", "situation": "face-off", "size": "equal", "role": "melee", "attack": "starter"}, "allies": 1, "friend": True, "tier": "fair",
     "title": "Prologue: Garfio with one friend", "notes": "A188: about 75 %. The friend is a sibling in C (same pack rules): STAND-IN."},
    {"c": {"teams": "1v1", "situation": "face-off", "size": "giant", "role": "melee", "attack": "starter"}, "tier": "must_flee",
     "title": "Prologue: the giant at the pass, straight fight", "notes": "A167: too big to bite; the early escape succeeds at least 70 %."},
    {"c": {"teams": "1v1", "situation": "chase-down", "size": "big_v_small", "role": "spitter", "attack": "starter"}, "role": "runner", "tier": "easy",
     "title": "Big v small chase-down", "notes": "Owner A193: you are the big one, the small runner flees from 6 m."},
    {"c": {"teams": "pack_v_giant", "situation": "face-off", "size": "giant", "role": "melee", "attack": "starter"}, "tier": "hard",
     "title": "Pack v giant, straight (stands in for the pit)", "notes": "A167: the giant in the pit or with rocks is Hard / techy; the pit itself needs terrain."},
]


def fight_scenarios():
    axes = {"teams": TEAMS, "situation": SITUATIONS, "size": SIZES, "role": ROLES, "attack": ATTACKS}
    preset = [h["c"] for h in HAND if "role" not in h]
    chosen, coverable = pairwise(axes, fight_valid, SEED, preset)
    scs = [build_fight(h["c"], h) for h in HAND] + [build_fight(c) for c in chosen]
    # a stable order: the owner's picks first, then by id
    for i, sc in enumerate(scs):
        sc["id"] = ("si_" if sc["standins"] else "fm_") + "%03d" % (i + 1)
    return scs, coverable, [dict(h["c"]) for h in HAND if "role" not in h] + chosen


# ---- social rules -----------------------------------------------------------------------------------------------------------
def social_valid(c):
    if c["recruit"] == "kin" and c["slots"] != "full":      # the unbonded kin waits at the nest only while the three slots are full (the song arena's 4th)
        return False
    return True


def social_expect(c):
    """The pass condition: what the C rules give for this chain (stage_song.c, stage_social.c, stage_world.c recruit). `act` is the befriend step on the
    wild creature (bonded or refused with a reason); `result` is the end of the chain. A refused act ends the chain, except for kin: U on the unbonded
    kin of your own species needs no song and no gift, unless an aggressive creature has started a fight (nothing can be recruited in a fight)."""
    sp, ap, me, sl, rc = c["species"], c["approach"], c["method"], c["slots"], c["recruit"]
    temp = S_TEMPERAMENT[sp]
    reason = ""
    if ap == "bite":
        reason = "fight"                                     # a bite order starts the fight at the engage range (stage_world.c); the song scare comes after the fight
    elif temp in ("aggressive", "territorial"):
        reason = "hostile"                                   # it attacks inside its own ground (Garfio 28 m, Espinodo 8 m); A22 refuses (stage_social.c refuses())
    elif me == "echo" and sp != "Rondo":
        reason = "no_voice"                                  # only Rondo sings yet (stage_song.c singer_species)
    elif ap == "run" and sp != "Rondo":
        reason = "scared"                                    # a timid creature runs from a runner; the calm Rondo of the lab holds (SONG_CALM)
    act = {"result": "refused", "reason": reason} if reason else {"result": "bonded", "reason": ""}
    if reason and (rc != "kin" or temp in ("aggressive", "territorial") or ap == "bite"):
        return {"result": "refused", "reason": reason, "act": act}
    if rc == "send_home":
        end = {"result": "joined", "reason": ""}             # send one home, then U on it again: it rejoins (the slot is free again)
    else:
        end = {"result": "refused", "reason": "slots_full"} if sl == "full" else {"result": "joined", "reason": ""}
    end["act"] = act
    return end


def build_social(c):
    sp = c["species"]
    return {
        "kind": "social", "axes": dict(c), "expect": social_expect(c), "standins": [],
        "needs_c": "", "seeds": SOCIAL_SEEDS,
        "foe": {"label": sp, "species": S_SPECIES_ID[sp], "x": 0.0, "z": 12.0, "temperament": S_TEMPERAMENT[sp], "gift_item": S_GIFT_ITEM[sp]},
        "family": 3 if c["slots"] == "full" else 2, "kin": 1 if c["recruit"] == "kin" else 0,
        "title": "%s: %s, %s, slots %s, recruit %s" % (sp, c["approach"], c["method"], c["slots"], c["recruit"].replace("_", " ")),
        "gift_hook": "gift has no key in the arena yet (C only): the Godot card shows it as watch-only" if c["method"] == "gift" else "",
    }


# The song arena's own paths (plan section 6): always added, and they count as covered.
S_HAND = [
    {"species": "Rondo", "approach": "walk", "method": "echo", "slots": "free", "recruit": "bonded_nonkin"},
    {"species": "Rondo", "approach": "walk", "method": "echo", "slots": "full", "recruit": "send_home"},
    {"species": "Rondo", "approach": "walk", "method": "echo", "slots": "full", "recruit": "kin"},
    {"species": "Zanco", "approach": "walk", "method": "gift", "slots": "free", "recruit": "bonded_nonkin"},
    {"species": "Babosa", "approach": "walk", "method": "gift", "slots": "free", "recruit": "send_home"},
]


def social_scenarios():
    axes = {"species": S_SPECIES, "approach": S_APPROACH, "method": S_METHOD, "slots": S_SLOTS, "recruit": S_RECRUIT}
    chosen, coverable = pairwise(axes, social_valid, SEED + 1, S_HAND)
    chosen = [dict(h) for h in S_HAND] + chosen
    scs = [build_social(c) for c in chosen]
    for i, sc in enumerate(scs):
        sc["id"] = "sm_%03d" % (i + 1)
    return scs, coverable, chosen


def check_cover(combos, coverable, axes):
    names = list(axes)
    covered = set()
    for c in combos:
        if all(n in c for n in names):
            covered.update(pairs_of(c, names))
    return coverable - covered


def main():
    fights, f_cov, f_combos = fight_scenarios()
    socials, s_cov, s_combos = social_scenarios()
    out = {
        "format": FORMAT, "seed": SEED,
        "axes": {"fight": {"teams": TEAMS, "situation": SITUATIONS, "size": SIZES, "role": ROLES, "attack": ATTACKS},
                 "social": {"species": S_SPECIES, "approach": S_APPROACH, "method": S_METHOD, "slots": S_SLOTS, "recruit": S_RECRUIT}},
        "fight": fights, "social": socials,
    }
    if "--check" in sys.argv:
        fa = {"teams": TEAMS, "situation": SITUATIONS, "size": SIZES, "role": ROLES, "attack": ATTACKS}
        sa = {"species": S_SPECIES, "approach": S_APPROACH, "method": S_METHOD, "slots": S_SLOTS, "recruit": S_RECRUIT}
        miss_f = check_cover(f_combos, f_cov, fa)
        miss_s = check_cover(s_combos, s_cov, sa)
        playable = [s for s in fights if not s["needs_c"]]
        print("fight scenarios %d (%d runnable on the C core, %d need C, %d with a stand-in); pairs %d, uncovered %d" %
              (len(fights), len(playable), len(fights) - len(playable), sum(1 for s in fights if s["standins"]), len(f_cov), len(miss_f)))
        print("social scenarios %d; pairs %d, uncovered %d" % (len(socials), len(s_cov), len(miss_s)))
        return 1 if (miss_f or miss_s) else 0
    path = os.path.join(DATA, "scenarios.json")
    with open(path, "w") as f:
        json.dump(out, f, indent=1, sort_keys=False)
        f.write("\n")
    print("wrote %s: %d fight, %d social" % (os.path.relpath(path, ROOT), len(fights), len(socials)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
