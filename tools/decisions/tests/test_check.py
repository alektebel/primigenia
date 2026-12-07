#!/usr/bin/env python3
"""Fixture tests for tools/decisions/check.py. Run: python3 tools/decisions/tests/test_check.py"""
import copy
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
CHECK = os.path.join(HERE, "..", "check.py")
FIX = os.path.join(HERE, "fixture")


class Case(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="decisions-test-")
        self.root = os.path.join(self.tmp, "root")
        shutil.copytree(os.path.join(FIX, "root"), self.root)
        with open(os.path.join(FIX, "register.json")) as fh:
            self.reg = json.load(fh)
        self.regpath = os.path.join(self.tmp, "register.json")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def write_reg(self):
        with open(self.regpath, "w") as fh:
            json.dump(self.reg, fh)

    def write(self, rel, text):
        p = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as fh:
            fh.write(text)

    def run_check(self, *args, register=True):
        self.write_reg()
        cmd = [sys.executable, CHECK, "--root", self.root]
        if register:
            cmd += ["--register", self.regpath]
        p = subprocess.run(cmd + list(args), capture_output=True, text=True)
        return p.returncode, p.stdout, p.stderr

    def dec(self, did):
        return next(d for d in self.reg if d["id"] == did)


class SchemaTests(Case):
    def test_clean_pass(self):
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("OK:", out)
        self.assertIn("0 stale citation(s) in code", out)

    def test_missing_register_exits_2(self):
        code, _, err = self.run_check(register=False)
        self.assertEqual(code, 2)
        self.assertIn("register not found", err)

    def test_duplicate_id(self):
        self.reg.append(copy.deepcopy(self.dec("A3")))
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("duplicate decision id", out)

    def test_out_of_order(self):
        self.reg.insert(0, self.reg.pop(2))
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("out of order", out)

    def test_dangling_replaced_by(self):
        self.dec("A5")["replaced_by"] = ["A77"]
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A5: replaced_by A77 does not exist", out)

    def test_dangling_rule_replaced_by(self):
        self.dec("A2")["rules"][0]["replaced_by"] = ["A3.9"]
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A2.1: replaced_by A3.9 does not exist", out)

    def test_replaced_without_replaced_by(self):
        self.dec("A5")["replaced_by"] = []
        self.dec("A2")["rules"][0]["replaced_by"] = []
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A5: status replaced but no replaced_by", out)
        self.assertIn("A2.1: status replaced but no replaced_by", out)

    def test_missing_source_and_ref(self):
        r = self.dec("A1")["rules"][0]
        r["source"] = ["core/nope.c"]
        r["check"]["ref"] = "tests/nope.c"
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A1.1: source file missing: core/nope.c", out)
        self.assertIn("A1.1: check.ref file missing: tests/nope.c", out)

    def test_bad_enums(self):
        r = self.dec("A1")["rules"][1]
        r["area"] = "weather"
        r["kind"] = "vibes"
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("area 'weather'", out)
        self.assertIn("kind 'vibes'", out)


class DuplicateAndPairingTests(Case):
    def design(self, *ids, extra=""):
        rows = "".join("| %s | text |\n" % i for i in ids)
        self.write("docs/DESIGN.md", "# Design\n\n| id | text |\n|---|---|\n" + rows + extra)

    def test_design_in_sync_passes(self):
        self.design("A1", "A2", "A3", "A5", "A6")
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)

    def test_design_duplicate_row(self):
        self.design("A1", "A2", "A3", "A3", "A5", "A6")
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("duplicate decision id A3 (first at line 7)", out)

    def test_design_row_missing_from_register(self):
        self.design("A1", "A2", "A3", "A5", "A6", "A7")
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A7: row in docs/DESIGN.md (line 10) has no entry in the register", out)

    def test_register_entry_missing_from_design(self):
        self.design("A1", "A2", "A3", "A5")
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A6: in the register but has no row in docs/DESIGN.md", out)

    def test_legacy_unpaired_is_warning(self):
        sys.path.insert(0, os.path.join(HERE, ".."))
        import check
        self.addCleanup(sys.path.remove, os.path.join(HERE, ".."))
        reg = check.Register(self.reg)
        self.design("A1", "A2", "A3", "A5", "A6", "A7")
        check.LEGACY_UNPAIRED.add("A7")
        try:
            errs, warns = check.design_check(reg, self.root)
        finally:
            check.LEGACY_UNPAIRED.discard("A7")
        self.assertEqual(errs, [])
        self.assertEqual(len(warns), 1)
        self.assertIn("A7: warning:", warns[0])

    def test_no_design_file_skips(self):
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)

    def test_duplicate_rule_id(self):
        rules = self.dec("A1")["rules"]
        rules.append(copy.deepcopy(rules[0]))
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("A1.1: duplicate rule id", out)


class CitationTests(Case):
    def test_stale_in_code_exits_1(self):
        self.write("core/old.c", "int a; /* A5 */\n/* A2.1 is gone */\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("core/old.c:1: A5 replaced by A3: Old idea", out)
        self.assertIn("core/old.c:2: A2.1 replaced by A3.1: Spit range is 4 m.", out)

    def test_retired_in_code(self):
        self.write("tools/x.py", "# A6.1 here\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("tools/x.py:1: A6.1 retired: Dropped rule.", out)

    def test_stale_in_docs_is_warning(self):
        self.write("docs/plans/p.md", "see A5 and A2.1\n")
        self.write("lore/l.md", "A6\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("docs/plans/p.md:1: warning: A5 replaced by A3", out)
        self.assertIn("lore/l.md:1: warning: A6 retired", out)

    def test_partly_replaced_bare_warns(self):
        self.write("tests/t.c", "/* A2 */\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("tests/t.c:1: warning: A2 is partly replaced (replaced rules: A2.1)", out)

    def test_partly_replaced_active_rule_ok(self):
        code, out, _ = self.run_check()
        self.assertNotIn("A2.2", out)  # docs/briefs/b.md cites A2.2: fine
        self.assertEqual(code, 0)

    def test_tokens_that_must_not_match(self):
        # godot/ui.gd in the fixture holds #A3FF00, BA3, A4, A999, A3.100
        self.write("core/more.c", "x A3.100 A999 A1000 #A1 BA1 A1x W11-A3 FL-A1 DR-A1\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)
        code, out, _ = self.run_check("impact", "A3")
        self.assertNotIn("godot/ui.gd", out)
        self.assertNotIn("core/more.c", out)

    def test_skipped_dirs_and_binary(self):
        self.write("core/build/gen.c", "A5\n")
        self.write("godot/bin/x.gd", "A5\n")
        self.write(".git/x", "A5\n")
        p = os.path.join(self.root, "core", "blob.bin")
        with open(p, "wb") as fh:
            fh.write(b"\0\0A5\n")
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)


class ImpactTests(Case):
    def test_impact_rule(self):
        code, out, _ = self.run_check("impact", "A1.1")
        self.assertEqual(code, 0)
        self.assertEqual(out.splitlines(), [
            "A1.1 [active] Each generation starts with 3 allies.",
            "citations of A1.1: 2",
            "core/pack.c:1: A1.1",
            "tests/test_pack.c:1: A1.1",
            "citations of the whole decision A1 (no rule number): 1",
            "core/pack.c:2: A1",
        ])

    def test_impact_decision_includes_rules(self):
        code, out, _ = self.run_check("impact", "A3")
        self.assertEqual(code, 0)
        self.assertIn("core/pack.c:1: A3.1", out)
        self.assertIn("docs/briefs/b.md:1: A3.2", out)
        self.assertIn("docs/briefs/b.md:1: A3", out)

    def test_impact_unknown(self):
        code, _, err = self.run_check("impact", "A999")
        self.assertEqual(code, 2)
        self.assertIn("unknown", err)


class OutputTests(Case):
    def read(self, rel):
        with open(os.path.join(self.root, rel)) as fh:
            return fh.read()

    def test_holds_deterministic_and_natural_order(self):
        self.dec("A3")["rules"].extend([
            {"id": "A3.10", "text": "Ten.", "area": "world", "kind": "taste", "status": "active"},
            {"id": "A3.9", "text": "Nine.", "area": "world", "kind": "taste", "status": "active"}])
        code, out1, _ = self.run_check("holds")
        self.assertEqual(code, 0, out1)
        a = self.read("docs/decisions/holds/world.md")
        _, out2, _ = self.run_check("holds")
        self.assertEqual(out1, out2)
        self.assertEqual(a, self.read("docs/decisions/holds/world.md"))
        self.assertLess(a.index("A3.2"), a.index("A3.9"))
        self.assertLess(a.index("A3.9"), a.index("A3.10"))
        combat = self.read("docs/decisions/holds/combat.md")
        self.assertIn("- A1.1 [number] Each generation starts with 3 allies. values={\"allies\": 3} (check: test tests/test_pack.c)", combat)
        self.assertNotIn("A2.1", combat)  # replaced rules are not holds
        self.assertIn("A2.2", combat)
        self.assertNotIn("A5.1", "".join(self.read("docs/decisions/holds/" + f)
                                         for f in os.listdir(os.path.join(self.root, "docs/decisions/holds"))))

    def test_coverage_deterministic(self):
        code, out1, _ = self.run_check("coverage")
        self.assertEqual(code, 0, out1)
        a = self.read("docs/decisions/COVERAGE.md")
        self.run_check("coverage")
        self.assertEqual(a, self.read("docs/decisions/COVERAGE.md"))
        self.assertIn("| combat | 4 | 1 | 0 | 3 |", a)
        self.assertIn("| look | 1 | 0 | 1 | 0 |", a)
        self.assertIn("1 of 4 (25.0%)", a)  # A1.1 test; A1.2, A2.2, A3.1 number/behaviour; A3.2 is taste
        self.assertIn("- A1.2 [combat, behaviour] The pack follows the leader.", a)
        self.assertIn("- A3.1 [combat, number] Spit range is 6 m.", a)
        self.assertNotIn("A3.2 [world, taste]", a)


class OwnerMarksTests(Case):
    def marks(self, d):
        p = os.path.join(self.tmp, "rule_checks.json")
        with open(p, "w") as fh:
            json.dump(d, fh)
        return p

    def test_round_trip(self):
        self.write_reg()
        rid = next(r["id"] for d in self.reg for r in d["rules"] if r["status"] == "active")
        other = next(r["id"] for d in self.reg for r in d["rules"] if r["status"] == "active" and r["id"] != rid)
        m = self.marks({rid: {"mark": "holds", "date": "2026-12-06", "build": "abc1234"},
                        other: {"mark": "no", "date": "2026-12-06", "build": "abc1234"}, "A999.1": {"mark": "holds"}})
        before = open(self.regpath).read()
        code, out, _ = self.run_check("owner-marks", m)
        self.assertEqual(code, 0, out)
        self.assertIn("DOES NOT HOLD (1", out)
        self.assertIn("skipped", out)
        after = json.load(open(self.regpath))
        r = next(r for d in after for r in d["rules"] if r["id"] == rid)
        self.assertEqual(r["check"], {"type": "owner", "ref": "", "note": "live 2026-12-06 abc1234"})
        o = next(r for d in after for r in d["rules"] if r["id"] == other)
        self.assertEqual(o["check"], next(r for d in self.reg for r in d["rules"] if r["id"] == other)["check"])
        self.assertTrue(open(self.regpath).read().endswith("]\n"))
        self.assertNotEqual(before, open(self.regpath).read())
        # the register still passes the checker
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)

    def test_beat_marks(self):
        """A beat card's mark (beat_checks.json) speaks for the rules it certifies: holds sets their check and names the beat and look; no is listed; an empty list is skipped."""
        self.write_reg()
        ids = [r["id"] for d in self.reg for r in d["rules"] if r["status"] == "active"]
        m = self.marks({"windup": {"mark": "holds", "variant": "crouch", "date": "2026-12-07", "build": "abc1234", "rules": [ids[0]]},
                        "lunge": {"mark": "no", "variant": "straight", "date": "2026-12-07", "build": "abc1234", "rules": [ids[1]]},
                        "nothing": {"mark": "holds", "rules": []}})
        code, out, _ = self.run_check("owner-marks", m)
        self.assertEqual(code, 0, out)
        self.assertIn("now checked by the owner: %s" % ids[0], out)
        self.assertIn("DOES NOT HOLD (1", out)
        self.assertIn("nothing", out)
        after = json.load(open(self.regpath))
        r = next(r for d in after for r in d["rules"] if r["id"] == ids[0])
        self.assertEqual(r["check"], {"type": "owner", "ref": "", "note": "live 2026-12-07 abc1234 beat windup crouch"})
        code, out, _ = self.run_check()
        self.assertEqual(code, 0, out)

    def test_bad_file(self):
        code, _, err = self.run_check("owner-marks", os.path.join(self.tmp, "none.json"))
        self.assertEqual(code, 2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
