"""The owner's three-way split of the eval's bodies (2026-12-07): (a) what the player meets, (b) the zoo bodies, (c) the random bank.
Every summary, triage and gate output leads with (a). Pure functions of the body id."""
GROUPS = [("a", "player-met: the starters + the 15 canon creatures"), ("b", "zoo: the 7 zoo test bodies"), ("c", "random: the seeded bank (and fresh bodies)")]
STARTERS = ("zoo:start0", "zoo:startB")


def group_of(body):
    if body.startswith("canon:") or body in STARTERS:
        return "a"
    if body.startswith("zoo:"):
        return "b"
    return "c"


def split(cases):
    out = {k: [] for k, _ in GROUPS}
    for c in cases:
        out[group_of(c["body"])].append(c)
    return out


def open_cases(d):
    """cases.json of a run folder, or the gzip of it that a committed baseline keeps (cases.json.gz)."""
    import gzip
    import os
    p = os.path.join(d, "cases.json")
    if os.path.exists(p):
        return open(p)
    return gzip.open(p + ".gz", "rt")
