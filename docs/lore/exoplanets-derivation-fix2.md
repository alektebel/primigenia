# L-EXO40: deterministic world-fact repair (fix 2)

2026-11-23. Brief: `docs/briefs/exoplanets-step2-fix2.md`. Implementation and verification are local and uncommitted for Claude. No live council/model call, restart, commit, push, merge or history rewrite. Owner L-EXO40 remains pending.

## World-file failure and repair

`write_world()` previously raised on the first absent or unknown `derivation_key`. It now calls one deterministic repair function before publication, independent of chair provider. Facts without value/unit retain valid links; otherwise claim keywords select one of the eight chain keys, with `chain` as the generic qualitative fallback. The validator explicitly accepts that generic link.

Facts containing value or unit must identify a supported scalar quantity or numeric `real.FIELD`. Repair uses an allowlist of quantity vocabulary and compatible units, then checks the supplied value against the immutable sheet. It prefers a valid supplied key, resolves matching measured/computed copies of a field, and drops ambiguous matches. Known units can be converted exactly (for example km/s to m/s); finite numeric strings are parsed. It never substitutes a computed value for an incorrect chair number. Unsupported values, units, unknown/null targets, booleans and non-finite values are dropped with fact-id diagnostics. Text state labels placed in value/unit fields are also dropped; the prompt now tells the chair to omit those fields for qualitative facts.

Numeric equality uses the existing 5% relative tolerance, with a 1e-12 absolute rounding floor so metre-valued wavelengths cannot exploit the old generic 0.005 floor. Archive upper/lower-limit metadata cannot turn equality into a one-sided acceptance test for facts. Numeric facts cannot hide under a chain key, including generic `chain`. `validate_facts()` uses the same matching rules but rejects facts whose supplied key still needs repair. This checks structured values; it does not extract or substantiate additional numbers embedded in prose, which remain the referee's responsibility.

Both initial and correction prompts receive the exact sheet quantity/real keys and eight chain keys, their meanings and canonical units/values, generic `chain`, and a complete example fact. Inputs, seeds and checked physics are unchanged by fact repair.

## Chair diagnosis

The world-file chair was **hard-coded to call `ask("skeptic")`**, then direct qwen on its final attempt. It never reached the sol route in `ask("chair")`. The old `(deepseek skeptic)` provenance was also hard-coded, so it could not establish a sol quota failure. No `sol_down_until` file was present in this worktree's council run tree during inspection, and the batch log had no sol timeout/retry/usage-limit messages.

The chair now uses `ask("chair")`: gpt-6.1-sol, then DeepSeek skeptic, then qwen. All outputs pass the same publication repair. Provider selections are appended to per-run `chair_providers.jsonl`; fallback and cooldown reasons are logged. Cooldown still lasts 60 minutes on a sol usage-limit response. Missing sol executables now return failure so fallback can proceed. World provenance no longer falsely names DeepSeek for every run. Tests simulate all three providers, usage-limit cooldown and an unavailable executable without invoking any provider.

## Toisa derivation

The saved `exo_toisa_561b/log.txt` shows repeated referee rejection, not failed arithmetic: the referee repeatedly said the code-owned quantities were consistent. Rejections concerned unsupported silicon life above the house hot-biochemistry window, then chemical biological production on a probably lifeless world, and use of the archive age 16.1 Gyr despite its explicit unreliable-age caveat. Some attempts also returned malformed catalog choices.

The catalog now restricts a global biosphere to `probably_lifeless` when **every compatible radiative scenario** exceeds the approximately 1500 K house silicon-hot window in `lore/rules/derivation.md`. Assembly deterministically applies that constraint to stale/model choices, with explicit reasons, no biological energy source, and unknown biochemical solvent. Cooler local refuges require a separate audited phase model. Any probably-lifeless choice also forces biological energy to `none`; abiotic redox is not metabolism. The immutable `real` block remains intact. Ages outside (0, 13.8] Gyr, including this seed's flagged age, produce a null locking-vs-age comparison and an explicit caveat; 13.8 is documented in the seed's `real.nulls` age caveat.

Replaying Toisa's actual saved `derivation_choices_2.json` now yields a strict-checker-valid sheet with those dependencies repaired. **No live referee acceptance is claimed.** The existing explicit `accepted: true` publication gate remains; tests still prove rejection prevents publication. The earlier Épsilon Indra effective-temperature seed issue is unaffected.

## Reset and evidence

All **28 failed exoplanet summaries** were archived under each run's `pre-derivation-fix2-2026-11-23/summary.json`, alongside a byte-identical copy of its previous `state.json`. Active state now contains empty `steps`, and the active failed summary is absent so default scheduling sees pending work. SHA-256 verification passed for every archived state/summary. Run logs, drafts, choices, chair output, existing sheets and successful/incomplete worlds were retained; no git history was changed. Local runs are gitignored.

`docs/evidence/lore/exoplanet-derivation-reset2.json` records the inventory and hashes. `docs/lore/AUTOLOOP.md` was regenerated offline. `docs/lore/REFERENCES.md` was stale from the previous runs; the existing renderer regenerated it from the current reference registry.

An offline replay of **all 19 cached chair outputs with sheets** writes **19 validator-accepted world files in temporary directories**, with no errors: 192 of 449 facts retained, 257 unsupported value/unit facts dropped. The audit does not publish these worlds or run the council. Per-world counts, repairs and drop reasons are in `docs/evidence/lore/exoplanet-fact-repair-audit.json`.

## Verification and handoff

- `PYTHONWARNINGS=ignore::ResourceWarning python3 -m unittest discover -s tools/lore/tests`: **54 tests pass**. Includes missing/wrong/valid keys, all chair providers through world-file publication, mismatching and invented values, unit conversion, ambiguity, unknowns, numeric strings, bounds, Toisa dependency repair, and referee rejection.
- `python3 tools/lore/validate.py`: **0 errors, 47 existing warnings**.
- Stdlib `trace` over the 36 exoplanet tests: **82.5%** executable-line coverage of `exoplanet.py`; repair **97.7%**, fact validation **94.1%**, catalog **98.8%**, assembly **92.6%**. Counts are in `docs/evidence/lore/exoplanet-fix2-coverage.json`.
- `git diff --check`: clean.

Claude must commit and handle integration with main before review, then decide when to restart the council. The pre-existing untracked `lore/worlds/exo_moara_192.derivation.json` was preserved. Reset state is local to this worktree. No owner Passed decision is implied.
