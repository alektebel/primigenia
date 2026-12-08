# Result: the bite opens the mouth, then closes it (branch combat/bite-beat-1, tracker test BITE-1)

Pillar: a face-off you can read. Not merged. No change in `core/`, no combat number, no file of `tools/loco/eval_protected.txt`.

## 1. Why the mouth did not read (foe bite, 600 ms, Garfio, old data; `godot/devtools/arena/tests/jaw_probe.gd`)
- The jaw worked. Per frame: `jaw.open` from the data 0.10 to 1.0 by 180 ms (0.35 of the wind-up, the 600 ms stretch scales the keys correctly: tau = t x 3 / 6), the layer hands the same value to the rig (action_layer.gd:862, no loss), jaw node rotation.x 0.13 to 0.81 rad, lip gap 0.04 to 0.40 m = 50 % of the head length (0.79 m). Neither the look mask (it only scales windup.json channels) nor grey-box touches the jaw.
- But the wind-up stance (windup.json: head.pitch -1.9, neck.coil 1.4) tucks the head under the chest. At 180 ms and 360 ms the gap is 0.40 m and no mouth is visible in the stills (`foe_600ms_old.jpg`). The mouth only shows in the lunge, at about 570 ms.
- The close was late: the old keys held the jaw at 1.0 until a:0.25 (snap) and the hit-pause freezes the layer 64 ms, so at the frame the damage lands (event tick) the gap is still 0.40 m and it shuts about 80 ms after. Seen: head hidden, mouth gapes as it strikes, bites with the mouth open, closes afterwards. That is the owner's "open then close" backwards.
- Bodies hit the same way: every body with a jaw had hit gap = max gap before (survey table).

## 2. What changed
- `godot/actions/data/bite.json`, `bite_walk.json`, `bite_walk_b.json`, `bite_gallop.json`, `bite_far.json`, `bite_far_b.json`: `jaw.open` keys by share of the wind-up: 0.1 at 0, full gape (peak 1.3, was 1.0) at 0.5, held to 0.84, closing to 0.03 at 1.0 (the frame the hit lands), then 0.03 to 0.06 through recovery. The hit-gated second opening of the settle (0.35) is removed. `bite_far` had only a 0.2 flutter; it now has the same shape.
- `bite`, `bite_walk`, `bite_walk_b`, `bite_gallop`: a new `head.pitch` track lifting the head out of the tuck (+1.0 from 0 to 0.45 of the wind-up, held to 0.7, back to 0 at 1.0). Without it the open mouth is hidden under the chest (tried neck.coil -1.0 and -1.4 instead: head vanishes under the body, worse).
- `godot/actions/action_layer.gd:35` new `jaw_scale` (default 1, visual only) and `:862` uses it. Needed because the card's gape looks must scale the jaw and data cannot know the body's head length.
- Card: `godot/devtools/arena/beat_cards.gd` (jaw measure statics, `observe_jaw`, `jaw_result`, readout `_mouth_lines`), `arena_scene.gd` (`_beat_jaw_scale`, `observe_jaw` call), `data/rule-cards/cards.json` (three looks `gape25`, `gape40`, `gape60`, V cycles them; the A164.5 card lists them; three number rows moved to page 2 of I). The panel readout: `mouth  gape 0.49 m = 61 % of head, expect >= 25 %`, `opens at .. ms, full at .. ms`, `shut on the hit: YES (0.01 m)`.
- Panel finding, fixed: since BITE-1c the card's panel grew taller and covered the fighters at 1280x720 (`card_full_screen_60pct.jpg` shows them above the panel again). Moving the damage, turn and reach number rows to page 2 did it.

## 3. Lip gap before and after (600 ms bite, `godot/actions/test/jaw_survey.gd`, lip gap in m and % of head chain length)
| body | mouth | before: gap, at the hit | after: gap, at the hit, full gape at |
|---|---|---|---|
| start0 | pico | 0.11 (34 %), 0.11 | 0.14 (44 %), 0.003, 233 ms |
| startB | pico | 0.07 (16 %), 0.07 | 0.10 (20 %), 0.002 |
| aceitera | pico | 0.17 (24 %), 0.17 | 0.22 (31 %), 0.005 |
| aguijon / cierzo / vinagron / tragarenas | fauces | 45 / 60 / 61 / 81 %, open at the hit | 57 / 77 / 78 / 103 %, 0.005 to 0.06 |
| hondero / lanudo / odrero / saltarroca | romo | 18 / 36 / 32 / 32 % | 23 / 47 / 42 / 41 % |
| atalaya, tizon | romo | 5 %, 14 % | 7 %, 18 % |
Foe on the card (Garfio, fauces): 0.40 m (50 %), open 0.40 at the hit before; after 0.50 m (63 %), 0.01 m at the hit, first opening 20 ms, full gape 230 ms of 600. Player bite (300 ms, start0): gap 0.19 m at 180 ms, 0.00 at the hit.

## 4. Bodies without a jaw (4 of the 17): arponera and globo (trompa), tejedora and trampero (pinzas: they have `pinch` hooks, which the same jaw.open drives, but no jaw node, so there is no lip gap to measure). Nothing was done for them (no scale tricks, per the brief). Not measured: `pinch` hooks.
Below 25 % of head length even now: startB 20, hondero 23, tizon 18, atalaya 7. The head length is the layer's head chain, which includes a long neck for atalaya and tizon, so those numbers understate the mouth. The 25 % starting value is checked on Merodeador and Garfio only; the V looks 25/40/60 are for the owner.

## 5. Tests
- `make`-less runs: actions tests 555 checks, 2 failures (the same two as before my change, 489/2: `Zancuda spit` bone speed 25.2, `Garfio charge` chain joint under the ground). Devtools tests 4226 checks, 0 failures. Play test 251 checks, 0 failures. Godot M0 4269 checks, 0 failures. `tools/decisions/tests` test_rule_cards + test_check 45 OK.
- New: `_t_bite_jaw` (run_tests.gd): for each of six bite clips shares 0 / 0.6 / 0.9 / 1.0 give about 0 / full / open / shut, recovery shut; for four bodies at 3 and 6 ticks: opens within 100 ms, full by 60 %, shut on the hit, no second opening. Changed old assertions (3, the old jaw shape): full open w:0.35 to a:0, shut from a:0.25, the 0.9 band per frame. `test_beats.gd`: gape and shut-on-hit for 300, 500, 600, 800 ms, the gape looks give 25 % and 60 %, V cycle. Harness: `jaw_bite`, `genome_override`; scripted feed `wticks`.

## 6. Evidence (`docs/evidence/beats/bite/jaw/`)
`foe_600ms_old.jpg` (before) and `foe_600ms_new.jpg` (side close-up, 6 stills: wind-up start, 30 %, 60 %, just before hit, hit frame, recovery), `player_300ms_new.jpg`, `foe_600ms_card_distance.jpg`, `card_full_screen_60pct.jpg`.

## 7. Unverified, and what the stills actually show
- New foe stills: at 570 ms (just before) the mouth is clearly open with teeth, at the hit frame and recovery it is shut. At 180 and 360 ms the head is reared up and the yellow lower jaw hangs open, readable close up but not crisp (the head is turned back, the mouth points up and away). At the card's camera distance (the foe about 90 px tall) the mid wind-up gape is hard to see. I do not claim it reads on the card.
- The player's bite (pico) reads clearly in the stills (beak open at 90, 180, 270 ms, shut at the hit).
- The new head lift changes the wind-up pose of the bite (head up, not tucked): the owner has not seen it. Peak 1.3 makes fauces wide (59 degrees).
- Nobody played it. `pinch` bodies, bodies not in the 17, and in-game bites other than bite, walk and gallop variants were not looked at.
- `jaw_probe.gd` and `jaw_survey.gd` are kept as tools (probe needs xvfb for stills).
