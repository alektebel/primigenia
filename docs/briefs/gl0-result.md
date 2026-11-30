# GL-0 result — paper curve, 2026-11-30

Tracker test: GL-0, growth-loop §5.1. **Built; owner confirmation pending.**
Pillars: 1 (choice parity), 6 (body growth), 4 (exploration), 3 (pack).
Scope: offline paper data/tool only; no game code, installs, pushes or GPU runs.

## Deliverables

- [Data](../plans/growth-curve.json): S1–S6, 474 minutes (7.9 h), 478 time
  buckets including opening half-minutes, explicit per-source DNA and paired
  encounters, thresholds, budgets, library/gear, verbs, reach, pack, A194 mixes
  and reward schedule. All unmeasured gameplay numbers are [S] for GL-B/owner.
- [Validator](../../tools/growth/curve.py) and
  [schema/usage](../../tools/growth/README.md).
- [Report](../evidence/growth/curve.md), [SVG](../evidence/growth/curve.svg),
  [full per-minute, per-path ledger](../evidence/growth/ledger.csv).

## Findings

The curve flags **11 rule breaks**, rather than hiding the plan's DNA mismatch:

- DNA totals: hunter **936**, befriender **1,810**; **93.4%** difference relative
  to the smaller total, over A205's 15% limit. Kill + carcass is 9×tier;
  bond + recruit is 28×tier. Recruitment duration/frequency needs GL-B3 before
  choosing a fix. Neither source values nor acceptance tolerances were tuned.
- Befriender S3/S4/S5/S6 unlock at **41/89/129/184 min**, outside their ±15%
  target windows (four failures).
- S3–S6 hunter/befriender stage-time parity exceeds 10% (four failures).
- Befriender S5/S6 entry libraries have **14/16** parts instead of **16–19/20–24**
  (two failures): DNA reaches the next stage before content does.

Hunter unlocks are **10/64/150/240/337 min** for E1–E5, all within ±15% of
11/65/150/240/345. Proposed lifetime thresholds are **101/247/420/597/780**,
fitted to hunter income at the nominal marks; original **100/400/900/1600/2500**
remain visible for comparison. Nest access is assumed immediate, so these
are earliest unlock times, not measured evolution times.

Opening: first part **2:30**, first wear **5:30**, bond **5:00**, E1 **10:00**,
Low step **13:00**, pass reveal **20:00**. Maximum progress gap **2 min**,
medium-or-big/new-content gap **8 min**, big gap **45 min**. Valley stimulus
gap **1 min**, valley medium gap **4 min**. Gaps include opening and tail.
Balance and lifetime DNA are separate; nest swaps do not evolve the creature.
Bonds award only the species signature; all stage-ups reset companions to 3,
with proposed pack capacity 3/3/4/5/6/8 and A186 gates beyond 5.

The plan places Hail at 330 min in S6 but starts S6 at 345. This schedule moves
Hail to **350 min [S]** and records the discrepancy. Reach includes provisional
additional species allocations to support 30 understood species. The ending
still requires 30 understood and five phrases; body stage is not a gate.

## Validation and limits

`python3 -B -m unittest discover -s tools/growth -v`: **16 tests pass**,
including mutation tests, boundary gaps, signature-only rewards, lifetime vs
spending, a synthetic all-pass fixture, invalid-input exit 2, full CLI output,
SVG XML parsing and deterministic regeneration. Standard-library `trace`
reports 100% line coverage for curve.py (not a branch-coverage claim).

`python3 tools/growth/curve.py`: **exit 1 expected**, 66 passed checks and the
11 curve-rule failures above; writes all three evidence artifacts. A failing
curve does not mean the tool failed. Exit 0 is covered by the hypothetical
balanced fixture, which does not change the supplied curve.

This is not playtest evidence. The 62 medium secret/recipe-clue allocations,
150 facts, successful encounters, recruitment assumptions, symbolic gear,
travel and immediate nest access need GL-B verification. The example loadouts
are combat choices; new-verb lists are opportunities, not simultaneous gear.
A194 win rates/skill gaps, A186 performance/readability, drop RNG and actual
phrase/voice/organ dependencies are not certified by the paper ledger.

Worktree `plan/gl0-curve` contained all of `claude/v0.1-restore` at start
(zero commits behind). No merge, commit or push performed. **All deliverables
are left uncommitted as explicitly requested**; Claude can review and commit.
No tracker test has been marked Passed by this work.
