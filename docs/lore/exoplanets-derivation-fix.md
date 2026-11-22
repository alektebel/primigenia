# L-EXO40: deterministic derivation repair

2026-11-22. Brief: `docs/briefs/exoplanets-step2-fix.md`. Local implementation only; Claude commits and reviews. No live council, model API, creature generation, install, push or merge was performed. Owner tracker L-EXO40 remains pending.

The physicist now returns only catalog option ids and qualitative reasons, plus an optional single violation. Python rejects extra fields, numeric choice values, invented options and missing reasons. It copies the world id and immutable seed `real` block, owns provenance links, assembles `cpore.derivation/1` and runs the checker before asking the astrobiology referee. A sheet is published only on `accepted: true`; rejected choices and the existing referee feedback drive the next attempt. Choice responses are retained as `derivation_choices_<attempt>.json` inside the run.

## Computations and uncertainty

- Mass/radius give gravity and escape velocity; luminosity/orbit give insolation and radiative equilibrium; stellar temperature gives a Wien spectrum proxy. Formulas, units, inputs, confidence and measurement-bound caveats are recorded. Orbital insolation has a separate key from heterogeneous archive insolation.
- Python offers a small grid of pressure, bulk gas, oxygen, thermal, radiative, exobase and tidal-dissipation scenarios. Each number is an explicit starting hypothesis for L-EXO40 referee review, not a new measurement. Unknown is an allowed choice. Reasons for all assumptions survive in the assembled sheet.
- Pressure scenarios give IAPWS water boiling temperatures; thermal/gas/gravity scenarios give ideal-gas scale heights. Jeans escape uses an explicitly chosen exobase temperature and radius, never a surface-temperature substitution. Missing inputs leave the result null with an explanation.
- Constant-Q despinning timescales use explicitly assumed initial spin, Q, Love number and moment coefficient. The sheet compares a selected timescale with available stellar age, retaining the seed's separate locking estimate. This is a conditional order-of-magnitude likelihood indicator, not a measured rotation or numerical probability.
- Oxygen partial pressure and D-28 gates are computed for an exposed atmosphere. The gate record explicitly excludes underwater fire and does not assert real combustion feasibility without fuel and moisture constraints.
- Numeric tolerances are unchanged. Python filters radiative scenarios against immutable archive Teq so the model need not calculate which convention is compatible. Unknown numeric input names now fail closed. Published sheets remain subject to the existing facts, traits, quota and one-violation checks.

All 11 previously failed seeds have a checker-valid offline physics path. A read-only audit of all 40 seeds found 39 such paths; only Épsilon Indra requires data review. **Épsilon Indra remains a seed-data issue**: its `real.teq_k = 275` is described in `real.nulls.planet.teq_caveat` as an imaged effective temperature including internal heat, while stellar radiative equilibrium is about 49 K. No offered albedo/redistribution convention can reconcile those; catalog construction fails before any model call. This repair does not change fixed observations or relax the checker to hide that discrepancy.

## Run reset

The 11 failed `state.json` files now contain empty `steps`. Each original state was copied to `runs/<world>/pre-derivation-fix-2026-11-22/state.json`, and its failed summary moved alongside it as `summary.json`. This matters because the default autoloop skips any world with an active summary, even a failed one. No prior run content was deleted: SHA-256 comparisons verified all original files at their original or archived locations. Logs and other artifacts remain in place. `docs/lore/AUTOLOOP.md` was regenerated offline and lists these worlds as pending.

Reset inventory and log hashes: `docs/evidence/lore/exoplanet-derivation-reset.json`. Runs are gitignored; the reset is local to this worktree. Claude can restart the existing autoloop after review; nothing was started here.

## Validation

- `PYTHONWARNINGS=ignore::ResourceWarning python3 -m unittest discover -s tools/lore/tests`: **49 tests pass** (31 exoplanet tests). Includes mocked water-carbon, hot-silicon and probably-lifeless sheets; every atmospheric/radiative/exobase/tidal option; missing data; numeric tampering; injection rejection; all 11 reset seeds; and the actual derivation stage with mocked physicist/referee calls proving rejection prevents publication.
- `python3 tools/lore/validate.py`: **0 errors, 47 pre-existing warnings**. Before this repair there were 2 duplicate flora chain errors and 47 warnings; the old test's expectation of 46 warnings was stale.
- Flora chains are now `ceniza_roja.f1` / `.f2`; the plant schema accepts both historical `.c` and flora `.f` ids. Flora review/render references were updated. Creature `.c1` / `.c2` identities are preserved.
- Stdlib `trace` measured **89.6% executable-line coverage** of `exoplanet.py` across the lore suite (the optional `coverage` package is not installed).
- `git diff --check`: clean. No live astrobiology approval or owner Passed claim is implied by these tests.

Main is 139 commits ahead of this task branch at handoff. Integration with `claude/v0.1-restore` remains for Claude's commit/review step, respecting the explicit no-commit instruction; this change does not incorporate that unrelated history.
