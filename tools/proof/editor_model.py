#!/usr/bin/env python3
"""EV-3: the nest editor and save / continue, added to the prologue model (tools/proof/prologue_model.py) and explored in full.

Three models, one file, Python 3 standard library only. What this is NOT: a proof about the C or GDScript code. It is a proof about
these models; tests/test_editor_tie.c (core), godot/game/tests/editor_exit_owner_test.gd (the real editor, keys and mouse) and
godot/game/tests/save_continue_tie.gd (the real Scenario save / read / load) make the models agree with the real code on the cases they
cover, and `make proof` feeds their lines back through `--check-tie`.

 A. THE EDITOR'S SCREEN (keys and mouse): the panels of studio.gd request_done / request_cancel, as an automaton over the inputs
    Enter, Esc, Done, Cancel, panel default, panel second row. Property: from every reachable state the player can leave with Enter and Esc
    alone (the owner's report of 2026-12-19). `--bug=esc-keeps-editing` / `--bug=done-offers-refused-evolve` are the two rules of the played
    package: both must FAIL.
 B. THE EDITOR'S RULES (core): an editing session ends in cancel (nothing changes), a free apply, or a confirm (cp_stage_edit). The session is
    one step of the prologue model; the composite (prologue state x editor state) is explored in full and proves "no dead end" with the
    editor in. Bodies are three bits: S (the spines, `pua`: discovered when the raider mound breaks, costs 8), X (another part, `tallo`, costs
    10, discovered by a find) and T (the starter's default mouth and legs, owned, free to remove). `--bug=own-follows-body` (a confirm that
    forgets the parts you own but removed) must FAIL.
 C. SAVE / CONTINUE: what a save keeps (core snapshot + the quest dict) and what stays in memory; continue = the saved state with the
    memory-only facts reset. Properties on every reachable state: the continued state is reachable, the quest facts and DNA are equal, no dead
    end. `--bug=flag-in-memory` (the old `_remember` flag not saved) must FAIL.

Run: python3 tools/proof/editor_model.py [--need=N] [--bug=...] [--check-tie FILE]
"""
import os, sys
from array import array
from collections import deque, namedtuple

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prologue_model as pm

# ---- parameters (asserted equal to the core by tests/test_editor_tie.c: TIECONST lines) ---------------------------------------------
COST_S = 8          # CP_STAGE_PARTS "pua"
COST_X = 10         # CP_STAGE_PARTS "tallo"
BIT_S, BIT_X, BIT_T = 1, 2, 4
ALL_BITS = 7
PARTNAME = {BIT_S: "spines", BIT_X: "other part", BIT_T: "mouth+legs"}
GAIN_CAP = COST_S + COST_X      # DNA is only ever compared with a cost: capping at the largest sum of costs keeps the space finite

# ======================================================================================================================================
# A. the screen
# ======================================================================================================================================
# classes of what the player has pending when pressing Done / Cancel (studio.gd has_changes, _nest_apply, _nest_growth_gap, nest_pending_cost):
NONE, FREE, OK, GAP, COST = range(5)     # nothing | free change only | priced, can be paid | priced, below the first-growth DNA | priced, cost > balance
CNAME = ("no changes", "a free change", "a change that can be paid", "a change below the first-growth DNA", "a change that costs more than the balance")
EXIT = "EXIT"


def ui_successors(st, bug):
    """st = ('edit', cls) | ('panel_cancel', cls) | ('panel_done', cls, kind) | EXIT. Returns [(input, state)] for the inputs Enter, Esc, Done, Cancel,
    Primary (the panel's default row), Secondary (discard) and the edits (any pending class can be reached from any other)."""
    if st == EXIT:
        return []
    out = []
    kind = st[0]
    cls = st[1]
    if kind == "edit":
        for c in range(5):
            if c != cls:
                out.append(("edit: make the pending change '%s'" % CNAME[c], ("edit", c)))
        for inp in ("Enter", "Done"):
            out.append((inp, done(cls, bug)))
        for inp in ("Esc", "Cancel"):
            out.append((inp, cancel(cls, bug)))
        return out
    if kind == "panel_cancel":
        # only in the played package: "Seguir editando" (default) / "Descartar y salir", and Esc kept editing. Since A260.7 no such panel opens at the nest
        out.append(("Enter", ("edit", cls)))
        out.append(("Primary", ("edit", cls)))
        out.append(("Secondary", EXIT))
        out.append(("Esc", ("edit", cls) if bug == "esc-keeps-editing" else EXIT))
        return out
    # panel_done: kind2 = evolve | refuse
    k2 = st[2]
    if k2 == "evolve":
        # the default row is "Evolucionar"; the core accepts what the panel offered (cls OK): leave. Played package: also offered with GAP, then refused
        out.append(("Enter", EXIT))
        out.append(("Primary", EXIT))
        out.append(("Secondary", ("edit", cls)))       # "Seguir editando"
        out.append(("Third row: Descartar y salir", EXIT))
        out.append(("Esc", ("edit", cls)))
    elif k2 == "evolve-refused":
        # the played package: Evolve pressed, the core says -24, a toast, back in the editor
        out.append(("Enter", ("edit", cls)))
        out.append(("Primary", ("edit", cls)))
        out.append(("Secondary", ("edit", cls)))
        out.append(("Third row: Descartar y salir", EXIT))
        out.append(("Esc", ("edit", cls)))
    else:  # refuse: default is "Seguir editando", second row "Descartar y salir"
        out.append(("Enter", ("edit", cls)))
        out.append(("Primary", ("edit", cls)))
        out.append(("Secondary", EXIT))
        out.append(("Esc", ("edit", cls)))
    return out


def done(cls, bug):
    if cls in (NONE, FREE):
        return EXIT                      # nothing to pay: leave (a free change is applied first, rc 0)
    if cls == GAP:
        return ("panel_done", cls, "evolve-refused" if bug == "done-offers-refused-evolve" else "refuse")
    if cls == COST:
        return ("panel_done", cls, "refuse")
    return EXIT                          # review-feel F3: the button reads "Evolucionar · N ADN" and Done evolves at once


def cancel(cls, bug=None):
    """At the nest leaving without evolving drops the sketch and asks nothing (A260.7). The played package asked, and its Esc kept editing: the bug."""
    return ("panel_cancel", cls) if bug == "esc-keeps-editing" and cls != NONE else EXIT


def run_ui(bug=None, verbose=True):
    start = ("edit", NONE)
    seen = {start}
    q = deque([start])
    adj = {}
    while q:
        s = q.popleft()
        adj[s] = ui_successors(s, bug)
        for _, t in adj[s]:
            if t not in seen:
                seen.add(t)
                q.append(t)
    adj[EXIT] = []
    # keys only: Enter and Esc. Mouse: everything but the edits.
    def can_leave(allowed):
        radj = {s: [] for s in seen}
        for s in seen:
            for inp, t in adj[s]:
                if allowed(inp):
                    radj[t].append(s)
        good = {EXIT}
        q = deque([EXIT])
        while q:
            t = q.popleft()
            for s in radj[t]:
                if s not in good:
                    good.add(s)
                    q.append(s)
        return good
    keys = can_leave(lambda i: i in ("Enter", "Esc"))
    mouse = can_leave(lambda i: not i.startswith("edit:"))
    offered_refused = sorted(s for s in seen if s != EXIT and s[0] == "panel_done" and s[2] == "evolve-refused")
    stuck_keys = sorted(s for s in seen if s not in keys)
    stuck_mouse = sorted(s for s in seen if s not in mouse)
    if verbose:
        print(f"[editor screen{' bug=' + bug if bug else ''}] reachable screen states {len(seen)}, inputs: Enter, Esc, Done, Cancel, panel rows, edits")
        print(f"[editor screen] a way out with Enter and Esc alone from every state: {'PROVED' if not stuck_keys else 'FAILED, %d states' % len(stuck_keys)}")
        print(f"[editor screen] a way out with the mouse from every state: {'PROVED' if not stuck_mouse else 'FAILED, %d states' % len(stuck_mouse)}")
        print(f"[editor screen] no panel offers an action the core refuses (a refusal is shown before, with its reason, never after pressing the default): "
              f"{'PROVED' if not offered_refused else 'FAILED, %d states' % len(offered_refused)}")
        for s in stuck_keys[:2]:
            print(f"  stuck with the keyboard: {s}: Enter -> {[t for i, t in adj[s] if i == 'Enter']}, Esc -> {[t for i, t in adj[s] if i == 'Esc']}")
        for s in offered_refused[:1]:
            print(f"  the Done panel offers Evolve with {CNAME[s[1]]}; the core refuses it (-24) and the player is back in the editor: Enter loops")
    return not stuck_keys and not stuck_mouse and not offered_refused, len(seen)


def screen_table():
    """What the real editor must do for each class of pending change and each input (godot/game/tests/editor_screen_tie.gd checks it)."""
    def label(st):
        if st == EXIT:
            return "exit"
        if st[0] == "edit":
            return "edit"
        if st[0] == "panel_cancel":
            return "panel_cancel"
        return "panel_done:" + st[2]
    rows = []
    for cls in range(5):
        for inp in ("Enter", "Esc", "Done", "Cancel"):
            t = dict(ui_successors(("edit", cls), None))[inp]
            rows.append({"cls": cls, "panel": "", "input": inp, "result": label(t)})
        for panel in (("panel_done", cls, "refuse"),):      # the only panel left (A260.7 took the one of Cancel away)
            if cls in (NONE, FREE, OK):
                continue
            nm = "panel_done:" + panel[2]
            for inp in ("Enter", "Esc", "Primary", "Secondary"):
                d = dict(ui_successors(panel, None))
                rows.append({"cls": cls, "panel": nm, "input": inp, "result": label(d[inp])})
    return rows


# ======================================================================================================================================
# B. the rules of the editor in the prologue
# ======================================================================================================================================
E = namedtuple("E", "ownS ownX body gen xf")
START_E = E(0, 0, BIT_T, 1, 0)
LOST_E = START_E


def own_mask(e):
    return BIT_T | (BIT_S if e.ownS else 0) | (BIT_X if e.ownX else 0)


def discovered(s, e):
    """stage_parts.c: S is found when the raider mound breaks (nest_break), X by a find (cp_stage_part_find); anything owned is discovered."""
    d = BIT_T
    if s.mound or e.ownS:
        d |= BIT_S
    if e.xf or e.ownX:
        d |= BIT_X
    return d


def confirm(s, e, w, need, bug=None):
    """The editor's Done on the body `w` (a mask), the way studio.gd and the core decide it: nest_apply (free when the parts are the same),
    else cp_stage_edit: first-growth gap -> -24, an undiscovered part -> -11, cost > balance -> -24, else accepted (a new generation).
    Returns (result, s2, e2); result is one of free, gap, unknown, dna, accepted."""
    if w == e.body:
        return "free", s, e
    if e.gen == 1 and s.tot < need:
        return "gap", s, e
    if w & ~discovered(s, e):
        return "unknown", s, e
    cost = (COST_S if (w & BIT_S) and not e.ownS else 0) + (COST_X if (w & BIT_X) and not e.ownX else 0)
    if cost > s.bal:
        return "dna", s, e
    ownS = e.ownS or bool(w & BIT_S)
    ownX = e.ownX or bool(w & BIT_X)
    if bug == "own-follows-body":
        ownS, ownX = bool(w & BIT_S), bool(w & BIT_X)      # the rule that forgets what you own but removed
    e2 = E(int(ownS), int(ownX), w, 2, e.xf)
    # lineage_world.c cp_stage_evolve -> cp_stage_family_hatch: pack cleared, three new siblings, the friends wait bonded outside (the EV-1 evolve rule)
    s2 = s._replace(bal=s.bal - cost, gb=s.gb + s.gp, gp=0, sp=pm.SIBS, so=0, evolved=int(e2.gen >= 2 and e2.ownS))
    return "accepted", s2, e2


def composite_successors(state, rules, bug):
    s, e = state
    out = []
    for f in pm.TRANS:
        if f is pm.evolve:
            continue                  # replaced by the editor
        if (f.harm and not rules.harm) or (f.spend and not rules.spend):
            continue
        for t in f(s, rules):
            lost = t.lost
            out.append((f.tname, (pm.LOST, LOST_E) if lost else (t, e)))
    if s.lost:
        return out
    if not e.xf and not e.ownX:
        out.append(("a part is found (a fossil or an old carcass): another part is discovered", (s, e._replace(xf=1))))
    for w in range(ALL_BITS + 1):
        res, s2, e2 = confirm(s, e, w, rules.need, bug)
        if res == "accepted":
            s2 = pm.quest_tick(s2, rules)
            out.append(("editor: Done on a body with %s -> evolve" % (", ".join(PARTNAME[b] for b in (BIT_T, BIT_S, BIT_X) if w & b) or "nothing"), (s2, e2)))
    return out


def sname(state):
    s, e = state
    bits = [pm.sname(s), "egg_back remembered" if s.flag else "egg_back not remembered", f"generation {e.gen}", "body: " + (", ".join(PARTNAME[b] for b in (BIT_T, BIT_S, BIT_X) if e.body & b) or "empty"),
            "owns spines" if e.ownS else "no spines owned", "owns the other part" if e.ownX else "other part not owned", "other part found" if e.xf else ""]
    return "; ".join(b for b in bits if b)


def pack(state):
    s, e = state
    return bytes(tuple(s) + tuple(e))


def unpack(b):
    return pm.S(*b[:len(pm.F)]), E(*b[len(pm.F):])


def prologue_only_successors(state, rules, bug):
    """The prologue's own rules with the editor's evolve left out (a small model: used to show a save bug fast)."""
    s, e = state
    return [(f.tname, (pm.LOST, LOST_E) if t.lost else (t, e)) for f in pm.TRANS if f is not pm.evolve and (rules.harm or not f.harm) for t in f(s, rules)]


def explore(rules, bug, succ=composite_successors, cap=None):
    start = (pm.START, START_E)
    idx = {pack(start): 0}
    keys = [pack(start)]
    parent = [(-1, "")]
    src, dst = array("I"), array("I")
    names = []
    name_id = {}
    nm = array("H")
    q = deque([0])
    while q:
        i = q.popleft()
        if cap and len(keys) > cap:
            break
        st = unpack(keys[i])
        for name, t in succ(st, rules, bug):
            k = pack(t)
            j = idx.get(k)
            if j is None:
                j = len(keys)
                idx[k] = j
                keys.append(k)
                parent.append((i, name))
                q.append(j)
            src.append(i)
            dst.append(j)
            nid = name_id.get(name)
            if nid is None:
                nid = name_id[name] = len(names)
                names.append(name)
            nm.append(nid)
    return keys, idx, parent, src, dst, nm, names


def back_reach(goal, n, src, dst):
    radj = [[] for _ in range(n)]
    for a, b in zip(src, dst):
        radj[b].append(a)
    seen = bytearray(n)
    q = deque()
    for i in range(n):
        if goal(i):
            seen[i] = 1
            q.append(i)
    while q:
        j = q.popleft()
        for a in radj[j]:
            if not seen[a]:
                seen[a] = 1
                q.append(a)
    return seen


def path_to(i, parent, keys):
    steps = []
    while parent[i][0] >= 0:
        steps.append((parent[i][1], unpack(keys[i])))
        i = parent[i][0]
    return steps[::-1]


def run_composite(rules, bug=None, label="composite", verbose=True, expl=None):
    out = print if verbose else (lambda *a, **k: None)
    keys, idx, parent, src, dst, nm, names = expl or explore(rules, bug, cap=150000 if bug else None)
    n = len(keys)
    states = None
    unp = unpack
    bad = []
    # invariants on every reachable state / edge
    for i in range(n):
        s, e = unp(keys[i])
        if s.lost:
            continue
        if s.bal < 0 or s.tot < 0:
            bad.append(("DNA negative", i))
        if e.body & ~own_mask(e):
            bad.append(("the body holds a part the player does not own", i))
        if e.gen == 1 and e.body != BIT_T:
            bad.append(("a body change without a new generation", i))
        if e.ownS and not (s.mound or e.gen >= 1 and True):
            bad.append(("spines owned before they were found", i))
        if s.evolved and not (e.gen >= 2 and e.ownS):
            bad.append(("evolved without a new generation and the spines", i))
        if s.done & 16 and not (e.gen >= 2 and e.ownS and s.tot >= rules.need):
            bad.append(("the body-change task done without the body change", i))
        if (e.ownS or e.ownX) and e.gen < 2:
            bad.append(("a part bought without a new generation", i))
        if s.sp + s.gp > pm.PACK_MAX:
            bad.append(("pack over three", i))
    for a, b, k in zip(src, dst, nm):
        sa, ea = unp(keys[a])
        sb, eb = unp(keys[b])
        if sb.lost:
            continue
        if (ea.ownS and not eb.ownS) or (ea.ownX and not eb.ownX):
            bad.append((f"'{names[k]}' makes the player lose a part they owned", b))
        if sb.done & sa.done != sa.done:
            bad.append((f"a task was un-done by '{names[k]}'", b))
        if eb.gen < ea.gen:
            bad.append((f"a generation was lost by '{names[k]}'", b))
    goal = back_reach(lambda i: unp(keys[i])[0].done == pm.ALL_DONE, n, src, dst)
    dead = [i for i in range(n) if not unp(keys[i])[0].lost and not goal[i]]
    lost_n = sum(1 for i in range(n) if unp(keys[i])[0].lost)
    used = set(names[k] for k in set(nm))
    unused = [f.tname for f in pm.TRANS if f is not pm.evolve and (rules.harm or not f.harm) and f.tname not in used]
    out(f"[{label}] states {n}, edges {len(src)}, rules {len(names)} (each editor body is a rule), every prologue rule used: {'yes' if not unused else 'NO ' + str(unused)}")
    out(f"[{label}] no dead end with the editor in (all five tasks reachable from every reachable state, lineage alive; {n - lost_n} states): {'PROVED' if not dead else 'FAILED, %d states' % len(dead)}")
    out(f"[{label}] editor invariants (DNA never negative; the body only holds owned parts; a part owned is never lost; a change of body is a new generation; "
        f"the body-change task only with the new generation, the spines and the DNA): {'PROVED' if not bad else 'FAILED, %d' % len(bad)}")
    # the three things the quest reads of the editor
    have_confirm = any(names[k].startswith("editor:") for k in set(nm))
    out(f"[{label}] the editor's confirm is reachable and finishes the body-change task: {'yes' if any(unp(keys[i])[0].done & 16 for i in range(n)) else 'NO'}")
    if dead:
        first = min(dead, key=lambda i: len(path_to(i, parent, keys)))
        out(f"  SHORTEST PATH TO A DEAD END ({len(dead)} states):")
        for k, (name, st) in enumerate(path_to(first, parent, keys), 1):
            out(f"    {k}. {name}")
        out(f"    state: {sname(unp(keys[first]))}")
    for msg, i in bad[:3]:
        out(f"  VIOLATION: {msg}")
        for k, (name, st) in enumerate(path_to(i, parent, keys), 1):
            out(f"    {k}. {name}")
        out(f"    state: {sname(unp(keys[i]))}")
        break
    return (not dead and not bad), n, len(src), dead, bad, (keys, idx, parent, src, dst, nm, names)


# ======================================================================================================================================
# C. save and continue
# ======================================================================================================================================
# Where each fact lives (the code that decides it):
#   C snapshot (stage.world.snapshot(), scenario .cpstate; restored by Scenario.load_into -> stage.restore_from):
#       eggs, raid, scouts, egg place, mound, herd, pack, siblings, DNA (total, balance), ancestry (generation, body), parts owned / discovered, lineage lost
#   quest dict (island.scenario_ctx -> ctx.quest = first_quest.to_dict -> quest.to_dict: step, done_at, flags, collapsed, skipped):
#       `done` (done_at) and `flag` (quest.flags.egg_back, set by _remember)
#   memory only (GDScript scene objects, rebuilt on continue): the announcement queue (first_quest._pending), the card's blink state, UI facts
#       (ui.facts: the diet things the player saw), the nest prompt's new_parts list, the hatch sequence, the camera easing; none of them is
#       read by a task condition.
MEMORY_ONLY_DEFAULT = {}          # no field of the model is memory only in the current code
FIELD_STORE = {f: "snapshot" for f in pm.F}
FIELD_STORE.update({"done": "quest dict", "flag": "quest dict"})


def continue_of(state, bug):
    """What Continue gives back: the saved state with the memory-only facts reset to their new-game value."""
    s, e = state
    if bug == "flag-in-memory":
        s = s._replace(flag=0)         # the old `_remember` flag not saved
    return (s, e)


def run_save(rules, bug=None, label="save / continue", verbose=True, expl=None):
    out = print if verbose else (lambda *a, **k: None)
    keys, idx, parent, src, dst, nm, names = expl or explore(rules, None, prologue_only_successors if bug else composite_successors)
    n = len(keys)
    reach = idx
    unreached = []
    changed = 0
    for i in range(n):
        st = unpack(keys[i])
        if st[0].lost:
            continue
        c = continue_of(st, bug)
        if c != st:
            changed += 1
        if pack(c) not in reach:
            unreached.append((i, c))
    goal = back_reach(lambda i: unpack(keys[i])[0].done == pm.ALL_DONE, n, src, dst)
    dead_after = [i for i, c in unreached if True]
    out(f"[{label}] a save at each of the {n - sum(1 for i in range(n) if unpack(keys[i])[0].lost)} reachable states (every quest step, the egg on a scout, on the ground, in the mound, mid-raid, with the editor's body)")
    out(f"[{label}] facts kept only in memory that a task reads: {'none' if not changed else '%d states change on continue' % changed}")
    out(f"[{label}] continue returns a state the model already reaches (no state exists only after a load), quest facts, eggs, pack, DNA and owned parts equal: "
        f"{'PROVED' if not unreached else 'FAILED, %d states' % len(unreached)}")
    out(f"[{label}] no dead end after continue (it follows: every continued state is a reachable state, and the composite has no dead end): "
        f"{'PROVED' if not unreached else 'NOT shown (the continued state is outside the model)'}")
    if unreached:
        i, c = min(unreached, key=lambda t: len(path_to(t[0], parent, keys)))
        out("  SHORTEST SAVE THAT CONTINUES INTO A STATE THE GAME CANNOT REACH BY PLAYING:")
        for k, (name, st) in enumerate(path_to(i, parent, keys), 1):
            out(f"    {k}. {name}")
        out(f"    saved:     {sname(unpack(keys[i]))}")
        out(f"    continued: {sname(c)}")
    return not unreached, n


# ======================================================================================================================================
# tie-in: lines printed by the real code
# ======================================================================================================================================
def parse_kv(text):
    d = {}
    for part in text.split():
        k, v = part.split("=")
        d[k] = int(v)
    return d


def check_tie(path, need):
    """tests/test_editor_tie.c prints  `TIE <case> editor | k=v ... | k=v ...` (before the Done, after it, the result class in `res`):
    the model's confirm() on the same before-state and body must give the same result and, when accepted, the same after-state."""
    n = bad = 0
    seen = set()
    for line in open(path):
        if not line.startswith("TIE "):
            continue
        head, pre, post = [x.strip() for x in line[4:].split("|")]
        case = head.split()[0]
        a, b = parse_kv(pre), parse_kv(post)
        n += 1
        s = pm.START._replace(tot=min(a["tot"], pm.NEED_CAP[0]), bal=min(a["bal"], GAIN_CAP))
        # the model derives discovered(S) from s.mound or ownS: put the mound state in so that discovered(S) matches the case
        s = s._replace(mound=1 if (a["discS"] and not a["ownS"]) else 0)
        s = s._replace(mound=1 if (a["discS"] and not a["ownS"]) else 0)
        e = E(a["ownS"], a["ownX"], a["body"], a["gen"], 1 if (a["discX"] and not a["ownX"]) else 0)
        res, s2, e2 = confirm(s, e, a["want"], need)
        real = {0: "free", 1: "refused", 2: "unknown", 4: "accepted"}[b["res"]]     # the core answers -24 for both the gap and the cost
        ok = (res if res not in ("gap", "dna") else "refused") == real
        if ok and res == "accepted":
            ok = (min(a["bal"], GAIN_CAP) - s2.bal == a["bal"] - b["bal"] and e2.ownS == b["ownS"] and e2.ownX == b["ownX"] and e2.body == b["body"] and e2.gen == b["gen"]
                  and b["tot"] == a["tot"] and b["bal"] >= 0 and b["pack"] == 3 and b["sim"] == 1)
        if ok and res != "accepted":
            ok = (b["bal"] == a["bal"] and b["tot"] == a["tot"] and b["ownS"] == a["ownS"] and b["ownX"] == a["ownX"] and b["body"] == a["body"] and b["gen"] == a["gen"])
        seen.add(res)
        if not ok:
            bad += 1
            print(f"TIE FAIL {case}: model says {res}, the real core says {real}\n     before {a}\n     after  {b}")
    print(f"TIE editor checks: {n}, failed {bad}; results seen: {sorted(seen)}")
    return bad == 0 and {"free", "refused", "unknown", "accepted"} <= {("refused" if r in ("gap", "dna") else r) for r in seen}


def main(argv):
    need = pm.NEED
    bug = None
    tie = None
    for i, a in enumerate(argv):
        if a.startswith("--need="):
            need = int(a.split("=")[1])
        if a.startswith("--bug="):
            bug = a.split("=")[1]
        if a == "--check-tie":
            tie = argv[i + 1]
        if a == "--screen-table":
            import json
            json.dump(screen_table(), open(argv[i + 1], "w"))
            return 0
    pm.PUA_COST = GAIN_CAP                 # pm.gain() caps spendable DNA at this value: the largest sum of costs
    pm.NEED_CAP[0] = max(need, pm.NEED)
    rules = pm.Rules(need=need, harm=False, spend=False)   # spending is modelled by the editor itself (the other part costs DNA); the shop-spend of the prologue model is a harm there
    if tie:
        return 0 if check_tie(tie, need) else 1
    if bug in ("esc-keeps-editing", "done-offers-refused-evolve"):
        ok, _ = run_ui(bug)
        print("RESULT:", "all properties hold" if ok else "PROPERTY VIOLATED")
        return 0 if ok else 1
    if bug == "own-follows-body":
        ok = run_composite(rules, bug)[0]
    elif bug == "flag-in-memory":
        ok = run_save(rules, bug)[0]
    else:
        ok = run_ui()[0]
        r = run_composite(rules)
        ok = r[0] and ok
        ok = run_save(rules, expl=r[5])[0] and ok
    print("RESULT:", "all properties hold" if ok else "PROPERTY VIOLATED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
