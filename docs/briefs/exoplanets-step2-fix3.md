# Exoplanets fix 3: multiple derivation keys in `because:`

Context: trial world `exo_kadusta_22b` (commit a834eae) failed validation with
`chains[i]: trait needs because: <derivation key> (unknown or missing 'light, energy_source')`.
The council writes several keys separated by commas; the validator in
`tools/lore/exoplanet.py` (~line 234) accepts only one.

Do:
1. Accept `because` as a string of one or more keys separated by `,` `;` `+` or ` and `,
   or as a JSON list. Every key must be a known derivation key; report the unknown ones by name.
   Normalise to a list when writing (keep reading old single-string files).
2. Update the chain schema prompt in `tools/lore/council/got.py` to say "one or more keys, as a list".
3. Re-validate `lore/creatures/ceniza_fractal.json` (and the rest of kadusta_22b): 0 errors.
4. Look at the 48 warnings and the numeric facts dropped by fix 2's repair in the kadusta log
   (`/home/diego/Desarrollo/cpore-wt/_agent/lore-exo-one.log`). If facts are dropped because of a
   fixable format issue, fix it deterministically; otherwise list counts by reason in your report.
5. Add tests next to the existing exoplanet tests; run them.

Do not run the autoloop or any LLM calls. Do not commit (Claude commits). Never pkill.
Report: files changed, test output, warnings/dropped-facts summary.
