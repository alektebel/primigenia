# GL-0 paper growth curve

**0 rule breaks; 77 checks pass. Owner tracker confirmation pending.**

474 min / 7.9 h main path is an authored hypothesis, not a measured playthrough. All unlabeled numbers below are starting values [S] for GL-B1/B2/B3 and owner validation.

Inputs: [growth-curve.json](../../plans/growth-curve.json). Sources: [growth-loop §§1–5](../../plans/growth-loop.md), [DESIGN A194/A205/A206](../../DESIGN.md) (A206 read from main).

Run: `python3 tools/growth/curve.py` (0 pass, 1 rule breaks, 2 invalid input). No third-party dependencies.

## Body curve

| Stage | Target min | Lifetime threshold [S] | Original plan threshold | Hunter unlock | Befriender unlock | Budget | Library target at entry | Pack capacity | DNA/min H / B [S] |
|---|---:|---:|---:|---:|---:|---:|---|---:|---|
| S1 Hatchling | 0 | 0 | 0 | 0 | 0 | 4 | 3–4 | 3 | 9.09 / 9.09 |
| S2 Juvenile | 11 | 100 | 100 | 10 | 10 | 6 | 5–7 | 3 | 3.20 / 3.20 |
| S3 Wanderer | 65 | 273 | 400 | 64 | 64 | 8 | 8–11 | 4 | 2.88 / 2.88 |
| S4 Ranger | 150 | 518 | 900 | 150 | 150 | 10 | 12–15 | 5 | 2.77 / 2.77 |
| S5 Climber | 240 | 767 | 1600 | 240 | 240 | 12 | 16–19 | 6 | 2.77 / 2.77 |
| S6 Elder | 345 | 1058 | 2500 | 337 | 337 | 14 | 20–24 | 8 | 2.26 / 2.26 |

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


Thresholds fit the common hunter/befriender ledger at the five target marks; they replace, rather than silently retain, §2.2’s unmeasured threshold guesses. Unlock is the earliest threshold crossing, with an available nest assumed. DNA/min is derived over each nominal stage interval, not added again as income. Spending uses balance only; part swaps do not evolve or reset companions. Every stage-up resets actual companions to 3; capacity is a separate proposed ceiling.

## Verbs, reach and difficulty

| Stage | New verbs | Cumulative reachable species (nominal route) | Intended easy/fair/hard/flee |
|---|---|---|---|
| S1 | bite; sprint; eat; dig; sing 3 notes; recruit | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso | 45/35/15/5 |
| S2 | spine volley or sour spit; push boulder; Low step | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso; Alfombrilla; Acechalunas | 45/35/15/5 |
| S3 | charge or acid spray; carry water; tremor sense; 5-note voice | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso; Alfombrilla; Acechalunas; Odrero; Trampero; Vinagron; Saltarroca; Mantohoja | 40/38/17/5 |
| S4 | throw; out-sing stalkers; Echo; read weakness at 40 m | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso; Alfombrilla; Acechalunas; Odrero; Trampero; Vinagron; Saltarroca; Hondero; Ecolumbre; Merodeador; Zancarril; Mantohoja; Mantohoja regional form | 30/40/22/8 |
| S5 | grip-climb; glide; Rattle; 8-note voice | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso; Alfombrilla; Acechalunas; Odrero; Trampero; Vinagron; Saltarroca; Hondero; Ecolumbre; Merodeador; Zancarril; Ojal; Alula; Aguijon; Tejedora; dusk swarm; Mantohoja; Mantohoja regional form; Brumascara | 25/38/27/10 |
| S6 | swim; Hail; Tide; army | Rondo; Zancuda; Espinodo; Garfio; Babosa; Coloso; Alfombrilla; Acechalunas; Odrero; Trampero; Vinagron; Saltarroca; Hondero; Ecolumbre; Merodeador; Zancarril; Ojal; Alula; Aguijon; Tejedora; dusk swarm; Sombra de la Marea; Arponera; Sifon; Corona; Globo; Mantohoja; Mantohoja regional form; Brumascara; Salinera; Cromabuceo | 20/35/35/10 |

Late army relief begins at minute 435 [S]: 60/25/10/5. These are intended scenario proportions, not measured win rates or the distribution of the 20 selected successful encounters. A194 needs the fight matrix; pack capacities above 5 need A186 performance/readability evidence.

## DNA sources and parity

| Path | Lifetime DNA | Balance after purchases | Final parts owned | Source totals |
|---|---:|---:|---:|---|
| hunter | 1349 | 1214 | 27 | bond=6, carcass=282, fact=300, kill=564, pass=50, quest=20, raid=25, recruit=12, seen=90 |
| befriender | 1349 | 1214 | 27 | bond=282, carcass=6, fact=300, kill=12, pass=50, quest=20, raid=25, recruit=564, seen=90 |

Same encounters, same tier, same shared exploration and fixed prologue. Hunter chooses kill + carcass; befriender chooses bond + recruit. The fixed prologue includes both a kill and a bond on both paths. Sources are explicit counts × base reward × tier (only kill/carcass/bond/recruit scale). New facts and sightings are one-time shared rewards. Repeat calls after fact 150 grant no DNA.

A206 balances explicit source rewards at 18×tier for either encounter path; no hidden balancing grant is applied. Recruitment frequency and action duration still need GL-B3 measurement. First-bond signatures are symbolic and species-specific; kill-table parts are symbolic separate allocations.

## Reward schedule and gaps

Gap histograms include time from start to first event and last event to finish. Simultaneous events count once. Medium-or-big defines “something new”; DNA-only pops cannot conceal a novelty drought. Small-progress cadence includes every reward size. Exclusive size histograms are shown separately.

| Stream | Events (unique minutes) | Max gap min | Gap histogram min: count |
|---|---:|---:|---|
| small | 243 | 2 | ≤2: 243 |
| medium | 68 | 12 | 2–3: 3, ≤2: 3, 3–6: 11, 10–30: 1, 6–10: 51 |
| big | 20 | 45 | 10–30: 12, ≤2: 1, 3–6: 2, 2–3: 1, 30–60: 4 |
| progress | 313 | 2 | ≤2: 314 |
| medium_or_big | 82 | 8 | 2–3: 9, ≤2: 11, 3–6: 18, 6–10: 45 |

Small stimuli every 2 min; medium finds every 4 min through hour one, then every 8 min, with extra encounter rewards. Big beats are authored between stage-ups to avoid 85–105 min body-stage stretches becoming empty. First part 2:30; first wear 5:30; first bond 5:00; Low step 13:00; pass reveal 20:00.

Plan inconsistency resolved as a starting schedule choice: §3.3 puts Hail at 330 min in S6, but S6 begins at 345. This curve puts Hail at 350 min, after S6. Species and clues allocated beyond §2.2 are provisional, not canon approval.

## Every rule check

- **PASS** main path 474 min (7.90 h); required 360–600 min
- **PASS** all minute buckets lie within main path
- **PASS** S1 lifetime threshold must be zero
- **PASS** stage budget progression 4/6/8/10/12/14 [S, §2.2]
- **PASS** pack capacity 3/3/4/5/6/8; >5 requires A186 gates (unmeasured)
- **PASS** A194 intended difficulty percentages sum to 100 (win rates require combat tests)
- **PASS** A194 / §2.2 intended mixes, including late army relief
- **PASS** small gap: 2 min; maximum 3 (opening and tail included)
- **PASS** medium gap: 8 min; maximum 10 (opening and tail included)
- **PASS** nothing-new gap: 8 min; maximum 10 (opening and tail included)
- **PASS** big gap: 45 min; maximum 60 (opening and tail included)
- **PASS** valley progress/stimulus gap: 1 min; maximum 1.5 (§4)
- **PASS** valley medium gap: 4 min; maximum 5 (§4)
- **PASS** first-hour medium-or-big gap: 4 min; target maximum 6 (§1.4)
- **PASS** Rondo first bond, signature, motif, recruitment: 5 min; required 0–6 (GL-B2)
- **PASS** Low step: 13 min; required 0–15 (GL-B2)
- **PASS** pass reveal: 20 min; required 17–23 (GL-B2)
- **PASS** hunter first part: 2.5 min; required ≤2.5
- **PASS** hunter first worn part: 5.5 min; required ≤6
- **PASS** hunter E1: 10 min; required 10–13 (GL-B2)
- **PASS** hunter S2 unlock: 10 min; target 11 ±15%
- **PASS** hunter S3 unlock: 64 min; target 65 ±15%
- **PASS** hunter S4 unlock: 150 min; target 150 ±15%
- **PASS** hunter S5 unlock: 240 min; target 240 ±15%
- **PASS** hunter S6 unlock: 337 min; target 345 ±15%
- **PASS** hunter: worn points within unlocked stage budget
- **PASS** hunter: balance never negative; spending does not reduce lifetime DNA
- **PASS** hunter: every worn part is owned
- **PASS** hunter: befriend awards only species signature parts
- **PASS** hunter: no repeated motif, phrase, understood species or discovery counted as new
- **PASS** hunter: encounter species reachable on nominal regional route
- **PASS** hunter S1 entry library: 4; §2.2 target 3–4
- **PASS** hunter S2 entry library: 7; §2.2 target 5–7
- **PASS** hunter S3 entry library: 10; §2.2 target 8–11
- **PASS** hunter S4 entry library: 14; §2.2 target 12–15
- **PASS** hunter S5 entry library: 18; §2.2 target 16–19
- **PASS** hunter S6 entry library: 22; §2.2 target 20–24
- **PASS** hunter ending: 30/30 understood, 6/5 phrases; body stage is not a gate (A204)
- **PASS** befriender first part: 2.5 min; required ≤2.5
- **PASS** befriender first worn part: 5.5 min; required ≤6
- **PASS** befriender E1: 10 min; required 10–13 (GL-B2)
- **PASS** befriender S2 unlock: 10 min; target 11 ±15%
- **PASS** befriender S3 unlock: 64 min; target 65 ±15%
- **PASS** befriender S4 unlock: 150 min; target 150 ±15%
- **PASS** befriender S5 unlock: 240 min; target 240 ±15%
- **PASS** befriender S6 unlock: 337 min; target 345 ±15%
- **PASS** befriender: worn points within unlocked stage budget
- **PASS** befriender: balance never negative; spending does not reduce lifetime DNA
- **PASS** befriender: every worn part is owned
- **PASS** befriender: befriend awards only species signature parts
- **PASS** befriender: no repeated motif, phrase, understood species or discovery counted as new
- **PASS** befriender: encounter species reachable on nominal regional route
- **PASS** befriender S1 entry library: 4; §2.2 target 3–4
- **PASS** befriender S2 entry library: 7; §2.2 target 5–7
- **PASS** befriender S3 entry library: 10; §2.2 target 8–11
- **PASS** befriender S4 entry library: 14; §2.2 target 12–15
- **PASS** befriender S5 entry library: 18; §2.2 target 16–19
- **PASS** befriender S6 entry library: 22; §2.2 target 20–24
- **PASS** befriender ending: 30/30 understood, 6/5 phrases; body stage is not a gate (A204)
- **PASS** DNA parity: hunter 1349, befriender 1349; difference / smaller = 0.0%; maximum 15% (A205)
- **PASS** S2 stage-time parity: 10 vs 10 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** S3 stage-time parity: 64 vs 64 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** S4 stage-time parity: 150 vs 150 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** S5 stage-time parity: 240 vs 240 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** S6 stage-time parity: 337 vs 337 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** hunter S1 DNA/min assumption 9.09091; ledger 9.090909
- **PASS** befriender S1 DNA/min assumption 9.09091; ledger 9.090909
- **PASS** hunter S2 DNA/min assumption 3.2037; ledger 3.203704
- **PASS** befriender S2 DNA/min assumption 3.2037; ledger 3.203704
- **PASS** hunter S3 DNA/min assumption 2.88235; ledger 2.882353
- **PASS** befriender S3 DNA/min assumption 2.88235; ledger 2.882353
- **PASS** hunter S4 DNA/min assumption 2.76667; ledger 2.766667
- **PASS** befriender S4 DNA/min assumption 2.76667; ledger 2.766667
- **PASS** hunter S5 DNA/min assumption 2.77143; ledger 2.771429
- **PASS** befriender S5 DNA/min assumption 2.77143; ledger 2.771429
- **PASS** hunter S6 DNA/min assumption 2.25581; ledger 2.255814
- **PASS** befriender S6 DNA/min assumption 2.25581; ledger 2.255814

## Evidence and limits

[DNA / stage / reward chart](curve.svg) · [Full per-minute, per-path ledger](ledger.csv). Ledger includes site, encounter, reward size, DNA by source, total, balance, owned/worn parts, points, motifs, phrases, understood count, stage, capacity, verbs, reachable species and intended difficulty.

- DNA is an expected paper ledger, not the C sim. Every modeled bond recruits; repeated recruitment is an optimistic upper bound, not a measured rate.
- Medium finds and small stimuli are authored assumptions, not proof the island contains enough content.
- Pack field is a proposed capacity ceiling; evolutions reset actual companions to 3. Values above 5 still require A186 frame/readability gates.
- Nest access is assumed immediate at threshold; the stage times are earliest unlocks, not measured travel/evolution times.
- Part ids other than starter/prologue are symbolic allocations, not approved catalogue entries. No combat success probabilities or drops are simulated.
- New-verb lists are stage opportunities, not a simultaneous loadout: the example worn bodies spend the full budget on combat choices. Alternate travel/voice configurations and their unlock dependencies remain for GL-B and owner tests.

Original threshold guesses, difficulty win probabilities, tier skill gaps, successful escapes, map stimulus spacing, actual travel, combat/bond durations, drop RNG, usable organs, voice/pack/phrase dependencies, and frame checks require the game or owner. A paper schedule cannot certify these. No ending gate on body stage is introduced.
