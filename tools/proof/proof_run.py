#!/usr/bin/env python3
"""`make proof`: parts 3 to 5 of docs/briefs/prologue-proof.md. Fails (exit 1) on any violation.
  1. the model with the herd left alone, DNA need 60 (the core's value) and 100: no dead end, no stuck task, the invariants          (must PASS)
  2. the model with the herd harmed (A243.1: a dead leader, dead or attacked friends, too few grazers, all DNA spent): no dead end, no stuck task (must PASS)
  3. each old rule on its own (egg-in-mound, leader, ritual, walk-in): must FAIL, with the shortest path printed       (must FAIL)
  4. the real core, transition by transition (build/prologue_tie), fed back through the model                          (must agree)
  5. the quest conditions (quest.gd) against the model's table                                                          (must agree)
  EV-3, started first in a second process (the machine has two cores):
  6. the nest editor's screen, the composite prologue x editor, save / continue (tools/proof/editor_model.py)            (must PASS)
  7. its four known bugs (esc-keeps-editing, done-offers-refused-evolve, own-follows-body, flag-in-memory)               (must FAIL)
  8. the real core's editor, case by case (build/editor_tie) fed back through the model                                  (must agree)
  9. the real editor's keys and mouse against the screen table (editor_screen_tie.gd)                                    (must agree)
 10. the real Scenario save, a new process, Continue (save_continue_tie.gd via save_continue_run.py)                     (must agree)
"""
import subprocess, sys, os, io, contextlib
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
import prologue_model as m

tie_bin = sys.argv[1] if len(sys.argv) > 1 else "build/prologue_tie"
editor_tie_bin = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(tie_bin), "editor_tie")
bad = []
root = os.path.abspath(os.path.join(here, "..", ".."))
build = os.path.dirname(os.path.abspath(tie_bin))
editor_py = os.path.join(here, "editor_model.py")
# EV-3: the editor / save models take about a minute alone; start them now so that they run beside the prologue model.
ed_main = subprocess.Popen(["nice", "-n", "10", sys.executable, editor_py], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

print("== 1. the model, the herd left alone ==")
for need in sorted({m.NEED, 100}, reverse=True):   # the core's value, and the old 100 as a stricter regression
    m.NEED_CAP[0] = max(need, m.NEED)
    ok, n, e, *_ = m.run(m.Rules(need=need, harm=False, spend=False), f"need {need}")
    if not ok:
        bad.append(f"properties failed with need {need}")
m.NEED_CAP[0] = m.NEED

print("\n== 2. the model, the herd harmed (a grazer or the leader dies, a friend is lost or attacked, all the DNA spent) ==")
ok, n, e, dead, stuck, states, parent = m.run(m.herd_rules(None, spend=True), "herd harmed")
if not ok:
    bad.append("with the herd harmed the model has a dead end or a stuck task (A243.1 is meant to remove them)")

print("\n== 2b. the reed ritual (A243.1 reeds), its own small model ==")
if not m.run_reeds():
    bad.append("the reed ritual has a dead end")

print("\n== 3. the old rules, one switch each: the model must fail ==")
for bug, harm in (("egg-in-mound", False), ("leader", True), ("ritual", True), ("walk-in", True)):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        okb, *_ = m.run(m.herd_rules(bug, harm=harm), "old rule " + bug)
    out = buf.getvalue()
    print(out, end="")
    if okb or "SHORTEST PATH TO A DEAD END" not in out:
        bad.append("the old rule '%s' did not fail: the model cannot catch it" % bug)
    else:
        print("  -> as required, the old rule '%s' (%s) FAILS and the path is printed above" % (bug, m.BUGS[bug]))

buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    okr = m.run_reeds(regrow=False, label="old rule reed")
out = buf.getvalue()
print(out, end="")
if okr or "SHORTEST PATH TO A DEAD END" not in out:
    bad.append("the old rule 'reed' did not fail: the model cannot catch it")
else:
    print("  -> as required, the old rule 'reed' (%s) FAILS and the path is printed above" % m.BUGS["reed"])

print("\n== 4. the real core, transition by transition ==")
r = subprocess.run([tie_bin], capture_output=True, text=True)
sys.stdout.write("\n".join(l for l in r.stdout.splitlines() if not l.startswith(("TIE ", "RTIE "))) + "\n")
if r.returncode != 0:
    bad.append("the real-core test failed: " + r.stdout[-300:])
tie_file = os.path.join(os.path.dirname(tie_bin), "prologue_tie.txt")
open(tie_file, "w").write(r.stdout)
if not m.check_tie(m.herd_rules(None, spend=True), tie_file):
    bad.append("the real core disagrees with the model")
if not m.check_reed_tie(tie_file):
    bad.append("the real core disagrees with the reed model")
fixed = [l for l in r.stdout.splitlines() if l.startswith("FIXED")]
if len(fixed) < 4:
    bad.append("expected the three herd findings of EV-1 (leader, ritual limit, too few grazers) to be shown fixed on the real core")

print("\n== 5. the quest conditions (quest.gd), real GDScript against the model's table ==")
import json
table = os.path.join(os.path.dirname(tie_bin), "prologue_quest_table.json")
json.dump(m.quest_table(), open(table, "w"))
godot = os.environ.get("GODOT", "godot")
env = dict(os.environ, XDG_DATA_HOME=os.path.join(os.path.dirname(tie_bin), "xdg"), XDG_CONFIG_HOME=os.path.join(os.path.dirname(tie_bin), "xdgc"))
g = subprocess.run(["nice", "-n", "10", "timeout", "120", godot, "--headless", "--audio-driver", "Dummy", "--path", "godot", "--script",
                    "res://game/tests/prologue_quest_tie.gd", "--", "table=" + os.path.abspath(table)], capture_output=True, text=True, env=env)
print("\n".join(l for l in g.stdout.splitlines() if l.startswith(("quest-tie", "FAIL"))))
if g.returncode != 0 or ", 0 failures" not in g.stdout:
    bad.append("quest.gd disagrees with the model's condition table (or the Godot run failed)")

print("\n== 6. EV-3: the nest editor's screen, the composite prologue x editor, save / continue (tools/proof/editor_model.py, DNA need 60) ==")
out6 = ed_main.communicate()[0]
print("\n".join(l for l in out6.splitlines() if l.startswith(("[", "RESULT"))))
if ed_main.returncode != 0 or "RESULT: all properties hold" not in out6 or "PROVED" not in out6:
    bad.append("the editor / save-continue model has a violated property")

print("\n== 7. EV-3: the known bugs, one switch each: the model must fail ==")
for b in ("esc-keeps-editing", "done-offers-refused-evolve", "own-follows-body", "flag-in-memory"):
    r7 = subprocess.run([sys.executable, editor_py, "--bug=" + b], capture_output=True, text=True)
    failed = [l for l in r7.stdout.splitlines() if "FAILED" in l]
    if "RESULT: PROPERTY VIOLATED" not in r7.stdout or not failed:
        bad.append("the editor bug '%s' did not fail: the model cannot catch it" % b)
    else:
        print("  -> as required, '%s' FAILS: %s" % (b, failed[0].strip()[:150]))

print("\n== 8. EV-3: the real core's editor, case by case (build/editor_tie) ==")
r8 = subprocess.run([editor_tie_bin], capture_output=True, text=True)
print("\n".join(l for l in r8.stdout.splitlines() if l.startswith(("TIECONST", "TIE-DONE"))))
etie = os.path.join(build, "editor_tie.txt")
open(etie, "w").write(r8.stdout)
if r8.returncode != 0:
    bad.append("the real-core editor test failed: " + r8.stdout[-300:])
r8b = subprocess.run([sys.executable, editor_py, "--check-tie", etie], capture_output=True, text=True)
print(r8b.stdout.strip())
if r8b.returncode != 0:
    bad.append("the real core's editor disagrees with the model")

print("\n== 9. EV-3: the real editor (studio.gd), keys and mouse, against the model's screen table ==")
stable = os.path.join(build, "editor_screen_table.json")
subprocess.run([sys.executable, editor_py, "--screen-table", stable], check=True)
g9 = subprocess.run(["nice", "-n", "10", "timeout", "300", godot, "--headless", "--audio-driver", "Dummy", "--path", "godot", "--script",
                     "res://game/tests/editor_screen_tie.gd", "--", "table=" + os.path.abspath(stable)], capture_output=True, text=True, env=env)
print("\n".join(l for l in g9.stdout.splitlines() if l.startswith(("editor-screen-tie", "FAIL"))))
if g9.returncode != 0 or ", 0 failures" not in g9.stdout:
    bad.append("studio.gd disagrees with the model's screen table (or the Godot run failed)")

print("\n== 10. EV-3: the real Scenario save, restart the process, Continue (save_continue_run.py) ==")
r10 = subprocess.run([sys.executable, os.path.join(here, "save_continue_run.py")], capture_output=True, text=True)
print(r10.stdout.strip())
if r10.returncode != 0:
    bad.append("save / continue: the continued game differs from the saved one (or the Godot run failed)")

print()
if bad:
    print("PROOF FAILED:")
    for b in bad:
        print("  -", b)
    sys.exit(1)
print("PROOF OK: properties hold in the model (herd left alone, the core value and the old 100); the old rule is caught; the real core agrees with every tied transition")
