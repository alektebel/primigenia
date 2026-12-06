# GL-0 result — A206 retune, 2026-12-01

Tracker test: GL-0, growth-loop §5.1. **Built; owner confirmation pending.**
Pillars: 1 (choice parity), 6 (body growth), 4 (exploration), 3 (pack).
Scope: offline paper data/tool only. No game code or C DNA table changed.

Owner authority: DESIGN A206 on `claude/v0.1-restore`, read directly from git:
lower bond and recruit, raise kill and carcass, and bring both paths within
±15% of planned stage times. Every final reward/threshold is a starting value
[S] for GL-B1/B2/B3 and owner validation; the per-source table below is the
starting input for the game's future C DNA table.

## Before / after — A206

A206, 2026-12-01; all retuned rewards and thresholds are starting values [S] for GL-B1/B2/B3 and owner validation, then the C DNA table. No acceptance rules or part arrivals changed.

Rule breaks: **11 → 0**. Part arrivals, encounter counts, opening milestones and acceptance tolerances are unchanged.

| Stage | Target min | Threshold before → after | Unlock H / B before → after | Entry library H / B before → after | Library target |
|---|---:|---|---|---|---|
| S1 | 0 | 0 → 0 | 0 / 0 → 0 / 0 | 4 / 4 → 4 / 4 | 3–4 |
| S2 | 11 | 101 → 100 | 10 / 10 → 10 / 10 | 7 / 7 → 7 / 7 | 5–7 |
| S3 | 65 | 247 → 273 | 64 / 41 → 64 / 64 | 10 / 10 → 10 / 10 | 8–11 |
| S4 | 150 | 420 → 518 | 150 / 89 → 150 / 150 | 14 / 12 → 14 / 14 | 12–15 |
| S5 | 240 | 597 → 767 | 240 / 129 → 240 / 240 | 18 / 14 → 18 / 18 | 16–19 |
| S6 | 345 | 780 → 1058 | 337 / 184 → 337 / 337 | 22 / 16 → 22 / 22 | 20–24 |

| Path | Lifetime DNA before | Lifetime DNA after |
|---|---:|---:|
| hunter | 936 | 1349 |
| befriender | 1810 | 1349 |

### Per-source DNA: starting values for the C table

| Source | Before | Final [S] | Scaling |
|---|---:|---:|---|
| kill | 6 | 12 | × tier (1 / 2 / 3 / 5) |
| carcass | 3 | 6 | × tier (1 / 2 / 3 / 5) |
| bond | 8 | 6 | × tier (1 / 2 / 3 / 5) |
| recruit | 20 | 12 | × tier (1 / 2 / 3 / 5) |
| seen | 3 | 3 | flat |
| fact | 2 | 2 | flat |
| escape | 10 | 10 | flat |
| raid | 25 | 25 | flat |
| pass | 50 | 50 | flat |
| quest | 10 | 10 | flat |

A206 starting choice: kill + carcass rises from 9 to 18 × tier; bond + recruit falls from 28 to 18 × tier, near their 18.5 midpoint with integer rewards. Both individual hunting rewards rise and both social rewards fall. Total-DNA parity improves from 93.4% to 0%; S3–S6 stage-time parity improves from 56.1%/68.5%/86.0%/83.2% to 0%. Thresholds fit the new common income; later social entry now has time to accumulate the existing parts. No extra part grants are needed.


## Opening and library checks

| Milestone | Before | After | Required |
|---|---|---|---|
| First part | 2:30 | 2:30 | ≤2:30 |
| First wear | 5:30 | 5:30 | ≤6:00 |
| First bond | 5:00 | 5:00 | ≤6:00 |
| E1, both paths | 10:00 | 10:00 | 10–13 min |
| Low step | 13:00 | 13:00 | ≤15:00 |
| Pass reveal | 20:00 | 20:00 | 17–23 min |

Thresholds 100/273/518/767/1058 replace the previous hunter-fitted thresholds.
The original plan guesses remain visible in `plan_threshold`. Rewards meet near
the old 18.5 DNA midpoint at 18 DNA per encounter tier. Using the same income
on both paths allows existing part arrivals to satisfy every entry target;
no extra grants, encounter changes or relaxed rules are needed.

Both paths unlock S2–S6 at 10/64/150/240/337 min, within ±15% of
11/65/150/240/345. Stage-time parity is 0%, within the unchanged 10% rule.
Final balance is 1,214 DNA each after 135 DNA of purchases. Lifetime DNA remains
separate from spendable balance; free swaps and signature-only bonds still pass.

## Validation and evidence

- `python3 tools/growth/curve.py`: **exit 0; 77 checks pass, 0 rule breaks**.
- `python3 -B -m unittest discover -s tools/growth -v`: **16 tests pass**.
  CLI tests now require the real A206 curve to pass. Restoring old rewards still
  triggers DNA parity failure. Tests also cover SVG XML, deterministic regeneration,
  opening delays, gaps, budgets, balance, signatures and invalid input.
- Regenerated [report](../evidence/growth/curve.md),
  [chart and comparison tables](../evidence/growth/curve.svg) and
  [full per-minute ledger](../evidence/growth/ledger.csv).
  The JSON preserves a pre-A206 snapshot for repeatable comparison tables;
  historical values do not enter rule evaluation.

Main path remains 474 minutes / 7.9 hours. Progress/new-content/big maximum gaps
remain 2/8/45 minutes. Valley stimulus/medium gaps remain 1/4 minutes.
No code acceptance logic, target times, tolerances, budgets, library targets,
part arrivals or opening schedule changed. Hail remains at 350 min [S].

## Limits and handoff

This is authored paper evidence, not a measured playthrough. All bonds recruit
in this ledger; duration, recruitment frequency, combat success, drop RNG,
travel, immediate nest access, usable voice/organ dependencies, 62 secrets,
150 facts and actual content placement still need GL-B testing. A194 combat
rates and A186 performance/readability beyond five companions remain unverified.
The ending still needs 30 understood species and five phrases, with no body-stage
gate. No tracker test has been marked Passed.

Branch `plan/gl0-curve` is four commits behind main at this session's check.
A206 was read from main without merging; integrating main remains for Claude
before review, since this session explicitly cannot commit. No commit, merge,
push, install, game launch or process kill performed. All changes remain in the
worktree, uncommitted as requested.
