#!/usr/bin/env python3
"""The owner's movement labels (docs/briefs/movement-label-tool.md, A224, tracker M10.2). Stdlib only.
  labels.py import [--from <file>]      copy new lines of the game's user file into docs/evidence/loco/labels/owner.jsonl (sorted, de-duplicated by id)
  labels.py stats [--file <jsonl>]      counts by verdict / where / course / body, and the agreement on repeats
  labels.py against <eval dir>          join the labels with a movement-eval run (cases.json[.gz]) and print, per check, how many good clips trip it,
                                        how many off clips trip it, and how many off clips trip nothing. A different build is said so and still printed.
The default user file is ~/.local/share/godot/app_userdata/Primigenia/movement_labels.jsonl."""
import argparse
import collections
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OWNER = os.path.join(ROOT, "docs", "evidence", "loco", "labels", "owner.jsonl")
USER_FILE = os.path.expanduser("~/.local/share/godot/app_userdata/Primigenia/movement_labels.jsonl")
SCHEMA = "primigenia.movement_label/1"
sys.path.insert(0, HERE)
from eval_sets import group_of, open_cases  # noqa: E402


def read_lines(path):
    out = []
    if not os.path.exists(path):
        return out
    for ln in open(path, encoding="utf-8"):
        ln = ln.strip()
        if not ln:
            continue
        try:
            d = json.loads(ln)
        except ValueError:
            continue          # a half-written last line is not an error
        if isinstance(d, dict) and d.get("schema") == SCHEMA:
            out.append(d)
    return out


def write_lines(path, lines):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        for d in lines:
            f.write(json.dumps(d, sort_keys=True, ensure_ascii=False) + "\n")


def sort_key(d):
    return (d.get("time", ""), d.get("id", ""))


def do_import(src, dst=OWNER):
    have = {d["id"]: d for d in read_lines(dst)}
    new = [d for d in read_lines(src) if d.get("id") not in have]
    for d in new:
        have[d["id"]] = d
    write_lines(dst, sorted(have.values(), key=sort_key))
    return len(new), len(have)


def case_key(d):
    p = d.get("pair") or {}
    return (d["body"], d["course"], p.get("other_body", ""), p.get("other_course", ""))


def effective(lines):
    """The label that counts per case: the newest line that no other line replaces. A repeat is its own judgement, kept apart."""
    replaced = {d["replaces"] for d in lines if d.get("replaces")}
    out = {}
    for d in sorted(lines, key=sort_key):
        if d["id"] in replaced or d.get("repeat_of"):
            continue
        out[(d.get("deck"), case_key(d))] = d
    return out


def agreement(lines):
    """Repeats against the line they repeat: {n, same_verdict, both_decided, same_where} (a skip is not a disagreement, it is not counted)."""
    byid = {d["id"]: d for d in lines}
    n = same = both = same_where = 0
    for d in lines:
        o = byid.get(d.get("repeat_of") or "")
        if o is None:
            continue
        n += 1
        if d["verdict"] in ("good", "off") and o["verdict"] in ("good", "off"):
            both += 1
            if d["verdict"] == o["verdict"]:
                same += 1
                if d["verdict"] == "off" and set(d.get("where", [])) == set(o.get("where", [])):
                    same_where += 1
    return {"repeats": n, "both_decided": both, "same_verdict": same, "same_where_of_off": same_where}


def stats(lines):
    eff = list(effective(lines).values())
    out = ["%d lines, %d cases with a label now (%d changed after the first answer), %d repeats" % (
        len(lines), len(eff), sum(1 for d in lines if d.get("replaces")), sum(1 for d in lines if d.get("repeat_of")))]
    for title, key in (("verdict", lambda d: [d["verdict"]]), ("where", lambda d: d.get("where") or (["(none given)"] if d["verdict"] == "off" else [])),
                       ("deck", lambda d: [d.get("deck")]), ("course", lambda d: [d["course"]]), ("body", lambda d: [d["body"]])):
        c = collections.Counter()
        for d in eff:
            for k in key(d):
                c[k] += 1
        out.append("%s: " % title + (", ".join("%s %d" % (k, v) for k, v in c.most_common()) or "-"))
    a = agreement(lines)
    if a["repeats"]:
        both = a["both_decided"]
        out.append("repeats: %d, both decided %d, same verdict %d (%s)%s" % (
            a["repeats"], both, a["same_verdict"], ("%.0f%%" % (100.0 * a["same_verdict"] / both)) if both else "n/a",
            ", same 'where' on the off ones %d" % a["same_where_of_off"] if a["same_where_of_off"] else ""))
    else:
        out.append("repeats: none yet")
    return "\n".join(out)


def build_matches(label_build, run_commit):
    """Labels carry '<sha8>' or '<sha8>+dirty'; a run carries its commit. Same build = same sha and a clean label."""
    if not run_commit or not label_build or label_build == "unknown":
        return False
    sha = label_build.split("+")[0]
    return (sha.startswith(run_commit) or run_commit.startswith(sha)) and not label_build.endswith("+dirty")


def against(lines, eval_dir):
    with open_cases(eval_dir) as f:
        data = json.load(f)
    run = {}
    rp = os.path.join(eval_dir, "run.json")
    if os.path.exists(rp):
        run = json.load(open(rp))
    cases = {(c["body"], c["course"]): c for c in data["cases"] if "broken" in c}
    out = []
    builds = sorted({d.get("build", "") for d in lines})
    ok = all(build_matches(b, run.get("commit", "")) for b in builds) if builds else True
    if not ok:
        out.append("BUILD MISMATCH: labels were made at %s, the eval run is %s. The counts below join different code, read them as a rough guide only." % (
            ", ".join(builds) or "-", run.get("commit", "unknown")))
    good = collections.Counter()
    off = collections.Counter()
    n_good = n_off = off_nothing = joined = 0
    skipped_no_case = 0
    off_where = collections.defaultdict(collections.Counter)
    per_case = {}
    for (deck, key), d in sorted(effective(lines).items(), key=lambda kv: sort_key(kv[1])):
        if d["verdict"] in ("good", "off") and d.get("deck") != "pairs":
            per_case[(d["body"], d["course"])] = d          # the same case in two decks counts once, the newest answer
    for d in per_case.values():
        c = cases.get((d["body"], d["course"]))
        if c is None:
            skipped_no_case += 1
            continue
        joined += 1
        broke = sorted(k for k, v in c["broken"].items() if v["broken"])
        if d["verdict"] == "good":
            n_good += 1
            for k in broke:
                good[k] += 1
        else:
            n_off += 1
            if not broke:
                off_nothing += 1
            for k in broke:
                off[k] += 1
                for w in d.get("where") or ["(none given)"]:
                    off_where[k][w] += 1
    out.append("joined %d labelled clips with the run (%d good, %d off); %d labelled clips have no case in the run" % (joined, n_good, n_off, skipped_no_case))
    checks = sorted(set(good) | set(off), key=lambda k: (-(off[k] + good[k]), k))
    out.append("%-18s %10s %10s   what the owner said on the off clips that trip it" % ("check", "good trips", "off trips"))
    for k in checks:
        out.append("%-18s %10d %10d   %s" % (k, good[k], off[k], ", ".join("%s %d" % kv for kv in off_where[k].most_common(3))))
    out.append("off clips that trip no check: %d of %d" % (off_nothing, n_off))
    return "\n".join(out), ok


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    pi = sub.add_parser("import")
    pi.add_argument("--from", dest="src", default=USER_FILE)
    ps = sub.add_parser("stats")
    ps.add_argument("--file", default=OWNER)
    pa = sub.add_parser("against")
    pa.add_argument("eval_dir")
    pa.add_argument("--file", default=OWNER)
    a = ap.parse_args(argv)
    if a.cmd == "import":
        if not os.path.exists(a.src):
            print("no label file at %s (the owner has not labelled anything on this machine yet)" % a.src)
            return 1
        added, total = do_import(a.src)
        print("imported %d new line(s) from %s; %s now holds %d" % (added, a.src, os.path.relpath(OWNER, ROOT), total))
    elif a.cmd == "stats":
        print(stats(read_lines(a.file)))
    else:
        text, _ = against(read_lines(a.file), a.eval_dir)
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
