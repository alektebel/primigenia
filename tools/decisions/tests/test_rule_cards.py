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


if __name__ == "__main__":
    unittest.main(verbosity=2)
