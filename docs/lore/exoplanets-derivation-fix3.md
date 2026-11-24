# L-EXO40: multiple trait derivation keys (fix 3)

2026-11-24. Brief: `docs/briefs/exoplanets-step2-fix3.md`. Local, uncommitted handoff for Claude from a834eae. No live council, model calls, autoloop execution, installs, pushes, merges or process kills. Owner L-EXO40 remains pending.

## Behavior

Trait validation accepts legacy single strings, strings separated by commas, semicolons, plus signs or whitespace-delimited `and`, and nonempty JSON lists of keys. Every key must exist in the audited sheet's chain or quantities. Diagnostics name unknown keys separately; missing, empty and malformed inputs fail. Validation does not modify source objects.

The GoT prompt requests "one or more keys, as a list". Import conversion and draft merging normalise `because` to lists, including legacy chains already in a merged draft. The creature schema accepts both strings and lists so old files remain readable. All four Kadusta creatures now store lists (15 chains); ceniza_fractal's three surviving multi-key chains validate.

## Dropped facts

The supplied Kadusta log records **12 dropped facts**, not 12 numeric measurements: **11 nonnumeric state labels in value/unit fields**, and **1 unmatched numeric fact**. Cached chair output was replayed through the original and updated repair functions offline. Per-fact results and references: `docs/evidence/lore/exoplanet-fix3-audit.json`.

| Outcome | Count | Facts and reason |
|---|---:|---|
| Restored | 3 | F21 (`energy_source=none`) and F14 (`biochemistry=probably_lifeless`) exactly match audited categorical fields; remove their numeric value/unit representation. F17's `oxygen` key with a percent unit deterministically aliases `o2_pct`; its zero value matches the checked quantity. |
| Format repaired, publication withheld | 1 | F4's `likely` label matches immutable `real.tidal_locking`, but its only reference `sanchis_ojeda_2015` is rejected. |
| Unsupported state labels | 8 | F8, F10, F11, F12, F13, F15, F16, F20 lack an exact supported audited field/unit/value mapping. Stripping these fields would bypass the evidence check. F13 additionally cites rejected `lovel_2003`. |

The new categorical repair permits only three explicit field/unit pairs and requires exact equality to an audited value; conflicting or invented labels still fail. Numeric alias repair retains unit, value, finiteness and tolerance checks. No quantities, measurements or physics were replaced. Prose and speculative claims remain subject to referee review; representation repair does not endorse every claim. F17 retains its existing unverified reference status.

The five later reference-based retirements in the log (F1, F3, F5, F6, F19) remain retired. The chain previously removed for lacking valid roots was not restored. The world now contains 12 facts: 7 active and 5 retired.

## Warnings

All **48 original warnings** were draft relations with unresolved targets. Removed Kadusta's literal `None (first species)` relation, leaving **47 warnings**, all outside Kadusta:

| Remaining reason | Count |
|---|---:|
| Unresolved named creature targets | 41 |
| Absence placeholders (`none`, `none (baseline)`) | 4 |
| Gameplay/variant labels (`Player`, `Nocturnal variant`) | 2 |

Those other worlds' relations were preserved. No target identities were guessed. All remaining messages are included in the audit JSON.

## Verification

- `PYTHONWARNINGS=ignore::ResourceWarning python3 -m unittest discover -s tools/lore/tests`: **Ran 59 tests in 10.516s; OK**. All model/provider/referee tests use mocks.
- `python3 tools/lore/validate.py`: **0 errors, 47 warnings** globally; Kadusta world, sidecar and all four creatures have zero errors and warnings.
- `python3 tools/lore/render.py`: regenerated documentation; the suite verifies generated documents match source.
- Stdlib trace over all 41 exoplanet tests: **83.3% executable-line coverage** of `exoplanet.py` (473/568 lines); all 41 pass under tracing.
- `git diff --check`: clean.

## Files changed

- Code: `tools/lore/exoplanet.py`, `tools/lore/import_got.py`, `tools/lore/council/got.py`.
- Schema/tests: `lore/schema/creature.schema.json`, `tools/lore/tests/test_exoplanets.py`.
- Data: `lore/worlds/exo_kadusta_22b.json`; `lore/creatures/{ceniza_errante,ceniza_fractal,ceniza_rastrera,corriente_roja}.json`.
- Generated: `docs/creatures/{ceniza_errante,ceniza_fractal,ceniza_rastrera,corriente_roja}.md`, `docs/lore/worlds/exo_kadusta_22b.md`, `docs/lore/REFERENCES.md`.
- Handoff: this report, `docs/evidence/lore/exoplanet-fix3-audit.json`, `docs/STATUS.md`. The untracked task brief existed at session start and was preserved.

Claude commits and handles integration/review. Nothing was committed or merged during this session.
