#!/usr/bin/env python3
"""EV-3 part 2 tie: run godot/game/tests/save_continue_tie.gd twice, as two processes (save, then Continue). Exit 1 on any difference."""
import os, subprocess, shutil, sys
root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
out = os.path.join(root, "build", "savetie")
shutil.rmtree(out, ignore_errors=True)
env = dict(os.environ, XDG_DATA_HOME=os.path.join(root, "build", "xdg"), XDG_CONFIG_HOME=os.path.join(root, "build", "xdgc"))
godot = os.environ.get("GODOT", "godot")
bad = False
for phase in ("save", "load"):
    r = subprocess.run(["nice", "-n", "10", "timeout", "900", godot, "--headless", "--audio-driver", "Dummy", "--path", os.path.join(root, "godot"), "--script",
                        "res://game/tests/save_continue_tie.gd", "--", "phase=" + phase, "dir=" + out], capture_output=True, text=True, env=env)
    for l in (r.stdout + r.stderr).splitlines():
        if l.startswith(("SAVETIE", "save phase", "save-continue-tie", "FAIL", "  ")):
            print(l)
    if r.returncode != 0:
        bad = True
sys.exit(1 if bad else 0)
