#!/usr/bin/env python3
"""Deck test of the rule cards (data/rule-cards/cards.json, brief docs/briefs/rule-cards.md). Run: python3 tools/decisions/tests/test_rule_cards.py
Every card ties to the register (rule exists, active, same text) and every stage resolves to a real scenario, gallery card or grid cell. Needs no Godot."""
import json
import os
import re
import unittest

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))


def load(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as fh:
        return json.load(fh)


STATES = {"live", "not_built", "differs"}
PROBES = {"pack_size", "loadout_slots", "fo_on", "gait_speeds", "spit_gap_m"}


class Deck(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cards = load("data/rule-cards/cards.json")["cards"]
        cls.rules = {r["id"]: r for d in load("docs/decisions/register.json") for r in d["rules"]}
        sc = load("data/fight-matrix/scenarios.json")
        pre = load("docs/evidence/fight-matrix/prepass.json")
        dropped = {r["id"] for k in ("fight", "social") for r in pre[k] if r.get("status") == "dropped"}
        cls.matrix = set()
        for k in ("fight", "social"):
            for s in sc[k]:
                if s.get("needs_c") or s["id"] in dropped:
                    continue
                if k == "social" and s["axes"].get("method") == "gift":
                    continue
                cls.matrix.add(s["id"])
        att = load("data/combat-grid/attacks.json")["attacks"]
        cls.attacks = {a["id"]: a for a in att}
        cls.creatures = {c["id"] for c in load("data/combat-grid/creatures.json")["creatures"]}

    def test_size_and_unique(self):
        self.assertGreaterEqual(len(self.cards), 30)
        self.assertLessEqual(len(self.cards), 50)
        ids = [c["rule"] for c in self.cards]
        self.assertEqual(len(ids), len(set(ids)), "a rule has two cards")

    def test_tied_to_the_register(self):
        for c in self.cards:
            r = self.rules.get(c["rule"])
            self.assertIsNotNone(r, "%s is not in the register" % c["rule"])
            self.assertEqual(r["status"], "active", "%s is not active" % c["rule"])
            self.assertEqual(c["text"], r["text"], "%s: card text differs from the register" % c["rule"])

    def test_a211_covered(self):
        have = {c["rule"] for c in self.cards}
        for n in range(1, 15):
            if n == 12:
                self.assertNotIn("A211.12", have, "A211.12 is a process rule: no card")
            else:
                self.assertIn("A211.%d" % n, have)

    def test_fields(self):
        for c in self.cards:
            self.assertIn(c["state"], STATES, c["rule"])
            self.assertTrue(c.get("look_for"), c["rule"])
            self.assertTrue(c.get("evidence"), "%s: a card names the file that proves its state" % c["rule"])
            if c["state"] != "live":
                self.assertTrue(c.get("says"), "%s: differs / not_built say what the game does" % c["rule"])
            if "probe" in c:
                self.assertIn(c["probe"], PROBES, c["rule"])
                self.assertIn("expect", c, c["rule"])

    def test_evidence_files_exist(self):
        for c in self.cards:
            for e in c["evidence"]:
                path, _, line = e.partition(":")
                full = os.path.join(ROOT, path)
                self.assertTrue(os.path.isfile(full), "%s: %s does not exist" % (c["rule"], path))
                if line:
                    with open(full, encoding="utf-8", errors="replace") as fh:
                        self.assertLessEqual(int(line), sum(1 for _ in fh), "%s: %s" % (c["rule"], e))

    def test_stages_resolve(self):
        for c in self.cards:
            parts = c["stage"].split(":")
            kind = parts[0]
            self.assertIn(kind, {"matrix", "gallery", "grid", "fight", "song", "island", "none"}, c["rule"])
            if kind == "matrix":
                self.assertIn(parts[1], self.matrix, "%s: matrix scenario %s is not in the Tab cycle" % (c["rule"], parts[1]))
            elif kind == "gallery":
                a = self.attacks.get(parts[1])
                self.assertIsNotNone(a, "%s: no attack %s" % (c["rule"], parts[1]))
                self.assertTrue(a["gallery"], "%s: %s has no gallery card" % (c["rule"], parts[1]))
                built = bool(a["built"])
                standin = a.get("gallery_standin") is not None
                if c["state"] == "not_built":
                    self.assertTrue(not built and not standin, "%s: the gallery shows %s as built or stand-in" % (c["rule"], parts[1]))
            elif kind == "grid":
                self.assertEqual(len(parts), 3, c["rule"])
                self.assertIn(parts[1], self.attacks, c["rule"])
                self.assertTrue(self.attacks[parts[1]]["grid"], c["rule"])
                self.assertIn(parts[2], self.creatures, c["rule"])
            elif kind == "island":
                self.assertTrue(re.fullmatch(r"[a-z_]+", parts[1]), c["rule"])
            if c["state"] == "live":
                self.assertNotEqual(kind, "none", "%s: a live card needs a stage" % c["rule"])


class Beats(unittest.TestCase):
    """The beat cards (data/rule-cards/cards.json `beats`, brief docs/briefs/bite-beat-1.md): nine beats in build order, one open, numbers that cite a real line."""

    @classmethod
    def setUpClass(cls):
        d = load("data/rule-cards/cards.json")
        cls.cards = d["cards"]
        cls.beats = d["beats"]
        cls.rules = {r["id"]: r for dd in load("docs/decisions/register.json") for r in dd["rules"]}
        with open(os.path.join(ROOT, "godot/devtools/arena/arena_checks.gd"), encoding="utf-8") as fh:
            src = fh.read()
        cls.fight = re.findall(r'\["(\w+)", "', src.split("const FIGHT")[1].split("const SONG")[0])

    def line_of(self, cite):
        path, _, n = cite.partition(":")
        with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as fh:
            return fh.read().splitlines()[int(n) - 1]

    def test_nine_beats_in_order(self):
        self.assertEqual(sorted(b["id"] for b in self.beats), sorted(self.fight), "the beats are the FIGHT beats of arena_checks.gd")
        self.assertEqual([b["n"] for b in self.beats], list(range(1, 10)))
        self.assertEqual([b["id"] for b in self.beats][:4], ["windup", "lunge", "dodge", "punish"], "plan section 5 build order")

    def test_one_open_the_rest_locked(self):
        opened = [b["id"] for b in self.beats if b["status"] == "open"]
        self.assertEqual(opened, ["windup"])
        for b in self.beats:
            self.assertIn(b["status"], ("open", "locked"))
            if b["status"] == "locked":
                self.assertIn(b["after"], {x["id"] for x in self.beats}, b["id"])

    def test_windup_card(self):
        w = next(b for b in self.beats if b["id"] == "windup")
        for r in w["rules"] + w["certifies"]:
            self.assertEqual(self.rules[r]["status"], "active", r)
        self.assertTrue(set(w["certifies"]) <= set(w["rules"]))
        for key in ("rule_lines", "numbers", "who_can", "frozen", "variants", "tests"):
            self.assertTrue(w[key], key)
        self.assertGreaterEqual(len(w["variants"]), 2)
        self.assertEqual(w["variants"][0]["id"], "both", "the default is today's look")
        self.assertEqual(w["variants"][0]["mask"], {}, "today's look is no mask")
        self.assertEqual(w["expect"]["windup_ms"], 600)

    def test_numbers_cite_a_real_line(self):
        w = next(b for b in self.beats if b["id"] == "windup")
        for n in w["numbers"]:
            self.assertIn(n["has"], self.line_of(n["cite"]), "%s: %s does not hold %r" % (n["key"], n["cite"], n["has"]))
        for cite in ("core/src/combat.c:61", "core/src/combat.c:86", "core/src/combat.c:91"):
            self.assertTrue(self.line_of(cite).strip())

    def test_foe_windup_is_the_c_constant(self):
        """The expected 600 ms is CB_FOE_BITE_WINDUP ticks at 0.1 s a tick (A222)."""
        w = next(b for b in self.beats if b["id"] == "windup")
        with open(os.path.join(ROOT, "core/include/cpore/combat.h"), encoding="utf-8") as fh:
            txt = fh.read()
        dt = float(re.search(r"#define CB_DT\s+([0-9.]+)f?", txt).group(1))
        ticks = int(re.search(r"#define CB_FOE_BITE_WINDUP\s+(\d+)", txt).group(1))
        self.assertEqual(round(ticks * dt * 1000), w["expect"]["windup_ms"])

    def test_windup_ms_is_the_c_table(self):
        """The player's 300 ms is 3 ticks of the bite row of the move table at 0.1 s a tick."""
        w = next(b for b in self.beats if b["id"] == "windup")
        row = self.line_of("core/src/combat.c:57")
        ticks = int(re.search(r'"bite",\s+(\d+),', row).group(1))
        with open(os.path.join(ROOT, "core/include/cpore/combat.h"), encoding="utf-8") as fh:
            dt = float(re.search(r"#define CB_DT\s+([0-9.]+)f?", fh.read()).group(1))
        self.assertEqual(round(ticks * dt * 1000), w["expect"]["player_windup_ms"])

    def test_variant_masks_name_real_channels(self):
        w = next(b for b in self.beats if b["id"] == "windup")
        stance = load("godot/actions/data/windup.json")
        chans = {t["ch"] for t in stance["tracks"]}
        for v in w["variants"]:
            self.assertTrue(set(v["mask"]) <= chans, "%s names a channel windup.json does not animate" % v["id"])

    def test_rule_card_carries_the_beat(self):
        """The A164.5 rule card has the two new fields: `beat` (an arena_checks id) and `variants` (the ids of the beat's looks)."""
        card = next(c for c in self.cards if c["rule"] == "A164.5")
        self.assertEqual(card["beat"], "windup")
        self.assertIn(card["beat"], self.fight)
        w = next(b for b in self.beats if b["id"] == card["beat"])
        self.assertEqual(card["variants"], [v["id"] for v in w["variants"]])
        self.assertIn(card["rule"], w["rules"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
