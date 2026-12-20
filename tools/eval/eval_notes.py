#!/usr/bin/env python3
"""EV-1 eval-notes: replay the owner's saved notes against a rule table (tools/eval/notes_rules.json).

  python3 tools/eval/eval_notes.py [NOTES_DIR]        (default ~/.local/share/primigenia/feedback/notes)

Each note folder holds scenario.json + scenario.cpstate (a saved world). A rule says what must hold in that world. The notes themselves are never committed;
QA-2: every rule also runs with no note at all, on a situation authored at the current snapshot version (the owner's old saves cannot load: snapshots have no
migration, and a cloud machine cannot read his files). A SKIP is never a pass: it prints loudly and the exit code is 2 (1 on a FAIL), unless --allow-skip.
"""
import json, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def find_note(base, short):
    for sub in sorted(os.listdir(base)):
        parts = sub.split("-")
        if len(parts) >= 2 and parts[1] == short and os.path.isdir(os.path.join(base, sub)):
            return os.path.join(base, sub)
    return None


def godot(args, tmp, timeout=600):
    env = dict(os.environ, XDG_DATA_HOME=os.path.join(tmp, "xdg"), XDG_CONFIG_HOME=os.path.join(tmp, "xdgc"), LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", str(timeout), os.environ.get("GODOT", "godot"), "--headless", "--audio-driver", "Dummy", "--path", os.path.join(ROOT, "godot")] + args
    p = subprocess.run(cmd, capture_output=True, text=True, env=env)
    return p.returncode, p.stdout + p.stderr


def main():
    args = [a for a in sys.argv[1:] if a != "--allow-skip"]
    allow_skip = "--allow-skip" in sys.argv[1:]
    base = os.path.expanduser(args[0] if args and args[0] else "~/.local/share/primigenia/feedback/notes")
    rules = json.load(open(os.path.join(ROOT, "tools", "eval", "notes_rules.json")))["rules"]
    print("eval-notes: notes in %s, %d rules (tools/eval/notes_rules.json)" % (base, len(rules)))
    if not os.path.isdir(base):
        print("note: the notes directory does not exist; the rules run on their authored situations (the notes are the owner's and are never committed)")
    tmp = tempfile.mkdtemp(prefix="evnotes")
    rows, bad = [], 0
    for r in rules:
        d = find_note(base, r["note"]) if os.path.isdir(base) else None
        if d is None and not r.get("authored", False):
            rows.append((r["note"], r["rule"], "SKIP", "no note with that time in %s" % base))
            continue
        if r["type"] == "godot-suite":
            if not os.path.exists(os.path.join(ROOT, r["needs_file"])):
                rows.append((r["note"], r["rule"], "SKIP", "%s is missing" % r["needs_file"]))
                continue
            rc, out = godot(["--fixed-fps", "60", "--script", "res://game/tests/run_m0_tests.gd", "--", "only=" + r["only"]], tmp)
            last = [l for l in out.splitlines() if l.startswith("M0 tests:")]
            if rc == 0 and last and last[-1].endswith(" 0 failures"):
                rows.append((r["note"], r["rule"], "PASS", last[-1]))
            else:
                rows.append((r["note"], r["rule"], "FAIL", (last[-1] if last else "exit %d" % rc) + "; " + "; ".join(l.strip() for l in out.splitlines() if "FAIL" in l)[:250]))
                bad += 1
            continue
        if r["type"] == "skip-unless":
            if not os.path.exists(os.path.join(ROOT, r["needs_file"])):
                rows.append((r["note"], r["rule"], "SKIP", "the branch with the check is not merged here (%s is missing)" % r["needs_file"]))
            else:
                rows.append((r["note"], r["rule"], "SKIP", "the check exists (%s) but eval-notes has no runner for it yet" % r["needs_file"]))
            continue
        if r["type"] == "godot-rule":
            rc, out = godot(["--script", "res://game/tests/prologue_notes.gd", "--", "rule=" + r["rule"], "dir=" + (d or "")], tmp)
            line = [l for l in out.splitlines() if l.startswith("NOTE ")]
            if not line:
                rows.append((r["note"], r["rule"], "FAIL", "the Godot run printed no result (exit %d): %s" % (rc, out.strip().splitlines()[-1] if out.strip() else "")))
                bad += 1
                continue
            parts = line[-1].split(" ", 3)
            rows.append((r["note"], r["rule"], parts[2], parts[3] if len(parts) > 3 else ""))
            bad += parts[2] == "FAIL"
        elif r["type"] == "godot-script":
            extra = [] if r.get("authored", False) else [os.path.join(d, "scenario.json")]
            rc, out = godot(["--headless", "--fixed-fps", "60", "--script", r["script"]] + (["--"] + extra if extra else []), tmp)
            if "skip" in out.lower() and r["pass_text"] not in out:
                rows.append((r["note"], r["rule"], "SKIP", "the script skipped"))
            elif rc == 0 and r["pass_text"] in out:
                rows.append((r["note"], r["rule"], "PASS", [l for l in out.splitlines() if "failures" in l][-1].strip()))
            else:
                rows.append((r["note"], r["rule"], "FAIL", "; ".join(l.strip() for l in out.splitlines() if "FAIL" in l or "failures" in l)[:300] or "exit %d" % rc))
                bad += 1
    print("")
    print("| note | rule | result | detail |")
    print("|---|---|---|---|")
    for n, ru, res, why in rows:
        print("| %s | %s | %s | %s |" % (n, ru, res, why))
    print("")
    skipped = sum(1 for x in rows if x[2] == "SKIP")
    verdict = "FAILED" if bad else ("INCOMPLETE: %d rule(s) SKIPPED, a skip is not a pass" % skipped if skipped and not allow_skip else "OK")
    print("EVAL-NOTES %s (%d pass, %d fail, %d skipped)" % (verdict, sum(1 for x in rows if x[2] == "PASS"), bad, skipped))
    return 1 if bad else (2 if skipped and not allow_skip else 0)


sys.exit(main())
