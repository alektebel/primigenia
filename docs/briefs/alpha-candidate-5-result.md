# Alpha candidate 5: result (2026-12-24)

Branch `integration/alpha-candidate-5`, base `1a940657`. Brief: `docs/briefs/opening-rules.md`. Decisions A262, A263, A265.3. Nothing here is confirmed by the owner yet.

**Verdict: both merges, the four rule changes and "herd before mound" are built and committed, and the golden is recorded (interim). NOT ready to hand over: the 100 bot runs, two of the three watched runs and most suites on the final tree are still to run.** The machine is short of memory and CPU, so only one Godot runs at a time, at about a tenth of its usual speed.

## Merged
- `fix/play-notes-1224` (68bda9f6) and `art/valley-look` (fc7f6e3f). Not merged, as asked: `integration/creator`, `ui/cinematics`.

## What the player now meets
**1. The chase (A263.2, f2323f56).** Play opens with one egg gone (two left in the nest) and the thief 14 m away, its back to the nest, walking off with the egg. It is caught by reaching it (3 m), not by one click from the hatch.
If it gets away, the egg is in the mound and the old path holds. No event, no new field: event 44, stage version 11 and snapshot 27 stay free/unchanged. No new text.

| 60 bot runs each (`opening_chase_test.gd`), seeds 1 / 7 / 42 | catches the thief | median time | band asked by the test |
|---|---|---|---|
| first-timer | 82 / 58 / 77 % | 19 to 22 s | 50 to 85 % |
| used to games | 100 % | 11.8 s | at least 85 % |
| practised | 100 % | 5.6 s | at least 95 % |

- The bots' reaction, aim and pace are my own starting values, not measured people: the owner's first play decides. The knob is `CP_RAID_CARRY_K` 0.9 (`world.h`), the thief's speed with the egg.
- Why 0.9 and not 0.85: at 1.0 first-timers catch it in 28 to 48 % of runs (most lose their first task), at 0.85 in 68 to 90 % (one seed is over the 85 % the test allows: hardly a chance to lose). 0.9 is the only one of the three that stays inside the band on all three seeds.
- A player who stands still loses the egg to the mound at 23 s; the latest start that still catches it is 9 s.
- Fixed on the way: one click on a creature 12 m away moved the player for a single tick (`stage_ui.gd`, `_next_order`). Now the click keeps chasing.

**At first control** (`first_control_test.gd`, nobody touches anything; 1280x720, seeds 1 / 7 / 42). There is no hatch at the start of a new game: the world waits while the island is built and runs from the frame the loading screen starts to fade, 0.25 s.
The player can act at tick 3. The thief is then 14.4 m away and in the clear on screen, above and to the right of the nest under its "!" mark; two seconds later 18.3 m, four seconds later 22.3 m, still on screen. So I did not hold it.
On a slow computer the first frames count as 0.25 s each at most, so a bad start costs two or three metres, not ten.
The egg in its tusks is too small to make out from the nest; it reads once the player is a few metres behind it (`docs/evidence/alpha-candidate-5/`).

**2. The thief drawn bigger (A263.1, 89b4e57d).** 0.726 instead of 0.455 (the size of the raiders' leader). Head 0.41 m, egg 0.33 by 0.46 m; both tusks touch the shell (under 1 mm).
Drawing was enough, so the hit circle did not change: of 388 clicks on the drawn body none missed, and at a bite the player's mouth is 0.19 m from the drawn body (0.46 m at the old size).
Fixed on the way: a creature that was hit swelled to its full model size for a moment.
Open: the mound's guards are still drawn at 0.52, now smaller than the scouts.

**3. The first friend (A263.3, 79ab3de3 and d4ab8220).** The first grazer joins in the tick the song ends. With a full pack the sibling farthest from the player goes home by itself and its usual card says so. Only the first time, only in the prologue's world;
later friends wait for room and U, as before. The leader never comes itself. Texts in `first.json` got shorter.

**4. The start at 10:00 (A263.5, 9f1a572a).** Clock speed unchanged (a day is 20 real minutes, 50 s an hour; the valley-look note's "24 min" is wrong).

| from the start of a new game | from 08:00 | from 10:00 |
|---|---|---|
| dusk begins (18:00) | 8 min 20 s | 6 min 40 s |
| full night (20:00) | 10 min | 8 min 20 s |
| full light again (07:00) | 19 min 10 s | 17 min 30 s |

Tests and captures that need an hour set it themselves; only `test_secrets.gd` had to change.

**5. The herd before the mound (A265.3, 4b379ce4).** If the thief gets away, the card and the mark go to the herd. The mound takes the card back once there is a friend, or if the player walks within 25 m of it alone. The hint "You can do this before befriending the grazers" is gone.

## Golden (interim)
It will be recorded again after the combat pass (A265). Ticks at which each task ends (`first_loop_e2e`, seed 1, `friend_first`):

| | thief fought | egg back | friend | recruit | mound | evolve | why |
|---|---|---|---|---|---|---|---|
| before | 114 | 172 | 817 | 2309 | 1946 | 3557 | |
| + 1 chase | 88 | 117 | 869 | 2461 | 2050 | 3712 | the thief starts 14 m away with the egg; no wait for it to arrive. Everything after is another draw of the same path |
| + 2 drawing | 88 | 117 | 869 | 2461 | 2050 | 3712 | drawing only |
| + 3 first friend | 88 | 117 | 864 | 2449 | 2073 | 3694 | the friend is in the pack when the song ends |
| + 4 clock, + 5 card | 88 | 117 | 864 | 2449 | 2073 | 3694 | same ticks; the clock is part of the hash |

**`tick=4015 hash=013f320e700c9997` -> `tick=4152 hash=d8ed229c5fdfc50f`**, the same twice, recorded once at the end with its scenario (`after_first_loop`, `f33f5f59877c52c3` -> `cc0c5c6fd50f3fe1`) in one commit.
The rules do not touch the chain that the golden runs (dig, wings, fire): from the old scenario this build still ends at 4015 `013f320e700c9997`. The new one starts 137 ticks later (3694 against 3557), and each step comes exactly 137 later.

## Bots
**Not run yet.** To compare with: 7 of 50 (follow) and 4 of 50 (ambush) runs with a death, median about 233 s to the last task. What there is so far, 14 runs of the same bot on the final rules (`godot-goals-test`): all reach the end card, one has a death (seed 7, thief lost on purpose, tick 1953).
The egg is back at tick 77 to 78 (before: 153 to 181), the friend at 525 to 537 (566 to 594), the last task at 2270 to 2462.

## Three runs watched
One of three. **Run 1** (seed 1, follow, `run1-follow-1..4.jpg`, a still every 2 s of play): the thief is in sight from the first still, the direction is clear (its "!" mark, up and to the right), the nest shows two eggs, the egg drops at 0:08 and is back at 0:12.8.
The first friend takes Neri's place in the pack column at 1:00. The mound falls at 3:05, the giant is seen at 3:50. The bot chases at full speed, so this says the picture reads, not how hard the chase is.
Still to do: seed 7 (mound first) and seed 42 (ambush).

## Tests
Old reds, seen on the merged tree before any rule change: camera, verb-target, ui, social, heights (as on candidate 4). `godot-first-loop-valley-check` was red there only because my copy of the tree had no `docs/`.

| On the new rules | |
|---|---|
| Green on the final rules | goals (14 runs), first-loop e2e, first-quest e2e (twice, with the new golden), first control (3 seeds) |
| Green when each change was made | chase, thief look, first-quest tie (42 checks) and model, review rules (C) |
| Was red, fixed | first-steps: the test bot bit in the first tick, before the lesson could show, and one check still expected the mound after a lost egg. Idle, skip and save modes pass now; the three follow runs are not finished |
| Running | `make -k test` (C) on the final core: no failure so far |
| Not run on the final rules | godot-test, review2, social-any, nest-edit, nest-family, play-notes, song-load, trap sweep, valley check, valley-look check, fight-frame, save-fixes, play, proof, and the old reds again |

## For the merges that come next
- **`integration/creator`** (at b50c6d61): `git merge-tree` finds no conflict. It also re-made the scenario and the golden (weapon size), so neither side's golden is right on the merged tree. After the merge: run `first_loop_e2e.gd` seed 1 `friend_first`
  (it saves `after_first_loop.json`), then `make godot-first-quest-e2e`, and commit both together.
- **`ui/cinematics`** (at 9613b792): `git merge-tree` finds conflicts in `craneo.gd`, `creature.gd`, `coloso.json`, `grass.gdshader`, `cine_giant.gd`, `strings.gd` and three map pictures (`fl6a-map-*.jpg`, take either). `island.gd`, `stage_ui.gd` and `game.gd` merge alone, but read them. By hand:
  - First friend: signal `first_friend(friend, leader, sent_home)` on `first_quest.gd`; if `island.cine` exists, `island.cine.play("first_friend", {friend, leader, sent_home})` is already called.
  - Opening: it must play before the first tick with the world stopped. The world opens at tick 0 with the thief at 14 m, egg in its tusks: that is the film's last picture.
    Where: `island.gd`, at the end of the build, the line right after `stage.paused = _stage_was_paused` in the same function: `cine.play("opening")`. It refuses while the stage is paused, and pauses it itself, so in that place not one tick runs before the film; the director lets the world go when it hands over. New games only (tick 0, no save, no scenario). The loading screen (`EntryVeil`, signal `faded`) lifts on its own over it.
  - `tusk_grip.gd` here and `cine_tusks.gd` there are the same solver: keep one.

## A save from package 7
Stage version 11 and snapshot 27 are the same in both, so it loads without a word. Tried with two saves made by the merged tree before the rule changes (same stage and snapshot versions as package 7) and carried on by this build, seed 1:
- **Saved at tick 30** (the thief still on its way in, three eggs in the nest): it goes on as the old opening did. The thief takes an egg at tick 85 with the player beside it, now walks off at the new slower speed and is only caught from 3 m; left alone it reaches the mound at tick 393. The card goes "Get your egg back", then the herd. The clock stays at 08:03.
- **Saved after the raid** (tick 830, egg in the mound): nothing changes in the world; the card, which said "the mound", now says "the herd" (A265.3).
- In both, the first friend joins at once if nobody has bonded yet. Nothing breaks; the player only never sees the new opening.

## A start with one egg
No shipped start has it. Every new world gets three eggs (`cp_stage_parts_reset`, `stage_parts.c`), the opening is placed right after that, and no scenario file sets eggs. The `eggs<2` test in `cp_stage_raid_open` is only a guard: if a start with one egg is ever made,
the scout stays at its mound and the raid comes on the old clock (first raid between ticks 700 and 900). The C tests that use one egg (`test_nest.c`, `test_prologue_tie.c`, `test_run_fall.c`) set it after the start, to test the last egg.

## For the combat pass (A265)
- **Bump `CP_STAGE_VERSION` to 12, once, on the merged tree** (this pass, the combat pass and the creator's shape change together). Line for its comment: `12: opening-rules (A263: play opens with the egg stolen and its thief walking off at 14 m, slower and engaged only from 3 m; the first friend joins at once) and <combat pass, creator>;`. Saves from package 7 are then refused with the existing message. Any test that loads a stored snapshot needs a new one.

| Change | Where it lives | What exists | Watch out for |
|---|---|---|---|
| 1. Warning, dodge, opening | Warning time: `CB_FOE_BITE_WINDUP` 6 ticks (`combat.h`, used in `move_windup`, `combat.c`; dev knob `cp_combat_set_foe_bite_windup`). Scout's numbers: `cp_stage_raider_profile` (`stage_nest.c`), lunge `CB_RAIDER_CHARGE` 5. Dodge: `dash_order` (`stage_world.c`) | The rule is there: a bite that misses a dodging player leaves the attacker open 12 to 17 ticks (`CP_PT_OPEN_TICKS`, `_STAGGER`; `pt_post`, `pt_open_mask`; event 42, drawn by `EV_OPENED` in `stage_ui.gd`) and the next heavy bite is free. Mouse mode only. Test: `pointer_feel_run.gd` | The scout has 45 hp and often dies before it bites once: with no bite there is nothing to dodge. While it carries the egg it fights only when the player is within 3 m. "ABIERTO" on screen is text that the owner's "no text" may want gone |
| 2. The pack at the mound | `cp_stage_nest_bite` (`stage_nest.c`): 40 ticks between bites, 190 hp; `defender()` picks the guard that answers; orders in `stage_world.c`; `nest_break` pays | Only the player bites the mound. Pack mates act only in fights: `friend_pick`, `friend_pick_pt`, `pt_friend_act`, `pack_foe`, `pack_join` | A field per pack mate changes the snapshot (next free: 28). The proof model, its C tie and the golden move |
| 4a. Spines felt | `pua` in `parts.json` is `cosmetic`; `profile.gd` turns its horn type into charge 1 | Nothing in `combat.c` hurts an attacker that bites spines | A new rule in the core, not a number. Guard against it changing every spined species |
| 4b. End card never in a fight | `_end_soon`, `_end_card_due` (`first_quest.gd`) | Already so: it waits for no fight, player alive and `CALM_S` 2 s; `review2_test.gd` checks it | Perhaps the owner saw a fight start just after the 2 s: ask what was on screen |

## Not checked
- Nothing was seen on the owner's graphics card or played by a person; all pictures are software rendering.
- While measuring the chase I had three Godot processes at once for a short time (the limit was two); a lock now prevents it, and since the coordinator's message of the evening only one runs at a time.
- The bots, two watched runs and the suites in the last row above.
