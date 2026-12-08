#!/usr/bin/env python3
"""Proof of the movement-eval gate (make movement-eval-gate-test; about 3 minutes, not part of `make test`).
 (a) an unchanged tree passes the quick gate against the committed baseline
 (b) a planted rig regression (MOTION_EVAL_PLANT: the first foot of zoo:hero sunk 6 cm) fails, and the right case is listed
 (c) touching a protected file fails with the distinct RULER CHANGED message (no run needed)
 (d) the lock: a live lock refuses a second run, a stale lock is reported and taken over, nothing is killed
 (e) a failing gate refuses --accept without --force
 This branch changes the eval itself, so (a), (b), (e) pass --eval-change; (c) does not."""
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
GATE = os.path.join(HERE, "eval_gate.py")
sys.path.insert(0, HERE)
fails = 0


def check(ok, what, detail=""):
    global fails
    print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "\n" + detail))
    fails += 0 if ok else 1


def gate(*args, env=None):
    e = dict(os.environ)
    if env:
        e.update(env)
    p = subprocess.run([sys.executable, GATE, "--quick", "--sheets", "0"] + list(args), cwd=ROOT, env=e, text=True, capture_output=True)
    return p.returncode, p.stdout + p.stderr


# (f) the newly-broken list prints and sorts (it crashed on n[5] with a FAIL verdict, 2026-12-07): no run needed
import eval_gate  # noqa: E402
import io  # noqa: E402
import contextlib  # noqa: E402
_v = lambda frames, first: {"frames": frames, "worst": 1.5, "first": first}  # noqa: E731
_newly = [("b", "zoo:hero", "fight_dodge", "face_foe", _v(9, 90)), ("a", "zoo:mite", "flat_walk", "foot_slide", _v(4, 12)), ("b", "zoo:hero", "fight_dodge", "leg_in_body", _v(30, 201))]
_buf = io.StringIO()
try:
    with contextlib.redirect_stdout(_buf):
        eval_gate.print_newly(_newly)
    _order = [(n[0], n[3]) for n in eval_gate.sorted_newly(_newly)]
    check("Newly broken" in _buf.getvalue() and "zoo:hero fight_dodge face_foe: 9 frames" in _buf.getvalue() and "--zoo-case=" in _buf.getvalue()
          and _order == [("a", "foot_slide"), ("b", "leg_in_body"), ("b", "face_foe")], "(f) a newly-broken list prints and sorts by set, then frames", _buf.getvalue() + str(_order))
except Exception as e:  # noqa: BLE001
    check(False, "(f) a newly-broken list prints and sorts by set, then frames", repr(e))
if "--fast" in sys.argv:
    print("%d failures" % fails)
    sys.exit(1 if fails else 0)
t0 = time.time()
rc, out = gate("--eval-change")
check(rc == 0 and "GATE PASS" in out.split("\n")[0] + out.split("\n")[1] if rc == 0 else False, "(a) unchanged tree: quick gate passes", out[-1500:])
rc, out = gate("--eval-change", env={"MOTION_EVAL_PLANT": "foot_down|0.06|zoo:hero"})
check(rc == 1 and "GATE FAIL" in out and "zoo:hero" in out and "foot_under" in out and "--zoo-case=zoo-hero:" in out,
      "(b) planted foot offset on zoo:hero fails and lists zoo:hero with foot_under and a replay command", out[-2000:])
check("zoo:mite" not in out.split("Newly broken")[-1], "(b) the cases of other bodies are not listed", out[-1500:])
rc, out2 = gate("--eval-change", "--no-run", "--accept")
check(rc == 1 and "ACCEPT REFUSED" in out2, "(e) a failing gate refuses --accept without --force", out2[-800:])
# (c) a protected file touched, no flag
path = os.path.join(ROOT, "godot", "devtools", "zoo", "motion_courses.gd")
orig = open(path).read()
try:
    open(path, "a").write("\n# gate test: a threshold nudged\n")
    rc, out = gate("--base", "HEAD")
    check(rc == 1 and "RULER CHANGED" in out and "motion_courses.gd" in out, "(c) a protected file in the diff fails with RULER CHANGED", out[-800:])
finally:
    open(path, "w").write(orig)
# (d) the lock
import eval_lock  # noqa: E402
lock = eval_lock.LOCK
saved = open(lock).read() if os.path.exists(lock) else None
try:
    os.makedirs(os.path.dirname(lock), exist_ok=True)
    open(lock, "w").write('{"pid": %d, "label": "other", "started": "now"}' % os.getppid())
    p = subprocess.run([sys.executable, os.path.join(HERE, "motion_eval.py"), "run", "--label", "lock-test", "--quick", "--courses", "flat_walk"], cwd=ROOT, text=True, capture_output=True)
    check(p.returncode == 1 and "LOCKED" in p.stderr, "(d) a live lock refuses a second run and names the pid", p.stderr)
    open(lock, "w").write('{"pid": 2147483000, "label": "dead", "started": "then"}')
    p = subprocess.run([sys.executable, "-c", "import sys; sys.path.insert(0, %r); import eval_lock; eval_lock.acquire('x'); eval_lock.release()" % HERE], capture_output=True, text=True)
    check(p.returncode == 0 and "stale lock" in p.stderr, "(d) a stale lock is reported and taken over (no process is killed)", p.stderr)
finally:
    if saved is not None:
        open(lock, "w").write(saved)
    elif os.path.exists(lock):
        os.remove(lock)
print("%d failures, %.0f s" % (fails, time.time() - t0))
sys.exit(1 if fails else 0)
