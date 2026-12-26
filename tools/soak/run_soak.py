#!/usr/bin/env python3
"""Sequential soak driver (one Godot at a time). usage: run_soak.py GROUP...   groups: goals firststeps goals10 saveload savetie idle
Run from anywhere; uses <repo>/build/guard/godot (user data isolated in <repo>/build/user). Appends one record per run to build/soak/runs.jsonl."""
import gzip, json, os, re, shutil, subprocess, sys, time

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = W + "/build/soak"
ENV = dict(os.environ, PATH=W + "/build/guard:" + os.environ["PATH"], XDG_DATA_HOME=W + "/build/user/data",
           XDG_CONFIG_HOME=W + "/build/user/config", XDG_CACHE_HOME=W + "/build/user/cache", LIBGL_ALWAYS_SOFTWARE="1")
NOISE = re.compile(r"at exit|leaked|still in use|Pages in use exist")

def run(group, name, script, args, limit, extra=()):
    free = shutil.disk_usage("/home").free / 1e9
    if free < 12:
        print("STOP: under 12 GB free", free, flush=True); sys.exit(2)
    cmd = ["timeout", "-k", "20", str(limit), "nice", "-n", "10", "godot", "--headless", "--audio-driver", "Dummy", *extra,
           "--fixed-fps", "60", "--path", W + "/godot", "--script", "res://game/tests/" + script, "--", *args]
    log = f"{OUT}/logs/{group}-{name}.log"
    t0 = time.time()
    with open(log, "wb") as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=ENV, cwd=W)
        open(OUT + "/child.pid", "w").write(str(p.pid))
        _, st, ru = os.wait4(p.pid, 0)
    code = os.waitstatus_to_exitcode(st)
    text = open(log, errors="replace").read()
    lines = text.splitlines()
    issues = {}
    for i, l in enumerate(lines):
        if re.match(r"\s*(ERROR|SCRIPT ERROR|WARNING|USER ERROR|USER WARNING|FAIL)\b", l) or "handle_crash" in l or "Program crashed" in l:
            k = re.sub(r"\d+", "N", l.strip())[:240]
            if i + 1 < len(lines) and lines[i + 1].strip().startswith("at:") and not NOISE.search(l):
                k += " | " + lines[i + 1].strip()[:160]
            issues[k] = issues.get(k, 0) + 1
    soak = None
    for l in lines:
        if l.startswith("SOAK "):
            soak = json.loads(l[5:])
    rec = {"group": group, "name": name, "cmd": " ".join(cmd), "exit": code, "wall": round(time.time() - t0, 1), "rss_mb": round(ru.ru_maxrss / 1024),
           "issues": issues, "soak": soak, "log": log + ".gz", "keep": [l for l in lines if re.match(r"(first loop e2e:|goals seed=|SAVETIE|save-continue|first_steps )", l)][:20]}
    if code != 0 or "handle_crash" in text:
        rec["tail"] = lines[-40:]
    with open(log, "rb") as a, gzip.open(log + ".gz", "wb") as b:
        shutil.copyfileobj(a, b)
    os.remove(log)
    with open(OUT + "/runs.jsonl", "a") as f:
        f.write(json.dumps(rec) + "\n")
    dirty = subprocess.run(["git", "-C", W, "status", "--porcelain", "--", "godot/scenarios"], capture_output=True, text=True).stdout.strip()
    if dirty:
        print("SCENARIOS TOUCHED, restoring:", dirty, flush=True)
        subprocess.run(["git", "-C", W, "checkout", "--", "godot/scenarios"])
    print(f"{time.strftime('%H:%M:%S')} {group} {name} exit={code} wall={rec['wall']} rss={rec['rss_mb']} free={free:.0f}G", flush=True)

def goals():
    for s in range(1, 51):
        for o in ("friend_first", "nest_first"):
            run("goals", f"{s}-{o}", "soak_goals.gd", [f"seed={s}", f"order={o}"], 900)

def firststeps():
    for i in range(30):
        s = (1, 7, 42)[i % 3]
        run("firststeps", f"{i:02d}-seed{s}", "first_steps_test.gd", [f"seed={s}", "mode=follow"], 900)

def goals10():
    for i in range(10):
        o = ("friend_first", "nest_first")[i % 2]
        s = (1, 7, 42)[i % 3]
        run("goals10", f"{i:02d}-seed{s}-{o}", "goals_test.gd", [f"seed={s}", f"order={o}"], 900)

def saveload():
    for s in range(1, 11):
        o = ("friend_first", "nest_first")[s % 2]
        run("saveload", f"{s}-{o}", "soak_goals.gd", [f"seed={s}", f"order={o}", "saveload"], 1200)

def savetie():
    for s in range(1, 11):
        d = f"{OUT}/savetie/{s}"
        shutil.rmtree(d, ignore_errors=True)
        for ph in ("save", "load"):
            run("savetie", f"{s}-{ph}", "soak_save_tie.gd", [f"phase={ph}", f"dir={d}", f"seed={s}"], 600)

def idle():
    for s in (1, 7, 13, 29, 42):
        run("idle", f"{s}", "soak_idle.gd", [f"seed={s}"], 2400)

# the reduced second soak (15c93c15: the end card comes after the giant step; `meet` is the bot that ambushes the scout)
def goals25(extra=(), group="goals25"):
    for s in range(1, 26):
        for o in ("friend_first", "nest_first"):
            run(group, f"{s}-{o}", "soak_goals.gd", [f"seed={s}", f"order={o}", *extra], 900)

def meet25():
    goals25(("meet",), "meet25")

def firststeps15():
    for i in range(15):
        s = (1, 7, 42)[i % 3]
        run("firststeps15", f"{i:02d}-seed{s}", "first_steps_test.gd", [f"seed={s}", "mode=follow"], 900)

def idle3():
    for s in (1, 13, 29):
        run("idle3", f"{s}", "soak_idle.gd", [f"seed={s}"], 2400)

for g in sys.argv[1:]:
    globals()[g]()
print("DONE", sys.argv[1:], flush=True)
