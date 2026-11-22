# Exoplanets Step 2 — pipeline handoff (L-EXO40)

2026-11-21, branch `lore/exoplanets-40`, starting at Step 1 `abedd69`.
Implementation is **uncommitted**, as requested. The council, reference checker
and external APIs have **not** been run. Owner acceptance and Claude review/merge
remain pending. No files in `core/`, `godot/` or `web/` were changed.

## Changes

- Added `kind: "exoplanet"`, keeping the existing kinds valid. World canons retain
  `real`, `biochem_hint`, `exo_kind` and `derivation_file`; the seed's real block
  is immutable. Contexts retain these and species `trophic`, `strangest` and
  `speculative` constraints. Lowercase seed `doi` is imported as CSL `DOI`.
- Added the `council.py derivation` stage. Its first lore artifact is
  `lore/worlds/<id>.derivation.json`, schema `cpore.derivation/1`. The physicist
  writes the spreadsheet, the local checks recompute it, and the astrobiology
  referee must accept it before planet prose and species generation proceed.
  A valid sheet is reused on resume; a failed sheet is never published.
- Sheet `chain` has eight ordered items: `biochemistry`, `energy_source`,
  `solvent_temperature`, `gravity_pressure`, `light`, `day_locking`,
  `oxygen_oxidisers`, `hazards`. Each has `value`, `formula_or_source`, `inputs`
  and `confidence` (`measured`, `derived`, `estimated`, `speculative`).
  `biochemistry.value.class` records the derived class, separately from the hint.
  There may be one `violation` object with `what`, `why` and
  `where_it_shows_in_play`; a second declaration anywhere in the world/sheet fails.
- Prompts require forward derivation, an honest probably-lifeless outcome,
  speculative exotic chemistry, and producers/food web before characters.
  Exoplanet species seeds run producers first; later seeds receive earlier
  biosphere output and their trophic/speculative/strangest constraints.
- Every creature chain needs `because: <sheet key>`; the GoT prompt, importer,
  creature schema and validator preserve/enforce it. World facts need
  `provenance.derivation_key`; numeric facts must point to a quantity or
  `real.FIELD` so their structured values can be checked. The world writer
  checks these before publishing the canon.
- Active exoplanet facts require references, just like real worlds. Rejected
  references are repaired under the same policy. World readers, renderer and
  repair exclude derivation sidecars from world-canon enumeration.
- Removed `paused: true` from exactly the 40 exoplanets after the new tests passed.
  The 28 earlier seeds, their pause state, all existing world/creature files and
  the retrieved catalogue are unchanged (25 existing world files are materialised).

## Numeric contract

`tools/lore/exoplanet.py` contains the prompt contract and offline checks.
Sheet `quantities` entries use the same four fields as chain items; numeric
`inputs` are named objects. Computable gravity and Teq must be present. Arguments
about scale height, boiling or escape must use the corresponding quantities.
Explicit unknowns use `value: null` with an explanation, rather than a guessed
measurement. Links to nonexistent inputs fail.

| Quantity | Inputs / calculation |
|---|---|
| `gravity_g` | `mass_earth / radius_earth²` |
| `teq_k` | `278.3 × [L/Lsun × (1−albedo) × redistribution_factor]^¼ / sqrt(a/AU)` |
| `scale_height_m` | `R × temperature_k / [(molar_mass_g_mol/1000) × 9.80665 × gravity_g]` |
| `water_boiling_k` | Invert the IAPWS saturation-pressure correlation, 0.00611657–220.64 bar (triple to critical point); outside that range, do not claim liquid-water boiling |
| `jeans_parameter` | `GMm/(kTr)` using **exobase** temperature/radius, mass in Earth units, molecular mass in u |
| `oxygen` | Check pO₂ = pressure × O₂/100 and the D-28 starting gates: flame ≥16% outside water; dry wildfire/open fire ≥18%; wet wildfire >25% |

Teq defaults to Bond albedo 0 and full redistribution (factor 1); explicit,
justified assumptions may use albedo in [0,1) and redistribution 1–4
(2 dayside, 4 substellar). Atmosphere/surface temperature is not Teq.
The oxygen flags describe availability with suitable fuel; moisture, alternative
heat paths and near-threshold uncertainty belong in the chain/referee audit.

Comparison tolerances are 5% (gravity, scale height, Jeans, structured values),
15% for Teq (heterogeneous archive conventions), and 2 K for boiling, with a
0.005 absolute rounding floor elsewhere. These are validator tolerances, not
gameplay parameters. Upper limits accept lower derived values; lower limits and
`measured_minimum` accept higher values. Gravity inherits mass/radius bounds.
Seed limit tags remain intact; sheet confidence uses the four derivation grades.

`python3 tools/lore/validate.py --quota-report` prints separate hint/derived
counts, including incomplete derived coverage (`passes: null`), and per-batch
reports when multiple exoplanet batches exist. Completed batches fail if
water-carbon exceeds 40%, silicon is below 20%, or either hot/cold silicon is
missing. Current hints: **13/40 water-carbon (32.5%), 11/40 silicon (27.5%;
7 hot, 4 cold)**. Derived: 0/40, pending Step 3.

Checks cover structured numbers/links; prose and biochemical plausibility still
need the astrobiology referee and Opus review. They do not infer quantities from
arbitrary prose or verify references without refcheck.

## Verification

```sh
python3 -m unittest discover -s tools/lore/tests -p test_exoplanets.py
python3 -m unittest discover -s tools/lore/tests
python3 tools/lore/validate.py --quota-report
python3 -m py_compile tools/lore/{exoplanet,validate,render,import_got,lorelib}.py tools/lore/council/{council,got,autoloop}.py
git diff --check
```

- **24 new offline tests pass**, covering schemas, immutable inputs, physics,
  confidence limits, O₂ boundaries, violations, missing/unknown `because`, import,
  context, quotas, sidecar readers, world writing and a CLI dry run.
- Full suite: **42 tests, 40 pass, 2 pre-existing failures**. Step 1 was also run
  from an isolated `git archive HEAD`: 18 tests, the same two failures. The failures
  are `test_repo_is_clean` (duplicate `ceniza_roja.c1/c2` in flora/creatures) and
  `test_repo_docs_up_to_date` (missing `docs/lore/worlds/wheels.md`; the existing
  references page is also stale). These tests were not weakened or skipped.
- Validator: **2 errors, 46 warnings**, exactly the baseline. The new tests assert
  the precise two existing errors and warning count.
- Standard-library `trace --count --summary --missing` reports **96.2% line coverage**
  for the new `exoplanet.py` validator module.
- Python compilation and `git diff --check` pass. No installations were needed.
- Real CLI context dry run succeeded for `exo_glisa_12b`, without API keys or
  model calls. Live council output is deliberately untested.

## Step 3 commands

Offline context-only check in this worktree (safe without API keys):

```sh
python3 tools/lore/council/autoloop.py --only exo_glisa_12b --dry-run --no-commit
```

A live one-world pilot, **when Step 3 is started**, makes model/API calls:

```sh
python3 tools/lore/council/autoloop.py --only exo_glisa_12b --no-commit
```

Batch launcher after Claude has integrated this code and seeds into its working
checkout:

```sh
tools/agents/agents.sh restart lore
```

That launcher currently changes directory to `cpore-wt/lore-autoloop2` and uses
`--include-paused`; it does not run this worktree or restrict itself to batch 2.
Integrate/review there before launching. `--only` alone is **not** a dry run;
`--dry-run` is the new explicit offline mode. The normal launcher can commit.
After the live batch, run validate, render and refcheck as in the original brief.

## Data and integration follow-ups

The default radiative-balance calculation exposes three Step 1 discrepancies:

| Seed | Retrieved Teq (K) | L/Lsun | a (AU) | Recomputed Teq (K), albedo 0 / full redistribution |
|---|---:|---:|---:|---:|
| `exo_kepleria_1649c` | 234 | 0.00516 | 0.0649 | 292.79 |
| `exo_kadusta_22b` | 2100 | 0.08426 | 0.009 | 1580.51 |
| `exo_epsilon_indra` | 275 | 0.239 | 15.76 | 49.02 |

The first two may be reconciled by **sourced** albedo/redistribution assumptions,
which the sheet must declare; do not fit them silently just to pass. Épsilon
Indra needs source review: even factor 4 gives about 69 K; 275 K may describe a
different temperature. That world will stop at derivation validation until the
data are reviewed/versioned. No retrieved number was changed or exempted.

Main advanced during this session (`e6362d2`, including `web/gaitlab`). It was not
merged into this uncommitted worktree: the owner forbids touching `web/` and asks
for an uncommitted Codex handoff. Sonnet/Claude should commit this work and merge
main into the branch before review, preserving the latest shared status. Owner
tracker L-EXO40 remains pending; Step 3 and Opus Step 4 remain outstanding.
