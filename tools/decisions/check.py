#!/usr/bin/env python3
"""Decision register checker (DR-1, docs/briefs/decision-register.md).

  check.py [check]        schema + citation checks (exit 1 on errors, 2 if no register)
  check.py impact <id>    every file:line citing a decision or rule
  check.py holds          write docs/decisions/holds/<area>.md
  check.py coverage       write docs/decisions/COVERAGE.md

Options: --root <repo root> (default: two levels above this file),
         --register <path>  (default: <root>/docs/decisions/register.json).
Standard library only. Output is deterministic (no timestamps).
"""
import argparse
import json
import os
import re
import sys

AREAS = ["combat", "growth", "social", "world", "look", "motion", "creator",
         "cell", "lore", "audio", "ui", "process", "tech"]
KINDS = ["number", "behaviour", "taste", "process"]
DEC_STATUS = ["active", "partly_replaced", "replaced", "retired"]
RULE_STATUS = ["active", "replaced", "retired"]
CHECK_TYPES = ["test", "owner", "none"]

CODE_DIRS = ["core", "godot", "tests", "tools"]
DOC_DIRS = ["docs/briefs", "docs/plans", "lore"]
SKIP_NAMES = {".git", "build", "node_modules", ".godot"}
# Paths (relative to root, '/' separated) never scanned.
SKIP_PATHS = ["godot/bin", "art/reference", "docs/evidence", "docs/decisions",
              "docs/DESIGN.md"]
SKIP_PREFIXES = ["tools/decisions/tests"]  # fixtures and tests cite fake ids
MAX_BYTES = 4 * 1024 * 1024

# A174 or A174.1 as a whole token. Not preceded by a word char or '#'
# (BA174, #A174FF); not followed by a word char or '.<digit>' (A174FF, A174.100).
# Also not task ids such as W11-A3, D-A1, FL-A2 (letter other than A, or two letters, then '-').
TOKEN = re.compile(r"(?<![\w#])(?<![B-Z]\d-)(?<![B-Z]\d\d-)(?<![B-Z]\d\d\d-)(?<![B-Z]-)(?<![A-Z][A-Z]-)A(\d{1,3})(\.\d{1,2})?(?!\w|\.\d)")


def nat_key(ident):
    return tuple(int(n) for n in re.findall(r"\d+", ident))


def sort_ids(ids):
    return sorted(ids, key=nat_key)


class Register:
    def __init__(self, data):
        if isinstance(data, dict):
            data = data.get("decisions", [])
        self.decisions = data
        self.dec = {}
        self.rule = {}
        self.rule_dec = {}
        for d in self.decisions:
            if isinstance(d, dict) and isinstance(d.get("id"), str):
                self.dec.setdefault(d["id"], d)
                for r in d.get("rules") or []:
                    if isinstance(r, dict) and isinstance(r.get("id"), str):
                        self.rule.setdefault(r["id"], r)
                        self.rule_dec.setdefault(r["id"], d)

    def eff_status(self, rid):
        r = self.rule[rid]
        d = self.rule_dec[rid]
        if d.get("status") in ("replaced", "retired"):
            return d["status"]
        return r.get("status", "active")


# ---------------------------------------------------------------- schema
def schema_check(reg, root):
    errs = []

    def err(where, msg):
        errs.append("%s: %s" % (where, msg))

    seen = set()
    prev = None
    for d in reg.decisions:
        if not isinstance(d, dict):
            err("register", "decision entry is not an object")
            continue
        did = d.get("id")
        if not isinstance(did, str) or not re.fullmatch(r"A\d+", did):
            err("register", "bad decision id %r" % (did,))
            continue
        if did in seen:
            err(did, "duplicate decision id")
        elif prev is not None and nat_key(did) < nat_key(prev):
            err(did, "out of order (after %s)" % prev)
        seen.add(did)
        prev = did
        for f in ("date", "title"):
            if not isinstance(d.get(f), str) or not d.get(f):
                err(did, "missing %s" % f)
        st = d.get("status")
        if st not in DEC_STATUS:
            err(did, "status %r not in %s" % (st, "|".join(DEC_STATUS)))
        if st == "replaced" and not d.get("replaced_by"):
            err(did, "status replaced but no replaced_by")
        rules = d.get("rules")
        if not isinstance(rules, list):
            err(did, "rules is not a list")
            rules = []
        rseen = set()
        for r in rules:
            if not isinstance(r, dict):
                err(did, "rule entry is not an object")
                continue
            rid = r.get("id")
            if not isinstance(rid, str) or not re.fullmatch(re.escape(did) + r"\.\d+", rid):
                err(did, "bad rule id %r" % (rid,))
                continue
            if rid in rseen or (rid in reg.rule and reg.rule_dec[rid] is not d):
                err(rid, "duplicate rule id")
            rseen.add(rid)
            if not isinstance(r.get("text"), str) or not r.get("text"):
                err(rid, "missing text")
            if r.get("area") not in AREAS:
                err(rid, "area %r not in %s" % (r.get("area"), "|".join(AREAS)))
            if r.get("kind") not in KINDS:
                err(rid, "kind %r not in %s" % (r.get("kind"), "|".join(KINDS)))
            rst = r.get("status")
            if rst not in RULE_STATUS:
                err(rid, "status %r not in %s" % (rst, "|".join(RULE_STATUS)))
            if rst == "replaced" and not r.get("replaced_by"):
                err(rid, "status replaced but no replaced_by")
            if st == "active" and rst in ("replaced", "retired"):
                err(rid, "rule %s inside an active decision (use partly_replaced)" % rst)
            if "values" in r and not isinstance(r["values"], dict):
                err(rid, "values is not an object")
            for ref in r.get("replaced_by") or []:
                _check_target(reg, rid, ref, err)
            _check_files(root, rid, r, err)
        for ref in d.get("replaced_by") or []:
            _check_target(reg, did, ref, err)
    return errs


def _check_target(reg, where, ref, err):
    if ref not in reg.dec and ref not in reg.rule:
        err(where, "replaced_by %s does not exist" % ref)
    if ref == where:
        err(where, "replaced_by points at itself")


def _check_files(root, rid, r, err):
    src = r.get("source") or []
    if not isinstance(src, list):
        err(rid, "source is not a list")
        src = []
    for p in src:
        if not os.path.isfile(os.path.join(root, p)):
            err(rid, "source file missing: %s" % p)
    chk = r.get("check")
    if chk is None:
        return
    if not isinstance(chk, dict):
        err(rid, "check is not an object")
        return
    ct = chk.get("type")
    if ct not in CHECK_TYPES:
        err(rid, "check.type %r not in %s" % (ct, "|".join(CHECK_TYPES)))
    ref = chk.get("ref")
    if ct == "test" and not ref:
        err(rid, "check.type test needs check.ref")
    if ref and ct == "test" and not os.path.isfile(os.path.join(root, ref)):
        err(rid, "check.ref file missing: %s" % ref)


# ---------------------------------------------------------------- DESIGN.md
# Decision ids that may exist in only one of DESIGN.md and the register (warning,
# not error). Empty today: both hold A1..A214. Any id above A214 is always an error.
LEGACY_UNPAIRED = set()
DESIGN_ROW = re.compile(r"\|\s*(A\d+)\s*\|")


def design_check(reg, root):
    """Return (errors, warnings) comparing docs/DESIGN.md decision rows with the register."""
    path = os.path.join(root, "docs", "DESIGN.md")
    if not os.path.isfile(path):
        return [], []
    errs, warns = [], []
    first = {}
    with open(path, encoding="utf-8", errors="replace") as fh:
        for ln, line in enumerate(fh, 1):
            m = DESIGN_ROW.match(line)
            if not m:
                continue
            did = m.group(1)
            if did in first:
                errs.append("docs/DESIGN.md:%d: duplicate decision id %s (first at line %d)" % (
                    ln, did, first[did]))
            else:
                first[did] = ln

    def report(did, msg):
        if did in LEGACY_UNPAIRED:
            warns.append("%s: warning: %s" % (did, msg))
        else:
            errs.append("%s: %s" % (did, msg))

    for did in sort_ids(set(first) - set(reg.dec)):
        report(did, "row in docs/DESIGN.md (line %d) has no entry in the register" % first[did])
    for did in sort_ids(set(reg.dec) - set(first)):
        report(did, "in the register but has no row in docs/DESIGN.md")
    return errs, warns


# ---------------------------------------------------------------- scan
def _skipped(rel):
    if rel in SKIP_PATHS or any(rel.startswith(p + "/") for p in SKIP_PATHS):
        return True
    return any(rel.startswith(p) for p in SKIP_PREFIXES)


def iter_files(root):
    """Yield (rel_path, is_code) for every text-candidate file in scan dirs."""
    for base, is_code in [(d, True) for d in CODE_DIRS] + [(d, False) for d in DOC_DIRS]:
        top = os.path.join(root, base)
        if not os.path.isdir(top):
            continue
        for cur, dirs, files in os.walk(top):
            rel_cur = os.path.relpath(cur, root).replace(os.sep, "/")
            dirs[:] = sorted(d for d in dirs if d not in SKIP_NAMES
                             and not _skipped(rel_cur + "/" + d))
            for f in sorted(files):
                rel = rel_cur + "/" + f
                if _skipped(rel):
                    continue
                yield rel, is_code


def read_text(path):
    try:
        if os.path.getsize(path) > MAX_BYTES:
            return None
        with open(path, "rb") as fh:
            data = fh.read()
    except OSError:
        return None
    if b"\0" in data[:8192]:
        return None
    return data.decode("utf-8", "replace")


def scan(reg, root):
    """Return a list of citations (path, line, token, is_code), sorted."""
    out = []
    for rel, is_code in iter_files(root):
        text = read_text(os.path.join(root, rel))
        if text is None or "A" not in text:
            continue
        for ln, line in enumerate(text.split("\n"), 1):
            if "A" not in line:
                continue
            seen = set()
            for m in TOKEN.finditer(line):
                did = "A" + m.group(1)
                if did not in reg.dec:
                    continue
                tok = did + (m.group(2) or "")
                if tok in seen:
                    continue
                seen.add(tok)
                out.append((rel, ln, tok, is_code))
    out.sort(key=lambda c: (c[0], c[1], nat_key(c[2])))
    return out


def judge(reg, tok):
    """Return (kind, message) for a citation; kind in ok|stale|partial."""
    if "." in tok:
        did = tok.split(".")[0]
        if tok in reg.rule:
            st = reg.eff_status(tok)
            r = reg.rule[tok]
            if st == "replaced":
                by = r.get("replaced_by") or reg.rule_dec[tok].get("replaced_by") or []
                return "stale", "%s replaced by %s: %s" % (tok, ", ".join(by), r.get("text", ""))
            if st == "retired":
                return "stale", "%s retired: %s" % (tok, r.get("text", ""))
            return "ok", ""
        d = reg.dec[did]
        if d.get("status") == "replaced":
            return "stale", "%s replaced by %s: %s" % (tok, ", ".join(d.get("replaced_by") or []), d.get("title", ""))
        if d.get("status") == "retired":
            return "stale", "%s retired: %s" % (tok, d.get("title", ""))
        return "ok", ""
    d = reg.dec[tok]
    st = d.get("status")
    if st == "replaced":
        return "stale", "%s replaced by %s: %s" % (tok, ", ".join(d.get("replaced_by") or []), d.get("title", ""))
    if st == "retired":
        return "stale", "%s retired: %s" % (tok, d.get("title", ""))
    if st == "partly_replaced":
        gone = [r["id"] for r in d.get("rules") or []
                if isinstance(r, dict) and r.get("status") in ("replaced", "retired")]
        return "partial", "%s is partly replaced (replaced rules: %s); cite a rule number" % (
            tok, ", ".join(sort_ids(gone)) or "none listed")
    return "ok", ""


def citation_check(reg, root):
    errors, warnings = [], []
    for rel, ln, tok, is_code in scan(reg, root):
        kind, msg = judge(reg, tok)
        if kind == "stale":
            if is_code:
                errors.append("%s:%d: %s" % (rel, ln, msg))
            else:
                warnings.append("%s:%d: warning: %s" % (rel, ln, msg))
        elif kind == "partial":
            warnings.append("%s:%d: warning: %s" % (rel, ln, msg))
    return errors, warnings


# ---------------------------------------------------------------- commands
def load(args):
    path = args.register or os.path.join(args.root, "docs", "decisions", "register.json")
    if not os.path.isfile(path):
        print("check.py: register not found: %s" % path, file=sys.stderr)
        print("  (docs/decisions/register.json comes from the plan/decision-register branch; "
              "pass --register <path> to use another file)", file=sys.stderr)
        sys.exit(2)
    try:
        with open(path, encoding="utf-8") as fh:
            return Register(json.load(fh)), path
    except (OSError, ValueError) as e:
        print("check.py: cannot read register %s: %s" % (path, e), file=sys.stderr)
        sys.exit(2)


def cmd_check(args):
    reg, path = load(args)
    errs = schema_check(reg, args.root)
    derrs, dwarns = design_check(reg, args.root)
    for e in errs:
        print("register: " + e)
    for e in derrs:
        print("design: " + e)
    if errs or derrs:
        for w in dwarns:
            print("design: " + w)
        print("FAIL schema: %d error(s); citation scan skipped" % (len(errs) + len(derrs)))
        return 1
    errors, warnings = citation_check(reg, args.root)
    warnings = ["design: " + w for w in dwarns] + warnings
    for w in warnings:
        print(w)
    for e in errors:
        print(e)
    print("%s: %d decisions, %d rules, %d stale citation(s) in code, %d warning(s)" % (
        "FAIL" if errors else "OK", len(reg.dec), len(reg.rule), len(errors), len(warnings)))
    return 1 if errors else 0


def cmd_impact(args):
    reg, _ = load(args)
    tid = args.id
    did = tid.split(".")[0]
    if tid not in reg.dec and tid not in reg.rule:
        print("check.py: unknown decision or rule id: %s" % tid, file=sys.stderr)
        return 2
    if tid in reg.rule:
        r = reg.rule[tid]
        print("%s [%s] %s" % (tid, reg.eff_status(tid), r.get("text", "")))
    else:
        d = reg.dec[tid]
        print("%s [%s] %s" % (tid, d.get("status"), d.get("title", "")))
    exact, family = [], []
    for rel, ln, tok, _ in scan(reg, args.root):
        if tok == tid:
            exact.append((rel, ln, tok))
        elif tok == did and tid != did:
            family.append((rel, ln, tok))
        elif tid == did and tok.startswith(did + "."):
            exact.append((rel, ln, tok))
    print("citations of %s: %d" % (tid, len(exact)))
    for rel, ln, tok in exact:
        print("%s:%d: %s" % (rel, ln, tok))
    if family:
        print("citations of the whole decision %s (no rule number): %d" % (did, len(family)))
        for rel, ln, tok in family:
            print("%s:%d: %s" % (rel, ln, tok))
    return 0


def _check_label(r):
    c = r.get("check") or {}
    t = c.get("type", "none")
    if t == "none" or t not in CHECK_TYPES:
        return "none"
    return "%s %s" % (t, c.get("ref")) if c.get("ref") else t


def active_rules(reg):
    out = []
    for rid in sort_ids(reg.rule):
        if reg.eff_status(rid) == "active":
            out.append(reg.rule[rid])
    return out


def _write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def cmd_holds(args):
    reg, _ = load(args)
    errs = schema_check(reg, args.root)
    if errs:
        print("check.py: schema errors; run `check.py check` first (%d)" % len(errs), file=sys.stderr)
        return 1
    by_area = {}
    for r in active_rules(reg):
        by_area.setdefault(r["area"], []).append(r)
    outdir = os.path.join(args.root, "docs", "decisions", "holds")
    for area in sorted(by_area):
        lines = ["# Holds: %s" % area, "",
                 "Active rules of area `%s`, from docs/decisions/register.json. Generated by "
                 "tools/decisions/check.py holds; do not edit." % area, ""]
        for r in by_area[area]:
            vals = r.get("values")
            vtxt = " values=%s" % json.dumps(vals, sort_keys=True) if vals else ""
            lines.append("- %s [%s] %s%s (check: %s)" % (
                r["id"], r["kind"], r["text"], vtxt, _check_label(r)))
        _write(os.path.join(outdir, area + ".md"), "\n".join(lines) + "\n")
        print("wrote docs/decisions/holds/%s.md (%d rules)" % (area, len(by_area[area])))
    return 0


def cmd_coverage(args):
    reg, _ = load(args)
    errs = schema_check(reg, args.root)
    if errs:
        print("check.py: schema errors; run `check.py check` first (%d)" % len(errs), file=sys.stderr)
        return 1
    rules = active_rules(reg)
    rows = {}
    for r in rules:
        t = (r.get("check") or {}).get("type", "none")
        row = rows.setdefault(r["area"], {"test": 0, "owner": 0, "none": 0})
        row[t if t in ("test", "owner") else "none"] += 1
    L = ["# Coverage of active rules", "",
         "Generated by tools/decisions/check.py coverage from docs/decisions/register.json; do not edit.", "",
         "| area | active rules | test | owner | none |", "|---|---|---|---|---|"]
    tot = {"test": 0, "owner": 0, "none": 0}
    for area in sorted(rows):
        row = rows[area]
        L.append("| %s | %d | %d | %d | %d |" % (area, sum(row.values()), row["test"], row["owner"], row["none"]))
        for k in tot:
            tot[k] += row[k]
    L.append("| **all** | %d | %d | %d | %d |" % (sum(tot.values()), tot["test"], tot["owner"], tot["none"]))
    nb = [r for r in rules if r["kind"] in ("number", "behaviour")]
    nb_test = [r for r in nb if (r.get("check") or {}).get("type") == "test"]
    pct = (100.0 * len(nb_test) / len(nb)) if nb else 0.0
    L += ["", "Share of `number` and `behaviour` rules with a test: %d of %d (%.1f%%)." % (
        len(nb_test), len(nb), pct), "",
        "## Gap list: number and behaviour rules with no check", ""]
    gaps = [r for r in nb if (r.get("check") or {}).get("type", "none") == "none"]
    if not gaps:
        L.append("None.")
    for r in gaps:
        L.append("- %s [%s, %s] %s" % (r["id"], r["area"], r["kind"], r["text"]))
    _write(os.path.join(args.root, "docs", "decisions", "COVERAGE.md"), "\n".join(L) + "\n")
    print("wrote docs/decisions/COVERAGE.md (%d active rules, %d gaps)" % (len(rules), len(gaps)))
    return 0


def cmd_owner_marks(args):
    """Imports the owner's live marks: user://rule_checks.json (the `--arena=rules` deck, {rule: {mark, date, build}}) or user://beat_checks.json (the
    `--arena=beats:bite` cards, {beat: {mark, variant, date, build, rules: [rule ids the beat certifies]}}).
    "holds" sets the rule's check to {"type": "owner", "ref": "", "note": "live <date> <build>"} (a beat adds " beat <id> <variant>"); "no" marks are only listed (they reopen the rule)."""
    reg, path = load(args)
    try:
        with open(args.marks, encoding="utf-8") as fh:
            marks = json.load(fh)
    except (OSError, ValueError) as e:
        print("check.py: cannot read marks %s: %s" % (args.marks, e), file=sys.stderr)
        return 2
    if not isinstance(marks, dict):
        print("check.py: marks file must be a JSON object {rule: {mark, date, build}}", file=sys.stderr)
        return 2
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    by_id = {r["id"]: r for d in data for r in d["rules"]}
    done, no, skipped = [], [], []
    for key in sorted(marks, key=lambda k: (0, nat_key(k)) if k in by_id else (1, (k,))):
        m = marks[key]
        if not isinstance(m, dict):
            skipped.append(key)
            continue
        targets, tag = [key], ""
        if key not in by_id and isinstance(m.get("rules"), list):      # a beat card: the mark speaks for the rules it certifies
            targets = [str(x) for x in m["rules"]]
            tag = " beat %s%s" % (key, (" " + str(m["variant"])) if m.get("variant") else "")
            if not targets:
                skipped.append(key)
        for rid in sort_ids(targets):
            r = by_id.get(rid)
            if r is None or r.get("status") != "active":
                skipped.append(rid)
                continue
            if m.get("mark") == "holds":
                note = ("live %s %s%s" % (m.get("date", ""), m.get("build", ""), tag)).strip()
                r["check"] = {"type": "owner", "ref": "", "note": note}
                done.append(rid)
            elif m.get("mark") == "no":
                no.append(rid)
            else:
                skipped.append(rid)
    if done:
        _write(path, json.dumps(data, indent=1, ensure_ascii=False) + "\n")
    print("owner-marks: %d rule(s) now checked by the owner: %s" % (len(done), ", ".join(done) or "-"))
    print("DOES NOT HOLD (%d, these reopen the rule; the register is not edited): %s" % (len(no), ", ".join(no) or "-"))
    if skipped:
        print("skipped (unknown, not active or unreadable mark): %s" % ", ".join(skipped))
    return 0


def main(argv=None):
    here = os.path.dirname(os.path.abspath(__file__))
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--root", default=os.path.normpath(os.path.join(here, "..", "..")))
    p.add_argument("--register", default=None)
    sub = p.add_subparsers(dest="cmd")
    sub.add_parser("check")
    pi = sub.add_parser("impact")
    pi.add_argument("id")
    sub.add_parser("holds")
    sub.add_parser("coverage")
    po = sub.add_parser("owner-marks")
    po.add_argument("marks")
    args = p.parse_args(argv)
    args.root = os.path.abspath(args.root)
    fn = {None: cmd_check, "check": cmd_check, "impact": cmd_impact,
          "holds": cmd_holds, "coverage": cmd_coverage, "owner-marks": cmd_owner_marks}[args.cmd]
    return fn(args)


if __name__ == "__main__":
    sys.exit(main())
