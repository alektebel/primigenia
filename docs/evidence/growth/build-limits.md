# Build-limit variants on the GL-0 paper curve

Inputs: [build-limits.json](../../plans/build-limits.json) on top of [growth-curve.json](../../plans/growth-curve.json). Plan: [build-limits.md](../../plans/build-limits.md).
Run: `python3 tools/growth/limits.py`. Every number is a starting value [S]. This is a fixed paper bot, not a playthrough.

Base curve: **77 of 77 GL-0 checks pass**. No variant changes a DNA source or a threshold, so that result holds for all of them; the stage times below add each variant's own slowdown.

## Summary

| Variant | Own rules passed | Unspent DNA, fighter / befriender | DNA wanted ÷ earned | Stage-ups S2–S6, fighter (min) | Stage-ups S2–S6, befriender (min) |
|---|---:|---|---|---|---|
| V0 As merged (A205): free library, budget only | 7 of 9 | 1214 / 1214 | 0.10 / 0.10 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V0b As coded today: catalogue prices and level prices, budget from A205 | 9 of 9 | 54 / 126 | 2.59 / 3.13 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V1 Germline: DNA grows parts for good, the budget caps the outing | 9 of 9 | 44 / 59 | 2.35 / 2.47 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V2 Appetite: every organ eats | 8 of 9 | 15 / 45 | 4.64 / 3.96 | 10 / 64 / 151 / 242 / 341 | 10 / 65 / 155 / 250 / 353 |
| V3 Body plan: seats on the body, not points | 8 of 9 | 90 / 33 | 3.27 / 4.51 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V4 Lineage: each generation fixes a trait | 9 of 9 | 58 / 5 | 2.73 / 3.37 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V4v Lineage, with the fighter fixing its voice at S3 | 8 of 9 | 6 / 5 | 2.64 / 3.37 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| VR Recommended hybrid: Germline prices and ladder, plus one fixed trait per generation | 9 of 9 | 49 / 49 | 2.01 / 2.28 | 10 / 64 / 150 / 240 / 337 | 10 / 64 / 150 / 240 / 337 |
| V5 Weight: the body is the budget | 6 of 9 | 47 / 18 | 4.00 / 6.32 | 10 / 64 / 151 / 242 / 340 | 10 / 64 / 151 / 242 / 340 |

Targets for the stage-ups: 11 / 65 / 150 / 240 / 345 min, each ±15 %, the two paths within 10 % of each other.

## V0 As merged (A205): free library, budget only

Reference. Spending is the 135 DNA the GL-0 curve authored; nothing else costs DNA.

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **FAIL** unspent DNA: fighter 1214, befriender 1214 of 1349; maximum 15 %
- **FAIL** mean level of the path's own organs at the end: fighter 1.0, befriender 1.0 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 0.1 and 0.1
- **PASS** DNA spent: fighter 135, befriender 135; gap 0.0%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 60%/71%/78%/82%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 42%/38%/33%/29%, befriender 42%/42%/35%/30%; window 25%–70%
- **PASS** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 5 vs 6, 7 vs 8, 9 vs 10, 11 vs 13; worst gap 20%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 1.0 / 1 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 1.0 / 1 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 19 | 1.0 / 1 | 17 | 9.3 | - | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 1.0 / 1 | 36 | 4.3 | - | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter | 10 / 26 | 1.0 / 1 | 35 | 11.3 | - | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx | 10 / 24 | 1.0 / 1 | 50 | 4.6 | - | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown | 12 / 36 | 1.0 / 1 | 43 | 18.3 | - | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 34 | 1.0 / 1 | 64 | 5.1 | - | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, placa | 14 / 49 | 1.0 / 1 | 69 | 23.3 | - | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern | 14 / 47 | 1.0 / 1 | 92 | 7.1 | - | - |

## V0b As coded today: catalogue prices and level prices, budget from A205

Reference. Not an approach: it shows what the existing C prices do once the bot buys levels.

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 54, befriender 126 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.7, befriender 3.4 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 2.6 and 3.1
- **PASS** DNA spent: fighter 1295, befriender 1223; gap 5.9%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 60%/71%/78%/82%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 42%/38%/33%/29%, befriender 42%/42%/35%/30%; window 25%–70%
- **PASS** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 5 vs 6, 7 vs 8, 9 vs 10, 11 vs 13; worst gap 20%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 2.0 / 2 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 19 | 3.0 / 3 | 17 | 9.3 | - | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 2.8 / 3 | 36 | 4.3 | - | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter | 10 / 26 | 3.5 / 4 | 35 | 11.3 | - | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx | 10 / 24 | 3.0 / 4 | 50 | 4.6 | - | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown | 12 / 36 | 3.6 / 4 | 43 | 18.3 | - | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 34 | 3.3 / 4 | 64 | 5.1 | - | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, placa | 14 / 49 | 3.7 / 5 | 69 | 23.3 | - | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern | 14 / 47 | 3.4 / 4 | 92 | 7.1 | - | - |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 13, level 5 (mean 3.7), 54 | 27, level 4 (mean 3.5), 66 |
| befriender | 14, level 4 (mean 3.4), 126 | 27, level 4 (mean 3.2), 47 |

## V1 Germline: DNA grows parts for good, the budget caps the outing

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 44, befriender 59 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.5, befriender 3.4 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 2.3 and 2.5
- **PASS** DNA spent: fighter 1305, befriender 1290; gap 1.2%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 60%/71%/78%/82%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 42%/38%/33%/29%, befriender 42%/42%/35%/30%; window 25%–70%
- **PASS** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 5 vs 6, 7 vs 8, 9 vs 10, 11 vs 13; worst gap 20%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 2.0 / 2 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 19 | 2.7 / 3 | 17 | 9.3 | - | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 2.5 / 3 | 36 | 4.3 | - | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter | 10 / 26 | 3.0 / 4 | 35 | 11.3 | - | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx | 10 / 24 | 2.8 / 4 | 50 | 4.6 | - | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown | 12 / 36 | 3.2 / 5 | 43 | 18.3 | - | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 34 | 3.2 / 5 | 64 | 5.1 | - | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, placa | 14 / 49 | 3.5 / 5 | 69 | 23.3 | - | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern | 14 / 47 | 3.4 / 5 | 92 | 7.1 | - | - |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 13, level 5 (mean 3.5), 44 | 27, level 5 (mean 2.8), 54 |
| befriender | 14, level 5 (mean 3.4), 59 | 27, level 4 (mean 2.8), 39 |

## V2 Appetite: every organ eats

- **PASS** stage-ups within ±15 % of target: fighter 10/64/151/242/341, befriender 10/65/155/250/353
- **PASS** stage-time parity: worst gap 3.6%; maximum 10 %
- **PASS** unspent DNA: fighter 15, befriender 45 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 2.7, befriender 2.9 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 4.6 and 4.0
- **PASS** DNA spent: fighter 1334, befriender 1304; gap 2.3%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 100%/100%/100%/81%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 68%/54%/56%/49%, befriender 53%/54%/47%/40%; window 25%–70%
- **FAIL** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 8 vs 8, 11 vs 11, 15 vs 14, 21 vs 16; worst gap 31%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | gut 1 | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | gut 1 | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 12 | 2.0 / 2 | 17 | 9.3 | gut 1 | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | gut 1 | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, placa, tremor_feet | 13 / 19 | 2.2 / 3 | 53 | 17.8 | gut 2 | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, tremor_feet | 10 / 19 | 2.2 / 3 | 50 | 4.8 | gut 2 | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, placa | 14 / 26 | 2.5 / 3 | 69 | 23.3 | gut 2 | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, colour_patch | 13 / 24 | 2.3 / 3 | 69 | 5.1 | gut 2 | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, placa, eye_stalk | 20 / 36 | 2.5 / 3 | 101 | 33.8 | gut 3 | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch | 16 / 34 | 2.6 / 3 | 95 | 6.3 | gut 3 | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, aguijon, placa, heavy_hide, maza | 24 / 49 | 2.7 / 4 | 121 | 53.3 | gut 3 | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, cheek_pouch, odre | 19 / 47 | 2.9 / 4 | 116 | 11.8 | gut 3 | - |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 21, level 4 (mean 2.7), 15 | 27, level 4 (mean 2.5), 34 |
| befriender | 19, level 4 (mean 2.9), 45 | 27, level 4 (mean 2.7), 25 |

## V3 Body plan: seats on the body, not points

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 90, befriender 33 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.2, befriender 2.8 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 3.3 and 4.5
- **PASS** DNA spent: fighter 1259, befriender 1316; gap 4.5%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 100%/78%/86%/87%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 53%/54%/53%/45%, befriender 63%/67%/53%/51%; window 25%–70%
- **FAIL** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 7 vs 8, 9 vs 12, 14 vs 14, 15 vs 20; worst gap 33%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 12 | 2.0 / 2 | 17 | 9.3 | nseats 1 | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | nseats 1 | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter | 10 / 19 | 2.2 / 3 | 35 | 11.3 | nseats 2 | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, lure_lantern, odre | 12 / 19 | 2.0 / 2 | 64 | 9.3 | nseats 2 | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown, tremor_feet | 14 / 26 | 2.8 / 4 | 57 | 18.8 | nseats 2 | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, lure_lantern, tremor_feet, odre | 16 / 24 | 2.3 / 3 | 92 | 10.1 | nseats 2 | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, eye_stalk | 19 / 36 | 2.9 / 4 | 97 | 27.8 | nseats 2 | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, lure_lantern, oreja, arm_grasper, odre | 18 / 34 | 2.8 / 4 | 114 | 15.8 | nseats 2 | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, placa, eye_stalk, odre | 22 / 49 | 3.2 / 4 | 109 | 37.8 | nseats 2 | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, lure_lantern, oreja, colour_patch, arm_grasper, supple_spine, resonant_chest, aleta | 24 / 47 | 2.8 / 4 | 169 | 18.8 | nseats 2 | - |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 17, level 4 (mean 3.2), 90 | 27, level 4 (mean 3.1), 10 |
| befriender | 21, level 4 (mean 2.8), 33 | 27, level 4 (mean 2.7), 53 |

## V4 Lineage: each generation fixes a trait

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 58, befriender 5 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.5, befriender 3.2 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 2.7 and 3.4
- **PASS** DNA spent: fighter 1291, befriender 1344; gap 4.1%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 67%/78%/83%/87%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 47%/46%/42%/37%, befriender 42%/50%/44%/36%; window 25%–70%
- **PASS** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 6 vs 6, 9 vs 10, 12 vs 13, 15 vs 16; worst gap 11%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 2.0 / 2 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, placa | 9 / 19 | 3.0 / 4 | 21 | 15.3 | - | pua |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 2.8 / 4 | 36 | 4.3 | - | cresta |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown | 12 / 26 | 2.8 / 4 | 43 | 18.3 | - | pua, cuerno |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 24 | 2.7 / 4 | 64 | 5.1 | - | cresta, throat_sac |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown | 15 / 36 | 3.2 / 5 | 73 | 24.3 | - | pua, cuerno, sac_spitter |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja | 15 / 34 | 3.1 / 4 | 90 | 6.3 | - | cresta, throat_sac, syrinx |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, placa | 18 / 49 | 3.5 / 5 | 85 | 33.3 | - | pua, cuerno, sac_spitter, arm_grasper |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, cheek_pouch | 17 / 47 | 3.2 / 4 | 108 | 7.8 | - | cresta, throat_sac, syrinx, deep_larynx |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 14, level 5 (mean 3.5), 58 | 27, level 5 (mean 3.1), 38 |
| befriender | 17, level 4 (mean 3.2), 5 | 27, level 4 (mean 2.9), 49 |

## V4v Lineage, with the fighter fixing its voice at S3

Same rules as V4. The fighter bot spends the free trait of its second evolution on its voice organ, so it never needs a voice outing.

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 6, befriender 5 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.7, befriender 3.2 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 2.6 and 3.4
- **PASS** DNA spent: fighter 1343, befriender 1344; gap 0.1%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 100%/100%/100%/100%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 47%/46%/42%/37%, befriender 42%/50%/44%/36%; window 25%–70%
- **FAIL** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 4 vs 6, 7 vs 10, 10 vs 13, 13 vs 16; worst gap 50%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 2.0 / 2 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, cresta, pua, placa | 9 / 19 | 3.0 / 3 | 28 | 12.3 | - | cresta |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 2.8 / 4 | 36 | 4.3 | - | cresta |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, cresta, pua, cuerno, sac_spitter | 12 / 26 | 3.0 / 4 | 47 | 12.3 | - | cresta, pua |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 24 | 2.7 / 4 | 64 | 5.1 | - | cresta, throat_sac |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, cresta, pua, cuerno, sac_spitter, arm_grasper | 15 / 36 | 3.2 / 5 | 77 | 18.3 | - | cresta, pua, cuerno |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja | 15 / 34 | 3.1 / 4 | 90 | 6.3 | - | cresta, throat_sac, syrinx |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, cresta, pua, cuerno, sac_spitter, arm_grasper, horn_crown, placa | 18 / 49 | 3.7 / 5 | 89 | 31.3 | - | cresta, pua, cuerno, sac_spitter |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, cheek_pouch | 17 / 47 | 3.2 / 4 | 108 | 7.8 | - | cresta, throat_sac, syrinx, deep_larynx |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 13, level 5 (mean 3.7), 6 | 27, level 5 (mean 3.3), 32 |
| befriender | 17, level 4 (mean 3.2), 5 | 27, level 4 (mean 2.9), 49 |

## VR Recommended hybrid: Germline prices and ladder, plus one fixed trait per generation

V1 and V4 together. Listed last in the plan; it sits here so the two parents are next to it.

- **PASS** stage-ups within ±15 % of target: fighter 10/64/150/240/337, befriender 10/64/150/240/337
- **PASS** stage-time parity: worst gap 0.0%; maximum 10 %
- **PASS** unspent DNA: fighter 49, befriender 49 of 1349; maximum 15 %
- **PASS** mean level of the path's own organs at the end: fighter 3.5, befriender 3.1 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 2.0 and 2.3
- **PASS** DNA spent: fighter 1300, befriender 1300; gap 0.0%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 67%/78%/83%/87%; minimum 50 %
- **PASS** share of the library worn S3–S6: fighter 47%/46%/42%/37%, befriender 42%/50%/44%/36%; window 25%–70%
- **PASS** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 6 vs 6, 9 vs 10, 12 vs 13, 15 vs 16; worst gap 11%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua | 6 / 12 | 2.0 / 2 | 12 | 5.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, placa | 9 / 19 | 2.8 / 3 | 21 | 15.3 | - | pua |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac | 8 / 19 | 2.8 / 4 | 36 | 4.3 | - | cresta |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, horn_crown | 12 / 26 | 2.4 / 4 | 43 | 18.3 | - | pua, cuerno |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx | 12 / 24 | 2.7 / 4 | 64 | 5.1 | - | cresta, throat_sac |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown | 15 / 36 | 3.0 / 4 | 73 | 24.3 | - | pua, cuerno, sac_spitter |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja | 15 / 34 | 2.9 / 4 | 90 | 6.3 | - | cresta, throat_sac, syrinx |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, placa | 18 / 49 | 3.5 / 5 | 85 | 33.3 | - | pua, cuerno, sac_spitter, arm_grasper |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, cheek_pouch | 17 / 47 | 3.1 / 4 | 108 | 7.8 | - | cresta, throat_sac, syrinx, deep_larynx |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 14, level 5 (mean 3.5), 49 | 27, level 4 (mean 2.9), 16 |
| befriender | 17, level 4 (mean 3.1), 49 | 27, level 3 (mean 2.6), 4 |

## V5 Weight: the body is the budget

- **PASS** stage-ups within ±15 % of target: fighter 10/64/151/242/340, befriender 10/64/151/242/340
- **PASS** stage-time parity: worst gap 0.7%; maximum 10 %
- **PASS** unspent DNA: fighter 47, befriender 18 of 1349; maximum 15 %
- **FAIL** mean level of the path's own organs at the end: fighter 2.4, befriender 2.1 of 5; window 2.5–4.5 (1.0 = DNA buys nothing, 5.0 = DNA buys everything); DNA wanted ÷ earned 4.0 and 6.3
- **PASS** DNA spent: fighter 1302, befriender 1331; gap 2.2%; maximum 15 %
- **PASS** no part of the bot's body waits on DNA at a stage entry
- **PASS** fighter voice outing S3–S6: voice yes/yes/yes/yes; weapon points kept 100%/100%/100%/94%; minimum 50 %
- **FAIL** share of the library worn S3–S6: fighter 68%/65%/64%/47%, befriender 74%/79%/76%/77%; window 25%–70%
- **FAIL** weapon points worn by the fighter vs social points worn by the befriender S3–S6: 8 vs 10, 12 vs 15, 14 vs 19, 17 vs 29; worst gap 71%; maximum 25 %

| Stage | Path | Worn (main outing) | Points worn / in library | Levels of its own organs, mean / top | Upkeep % | Load % | Bought capacity | Fixed traits |
|---|---|---|---|---|---:|---:|---|---|
| S1 | fighter | forelegs, hindlegs, fauces, ojo | 4 / 6 | 1.0 / 1 | 6 | 2.3 | - | - |
| S1 | befriender | forelegs, hindlegs, romo, ojo | 4 / 6 | 1.0 / 1 | 4 | 1.3 | - | - |
| S2 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno | 8 / 12 | 2.0 / 2 | 17 | 9.3 | - | - |
| S2 | befriender | zanca, hindlegs, romo, ojo, cresta | 6 / 11 | 2.0 / 2 | 24 | 3.3 | - | - |
| S3 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, placa, tremor_feet | 13 / 19 | 2.2 / 3 | 53 | 17.8 | muscle 3 | - |
| S3 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, lure_lantern, tremor_feet, odre | 14 / 19 | 2.3 / 3 | 78 | 9.8 | - | - |
| S4 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tremor_feet | 17 / 26 | 1.8 / 3 | 87 | 24.8 | muscle 5 | - |
| S4 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, colour_patch, tremor_feet, odre | 19 / 24 | 2.4 / 3 | 111 | 10.6 | - | - |
| S5 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, eye_stalk, tremor_feet, odre | 23 / 36 | 2.0 / 3 | 119 | 32.3 | muscle 7 | - |
| S5 | befriender | zanca, hindlegs, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, arm_grasper, tremor_feet, wing_glider, odre | 26 / 34 | 2.4 / 3 | 169 | 21.8 | muscle 4 | - |
| S6 | fighter | forelegs, hindlegs, fauces, ojo, pua, cuerno, sac_spitter, arm_grasper, horn_crown, tail_spike, aguijon, placa, eye_stalk, oreja | 23 / 49 | 2.4 / 3 | 125 | 36.0 | muscle 8 | - |
| S6 | befriender | zanca, foot_spring, romo, ojo, cresta, throat_sac, syrinx, deep_larynx, lure_lantern, oreja, colour_patch, cheek_pouch, arm_grasper, frill_fan, supple_spine, resonant_chest, scent_gland, tremor_feet, wing_glider, aleta | 36 / 47 | 2.1 / 3 | 254 | 27.6 | muscle 6 | - |

The same bot buying every part it finds before any level (breadth first), against the bot above (depth first):

| Path | Depth first: parts paid for, top level, unspent | Breadth first: parts paid for, top level, unspent |
|---|---|---|
| fighter | 20, level 3 (mean 2.4), 47 | 27, level 3 (mean 2.2), 14 |
| befriender | 27, level 3 (mean 2.1), 18 | 27, level 3 (mean 2.1), 18 |

## Limits of this test

- One fixed wish order per path. A real player mixes; the bot shows whether the limit binds, not what is fun.
- Part ids, regions, masses and upkeeps are authored for this test. The curve's own part ids are symbolic.
- The bot spends at stage entries, stage midpoints and the end, with a nest assumed at each.
- "DNA wanted" counts the parts in the library and the levels of the bot's own organs up to the stage cap. It leaves out size, repainting and anything the variant does not price.
- Fight strength and bond speed are not simulated: "path parity" compares points worn, not win rates.
