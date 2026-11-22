# Step 2 (Codex): `exoplanet` world kind in the lore pipeline

Worktree `/home/diego/Desarrollo/cpore-wt/lore-exo`, branch `lore/exoplanets-40` (Step 1 is done at abedd69). Read first:
- `AGENTS.md`
- `docs/briefs/exoplanets-40.md` (Step 2)
- `lore/rules/derivation.md`
- `lore/rules/technosphere.md`
- `docs/lore/EXOPLANETS.md`
- `lore/exoplanets/exoplanets-40.json`
- the 40 new entries at the end of `tools/lore/council/worlds_seed.json` (all carry `paused: true`)

You cannot commit: leave the changes uncommitted and say so. Do not run the council (no API calls). Do not touch `core/`, `godot/` or `web/`.

## What breaks today (from the Step 1 report)
- The `kind` enum in `lore/schema/world.schema.json` only allows fictional, real and third_party. Add `exoplanet`, or keep `real` and add `exo_kind`; choose one and keep the existing worlds valid.
- `council.py:182`: `TASK_PLANET` has no entry for exoplanet.
- `got.py:42`, `validate.py:60` and `autoloop.py:274` apply "references required" only to `real`. Extend this to exoplanet.
- `autoloop.build_ctx` (about line 77) copies a fixed list of keys. Also pass `real`, `biochem_hint`, `exo_kind`, `derivation_file` and the new species keys (`trophic`, `strangest`, `speculative`).
- `csl_from_spec` drops `seed_refs[].doi`. Map it to `DOI`.

## What to add
1. **Planet stage for exoplanets.** Start from the `real` block (measured values are fixed; fill only the nulls, marked with a confidence). The first output is `lore/worlds/<id>.derivation.json`: the forward chain in order (biochemistry, energy source, solvent and temperature, gravity and pressure, light, day and locking, O₂ and oxidisers, hazards), each item with `value`, `formula_or_source`, `inputs`, `confidence` (measured / derived / estimated / speculative), and at most one `violation`.
2. **Frame text for exoplanets** that encodes `lore/rules/derivation.md`: derive forward, biosphere before creatures, biochemistry derived (water is not the default; the `biochem_hint` is a hint, not a fact), honest "probably lifeless".
3. **Validator checks:**
   - Recompute `gravity_g` from mass and radius², and Teq from the star's luminosity and orbit where both are present. Respect `confidence` limits: an upper limit is not a contradiction when the derived value is lower.
   - Check the scale height and water's boiling point at pressure when the chain uses them, and the O₂ thresholds from the technosphere rule.
   - Fail when a world contradicts its `real` block, when a creature trait has no `because: <derivation key>`, or when a world has more than one violation.
   - Add a batch quota report: count `biochem_hint.class`, and the derived class when present. Water-carbon must be ≤ 40% and silicon ≥ 20%.
4. **Tests** (`tools/lore/tests/` or the existing test location): the new kind validates, a contradiction fails, a missing `because` fails, limit confidences are handled, the quota counts. The existing 28 worlds and the current validator baseline (2 errors and 46 warnings on main) must not get worse.
5. When the tests pass, remove `paused: true` from the 40 entries. Write `docs/lore/exoplanets-step2.md`: what changed, the commands to run step 3 (`tools/agents/agents.sh restart lore`, or `autoloop.py --only <id>` for a dry run on one world), and anything left over.
