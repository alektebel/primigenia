#!/usr/bin/env python3
"""The table and the questions of docs/briefs/fight-stress.md, from the runs fight_stress.gd wrote.
    fight_stress_table.py runs.json [more.json ...]      a later file replaces the cells it has
"""
import json, sys
cells = {}
for p in sys.argv[1:]:
    cells.update(json.load(open(p)))
FIGHTS = ["thief", "scout", "mound", "mound_alone", "spines", "no_spines"]
WHO = ["clicker", "first_timer", "normal", "expert", "runner", "loner", "idle"]
def q(a, k):
    a = sorted(a)
    return a[min(len(a) - 1, int(len(a) * k))] if a else -1
def cell(f, p):
    c = cells.get(f + "/" + p)
    if not c:
        return None
    n = len(c); s = lambda k: sum(float(x[k]) for x in c); end = lambda e: sum(x["end"] == e for x in c)
    dealt = max(s("by_me") + s("by_pack") + s("by_spines"), .001)
    ended = [x["len"] for x in c if x["end"] != "none"]
    return dict(n=n, win=end("win"), death=end("death"), apart=end("apart"), none=end("none"), med=q(ended, .5), p90=q(ended, .9), wmed=q([x["len"] for x in c if x["end"] == "win"], .5), hp=100 * s("hp") / n,
        worked=int(s("worked")), tried=int(s("tried")), refused=int(s("refused")), bitten=s("bitten") / n, open=100 * s("open_bites") / max(s("bites"), 1), me=100 * s("by_me") / dealt, pack=100 * s("by_pack") / dealt, spines=100 * s("by_spines") / dealt,
        dead=100 * s("dead_time") / max(s("len") * 10, 1), unseen=int(s("unseen")), bites=int(s("bitten")), piles=int(s("piles")), lost=int(s("lost_clicks")), clicks=int(s("clicks")), burst=int(s("burst")), reset=int(s("reset")),
        ml=s("mates_lost") / n, mates=s("mates") / n, foes=s("foes") / n, mm=s("mound_me") / n, mp=s("mound_pack") / n)
print("| Fight | Player | Runs | Won / died / apart / no end | Median s (won) | p90 s | Health left | Dodges that worked / tried / refused | Bitten | On an open foe | Player / pack / spines | Dead time | Unwarned | Pile-ups | Lost clicks | Sudden deaths | Pack lost | Foes at once | Mound bites: player / pack |")
print("|" + "---|" * 19)
C = {}
for f in FIGHTS:
    for p in WHO:
        d = cell(f, p)
        if not d: continue
        C[f, p] = d
        print("| %s | %s | %d | %d / %d / %d / %d | %.1f (%s) | %.1f | %.0f %% | %d / %d / %d | %.1f | %.0f %% | %.0f / %.0f / %.0f %% | %.0f %% | %d of %d | %d | %d of %d | %d | %.1f of %.0f | %.1f | %s |" % (f, p, d["n"], d["win"], d["death"], d["apart"], d["none"], d["med"], "%.1f" % d["wmed"] if d["win"] else "-", d["p90"], d["hp"],
            d["worked"], d["tried"], d["refused"], d["bitten"], d["open"], d["me"], d["pack"], d["spines"], d["dead"], d["unseen"], d["bites"], d["piles"], d["lost"], d["clicks"], d["burst"], d["ml"], d["mates"], d["foes"], "%.0f / %.0f" % (d["mm"], d["mp"]) if "mound" in f else "-"))
def ask(name, ok, text): print("%s %s: %s" % ("ok  " if ok else "FAIL", name, text))
print()
g = lambda f, p: C.get((f, p))
for f in ["thief", "scout", "spines"]:
    c, e = g(f, "clicker"), g(f, "expert")
    if c and e:
        ask("skill, health, " + f, 100 - e["hp"] <= .5 * (100 - c["hp"]), "expert loses %.0f %%, clicker %.0f %%" % (100 - e["hp"], 100 - c["hp"]))
        ask("skill, time, " + f, e["wmed"] <= .8 * c["wmed"], "expert wins in %.1f s, clicker %.1f s" % (e["wmed"], c["wmed"]))
for f in FIGHTS:
    c, n = g(f, "clicker"), g(f, "normal")
    if c and n: ask("dodge worth it, " + f, n["hp"] > c["hp"], "normal keeps %.0f %%, wins %d; clicker %.0f %%, wins %d" % (n["hp"], n["win"], c["hp"], c["win"]))
if g("spines", "normal") and g("no_spines", "normal"):
    for p in WHO:
        a, b = g("spines", p), g("no_spines", p)
        if a and b: ask("spines, " + p, 15 <= a["spines"] <= 35 and a["wmed"] < b["wmed"], "they take %.0f %%; %.1f s with, %.1f s without; health left %.0f / %.0f %%" % (a["spines"], a["wmed"], b["wmed"], a["hp"], b["hp"]))
for f in ["thief", "mound"]:
    if g(f, "idle"): ask("idle, " + f, g(f, "idle")["win"] < .2 * g(f, "idle")["n"], "wins %d of %d" % (g(f, "idle")["win"], g(f, "idle")["n"]))
if g("scout", "loner"): ask("loner, scout", g("scout", "loner")["win"] > 0, "wins %d of %d" % (g("scout", "loner")["win"], g("scout", "loner")["n"]))
if g("mound_alone", "loner"): ask("loner, mound alone", 45 <= g("mound_alone", "loner")["wmed"] <= 70, "wins %d of %d, in %.1f s" % (g("mound_alone", "loner")["win"], g("mound_alone", "loner")["n"], g("mound_alone", "loner")["wmed"]))
for p in ["first_timer", "normal", "expert"]:
    a, b = g("mound", p), g("mound_alone", p)
    if a and b: ask("pack twice as fast, " + p, 0 < 2 * a["wmed"] <= b["wmed"], "%.1f s with the pack, %.1f s alone" % (a["wmed"], b["wmed"]))
for (f, p), d in C.items():
    if d["p90"] > 2 * d["med"]: ask("drags, %s %s" % (f, p), False, "median %.1f, p90 %.1f" % (d["med"], d["p90"]))
    if d["dead"] >= 20: ask("dead time, %s %s" % (f, p), False, "%.0f %%" % d["dead"])
    if d["none"]: ask("no end, %s %s" % (f, p), False, "%d of %d" % (d["none"], d["n"]))
    if d["burst"]: ask("sudden death, %s %s" % (f, p), False, "%d of %d deaths" % (d["burst"], d["death"]))
    if d["reset"] > .05 * d["n"]: ask("health reset, %s %s" % (f, p), False, "%d of %d" % (d["reset"], d["n"]))
    if d["lost"]: ask("lost clicks, %s %s" % (f, p), False, "%d of %d" % (d["lost"], d["clicks"]))
    if p == "runner" and (f, "expert") in C:
        e = C[f, "expert"]
        if d["hp"] > e["hp"] and 0 < d["wmed"] < e["wmed"]: ask("runner beats expert, " + f, False, "health %.0f / %.0f %%, time %.1f / %.1f s" % (d["hp"], e["hp"], d["wmed"], e["wmed"]))
    if p == "runner" and d["apart"] > .05 * d["n"]: ask("runner loses the foe, " + f, False, "%d of %d" % (d["apart"], d["n"]))
t, rr = sum(d["tried"] for d in C.values()), sum(d["refused"] for d in C.values())
ask("dodge clicks obeyed", rr == 0, "%d of %d refused (%.0f %%)" % (rr, t, 100 * rr / max(t, 1)))
u, b = sum(d["unseen"] for d in C.values()), sum(d["bites"] for d in C.values())
ask("warned", u <= .05 * max(b, 1), "%d of %d bites came without a warning (%.1f %%)" % (u, b, 100 * u / max(b, 1)))
print("pile-ups in all: %d" % sum(d["piles"] for d in C.values()))
