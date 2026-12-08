#!/usr/bin/env python3
"""Proof of tools/loco/labels.py on a fixture (no Godot, no real labels): import, stats, against. Run: python3 tools/loco/test_labels.py"""
import gzip
import io
import json
import os
import sys
import tempfile
import contextlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import labels  # noqa: E402

fails = 0


def check(ok, what, detail=""):
    global fails
    print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "\n" + str(detail)))
    fails += 0 if ok else 1


def line(i, body, course, verdict, where=(), build="abcd1234", t=None, **kw):
    d = {"schema": labels.SCHEMA, "id": i, "time": t or "2026-12-08T10:00:%02dZ" % int(i[-2:]), "build": build, "body": body, "course": course,
         "deck": "fight", "verdict": verdict, "where": list(where), "marks": [], "text": "", "speed_seen": [1.0], "loops_seen": 1, "seconds_watched": 9.0,
         "repeat_of": None, "pair": None}
    d.update(kw)
    return d


def broken(*names):
    allc = ["foot_slide", "face_foe", "knee_flip", "stalled"]
    return {k: {"broken": k in names, "frames": 5 if k in names else 0} for k in allc}


with tempfile.TemporaryDirectory() as tmp:
    user = os.path.join(tmp, "movement_labels.jsonl")
    owner = os.path.join(tmp, "owner.jsonl")
    rows = [line("l01", "canon:a", "fight_bite", "good"), line("l02", "canon:b", "fight_bite", "off", ["legs", "feet"]),
            line("l03", "canon:c", "fight_bite", "off", ["speed"]), line("l04", "canon:d", "fight_bite", "skip"),
            line("l05", "canon:a", "fight_bite", "good", repeat_of="l01"),       # a repeat that agrees
            line("l06", "canon:b", "fight_bite", "good", repeat_of="l02"),       # a repeat that does not
            line("l07", "canon:c", "fight_bite", "good", replaces="l03", where=[])]  # the owner changed his mind
    with open(user, "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")
        f.write('{"schema": "primigenia.movement_label/1", "id": "half')           # a crash in the middle of a line
    added, total = labels.do_import(user, owner)
    check((added, total) == (7, 7), "import copies 7 lines and skips the half-written one", (added, total))
    added2, total2 = labels.do_import(user, owner)
    check((added2, total2) == (0, 7), "a second import adds nothing (de-duplicated by id)", (added2, total2))
    with open(user, "a") as f:
        f.write("\n" + json.dumps(line("l08", "canon:e", "fight_bite", "off", ["turn"])) + "\n")
    check(labels.do_import(user, owner) == (1, 8), "a later import adds only the new line")
    ls = labels.read_lines(owner)
    check([d["id"] for d in ls] == sorted(d["id"] for d in ls), "owner.jsonl is sorted")
    eff = labels.effective(ls)
    verd = {k[1][0]: v["verdict"] for k, v in eff.items()}
    check(verd == {"canon:a": "good", "canon:b": "off", "canon:c": "good", "canon:d": "skip", "canon:e": "off"}, "the newest line wins, repeats stay apart", verd)
    ag = labels.agreement(ls)
    check(ag["repeats"] == 2 and ag["both_decided"] == 2 and ag["same_verdict"] == 1, "agreement on repeats: 1 of 2", ag)
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        labels.main(["stats", "--file", owner])
    out = buf.getvalue()
    check("verdict: good 2, off 2, skip 1" in out and "same verdict 1 (50%)" in out, "stats prints verdict counts and the agreement", out)
    # against: a fixture eval run at the same build and at another
    ed = os.path.join(tmp, "run")
    os.makedirs(ed)
    cases = [{"body": "canon:a", "course": "fight_bite", "broken": broken("foot_slide")}, {"body": "canon:b", "course": "fight_bite", "broken": broken("foot_slide", "knee_flip")},
             {"body": "canon:c", "course": "fight_bite", "broken": broken("foot_slide")}, {"body": "canon:e", "course": "fight_bite", "broken": broken()}]
    with gzip.open(os.path.join(ed, "cases.json.gz"), "wt") as f:
        json.dump({"version": 1, "bodies": {}, "cases": cases}, f)
    json.dump({"commit": "abcd1234"}, open(os.path.join(ed, "run.json"), "w"))
    text, ok = labels.against(ls, ed)
    rows_ = {ln.split()[0]: ln.split()[1:3] for ln in text.splitlines() if ln.startswith(("foot_slide", "knee_flip", "face_foe"))}
    check(ok and "BUILD MISMATCH" not in text, "same build: no mismatch note", text)
    check(rows_.get("foot_slide") == ["2", "1"] and rows_.get("knee_flip") == ["0", "1"], "per check: good clips tripping it, off clips tripping it", rows_)
    check("off clips that trip no check: 1 of 2" in text, "an off clip that trips nothing is counted", text)
    json.dump({"commit": "99999999"}, open(os.path.join(ed, "run.json"), "w"))
    text2, ok2 = labels.against(ls, ed)
    check((not ok2) and text2.startswith("BUILD MISMATCH") and "foot_slide" in text2, "another build: says so and still prints", text2)
print("failures: %d" % fails)
sys.exit(1 if fails else 0)
