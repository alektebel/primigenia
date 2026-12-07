# GL-0 paper curve

Run with Python 3, from any working directory; uses only the standard library:

```sh
python3 tools/growth/curve.py
python3 -B -m unittest discover -s tools/growth -v
```

The default input is `docs/plans/growth-curve.json`. Outputs are
`docs/evidence/growth/{curve.md,curve.svg,ledger.csv}`. The report is also printed.
Exit status: **0** all rules pass; **1** modeled rules break;
**2** malformed/missing input. For experiments, use
`--data /tmp/candidate.json --output-dir /tmp/candidate-evidence`.

Input schema v1:

- `stages`: six ordered stages; target minute, lifetime threshold, complexity
  budget, library target at entry, proposed pack capacity, intended difficulty,
  opportunities for new verbs, cumulative reachable species, implied DNA/min.
- `rows`: all whole-minute buckets plus half-minute opening encounters. Each
  event has `kind` (small/medium/big), `label` and optional state changes.
- `shared_sources`: source → count paid to both paths. An `encounter` supplies
  species, tier and separate `hunter_sources` / `befriender_sources`.
  Only kill/carcass/bond/recruit use tier multipliers. Per-minute assumptions
  are derived audit labels, never an additional DNA income.
- `parts_shared`, `parts_hunter`, `parts_befriender`: newly owned part ids and
  complexity points. Befriender encounter rewards must be `species.signature`.
  These symbolic parts are paper allocations, not approved catalogue entries.
- `wear` or `wear_hunter` / `wear_befriender`: complete example loadout at a
  nest, free to rearrange. Separate `spend` means buying a part or level, not
  charging a swap or a stage-up. Lifetime DNA remains untouched.
- `motif`, `phrase`, `understood`, `discovery`: unique content ids. Repeat ids
  are flagged. The 62 secret/recipe-clue finds are provisional authored medium
  rewards, not verified map content. Facts/calls alone are small rewards.

Thresholds are explicitly proposed [S], fitted to common hunter/befriender income at the five
nominal targets. Original plan guesses are retained in `plan_threshold`.
The two paths use the same encounters, tiers, exploration and mixed prologue.
No parity compensation is invented. DNA parity is difference / smaller total;
stage-time parity is difference / earlier time. Reward gaps include both the
opening and the tail. Bigger rewards satisfy smaller cadence requirements;
exclusive small/medium/big histograms remain available.

Actual companions reset to 3 at each evolution; `pack_capacity` is a proposed
ceiling, not a simultaneous recruitment count. New verbs are possible choices,
not a claim that the example combat body can wear every travel/voice organ.
The tool assumes immediate nest access and reports earliest threshold unlocks.
Paper results do not replace bot tests, performance gates or owner approval.

A206 retunes kill/carcass to 12/6 and bond/recruit to 6/12 DNA [S].
The optional `calibration.before` snapshot preserves pre-A206 source values,
thresholds, unlocks, entry libraries and totals for report/SVG comparison tables;
it does not affect rule evaluation. Default input now passes all 77 checks.

## Build-limit variants

```sh
python3 tools/growth/limits.py
```

Reads `docs/plans/build-limits.json` (variants, a paper part table, each path's
library order and wish order; every number [S]) on top of the curve above, and
writes `docs/evidence/growth/build-limits.md`. Plan: `docs/plans/build-limits.md`.
A fixed bot per path builds its body under each variant's limit at every stage
entry, stage midpoint and the end, pays what the variant charges, then buys
levels. Nine rules per variant: stage times, stage parity, unspent DNA, mean
organ level, spend parity, no part waiting on DNA, the fighter's 5-note voice
outing (A210), the share of the library worn, and weapon-vs-social points.
Exit status: **0** ran (a variant that breaks a rule is a finding); **1** with
`--strict` if any rule breaks; **2** bad data. It simulates no fight or duel.
