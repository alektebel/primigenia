# Creator package 2, the hand and the camera: result

Branch `ui/creator-hand-camera`, on `fix/creator-solid` (merged up to e6ab483e). Brief: `creator-hand-camera.md`. Pictures: `docs/evidence/godot/creator-hand/`; owner page `build/parts-review/creador-mano/index.html`.

**Verdict:** every row is done. The size of the weapons moves the first-quest golden (below): the integrator has to accept the new hash.

## Rows
| Row | State | Measured (`test_hand`, `test_camera_keep`: real pointer, real valley) |
|---|---|---|
| 3 tabs on click | done | from every tab straight to each of its tiles at 600 px/s: no tab changes |
| 12 no red in the panel | done | 12 places over the palette, red in 0 |
| 17 no "+0" | done | first spike says 8; moving it and a second one say nothing |
| 8 the part stays under the hand | done, one limit | 0.2 to 1.1 px of jump on 4 of 5 places; 5.1 px for a horn whose base is hidden behind the neck |
| 7 snap 48 / 64 px | done | placed from 40 px above and below; off the body in 0 of 41 steps along the back |
| 4 the camera stays | done | 0.00 % in 10 edits; backs off (1.97 to 2.88 m) when the body outgrows the picture |
| 5 zoom to the pointer | done | the point under the pointer moves 0.0 px in 8 notches in and 8 out; double click on nothing: whole body again |
| 13 the palette stays | done | 3 parts from one opening; closes 0.5 s after work on the body starts |
| 6 the real part in the hand | done | 5 kinds, shown at most 2 frames after the drag starts, with shadow; no sentence |
| 14 the vertebra you see | done | side 7 of 8 visible, above 7 of 8, behind 8 of 8: each changes itself. Eyes keep their reach |
| 10 "Cosmético" gone | done | 28 parts with a move, each with its glyph (test reads `stage_parts.c`) |
| 19 the balance runs down | done | 404 to 396 on the frame of first contact |
| 15 taking off | done | no handle left; shiver 0.28 s, 2.3 degrees; none with the Delete key |
| 16 one arc | done | 40 degrees of pointer turn the part 40.0; band 24 px; wheel inside it sizes the part. The tilt slider stays in the drawer |

## A260 extras
- **Weapons x2** (`CATEGORY_SIZE.weapons` 2.0, starting value, amends A73.1): the spike goes from 53 to 86 px at the opening camera, 1280x720. Not double: the fit to the body caps it. Test `spike_seen` asks for 70 px. The brief said 40, which the old size already passed.
- **Too dear:** the tile stays, shakes 3 degrees for 0.18 s, price red, no sentence.
- **Leaving without evolving** at the nest: silent by Esc, Cancel and the arrow; same body, same DNA. The world's tick and hash do not move while the creator is open.
- **No instructions:** all removed from the build panel, the overlay and the bottom line; the help button is hidden at the nest.
- **Sounds:** `creator-take`, `-place`, `-remove`, made by `tools/creator/make_sounds.py` from the reed timbre of `call_notes.gd` plus filtered noise. **Nobody has heard them.** They are on the owner page.

## Asked by package 1
Own commits: no handle over a held part (except the part the arc itself is turning, which `held_part()` also names); DNA card and prices once a frame; one change per pointer event.

## The golden
`first_quest_e2e` ends at the same tick 4015, with the same tasks at the same ticks, but hash `23e7fafb30158c3a` instead of `013f320e700c9997`. The reason is the weapons size: the body saved in the world carries it (the fire gland is a weapon), and the hash covers the body. The same tree with only that number set back to 1.0 gives `013f320e700c9997`. The core uses a part's size in play only for the grasper arm (`stage_genome.c`), so nothing plays differently. `Makefile` (`FIRST_QUEST_GOLDEN`) is not ours: not changed.

## Tests and rules our change makes wrong (not edited)
| Where | Why |
|---|---|
| `creator_solid_test` `delete_in_hand` | uses `_handles().tilt`; there is no tilt dot |
| `creator_solid_test` `on_off_on`, `focus_lost`, and the bot's `palette()` | open a tab by hovering. Working version: `palette()` and `tile()` in `test_hand.gd` |
| `editor_fuzz` "bead" step | its `tilt` half finds nothing to press |
| `editor_exit_test` section 2, `editor_exit_owner_test` section 1 | expect Cancel to ask (A260.7); they stop there |
| `tools/proof/editor_states.py` | 20 rows expect the cancel panel; the editor leaves |
| `test_budget`, 2 checks | the tooltip and the sentence with what is left |
| `test_picking_order`, 2 checks | it now runs at 13 m and 45 m for the first time: before, adding the eye pulled the camera back to 1.98 m. At 45 m the untouched code fails too (measured). At 13 m the vertebra wins over a leg root under the skin, which is row 14 |

With only those lines taken out (throwaway copies, deleted), the three `creator_solid_test` cases and the rest of both exit tests pass.

## Suites
- On the final code, all pass: `test_hand` 207 checks, `test_camera_keep` 47, `test_studio` 944, `test_interaction` 202, bot seed 1.
- After package 1's three requests, before the last merge of `fix/creator-solid` (a press rule and a leg-handle guard in `studio.gd`), all pass: `test_editor_pass` 299, `test_spine_v`, `editor_eye_test`, nest-edit 20, nest-family 36, `parts_nest_test`; first-quest e2e as above.
- Before package 1's requests, or while they went in, all pass: goals 12 runs, first steps 6 runs, review-feel, monkey 60,086 inputs with 0 failures (worst case 3 Esc presses).
- Fail only where the table above says: `test_picking_order` 2, `test_budget` 2, `creator_solid_test` 3 of 198, both exit tests, `editor_states_tie` 20 rows.
- Fuzz bot with this package's hand (`test_hand.gd -- fuzz`): seeds 1 to 5, 80 steps each, clean; the time limit stopped it before seeds 6 to 8. An earlier run found a vertebra drag left open when the left button is pressed twice and the second press lands on the open palette. The bug hunt fixed the same bug (`pressed_twice`); theirs is the one kept, and that seed passes with it.
- Creator score 62 of 63. The point lost is the body's height at the end (0.65 of the picture against 0.50): the camera no longer backs off after a drop. Its "ui" gate fails on "Befriend keeps the petals", and so does the base.

## Trial merge with package 1
`ui/creator-live-drag` b6234144 merged into this branch (before that last merge) in a throwaway worktree: **no conflicts**. Together: `test_live_drag` 2408 checks, `test_hand` 207 and `test_camera_keep` 47, all 0 failures; `creator_solid_test` the same 3 cases as without it. The merge is not on this branch.

## Not checked
- Nobody has tried it by hand or heard it; the pictures are software GL and the pointer is a test's.
- Taking off a part already placed: the DNA card changes when it is let go, not while it is in the air.

## Seen in passing
- **The blank "Fauces" tile** (for `fix/play-notes-1224`): very likely `thumb_baker.gd` line 110 calls `maker.make` with `maker.welded` still true. A mouth is then treated as skin of the head and comes out with no mesh; the same call gave 0 meshes in the hand until `carry_part.gd` set `welded = false` around it. Not tried in the baker.

## Left as it was, for the owner
- The creature turns by itself after 6 s without input.
- Words still in the creator: the reason in the ring of a limb, "Aún no tienes ninguna...", the DNA tooltip, and the first-steps strip (not our file).
