# Result: BITE-1, the wind-up as a beat card (branch combat/bite-beat-1)

Pillar: a face-off you can read (docs/VISION.md, pillar 2). Tracker test: BITE-1 "The wind-up reads". Not merged. No change in `core/`.

## Open it
`godot --path godot -- --arena=beats:bite` (also G from the rules deck: matrix, gallery, grid, rules, beats, matrix).
Keys: B grey-box on/off, V next look (Shift+V back), H speed 1x / 0.5x / 0.25x (T still cycles the ring's own), Z practice loop on/off, I info page (rules and numbers / who can do what and what is frozen), Q / E dodge (S held: back), 1 bite, WASD move, R restart, Y the wind-up reads, X it does not, N note (meta carries `beat`, `variant`), Esc back.
Marks: `user://beat_checks.json`, printed `BEAT_CHECK windup <holds|no> <variant>`; import with `python3 tools/decisions/check.py owner-marks <that file>` (a beat mark certifies `A71.1` only; A164.5 already has a test).

## What the card states (numbers read from the code; a test checks each cited line holds its token)
- Wind-up of the bite: 3 ticks = 300 ms. `core/src/combat.c:57` (bite row 3/1/2, reach 1.8), tick 0.1 s `core/include/cpore/combat.h:32`; the face-off table leaves it at its own 3 (`combat.c:118`), read at `combat.c:933`.
- Turn in the wind-up: 1.5 rad/s, 0.15 rad per tick: `combat.h:318`, used at `combat.c:1055`.
- Lunge 0.8 m in the active tick, recovery 3 ticks: `combat.c:118`. Dodge 1/3/2 ticks `combat.c:61`, avoids a hit while active `combat.c:86`; a spit/volley/flame hit interrupts a bite in its wind-up `combat.c:91`.
- Rules in force: A164.5 (committed attacks), A71.1 (bite lands 0.3 s after the press). Frozen: every number above; lunge, dodge, punish stay locked (beats 2-4).
- The other eight beats are listed locked, in the plan's order (windup, lunge, dodge, punish, lockon, notice, flee_kill, eat, siblings_join).

## tell_ms per variant (measured by the evidence run, 10 ms steps, same fight each time)
| look | windup_ms | tell_ms |
|---|---|---|
| both (today) | 300 | 280 |
| crouch only | 300 | 270 |
| draw-back only | 300 | 280 |
| grey-box | 300 | 290 |

"Tell visible" = 25 % of today's wind-up pose shows (layer `windup_ratio`) or, in grey-box, 25 % of the tint ramp: a starting value, flagged in `beat_cards.gd`. All looks pass the card's 200 ms; they differ by only 10-20 ms because the stance fades in in 50 ms for every variant, so tell_ms does not tell the owner which looks better. That is a judgement for the eyes.

## Event-log identity
`test_beats.gd` runs a scripted fight (260 ticks, same seed, dodges and a bite at fixed ticks), logs per tick the C events, every fighter's move/phase/hp and the world hash, and compares: no scene at all against 3 looks x grey-box on/off with the scene drawing four frames per tick. Result: `BEAT_LOG identical 6 / 6 looks, 260 ticks, sha256 2ad78d925224b789`. The look is a mask on the wind-up stance inside the action layer (`windup_mask`); C never sees it.

## Variants
crouch / draw-back / both (today = no mask), switchable live. Implemented as per-channel factors on `godot/actions/data/windup.json` (data in cards.json, `variants[].mask`): crouch keeps root.lift and root.pitch x1.5 and zeroes neck.coil, root.lunge, tail.pitch; draw-back is the reverse. Head pitch stays in both (the one channel the animation system cannot split). The strips show them visibly different. The bite's own wind-up tracks (`bite.json`) still play on top in every look.

## Evidence (`docs/evidence/beats/bite/`, JPG)
`card_greybox.jpg`, `card_fulllook.jpg` (the whole screen with the card), `strip_both.jpg`, `strip_crouch.jpg`, `strip_draw_back.jpg`, `strip_grey.jpg` (frames left to right at -50, 30, 60, 100, 150, 200, 250, 310 ms into the wind-up; the bite lands at 300), `numbers.json`. Script: `godot/devtools/arena/tests/beats_evidence.gd` (software GL, xvfb).

## Things that differ from what the brief assumed (honest list)
- **The arena had no Q/E dodge** (the help line promises it; nothing routes the keys). The card sends the dodge order itself, only on this card. Other arenas still have no dodge key.
- **The foe cannot be held or moved in a fight** (C refuses the teleport; the AI flag does not stop a fight). So the practice loop is a rebuild: 0.3 s after a bite resolves the same world is built again (Garfio 6 m away), the foe hunts you, approach, wind-up, bite, about every 2.5-3.5 s (roughly 20 a minute at 1x). Toggle off with Z for a free fight. It costs a hitch per cycle that I did not measure with a real display.
- **Foe**: the scout fights at once but mixes roar, charge and bite; Garfio bites only, but patrols for 60 s (`stage_social.c:212`). The card steps the world past that grace silently on build (`BEAT_GRACE`, world.h:22), and drops the arena's walk flag in this mode (a walker is ignored). Other wind-ups seen (tail strike) are listed on the card, not counted.
- Windup measurement: first state in the wind-up phase to the state of landing; confirmed by the C event (hit, blocked, dodged) in every bite of the test.

## Tests and suites
- `make test`: not complete. It reached `nest-test` and my 590 s timeout killed it (rc 124); no FAIL line before that. No C file changed (`git diff main -- core` is empty), so it is unchanged by this branch; test_routes was not reached.
- `godot ... run_devtools_tests.gd`: `devtools tests: 4036 checks, 0 failures` (new: `test_beats.gd`; the G cycle in `test_gallery.gd` and `test_rules.gd` now includes the beat card, assertions kept).
- `python3 tools/decisions/tests/test_rule_cards.py`: 13 tests OK (new `Beats` class: nine beats, one open, cited lines hold their tokens, 300 ms = 3 ticks x 0.1 s from the table, mask channels exist in windup.json, A164.5 card carries `beat` and `variants`). `test_check.py`: 31 tests OK (new beat-marks import). `make decisions-check`: OK, 217 decisions, 743 rules, 0 stale citations.

## Not verified
- Never played live with a real display or GPU: the hitch at each practice restart, the panel on other resolutions, the camera lift (`BEAT_VIEW_LIFT`) are judged from 1280x720 software stills only.
- Whether the owner's dodge can actually beat the bite in practice: the counter is tested to count a try, not to win one.
- The foot of the crouch variant (root.lift x1.5) was not checked against the ground in motion, only in the strip stills.
- Thresholds (`TELL_VISIBLE`, `REST_TICKS`, mask factors) are starting values.
