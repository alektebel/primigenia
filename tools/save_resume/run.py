#!/usr/bin/env python3
"""Save, kill, resume (docs/briefs/save-resume.md, godot/game/tests/save_resume_test.gd).
  run.py cases [name ...]     the hard cases
  run.py hammer              60 kills of a program that only saves
  run.py trip [--draws 6]     the round trip: 5 seeds x draws, a kill in each of the six tasks, against the same seeds uninterrupted
Uses `godot` from PATH; user data stays in build/save-resume. Kills only the processes it started, by their pid, with SIGKILL."""
import json, os, random, shutil, signal, subprocess, sys, threading, time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "save-resume")
CASES = ["chase", "egg_ground", "fight", "gave_up", "reed", "song", "sent_home", "pack_full", "creator", "repaint", "reshape", "hatch", "dead", "lost", "giant", "endcard", "free", "night", "menu", "quit", "held"]
SEEDS = [1, 2, 7, 13, 42]


def godot(d, name, *args):
    """A run the system took (a signal that is not ours, or the time limit) says nothing about the game: once more, from the same files."""
    keep = d + ".before"
    shutil.rmtree(keep, ignore_errors=True)
    shutil.copytree(d, keep)
    rc, lines = once(d, name, *args)
    if rc == "timeout" or (isinstance(rc, int) and rc < 0):
        print("  %s %s: %s, once more" % (os.path.basename(d), name, rc), flush=True)
        os.replace(os.path.join(d, name + ".log"), os.path.join(OUT, os.path.basename(d) + "-" + name + ".taken.log"))
        time.sleep(60)
        shutil.rmtree(d)
        shutil.copytree(keep, d)
        rc, lines = once(d, name, *args)
    shutil.rmtree(keep, ignore_errors=True)
    return rc, lines


def room():
    """Not on a machine that is out of memory: waits for 4 GB."""
    while int(next(l for l in open("/proc/meminfo") if l.startswith("MemAvailable")).split()[1]) < 4 << 20:
        time.sleep(20)


def once(d, name, *args, limit=3300):
    """Runs one process; kills it with SIGKILL when it says READY (a line, never a time). Returns (rc or 'killed', its lines)."""
    room()
    env = dict(os.environ, CPORE_TEST="1", XDG_DATA_HOME=os.path.join(OUT, "data"), XDG_CONFIG_HOME=os.path.join(OUT, "data"))
    cmd = ["nice", "-n", "10", "godot", "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", os.path.join(ROOT, "godot"),
           "--script", "res://game/tests/save_resume_test.gd", "--", "dir=" + d, *args]
    lines, late = [], threading.Event()
    with open(os.path.join(d, name + ".log"), "w", buffering=1) as log:
        p = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")

        def too_long():
            late.set()
            p.kill()
        clock = threading.Timer(limit, too_long)
        clock.start()
        try:
            for line in p.stdout:
                log.write(line)
                lines.append(line.rstrip())
                if line.startswith("READY"):
                    p.kill()                        # SIGKILL. nice and the guard exec: this pid is the game's
                    p.wait()
                    return "killed", lines
            rc = p.wait()
            return ("timeout" if late.is_set() else rc), lines
        finally:
            clock.cancel()


def fresh(name):
    d = os.path.join(OUT, name)
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d)
    return d


def fails(lines):
    return [l for l in lines if l.startswith("FAIL")]


def case(name):
    d = fresh("case-" + name)
    rc, a = godot(d, "save", "phase=save", "case=" + name, "seed=1", "order=friend_first")
    if rc != "killed":
        return name, False, ["not saved: rc %s" % rc] + fails(a)[:4]
    rc, b = godot(d, "resume", "phase=resume", "case=" + name, "seed=1", "order=friend_first")
    bad = fails(a) + fails(b)
    return name, rc == 0 and not bad, ["rc %s" % rc][:rc != 0] + bad[:6] or [l for l in b if l.startswith("END")]


def end_of(lines):
    return next((json.loads(l[4:]) for l in lines if l.startswith("END ")), None)


def trip(seed, draw):
    order = ["friend_first", "nest_first"][draw % 2]
    rng = random.Random(seed * 1000 + draw)
    d = fresh("trip-%d-%d" % (seed, draw))
    kills = []
    for leg in range(6):
        rc, l = godot(d, "leg%d" % leg, "phase=leg", "leg=%d" % leg, "draw=%.3f" % rng.random(), "seed=%d" % seed, "order=" + order)
        if rc != "killed":
            return {"seed": seed, "draw": draw, "order": order, "ok": False, "why": "leg %d: rc %s %s" % (leg, rc, fails(l)[:3]), "kills": kills}
        kills.append(json.loads(next(x for x in l if x.startswith("READY")).split(" ", 4)[4]))
        kills[-1]["from"] = int(next(x for x in l if x.startswith("LEG")).split("tick=")[1].split()[0])
        if fails(l):
            return {"seed": seed, "draw": draw, "order": order, "ok": False, "why": str(fails(l)[:3]), "kills": kills}
    rc, l = godot(d, "leg6", "phase=leg", "leg=6", "seed=%d" % seed, "order=" + order)
    return {"seed": seed, "draw": draw, "order": order, "ok": rc == 0 and end_of(l) is not None, "why": str(fails(l)[:3]), "kills": kills, "end": end_of(l)}


def plain(seed, order):
    d = fresh("plain-%d-%s" % (seed, order))
    rc, l = godot(d, "plain", "phase=leg", "leg=6", "seed=%d" % seed, "order=" + order)
    return {"seed": seed, "order": order, "plain": True, "ok": rc == 0, "why": str(fails(l)[:3]), "end": end_of(l)}


def hammer(kills=60):
    """Kills a program that does nothing but save, at random moments; the next one must find its last finished save."""
    d, rng, found = fresh("hammer"), random.Random(1), []
    for k in range(kills):
        env = dict(os.environ, CPORE_TEST="1", XDG_DATA_HOME=os.path.join(OUT, "data"), XDG_CONFIG_HOME=os.path.join(OUT, "data"))
        p = subprocess.Popen(["nice", "-n", "10", "godot", "--headless", "--audio-driver", "Dummy", "--path", os.path.join(ROOT, "godot"),
                              "--script", "res://game/tests/save_slot_test.gd", "--", "hammer=" + d], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        for line in p.stdout:
            if line.startswith("FAIL"):
                print(line)
                p.wait()
                return 1
            if line.startswith("HAMMER"):
                found.append(line.strip())
                time.sleep(rng.uniform(0.05, 0.4))
                os.kill(p.pid, signal.SIGKILL)
                break
        p.wait()
    print(found[-1], "after %d kills" % len(found))
    return 0 if len(found) == kills else 1


def main():
    os.makedirs(OUT, exist_ok=True)
    what, rest = sys.argv[1], sys.argv[2:]
    bad = 0
    if what == "hammer":
        return hammer()
    with ThreadPoolExecutor(int(os.environ.get("SAVE_RESUME_JOBS", "1"))) as ex:
        if what == "cases":
            for name, ok, why in ex.map(case, rest or CASES):
                bad += not ok
                print("%-10s %s  %s" % (name, "pass" if ok else "FAIL", "; ".join(why)), flush=True)
        else:
            draws = int(rest[1]) if rest[:1] == ["--draws"] else 6
            path, had = os.path.join(OUT, "trip.jsonl"), set()
            if "--more" in rest and os.path.exists(path):          # go on after an interruption
                had = {(r["seed"], r.get("draw", r["order"])) for r in map(json.loads, open(path))}
            plan = [(plain, s, o) for s in SEEDS for o in ("friend_first", "nest_first")] + [(trip, s, k) for k in range(draws) for s in SEEDS]
            jobs = [ex.submit(f, s, k) for f, s, k in plan if (s, k) not in had]
            with open(path, "a" if had else "w") as f:
                for j in jobs:
                    r = j.result()
                    bad += not r["ok"]
                    f.write(json.dumps(r) + "\n")
                    f.flush()
                    print(json.dumps({k: v for k, v in r.items() if k != "kills"}), flush=True)
    print("save-resume %s: %d failures" % (what, bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
