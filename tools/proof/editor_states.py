#!/usr/bin/env python3
"""ED-2: "the nest editor can never leave the player stuck", over every reachable editor state (not only the exit panels of editor_model.py A).

State = (busy, dialog, cls, sel, bits, budget, inv)
  busy    none | new (a palette part is being dragged) | other (a part, a vertebra, an arrow, a handle or the camera is being dragged) | pending (a palette
          part was clicked and waits for a click on the body)
  dialog  none | cancel (the "discard changes?" panel: gone from the nest since A260.7, only the old rules open it) | evolve (the Done panel that offers Evolve) | refuse (the Done panel that explains why not) |
          guard (the "this body cannot be played" panel, only when the editor has the guard) | file (the OS file dialog, Ctrl+O / the folder menu)
  cls     what is pending (as editor_model.py A): none | free | ok | gap | cost
  sel     a part is selected
  bits    mouth, legs, eye, other part present (4 bits)
  budget  room | full (an add is refused with a line in words when full)
  inv     the body is one the core refuses (a combination that does not fit): Done says so in words and stays
Outside: DONE (the editor is gone), HATCH (an applied body plays the hatch sequence; it ends by itself and any key or click skips it).

Inputs carry the way they can be given: K (keyboard), M (mouse), T (time passes). A claim "by keyboard alone" uses K and T edges only; "by mouse alone", M and T.
The model is of studio.gd (the nest editor) as of ED-2; godot/game/tests/editor_states_tie.gd runs the same inputs on the real editor and compares.

Properties (each over every reachable state, with the game's setting `refuse` = does the game refuse a body without a mouth or without legs? an OPEN OWNER DECISION: both settings):
  a. from every state a finite input sequence leaves the editor, by keyboard alone and by mouse alone
  b. no state accepts no input (every state has an input that changes it)
  c. no dialog opens on top of another or of itself; every dialog has a way to dismiss it by one key and by one click
  d. leaving never loses the creature (a discard restores the opened body, an apply keeps the edited one) and never applies a body the game refuses
  e. no unskippable wait: the hatch after an apply ends by itself and a key and a click skip it
  f. leaving without evolving is one press and no question (A260.7)

Run: python3 tools/proof/editor_states.py [--refuse] [--guard] [--bug=NAME] [--tie-table FILE]
  --refuse: the game refuses a body without mouth or legs.  --guard: the editor stops a Done with such a body and says why (the rule that would be needed).
"""
import sys, json
from collections import deque

NONE, FREE, OK, GAP, COST = range(5)
CNAME = ("no changes", "a free change", "a change that can be paid", "a change below the first-growth DNA", "a change that costs more than the balance")
MOUTH, LEGS, EYE, OTHER = 1, 2, 4, 8
DONE = "DONE"
HATCH = "HATCH"
K, M, T, E = "K", "M", "T", "E"      # E: the two exit keys, Enter and Esc, on their own (the owner's report of 2026-12-19)

BUGS = {
    "esc-ignored-in-drag": "Esc does not drop a part in hand (Enter is ignored while dragging): keys cannot leave a drag",
    "pending-no-esc": "Esc does not clear a clicked palette part",
    "dialog-stack": "Done / Cancel open a second panel on top of an open one",
    "cancel-asks": "Cancel and Esc ask before dropping the sketch (the rule before A260.7)",
    "esc-keeps-editing": "Cancel asks and Esc on its panel keeps editing (the EV-3 trap)",
    "hatch-unskippable": "the hatch sequence ignores keys and clicks",
    "file-dialog-trap": "the file dialog has no way out",
    "done-applies-invalid": "Done applies a body the core refuses and leaves",
}


def state_ok(s):
    return s == DONE or s == HATCH or len(s) == 7


def start_states(refuse):
    out = []
    for bits in range(16):
        if refuse and not (bits & MOUTH and bits & LEGS):
            continue
        out.append(("none", "none", NONE, 0, bits, "room", 0))
        out.append(("none", "none", NONE, 0, bits, "full", 0))       # opened already at the budget
    return out


def body_bad(bits):
    return not (bits & MOUTH and bits & LEGS)


def edits(s):
    """Any edit: what is pending can become anything, the body gains or loses a part, the budget and validity change (a superset of the real edits)."""
    busy, dlg, cls, sel, bits, bud, inv = s
    out = []
    for c in (FREE, OK, GAP, COST):
        for b2 in range(16):
            for bud2 in ("room", "full"):
                for inv2 in (0, 1):
                    out.append((busy, dlg, c, sel, b2, bud2, inv2))
    return out


def succ(s, refuse, guard, bugs):
    """[(label, modes, next)]"""
    if s == DONE:
        return []
    if s == HATCH:
        e = [("the sequence ends by itself", {T}, DONE)]
        if "hatch-unskippable" not in bugs:
            e += [("any key skips", {K, E}, DONE), ("a click skips", {M}, DONE)]
        return e
    busy, dlg, cls, sel, bits, bud, inv = s
    out = []
    mk = lambda **kw: tuple(kw.get(n, v) for n, v in zip(("busy", "dlg", "cls", "sel", "bits", "bud", "inv"), s))
    if dlg == "file":
        # the OS dialog owns the window: Esc or its Cancel button closes it; choosing a file replaces the body (a free change at least)
        if "file-dialog-trap" not in bugs:
            out.append(("Esc in the file dialog", {K, E}, mk(dlg="none")))
            out.append(("Cancel in the file dialog", {M}, mk(dlg="none")))
        out.append(("pick a file", {M}, mk(dlg="none", cls=FREE if cls == NONE else cls)))
        return out
    if dlg != "none":
        # the confirm panel owns the keyboard and covers the screen (studio.gd _unhandled_key_input / _show_confirm)
        if dlg == "cancel":
            out.append(("Enter: Seguir editando (default)", {K, E}, mk(dlg="none")))
            out.append(("row 1: Seguir editando", {M}, mk(dlg="none")))
            out.append(("row 2: Descartar y salir", {M}, DONE))
            out.append(("Esc: " + ("keep editing" if "esc-keeps-editing" in bugs else "discard and leave"), {K, E}, mk(dlg="none") if "esc-keeps-editing" in bugs else DONE))
        elif dlg == "evolve":
            out.append(("Enter / row 1: Evolucionar (the core accepts what was offered)", {K, M, E}, HATCH))
            out.append(("row 2: Seguir editando", {M}, mk(dlg="none")))
            out.append(("row 3: Descartar y salir", {M}, DONE))
            out.append(("Esc: keep editing", {K, E}, mk(dlg="none")))
        else:   # refuse / guard: the default row keeps editing, the second discards
            out.append(("Enter: Seguir editando (default)", {K, E}, mk(dlg="none")))
            out.append(("row 1: Seguir editando", {M}, mk(dlg="none")))
            out.append(("row 2: Descartar y salir", {M}, DONE))
            out.append(("Esc: keep editing", {K, E}, mk(dlg="none")))
        if "dialog-stack" in bugs:
            out.append(("Done while a panel is open", {M}, mk(dlg="cancel" if dlg != "cancel" else "evolve")))
        return out
    # ---- no dialog ----
    # keyboard
    if busy == "none":
        out.append(("Enter (Done)", {K, E}, after_done(s, refuse, guard, bugs)))
        out.append(("Esc (Cancel)", {K, E}, after_cancel(s, bugs)))
    else:
        if not (busy == "other" and "esc-ignored-in-drag" in bugs) and not (busy == "pending" and "pending-no-esc" in bugs):
            out.append(("Esc drops what is in hand", {K, E}, mk(busy="none")))
        # Enter is ignored while something is in hand (studio.gd: `_drag.is_empty() and _pending_type == ""`)
    out.append(("Ctrl+O", {K}, mk(dlg="file")))
    if sel:
        out.append(("Delete", {K, M}, mk(sel=0, bits=bits & ~OTHER if bits & OTHER else (bits & ~EYE if bits & EYE else bits), cls=FREE if cls == NONE else cls, bud="room")))
        out.append(("arrow keys nudge the selected part", {K}, mk(cls=FREE if cls == NONE else cls)))
    out.append(("Ctrl+Z", {K, M}, mk(cls=NONE if cls != NONE else cls)))
    # mouse
    done_state = after_done(mk(busy="none"), refuse, guard, bugs)
    out.append(("Done button", {M}, done_state))
    cancel_state = after_cancel(mk(busy="none"), bugs)
    out.append(("Cancel button", {M}, cancel_state))
    if "dialog-stack" in bugs:
        pass
    out.append(("folder menu, Import / Export", {M}, mk(dlg="file")))
    if busy == "none":
        if bud == "room":
            out.append(("press on a palette part", {M}, mk(busy="new")))
            out.append(("click a palette part", {M}, mk(busy="pending")))
        else:
            out.append(("press a palette part that does not fit: a line says what it costs", {M}, s))
        out.append(("press a part", {M}, mk(busy="other", sel=1)))
        out.append(("press empty space (camera)", {M}, mk(busy="other", sel=0)))
        out.append(("wheel over a part", {M}, mk(cls=FREE if cls == NONE else cls)))
    elif busy == "new":
        out.append(("release over the body: the part lands", {M}, mk(busy="none", sel=1, bits=bits | OTHER, cls=OK if cls in (NONE, FREE) else cls)))
        out.append(("release off the body: nothing lands", {M}, mk(busy="none")))
        out.append(("release over the body: the part lands (eye)", {M}, mk(busy="none", sel=1, bits=bits | EYE, cls=FREE if cls == NONE else cls, bud="full")))
        out.append(("release over the body: the part lands (mouth)", {M}, mk(busy="none", sel=1, bits=bits | MOUTH, cls=OK if cls in (NONE, FREE) else cls)))
        out.append(("release over the body: the part lands (legs)", {M}, mk(busy="none", sel=1, bits=bits | LEGS, cls=OK if cls in (NONE, FREE) else cls)))
    elif busy == "other":
        out.append(("release", {M}, mk(busy="none")))
        out.append(("release a part off the body: it is removed", {M}, mk(busy="none", sel=0, bits=bits & ~EYE, cls=FREE if cls == NONE else cls, bud="room")))
        out.append(("release a mouth off the body: it is removed", {M}, mk(busy="none", sel=0, bits=bits & ~MOUTH, cls=FREE if cls == NONE else cls, bud="room")))
        out.append(("release a leg off the body: it is removed", {M}, mk(busy="none", sel=0, bits=bits & ~LEGS, cls=FREE if cls == NONE else cls, bud="room")))
    elif busy == "pending":
        out.append(("click the body: the part lands", {M}, mk(busy="none", sel=1, bits=bits | OTHER, cls=OK if cls in (NONE, FREE) else cls)))
        out.append(("click empty space: a line says where to put it", {M}, s))
    # edits through sliders / paint (mouse): the pending class and validity change
    if busy == "none":
        out.append(("paint / sliders: a free change", {M}, mk(cls=FREE if cls == NONE else cls, inv=0)))
        out.append(("combine parts the core refuses", {M}, mk(inv=1, cls=FREE if cls == NONE else cls)))
        out.append(("add a priced level / part", {M}, mk(cls=OK, bud="full" if bud == "room" else bud)))
        out.append(("level costs more than the balance", {M}, mk(cls=COST)))
        out.append(("the lifetime DNA is below the first growth", {M}, mk(cls=GAP)))
    return out


def after_done(s, refuse, guard, bugs):
    """studio.gd request_done."""
    busy, dlg, cls, sel, bits, bud, inv = s
    s = (("none", dlg, cls, sel, bits, bud, inv))
    if cls == NONE:
        return DONE                       # nothing changed: leave, the body is the one that was loaded
    if refuse and guard and body_bad(bits):
        return ("none", "guard", cls, sel, bits, bud, inv)
    if inv and "done-applies-invalid" not in bugs:
        return s                          # the core refuses the body: a toast in words, back in the editor
    if cls == FREE:
        return HATCH                      # applied (rc 0): the world reloads the body and plays the hatch
    if cls == OK:
        return HATCH                      # review-feel F3: Done says the price and evolves at once
    if cls == GAP or cls == COST:
        return ("none", "refuse", cls, sel, bits, bud, inv)
    return s


def after_cancel(s, bugs=frozenset()):
    """studio.gd request_cancel at the nest: the sketch is dropped, no DNA was spent, nothing is asked (A260.7)."""
    busy, dlg, cls, sel, bits, bud, inv = s
    if cls == NONE or not {"cancel-asks", "esc-keeps-editing"} & set(bugs):
        return DONE
    return ("none", "cancel", cls, sel, bits, bud, inv)


def explore(refuse, guard, bugs):
    starts = start_states(refuse)
    seen = set(starts)
    q = deque(starts)
    adj = {}
    while q:
        s = q.popleft()
        adj[s] = succ(s, refuse, guard, bugs)
        for _, _, t in adj[s]:
            if t not in seen:
                seen.add(t)
                q.append(t)
    adj.setdefault(DONE, [])
    seen.add(DONE)
    return seen, adj


def can_reach_done(seen, adj, modes):
    radj = {s: [] for s in seen}
    for s in seen:
        for lab, md, t in adj[s]:
            if md & modes:
                radj[t].append(s)
    good = {DONE}
    q = deque([DONE])
    while q:
        t = q.popleft()
        for s in radj[t]:
            if s not in good:
                good.add(s)
                q.append(s)
    return good


def describe(s):
    if s in (DONE, HATCH):
        return s
    busy, dlg, cls, sel, bits, bud, inv = s
    parts = [n for n, b in (("mouth", MOUTH), ("legs", LEGS), ("eye", EYE), ("other part", OTHER)) if bits & b]
    return "busy=%s dialog=%s pending=%s sel=%s parts=[%s] budget=%s%s" % (busy, dlg, CNAME[cls], bool(sel), ",".join(parts) or "none", bud, " body-refused-by-core" if inv else "")


def run(refuse=False, guard=False, bugs=(), verbose=True, label=""):
    bugs = set(bugs)
    seen, adj = explore(refuse, guard, bugs)
    tag = "[editor states%s%s%s%s]" % (" refuse" if refuse else "", " guard" if guard else "", " bug=" + ",".join(sorted(bugs)) if bugs else "", " " + label if label else "")
    live = [s for s in seen if s != DONE]
    keys = can_reach_done(seen, adj, {K, T})
    enter_esc = can_reach_done(seen, adj, {E, T})
    mouse = can_reach_done(seen, adj, {M, T})
    stuck_keys = [s for s in live if s not in keys]
    stuck_ee = [s for s in live if s not in enter_esc]
    stuck_mouse = [s for s in live if s not in mouse]
    noinput = [s for s in live if not any(t != s for _, _, t in adj[s])]
    # c1: from a state with a dialog, an opening input never leads to a different dialog (stacking); opening inputs: Done / Cancel / Enter / Esc / Ctrl+O
    stack = []
    for s in live:
        if s == HATCH:
            continue
        if s[1] != "none":
            for lab, md, t in adj[s]:
                if t not in (DONE, HATCH) and t[1] != "none" and t[1] != s[1]:
                    stack.append((s, lab, t))
    # c2: every dialog state has a dismissal by one key and by one click that reaches a state with no dialog (or leaves)
    nodismiss = []
    for s in live:
        if s == HATCH or s[1] == "none":
            continue
        for modes in ({K}, {M}):
            if not any((md & modes) and (t in (DONE, HATCH) or t[1] == "none") for _, md, t in adj[s]):
                nodismiss.append((s, "key" if modes == {K} else "click"))
    # f: leaving without evolving is one press and no question (A260.7)
    asks = [(s, lab) for s in live if s != HATCH and s[1] == "none" for lab, md, t in adj[s]
            if (lab == "Cancel button" or lab == "Esc (Cancel)") and t != DONE]
    # d: an apply never carries a body the game refuses; an apply only follows what the core accepts (inv = 0)
    bad_apply = []
    for s in live:
        if s == HATCH:
            continue
        for lab, md, t in adj[s]:
            if t == HATCH:
                if refuse and body_bad(s[4]):
                    bad_apply.append((s, lab))
                if s[6]:
                    bad_apply.append((s, lab + " (core refuses this body)"))
    # e: the hatch ends by time, by key and by click
    hatch_ok = HATCH not in seen or all(any(md & {m} for _, md, _ in adj[HATCH]) for m in (K, M, T))
    results = [
        ("a. a way out with the keyboard alone from every state", not stuck_keys, "%d states" % len(stuck_keys)),
        ("a. a way out with Enter and Esc alone from every state", not stuck_ee, "%d states" % len(stuck_ee)),
        ("a. a way out with the mouse alone from every state", not stuck_mouse, "%d states" % len(stuck_mouse)),
        ("b. no state accepts no input", not noinput, "%d states" % len(noinput)),
        ("c. no dialog opens on top of another one", not stack, "%d transitions" % len(stack)),
        ("c. every dialog has a one-key and a one-click way out", not nodismiss, "%d cases" % len(nodismiss)),
        ("d. an apply never carries a body the game or the core refuses", not bad_apply, "%d transitions" % len(bad_apply)),
        ("e. the hatch ends by itself, by a key and by a click", hatch_ok, "no skip"),
        ("f. Cancel, and Esc with an empty hand, leave in one press and ask nothing", not asks, "%d transitions" % len(asks)),
    ]
    if verbose:
        edges = sum(len(v) for v in adj.values())
        print("%s reachable states %d, transitions %d" % (tag, len(seen), edges))
        for name, ok, why in results:
            print("%s %s: %s" % (tag, name, "PROVED" if ok else "FAILED, " + why))
        for name, items in (("keyboard", stuck_keys), ("Enter and Esc", stuck_ee), ("mouse", stuck_mouse)):
            for s in items[:1]:
                print("  stuck with the %s alone: %s" % (name, describe(s)))
        for s, lab in bad_apply[:1]:
            print("  leaves with a body the game refuses: %s, input '%s'" % (describe(s), lab))
        for s, lab, t in stack[:1]:
            print("  stacked panels: %s, input '%s' -> %s" % (describe(s), lab, describe(t)))
        for s in noinput[:1]:
            print("  accepts no input: %s" % describe(s))
    return all(r[1] for r in results), len(seen), results


def tie_table():
    """What the real editor must do, for the states the nest editor can be driven into headless (busy x pending class), by the inputs both share.
    The state labels the tie reads are busy (none|new|other|pending), dialog (none|cancel|evolve|refuse|exit) and, for exit, nothing else."""
    rows = []
    for busy in ("none", "new", "other", "pending"):
        for cls in (NONE, FREE, OK, GAP, COST):
            s = (busy, "none", cls, 0, MOUTH | LEGS, "room", 0)
            for inp, label in (("Enter", "Enter (Done)"), ("Esc", "Esc (Cancel)"), ("Done", "Done button"), ("Cancel", "Cancel button")):
                edges = succ(s, False, False, set())
                if busy != "none" and inp in ("Enter",):
                    t = s                     # ignored while something is in hand
                elif busy != "none" and inp == "Esc":
                    t = ("none",) + s[1:]
                else:
                    t = None
                    for lab, md, tt in edges:
                        if lab.startswith(label.split(" (")[0]) or lab == label:
                            t = tt
                    if t is None:
                        continue
                rows.append({"busy": busy, "cls": cls, "input": inp, "result": tlabel(t)})
            if busy in ("new", "other"):
                rows.append({"busy": busy, "cls": cls, "input": "Release", "result": "busy=none dialog=none"})
    return rows


def tlabel(t):
    if t == DONE:
        return "exit"
    if t == HATCH:
        return "exit"          # the apply emits exit_requested / the host plays the hatch
    return "busy=%s dialog=%s" % (t[0], t[1])


def main(argv):
    refuse = "--refuse" in argv
    guard = "--guard" in argv
    bugs = [a.split("=", 1)[1] for a in argv if a.startswith("--bug=")]
    for i, a in enumerate(argv):
        if a == "--tie-table":
            json.dump(tie_table(), open(argv[i + 1], "w"))
            return 0
    ok, n, _ = run(refuse, guard, bugs)
    print("RESULT:", "all properties hold" if ok else "PROPERTY VIOLATED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
