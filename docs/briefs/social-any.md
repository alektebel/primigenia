# social-any: talk to any creature at any time, or be told why not

Owner, 2026-12-22: "Make sure we can social any creature at any time and if not we Get a message of (can't go there) or something".

- **Pillar** (`docs/VISION.md`): the creature loop, befriending as an equal of fighting.
- **Base:** `integration/alpha-candidate` 905f9ac3. **Branch:** `fix/social-any`.
- **Done when:** for every species and every state below, an attempt made with the normal input (B, then a click; Tab; the mode ring) either starts the
  interaction or puts a named message on screen, inside a tick budget. `make godot-social-any-test` proves it. Never neither.
- **Not in scope:** new rules about who can be befriended. A real rule stays and gets a message.

## Audit (code read and run on the base, before any change)

"Before" is what `social_any_test.gd ... report` and the code show on 905f9ac3.

| # | Case | Before (code path) | Should be |
|---|---|---|---|
| 1 | A tree, rock or prop between you and the creature | The pursuit sends APPROACH, a straight line with no planner and no give-up (`stage_ui.provide`). The player pushes against it for ever, silent | Go round with the planner (GO) |
| 2 | No way at all: water, ledge, rim | Same: pushes for ever, silent | Walk as near as possible, then "can't get there" |
| 3 | Creature running away | Chased for ever, silent | Give up after a while and say so |
| 4 | Farther than 160 m | `pick_for_verb` drops it, the click becomes a walk; a locked one is dropped by `_on_tick`. Silent | "Too far" |
| 5 | Hostile (Garfio, Acechalunas awake, raiders in their ground), B armed, click | Pointer mode takes the click first (`island._on_button`): the click goes to the bite instead of the hello | Do not bite; say it is angry |
| 6 | Hostile, by Tab or the ring | Tab: nothing, or it sings to someone else. Ring: nothing | Say it is angry |
| 7 | Singer (Rondo, Zanco, Espinodo) by the ring | The mode changes, its bar is empty, nothing is ordered | Start as B does |
| 8 | Singer, Tab, farther than 22 m | Nothing (`candidate` returns -1) | Walk up and sing |
| 9 | Singer in a group | C engages the **nearest** singer, not the one clicked (`stage_song.c`) | Sing to the chosen one |
| 10 | Singer that does not come to your ring | The song screen stays open, idle, for ever | Walk closer; then say it does not want to sing |
| 11 | Singer that just walked off or was scared (20 s) | The song screen opens and nothing happens | "It is upset, wait a little" |
| 12 | Already a friend | Singer: the song screen opens and nothing happens, you are stuck until Tab | "Already your friend", and what U does |
| 13 | Sibling | The 1-4 skills run on somebody who is already family | "Already family", and what U does |
| 14 | Herd leader, no call yet | Raw English "Blocked: busy (cooldown)"; the pursuit runs, which scatters the herd | Walk up slowly; say what the herd wants now |
| 15 | Herd member that is not the leader | Skills run but can never bond (`check_bond`) | Starts, and says to go to the leader |
| 16 | Raiders when calm | Skills run (C allows it) | Unchanged. Owner question |
| 17 | You are in a fight | The choice is dropped, silent (-14) | "Finish the fight first" |
| 18 | You are down (between death and the new body) | Dropped, silent (-14) | "You are down" |
| 19 | You are in the air | "Blocked: busy (cooldown)" every tick | Wait for the landing, then go |
| 20 | You are out of breath (-19) | Only a petal shakes | Say so |
| 21 | Staggered by a rival (-18), heckled (cancel 2), it walked away (cancel 4), it died (cancel -2) | A flash or nothing | Say so |
| 22 | It refuses (-15) | Text only the first two times, then silent | Say so every time |
| 23 | Dead creature | The click becomes a walk, silent | "It is dead" |
| 24 | Asleep and hidden | Cannot be seen or picked; a locked one that falls asleep ends the pursuit, silent | "It is asleep" |
| 25 | Scenery that looks alive (sea bells, `radial_fauna.gd`) | The click becomes a walk, silent | "Too far out at sea to hear you" |
| 26 | Click on a map icon with B armed | The armed verb is ignored | Same as a click on the creature |
| 27 | Night | No rule of its own: the same cases | Same |
| 28 | Every move order | "Arrived" on each arrival; "Blocked: <code>" in raw English, written over the localised line | No "Arrived"; plain Spanish or English for each code |

States that do not exist in this build: swimming (water deeper than 0.7 m blocks the walk, so it is case 2), the player carrying an egg (the scout carries it),
dashing outside a fight (case 17). In the nest editor and the hatching scene the world is paused and the HUD hidden.

## Design

- `godot/game/stage/social_reach.gd`: the walk. APPROACH while it gains ground (old replays stay the same); when it stops gaining, GO by the planner; when there is no
  way, the nearest spot that has one, then the message. Front end only: `CporeWorld.command_input("go x z")` tests a route on a scratch copy of the world.
- `stage_ui.social_blocker(id)`: one function that says why a creature cannot be socialised with now, or "" when it can. Every input goes through it.
- `Strings`: `soc_*` (why not) and `err_*` (one per C reason), English and Spanish.
- One small C change (found by the test, case 9): "song on" may name its creature (`target` of NOTE -1). The core sang to the nearest singer and kept the last one within
  22 m even after the song was closed, so the chosen one could not be reached from the front end. `target` 0 is exactly the old behaviour, so old logs and goldens stay.
- No new event, no snapshot change, no new rule. A click on a hostile creature with B armed no longer bites; with no verb armed the click still attacks (A232).
- "Arrived" goes away: the move marker already grows and fades on arrival, and the line covered messages that matter.

Numbers (starting values, all checked by `social_any_test.gd`): see the constants in `social_reach.gd`.
