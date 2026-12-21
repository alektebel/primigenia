# ED-2 item 8b: "Es lioso a dónde hay que ir" (where to go in the first tasks)

What already points at a place: the minimap (top right, faint at rest) always draws the home nest and the two mounds (grazers, raiders) as glyphs, and pings
(copper dot, ring) the place of the *first* open task (`quest.marker`, `minimap._ping`); the egg task also has "!" marks on the scout and the egg
(`egg_task.gd`, `interact_mark.gd`) and a raid ping; mounds carry a name label in the world (`nest_markers.gd`). Screenshot of task 1 as played:
`docs/evidence/editor-pass-2/where-to-go/task0.jpg` (card, minimap, nest, siblings; the map is a small faint circle, nothing in the world points beyond the egg marks).
Only task 1 was captured: the software-GL run of the other tasks did not finish in time on the loaded machine (see "not verified").

| task | what the player sees | pointer to the goal? | gap | smallest sign | done |
|---|---|---|---|---|---|
| Recupera tu huevo | card line (phase text: wait / chase / pick up), "!" on scout and egg, raid ping | yes | none beyond the map being small and faint | none | no |
| Haz un amigo (open together with the mound task) | card lists both open tasks; map pings only the FIRST open task (the grazers) | grazers yes; mound task no ping | the card names two tasks, the map answers one | ping every open task | **yes** |
| Destruye el nido saqueador | same card; the mound has a static glyph and a world label, no ping while "friend" is first | partial | as above | ping every open task | **yes** |
| Un segundo herbívoro | ping on the grazer mound | yes | none | none | no |
| Crece con las púas (evolve, at the nest) | text says "at your nest"; `marker` was `""`: no ping | static home glyph only | the last task has no ping | ping the home nest (`marker: "home"`) | **yes** |
| The second chain (hunt / friend / dig / wings / fire) | hunt, friend, wings ping; `dig` and `fire` have `marker ""` | dig: it is "anywhere" by design; fire: opens the editor, no place | none needed | none | no |

Not changed, proposals (each is a sign per the quiet-signs decisions, no new system): (1) when a task is added to the card, brighten the minimap once (it already
brightens on `poke()`), so the player looks at it; (2) a one-line "Mapa arriba a la derecha" hint is NOT proposed (A-decisions: no persistent instructions);
(3) the grazer and raider mounds in the world could show the same copper ring as the ping when their task is open (world-space version of the same sign).

## Implemented (UI only, no sim change)
- `godot/game/stage/quest.gd`: `markers(state)` (every open task's place), `marker_of(step, state)`; `marker()` unchanged for the first task; new marker kind `home`.
- `godot/game/data/quests/first.json`: evolve step `marker: "home"`.
- `godot/ui/minimap.gd`: `quest_pings` drawn beside `quest_ping`; `godot/game/stage/first_quest.gd` feeds it.
- Test `godot/game/tests/where_to_go_test.gd` (4 checks, 0 failures); `run_m0_tests only=test_first_quest` 80 checks, 0 failures.
- Evidence script `godot/game/tests/where_to_go_evidence.gd`.

## Not verified
- The first-quest e2e hash was not re-run by this change (nothing it touches feeds the sim: `marker` is read only by the minimap); the parent should run it with the suites.
- No screenshot of the new double ping; only task 1 was captured (the other tasks' states were derived from the quest data and `quest.gd`).
