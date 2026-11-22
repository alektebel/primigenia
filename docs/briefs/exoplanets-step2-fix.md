# Brief: fix the exoplanet derivation stage (Codex)

Step 3 ran the council on 11 exoplanet worlds and every one failed at `derivation`, with 0 creatures each. One commit per world shows "(0 creatures)", from 0c98d9b to d789cea.

## Why it failed
Example log: `tools/lore/council/runs/exo_kadosbe/log.txt`. The model (qwen3.6 via NAN) has to write numbers that the checker recomputes (teq_k, scale_height_m, jeans_parameter, water_boiling_k, pressure). It gets them wrong, and it also rewrites the immutable `real` block, invents inputs (`biochem_hint`, `star_luminosity_lsun`) and writes the wrong world id. Three attempts are not enough, and they never will be: an LLM should not be doing this arithmetic.

## Fix
1. **Python computes every quantity.** Compute every derivable quantity deterministically from the seed's `real` block: equilibrium temperature, surface gravity, escape velocity, scale height, Jeans parameter, boiling points at the estimated pressure, insolation, tidal-lock likelihood, and so on. Record each quantity's formula and inputs.
   - For quantities the data can't fix (pressure, atmosphere composition, oxygen), the code builds a small set of allowed ranges or options with justifications.
   - The model then **chooses** among those options and writes the reasoning. It never types numbers that are checked.
2. **The model's job is qualitative.** It picks the biochemistry class with its justification, the energy source, the solvent, the one allowed violation, and so on, and it fills only the `value` choices and prose fields of the sheet.
3. **Code assembles the sheet.** The code merges the computed numbers with the model's choices into `cpore.derivation/1`. The `real` block and world id are copied by code, never by the model.
4. **The checks stay strict.** The astrobiology referee still has to accept the sheet. Unknown inputs or a mismatched `real` block are now impossible by construction.
5. **Reset the failed worlds and record the fix.** Clear the 11 failed worlds' derivation state so a re-run retries them, without deleting their runs. Add tests in `tools/lore/tests/test_exoplanets.py`: a dry-run sheet for 3 seeds (one water-carbon, one silicon, one probably-lifeless) passes the checker with a mocked model response.
6. **Do not run the council.** Claude restarts it after review. Do not commit; Claude commits.

The 2 pre-existing validate errors (duplicate chain ids in `ceniza_roja`) can be fixed too, by renaming the flora chain ids to `ceniza_roja.f1` / `.f2` and updating every reference.

Tracker: **L-EXO40**. Acceptance evidence: 3 mocked biochemistry sheets pass the strict checker; all 11 failed seeds have offline derivation paths; rejected astrobio review prevents publication; 11 runs reset without losing artifacts. Implementation report: `docs/lore/exoplanets-derivation-fix.md`.
