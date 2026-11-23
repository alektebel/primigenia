# Brief: exoplanet world-file stage fails on every world (Codex), fix 2

Tracker: **L-EXO40**. Offline acceptance: all cached chairs with valid sheets write validator-accepted temporary worlds; missing/wrong/valid-key regressions pass; failed state/summary archives retain matching hashes.

After fix 1 (472c68f) the derivation stage works on most worlds. The next stage, the world file, still failed on every world it reached. Example: `[13:52:50] exo_kadusta_22b: world file failed: ValueError('fact F8 missing valid derivation_key')`. See `/home/diego/Desarrollo/cpore-wt/_agent/lore-exo-autoloop.log` and `tools/lore/council/runs/*/summary.json`; 28 of the 29 exoplanet runs ended failed.

Three things went wrong:
1. **The chair's facts don't carry the right key.** `tools/lore/council/autoloop.py:157-163` requires every exoplanet fact to carry a `derivation_key` that exists in the derivation sheet. The chair's facts often have none, or carry an invalid one, and a single bad fact throws away the whole world.
2. **The chair fell back.** Provenance shows the chair fell back to the DeepSeek skeptic, which means Codex sol, the intended chair, failed or hit its limit. Check the `sol_down_until` cooldown and the sol logs.
3. **Derivation still fails on a few worlds.** exo_toisa_561b failed derivation after 3 attempts. Find out why.

## Fix, the same deterministic approach as fix 1: the code repairs, the model doesn't have to be perfect
- **Repair missing keys in code.** Don't fail the world on a missing key.
  - Numeric facts (with value or unit): assign the key in code by matching the fact's quantity to the sheet's computed quantities or `real.*` fields, using the unit plus the claim's keywords. If none matches, drop that numeric fact and log it.
  - Qualitative facts: assign the sheet chain key they rely on, matched by the claim's keywords to the 8 chain keys (biochemistry, energy_source, …). If none matches, use `chain` as a generic link.
  - The validator must accept the result. Keep it strict on numbers: a numeric value must equal the computed quantity within tolerance.
- **Prompt the chair better.** Give it the exact list of valid keys with a one-line meaning each, and an example fact.
- **Re-check the chair fallback.** If the sol chair failed, make the fallback chair produce valid output through the same repair.
- **Fix the toisa derivation failure.**
- **Reset the failed worlds' state**, the same way as fix 1: archive the old state and summary. The bad "(0 creatures)" commits are just history; don't rewrite git.
- **Tests:** add tests with a mocked chair response that has missing, wrong and valid keys. The world must be written, numeric facts must be checked, and nothing may be invented.
- **Don't run the council.** Don't commit; Claude commits. Write `docs/lore/exoplanets-derivation-fix2.md`.
