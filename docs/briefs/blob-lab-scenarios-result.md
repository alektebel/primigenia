# Blob lab scenarios: result

Branch `lab/blobs`. Brief: `docs/briefs/blob-lab-scenarios.md`. Evidence: `docs/evidence/lab/blobs/scenarios/` (one `still_<id>.jpg` per scenario, `still_pair_open.jpg` for the gold OPEN, `bot_table.txt`).

## Picker
` (the key left of 1) opens the list: click, press the number (0 = tenth), or Up/Down + Enter; Esc closes. F12 / Shift+F12 next / previous. `--blob-lab=x:<id>` starts one. Ids in order: duel, pair, swarm, pack, nest, hunt, ambush, titan, titan_pack, titan_flee. Name and goal sit in the experience panel; the goal is also shown large for 7 s. Marks and result cards carry `scenario`.

## Fixes
1. Opening fires on any wedge exit (dodge, interrupt, lunge or leap out, a wind-up cancelled): a gold OPEN pop, chime, shrinking ring, the foe hangs forward. `impact.opening_s` 1.2, `open_hang_s` 0.5, `open_stumble_m` 0.6.
2. Default fight harder without raw damage: `impact.foe_dmg_k` 1.5 shared, pair preset 1.75 (starting values).

## Goals
duel: beat one tough bruiser (charge lane). pair: kill biter and spitter before the third foe arrives. swarm: six small foes ring you; lunge out, let them knock each other. pack: two friends follow the foe you click. nest: keep one of three eggs from raiders. hunt: kill the prey before it reaches the edge (two guards). ambush: start at 60 % health surrounded; reach the exit or kill all three. titan: break both legs, hit the head when it topples. titan_pack: same with two friends that hit what you target. titan_flee: invulnerable titan; reach the far side.

## Bot table (20 seeds, win % / mean s)
See `docs/evidence/lab/blobs/scenarios/bot_table.txt`. Mash / careful / opening / idle win %:
duel 0/100/5/0; pair 55/100/100/0; swarm 5/100/85/0; pack 55/100/80/0; nest 85/85/100/0; hunt 0/65/10/0; ambush 0/100/100/0; titan 0/45/0/0; titan_pack 5/75/35/0; titan_flee 0/100/100/0.

## Titan tunables (starting values, `data/tunables/titan.json`)
hp 550, leg_hp 75, r_k 5.5, walk_mps 2, pause_s 1.8, body_k 0.2, leg_k 1, head_k 2.5, topple_s 4, stun_s 2, stomp 1.2 s / r 4 / dmg 14, wave speed 6 / max 10 / dmg 6, sweep 1.1 s / reach 9 / 160 deg / dmg 14, bite_down 1.0 s / r 2.8 / dmg 18 / head down 1.5 s, charge 1.4 s / len 22 / speed 14 / dmg 18, invuln 0. titan_pack overrides hp 1000 and leg_hp 100.

## Test counts
run_devtools_tests: 5980 checks, 0 failures (scenarios 334, impact 226, pointer 147, experiences 235, lab 509). run_m0_tests: 4269 checks, 0 failures.

## Misses and what I could not verify
- Mash is not clearly worse than careful in nest (85 vs 85) and pair is easy for careful; hunt, ambush and nest end in 4 to 20 s, shorter than the 20 s hoped for in some.
- duel idle often survives to the 130 s timeout (the bruiser is slow to kill an idle player); opening bot is weak in duel and hunt.
- Titan numbers swing a lot between 10 and 20 seed runs (careful 80 % vs 15 % at different hp); 45 % is the compromise. titan_pack idle can occasionally win via friends.
- Hunt, nest and duel needed two tuning passes before bots could win.
- Titan visuals are a flat translucent body and circles, checked only in software-GL stills; camera shake, sounds and the step rhythm were not heard or felt. No human played any scenario.
