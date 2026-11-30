# GL-0 paper growth curve

**11 rule breaks; 66 checks pass. Owner tracker confirmation pending.**

474 min / 7.9 h main path is an authored hypothesis, not a measured playthrough. All unlabeled numbers below are starting values [S] for GL-B1/B2/B3 and owner validation.

Inputs: [growth-curve.json](../../plans/growth-curve.json). Sources: [growth-loop §§1–5](../../plans/growth-loop.md), [DESIGN A194/A205](../../DESIGN.md).

Run: `python3 tools/growth/curve.py` (0 pass, 1 rule breaks, 2 invalid input). No third-party dependencies.

## Body curve

| Stage | Target min | Lifetime threshold [S] | Original plan threshold | Hunter unlock | Befriender unlock | Budget | Library target at entry | Pack capacity | DNA/min H / B [S] |
|---|---:|---:|---:|---:|---:|---:|---|---:|---|
| S1 Hatchling | 0 | 0 | 0 | 0 | 0 | 4 | 3–4 | 3 | 9.18 / 9.18 |
| S2 Juvenile | 11 | 101 | 100 | 10 | 10 | 6 | 5–7 | 3 | 2.70 / 3.76 |
| S3 Wanderer | 65 | 247 | 400 | 64 | 41 | 8 | 8–11 | 4 | 2.04 / 3.82 |
| S4 Ranger | 150 | 420 | 900 | 150 | 89 | 10 | 12–15 | 5 | 1.97 / 3.66 |
| S5 Climber | 240 | 597 | 1600 | 240 | 129 | 12 | 16–19 | 6 | 1.74 / 3.91 |
| S6 Elder | 345 | 780 | 2500 | 337 | 184 | 14 | 20–24 | 8 | 1.21 / 3.42 |

Thresholds fit the hunter ledger at the five target marks; they replace, rather than silently retain, §2.2’s unmeasured threshold guesses. Unlock is the earliest threshold crossing, with an available nest assumed. DNA/min is derived over each nominal stage interval, not added again as income. Spending uses balance only; part swaps do not evolve or reset companions. Every stage-up resets actual companions to 3; capacity is a separate proposed ceiling.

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
| hunter | 936 | 801 | 27 | bond=8, carcass=141, fact=300, kill=282, pass=50, quest=20, raid=25, recruit=20, seen=90 |
| befriender | 1810 | 1675 | 27 | bond=376, carcass=3, fact=300, kill=6, pass=50, quest=20, raid=25, recruit=940, seen=90 |

Same encounters, same tier, same shared exploration and fixed prologue. Hunter chooses kill + carcass; befriender chooses bond + recruit. The fixed prologue includes both a kill and a bond on both paths. Sources are explicit counts × base reward × tier (only kill/carcass/bond/recruit scale). New facts and sightings are one-time shared rewards. Repeat calls after fact 150 grant no DNA.

Raw per-encounter DNA is 9×tier vs 28×tier. This paper curve intentionally exposes that mismatch: no hidden balancing grant or altered accepted reward is applied. Recruitment frequency and action duration need GL-B3 measurement before changing rewards. First-bond signatures are symbolic and species-specific; kill-table parts are symbolic separate allocations.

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
- **FAIL** befriender S3 unlock: 41 min; target 65 ±15%
- **FAIL** befriender S4 unlock: 89 min; target 150 ±15%
- **FAIL** befriender S5 unlock: 129 min; target 240 ±15%
- **FAIL** befriender S6 unlock: 184 min; target 345 ±15%
- **PASS** befriender: worn points within unlocked stage budget
- **PASS** befriender: balance never negative; spending does not reduce lifetime DNA
- **PASS** befriender: every worn part is owned
- **PASS** befriender: befriend awards only species signature parts
- **PASS** befriender: no repeated motif, phrase, understood species or discovery counted as new
- **PASS** befriender: encounter species reachable on nominal regional route
- **PASS** befriender S1 entry library: 4; §2.2 target 3–4
- **PASS** befriender S2 entry library: 7; §2.2 target 5–7
- **PASS** befriender S3 entry library: 10; §2.2 target 8–11
- **PASS** befriender S4 entry library: 12; §2.2 target 12–15
- **FAIL** befriender S5 entry library: 14; §2.2 target 16–19
- **FAIL** befriender S6 entry library: 16; §2.2 target 20–24
- **PASS** befriender ending: 30/30 understood, 6/5 phrases; body stage is not a gate (A204)
- **FAIL** DNA parity: hunter 936, befriender 1810; difference / smaller = 93.4%; maximum 15% (A205)
- **PASS** S2 stage-time parity: 10 vs 10 min; 0.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **FAIL** S3 stage-time parity: 64 vs 41 min; 56.1% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **FAIL** S4 stage-time parity: 150 vs 89 min; 68.5% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **FAIL** S5 stage-time parity: 240 vs 129 min; 86.0% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **FAIL** S6 stage-time parity: 337 vs 184 min; 83.2% difference / earlier; maximum 10% (§1.2 / GL-B3)
- **PASS** hunter S1 DNA/min assumption 9.18182; ledger 9.181818
- **PASS** befriender S1 DNA/min assumption 9.18182; ledger 9.181818
- **PASS** hunter S2 DNA/min assumption 2.7037; ledger 2.703704
- **PASS** befriender S2 DNA/min assumption 3.75926; ledger 3.759259
- **PASS** hunter S3 DNA/min assumption 2.03529; ledger 2.035294
- **PASS** befriender S3 DNA/min assumption 3.82353; ledger 3.823529
- **PASS** hunter S4 DNA/min assumption 1.96667; ledger 1.966667
- **PASS** befriender S4 DNA/min assumption 3.65556; ledger 3.655556
- **PASS** hunter S5 DNA/min assumption 1.74286; ledger 1.742857
- **PASS** befriender S5 DNA/min assumption 3.91429; ledger 3.914286
- **PASS** hunter S6 DNA/min assumption 1.2093; ledger 1.209302
- **PASS** befriender S6 DNA/min assumption 3.4186; ledger 3.418605

## Evidence and limits

[DNA / stage / reward chart](curve.svg) · [Full per-minute, per-path ledger](ledger.csv). Ledger includes site, encounter, reward size, DNA by source, total, balance, owned/worn parts, points, motifs, phrases, understood count, stage, capacity, verbs, reachable species and intended difficulty.

- DNA is an expected paper ledger, not the C sim. Every modeled bond recruits; repeated recruitment is an optimistic upper bound, not a measured rate.
- Medium finds and small stimuli are authored assumptions, not proof the island contains enough content.
- Pack field is a proposed capacity ceiling; evolutions reset actual companions to 3. Values above 5 still require A186 frame/readability gates.
- Nest access is assumed immediate at threshold; the stage times are earliest unlocks, not measured travel/evolution times.
- Part ids other than starter/prologue are symbolic allocations, not approved catalogue entries. No combat success probabilities or drops are simulated.
- New-verb lists are stage opportunities, not a simultaneous loadout: the example worn bodies spend the full budget on combat choices. Alternate travel/voice configurations and their unlock dependencies remain for GL-B and owner tests.

Original threshold guesses, difficulty win probabilities, tier skill gaps, successful escapes, map stimulus spacing, actual travel, combat/bond durations, drop RNG, usable organs, voice/pack/phrase dependencies, and frame checks require the game or owner. A paper schedule cannot certify these. No ending gate on body stage is introduced.
