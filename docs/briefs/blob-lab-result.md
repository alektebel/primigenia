# Blob lab, stage 1: result (branch `lab/blobs`)

Tracker test: LAB-1 (not marked by anyone yet: the owner's hands decide). Pillar: the fight and befriend loop must be fun before it is pretty (VISION, A219, A225).

## Run it

    cd godot && godot --path . -- --blob-lab                       # melee, biter kit
    godot --path godot -- --blob-lab=duel:charger                  # <style>[:<kit>[:<mode>]]   styles duel melee target softlock; kits bite_only biter charger spitter tail fire custom

Needs `make godot` once (the project loads the extension although the lab does not use the sim). Same camera and input actions as the game (WASD, Shift or Ctrl sprint,
Alt walk, right-drag orbit, wheel zoom, middle click or Home camera behind). The camera starts one notch out of the close band with 14 degrees more height (starting
values, `START_ZOOM` / `START_HEIGHT_DEG` in `blob_lab.gd`) so the shapes on the ground are in view. `?` or `H` shows the key page.

## Keys

| Keys | What |
|---|---|
| F1 F2 F3 F4, Tab / Shift+Tab | style: duel, melee, target, softlock; cycle |
| 1 2 3 4 | the four slots of the kit (a press is kept 0.4 s, 2.5 s in target) |
| Q / E | dodge left / right of the foe line (duel only); Space dash (melee, softlock) |
| T | pick the nearest foe, again the next (target); click a foe on the ground also picks it |
| F (hold) | softlock: face the nearest foe and strafe it |
| K / Shift+K | your kit / the foe kit (cycles bite_only biter charger spitter tail fire custom); U opens the custom picker (Up/Down, 1-4 puts a move in a slot, Backspace empties) |
| O | foe brain: dummy brawler skirmisher ranged coward |
| P / Shift+P, I | add / remove a foe (to 4), add a friend |
| Z / Shift+Z, M, C, R | foe size / your size, movement mode, counters on/off, restart the fight (it also restarts 3 s after it ends) |
| [ ] (or PageUp/PageDown), - = (or keypad - +), 0 | pick a number (the style's, the shared ones, the numbers of the move of the slot you pressed last), change it, reset it |
| F5 / F9 | save the numbers as `user://blob_lab/picks/<style>_<kit>_<time>.json` / load the newest pick |
| G, B (then 1..6, Enter), V, Y (words, Enter) | marks: good, off with reasons, cannot tell, a few words. `user://blob_lab/marks.jsonl` |
| ? or H, Esc | help; closes it, or quits the lab |

Deviations from the brief, on purpose: "cannot tell" is `V` (the brief's `S` is the back key); the words box is `Y` (the brief's `T` picks a target); help is `?`/`H` (F1 is the duel);
`PageUp/PageDown` and the keypad also work for the numbers (on a Spanish keyboard `[` `]` need AltGr). `python3 tools/lab/blob_marks.py stats` prints the style x kit table.

## Built

- **Styles (4, all play):** `duel` locks inside 10 m (breaks at 24 m after 1 s), faces the foe, W/A/D relative to the foe line, S holds ground (a 1 m hurt retreat right after a hit), circling at half the
  run speed with the gap held, committed attacks with the CP_FACEOFF_MOVES lunge/recovery/wind-up, Q/E sidestep. `melee` free movement, attack on press with aim help (25 degrees inside a 60 degree half-cone, 0 = none),
  slower while attacking, Space dash (3 m, 1.5 s cooldown, invulnerability a tunable, default off). `target` T/click picks, the blob faces the target, runs to it by itself if no key is held,
  a press out of range waits 2.5 s for the blob to close in, no dodge, no dash. `softlock` melee plus hold F: face the nearest foe and strafe (toggle tunable).
  Hit pause 80 ms and pushback 0.6 m are tunables shared by all styles (default on).
- **Moves: all 15** of `CP_COMBAT_MOVES`, copied with their source lines: close cones (bite, claw_swipe), back cone (tail_strike), circles (stomp, roar), cone that stays (flame), dashes that end on contact
  (charge, pounce, peck; the peck becomes a standing jab inside 2.5 m), projectile fans that can be sidestepped (spit 1 ball, quill_volley and spine_volley 3), self moves (guard, curl_up, dodge).
  Statuses stun, bleed, slow, fear, knockdown, burn work. The 23 counter rows are a switch (`C`); off = a guard cuts to a quarter and a dodge avoids, nothing else.
  Stamina costs and regen, flank bonus (1.25 side, 1.5 back) and no-water moves (cannot start in the pond) are in.
- **Kits:** the six shipped plus `custom` and the picker. **Foes:** dummy, brawler, skirmisher, ranged, coward, plus the green `friend` brain; reaction time and aggression are tunables; 1 to 4 foes; sizes small/medium/large (r 0.4 / 0.6 / 1.0, speed x sqrt(r / 0.6)).
- **Arena:** 40 m ground, 5 rocks (stop projectiles and block foe sight lines), a slope on the east side (+0.22 m per m, uphill slows), a pond on the west side (x0.6 speed), empty anchors `Canopy`, `DigGround`, `Cliff`, `Air`.
- **Plug-ins:** registry of `styles/ modes/ foes/ bonds/` (script per item) and `moves/ kits/ data/tunables/` (json per item); a test writes one file of each kind, sees it registered and deletes it. Interfaces: `godot/lab/blobs/README.md`.
- **Screen:** status block (style, mode, foe brain/kit/size, counters, the four slots with cooldown fill, the number being tuned and its source note), blob labels (name, move and phase, status) with hp bars (your stamina under yours), damage numbers, the keys of the current style at the bottom, help page, picker, mark prompts.

## Not built / differs from the brief

- Movement modes other than `ground`, and bonding styles beyond one empty example file: stages 2 and 3, as the brief says.
- Friends: one brain, follows and fights; no `Shift+I` removal. Moves have no "level" scaling. Calcium meter (`meter_cost`) and `max_targets` of the spine volley are copied but unused.
- Stamina is simple (cost at start, regen as the C table) and sprint is free. The guard rule is the table's, but the C's "also cancels the defender's own hit in the same tick" of INTERRUPT is not done.
- Reach is measured as the game does (attacker centre to target surface), so brains and the target style use `sim.cs()`; the shapes drawn are that distance plus a 0.6 m target radius.
- The projectile's speed (12, 14, 16 m/s), count and spread of the volleys, the lab body sizes, arena layout, the 10 m duel lock range, aim cone and dash numbers are starting values (marked in `note`), not game numbers.
- Marks: `outcome` carries `won, hits_given, hits_taken, time_to_kill` of the fight on screen; `seconds_played` counts since the style/kit/foe/mode last changed.

## Unverified

- Nobody has played it with a keyboard and a GPU. Everything below is software GL or headless. Feel (turn rate, speeds in a fight, whether a 0.4 s wind-up is readable at 60 Hz on a real screen) is the owner's call.
- The mouse (orbit, wheel, click-to-pick) is only exercised by code reading and the camera's own tests; no mouse event is simulated.
- `PageUp/PageDown`, `-`/`=` on non-US layouts, Alt (walk) under some window managers: unchecked.
- Bot table (below): the player bot is the brawler brain; `melee` and `softlock` rows are identical because that bot never changes anything by holding the lock. It shows the lab runs, not which style is good.

## Evidence

Stills (`docs/evidence/lab/blobs/`, software GL, 1280x720 JPG): `still_duel.jpg` (charge wind-up lane in yellow with the fill growing to it, lock ring on the foe), `still_melee.jpg` (a foe's stomp circle),
`still_target.jpg` (quill volley lanes, target picked), `still_softlock.jpg` (active flame cone, blue fill with white outline); `moves_sheet_1..3.jpg`: all 15 moves, wind-up then active.
`still_four_foes.jpg` (4 skirmishers, wind-up lanes in yellow, recovering foes greyed).

## Numbers

Bot table (`godot/lab/blobs/tests/test_blob_lab.gd`, printed by the test; the player bot is the `brawler` brain, the foe a brawler with a bite, 20 s cap, seed 11, 60 Hz):

    style     kit        winner  time    you hp  foe hp
    duel      bite_only  player   6.3 s     7      0
    duel      biter      player   6.3 s     8      0
    duel      charger    player   6.2 s    83      0
    duel      spitter    foe      6.3 s     0      8
    duel      tail       foe     15.6 s     0     42
    duel      fire       player   6.3 s    22      0
    melee     bite_only  player   5.7 s    25      0
    melee     biter      player   6.0 s     1      0
    melee     charger    player   7.4 s    39      0
    melee     spitter    foe      5.8 s     0     42
    melee     tail       foe     12.7 s     0     42
    melee     fire       foe      5.7 s     0      4
    target    bite_only  player   5.7 s    12      0
    target    biter      foe      5.8 s     0     11
    target    charger    player   7.4 s    39      0
    target    spitter    foe      5.9 s     0     28
    target    tail       foe     13.8 s     0     27
    target    fire       foe      5.8 s     0     26
    softlock  (identical to melee, kit by kit: this bot never changes anything by holding the lock)

Frame time (software GL, llvmpipe, 1280x720, xvfb, `blob_lab_evidence.gd`; three runs): 1 foe 15 to 30 ms per frame wall clock, 4 foes 25 to 38 ms. The lab's own per-frame work
(`_process`: interpolation, camera, 3D view sync) averages 0.3 to 0.4 ms, max 1.7 ms, so the time is the software renderer; on a GPU it is not a concern. The numbers vary by about a third
between runs on this shared machine. I did not time the sim step on its own; the 24 bot fights of 20 s (28,800 steps) plus the rest of the file run in about 1.4 s.

Tests: devtools suite `4629 checks, 0 failures` (the lab's own file is 509 checks: registry, the move/counter/face-off tables equal to `core/src/combat.c` parsed in the test, every shape hit/miss,
projectiles and a sidestep, a rock stopping a spit, counters on and off, each style's own rule, 24 bot fights, 4 foes x every brain, marks and tuning save/load, the marks stats tool on a fixture,
one file per plug-in kind added and removed, no-water, the whole scene driven by key events and the game's input actions: run 6, sprint 9, walk 2 m/s). Godot game tests (`run_m0_tests.gd`, after building
`build/terrain_cli` and `build/island/star_f0.isl` that `make godot-test` builds): `4269 checks, 0 failures`. `python3 tools/loco/eval_gate.py --quick`: `GATE PASS`, 442 cases, no RULER CHANGED.
Run the lab's test alone: `godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab`.
