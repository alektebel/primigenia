# Brief: decision register (DR-1)

Owner, 2026-12-06: "is there any way to formalize these decisions, so that we don't break anything we decided that is still relevant? (imagine if we change opinion)"; then "yeah do that. Is there any way to test that these decisions are correctly reflected in the game?"

**Tracker test:** DR-1. **Pillar:** none (process); it protects every pillar's accepted decisions.

## Problem
`docs/DESIGN.md` is a log of 210 entries (A1–A210, 173 kB). Each is one long paragraph. Nothing marks an entry as replaced, so nobody can tell which parts still hold. Code cites decisions about 1,200 times (`/* A174: ... */`) and nothing checks those citations. There is no way to see whether a decision is actually enforced in the game.

## What gets built
Two branches, merged together.

### 1. The register (`plan/decision-register`, Opus; data and docs only, no code)
`docs/decisions/register.json`, one object per decision, in id order:

```json
{
  "id": "A174",
  "date": "2026-11-26",
  "title": "Valley accepted, pack on evolve, longer spit and charge",
  "status": "active | partly_replaced | replaced | retired",
  "replaced_by": ["A190"],
  "rules": [
    {
      "id": "A174.1",
      "text": "Each generation starts with 3 allies of the new body.",
      "area": "combat | growth | social | world | look | motion | creator | cell | lore | audio | ui | process | tech",
      "kind": "number | behaviour | taste | process",
      "status": "active | replaced | retired",
      "replaced_by": ["A190.2"],
      "values": {"allies_on_evolve": 3},
      "source": ["core/src/stage_pack.c"],
      "check": {"type": "test | owner | none", "ref": "tests/test_pack.c", "note": ""}
    }
  ]
}
```

Rules for writing it:
- **One rule = one sentence that can be true or false of the game.** Session narration, merge notes and quotes are not rules; leave them in DESIGN.md.
- A rule is `replaced` only when a later entry says something incompatible about the same thing. Name the replacing rule. When unsure, keep it `active` and add it to the conflicts list (below). Never guess.
- `values` holds every gameplay number the rule fixes, as stated in DESIGN.md. Do not invent numbers.
- `source` and `check.ref` are filled only when found by search (`grep -rn "A174" core godot tests tools`), and the file must exist on main. `check.type` is `test` only when a test really asserts the rule; `owner` for taste rules with a tracker test; otherwise `none`.
- `kind: process` covers rules about how agents work (A33, A34 and similar).
- DESIGN.md is not edited, except one line at the top that points to the register.

Also deliver:
- `docs/decisions/CONFLICTS.md`: every pair of decisions that seem to disagree and that the text does not settle, with a recommended reading. This is the only part the owner reviews. Keep it short and concrete.
- `docs/decisions/README.md`: the schema, and the procedure for a change of opinion (new entry names what it replaces; the check lists every citation of the replaced rule; that list is the task).
- `docs/plans/decision-proof.md`: the plan for DR-2, proving that rules hold in the game (see below). Plan only.

Work in order A1 → A210, keeping a running index of what each area currently says, so replacements are caught. Commit in batches of about 40 decisions (`WIP: register A1–A40`).

### 2. The checker (`tools/decisions-check`, Sonnet)
`tools/decisions/check.py`, Python 3 standard library only, plus `make decisions-check` and a test with a small fixture register (`tools/decisions/tests/`).

- **Schema check:** ids unique and in order, every `replaced_by` points at an existing decision or rule, a `replaced` item has a `replaced_by`, every `source` and `check.ref` file exists.
- **Citation check:** scan `core/ godot/ tests/ tools/ docs/briefs/ docs/plans/ lore/` for `A<number>` and `A<number>.<n>` as whole tokens (skip `docs/DESIGN.md`, `docs/decisions/`, `docs/evidence/`, build output and binary files). A citation of a `replaced` or `retired` decision or rule is reported with file and line. Exit 1 on any such citation in `core/ godot/ tests/ tools/`; warnings only for docs and lore. `partly_replaced` decisions cited without a rule number are warnings.
- **`check.py impact A174.1`:** list every file and line that cites the rule or its decision. This is what the owner sees before changing a decision.
- **`check.py holds`:** write `docs/decisions/holds/<area>.md`, the active rules of each area, one line each with id, text and how it is checked. Deterministic output.
- **`check.py coverage`:** write `docs/decisions/COVERAGE.md`: per area, how many active rules are checked by a test, by the owner, or by nothing; then the list of `number` and `behaviour` rules with no check, which is the gap list.
- `make decisions-check` runs schema + citation checks. Do **not** add it to `make test` yet; the first run on the real register will report existing stale citations, and those are triaged before it becomes a gate.
- No false positives from hex colours, hashes, `A4` paper, part ids and similar: require the pattern `\bA\d{1,3}(\.\d{1,2})?\b` and that the number is a known decision id; list what you excluded in the result note.

Result note: `docs/briefs/decisions-check-result.md` with the commands and their output on the fixture.

## DR-2 (plan only now): proving rules hold in the game
Three kinds of proof, by rule kind:
1. **Numbers:** a test reads the value from the game (C constant, data file or a headless run) and asserts it equals the register's `values`. One generated test covers every rule whose value can be read from a named symbol or JSON field.
2. **Behaviour:** an existing bot or scenario asserts it (loop bot, fight matrix, routes, first-loop e2e). The rule names the assertion.
3. **Taste:** an owner test in the tracker with evidence captures; the register records the tracker id and the date it passed.

And a **proof that the test guards the rule**: for a number rule, change the value in a throwaway copy, run the named test and require it to fail. A test that still passes does not guard the rule. The plan says which rules get this, the cost per run, and where it runs (never in `make test`).

## Numbers that prove DR-1
- Register covers 210 of 210 decisions; schema check passes.
- Every active rule has an area and a kind; conflicts file lists every unresolved pair.
- `make decisions-check` runs in under 10 s; the fixture test passes.
- COVERAGE.md states the share of `number` and `behaviour` rules with a test (the baseline; no target yet).

## Limits
No changes to `core/`, `godot/` or existing tests. No installs, no pushes. Commit work in progress before stopping.
