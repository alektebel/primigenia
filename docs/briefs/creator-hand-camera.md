# Creator package 2: the hand and the camera

Plan: `docs/plans/creator-smooth.md` (branch `plan/creator-ref`), package 2. Owner's answers: A260, A261 (`docs/DESIGN.md` on `claude/v0.1-restore`).
**Pillar 6, "Your body, your rules"** (`docs/VISION.md`). Advances owner tests ED-1 and ED-2. Base: `fix/creator-solid` f38cd2bc. Branch `ui/creator-hand-camera`.

**Files:** `godot/studio/ui/studio.gd`, `godot/studio/model.gd`, new `godot/studio/carry_part.gd`, tests `godot/game/tests/test_hand.gd` and `test_camera_keep.gd`, three sounds and the script that makes them.
Not ours: `creature.gd`, `creature_view_real.gd` (package 1), `stage_ui.gd`, `hatch_sequence.gd`, `editor_fade.gd` (package 3), `creator_solid_test.gd`, `editor_fuzz.gd` (bug hunt).

## Rows, one commit each, small ones first
| Row | What | Closed when |
|---|---|---|
| 3 | tabs open on click | a straight line from any tab to any tile of it at 600 px/s never changes tab |
| 12 | no red over the palette | no red before leaving the panel |
| 17 | no "+0" | none |
| 8 | a placed part stays where the hand took it | under 2 px of jump |
| 7 | snap to the body within 48 px, let go at 64 | placed from 40 px outside; no off/on in a pass along the back |
| 4 | the camera stays after an edit unless the body leaves the view | distance changes 0 % in 10 edits that stay in view |
| 5 | zoom to the pointer; double click on nothing reframes | the point under the pointer moves under 5 px a notch |
| 13 | palette open after a drop | 3 parts placed without reopening |
| 6 | the real part in the hand, with its shadow; the nearest flank brightens | visible 2 frames after the drag starts; no sentences |
| 14 | the visible vertebra answers the wheel | each visible vertebra changes itself, 3 views (A141.1 kept) |
| 10 | "Cosmético" gone; icon of the move beside the price | no part with a move in `CP_STAGE_PARTS` / `CP_STAGE_PART_MOVES` lacks one |
| 19 | the balance shows what will be left | on the frame of first contact |
| 15 | taking a part off: nothing left behind, a shiver | no ring on a missing part; 0.3 s |
| 16 | one thin arc | press area 24 px, touching the part's ring |
| A260 | weapons twice as big; unaffordable part shakes, price red, no sentence; three sounds; closing cancels silently; no instructions | see the result note |

## Numbers (all starting values; the test that checks each)
| Number | Value | Test |
|---|---|---|
| `CATEGORY_SIZE.weapons` | 2.0 (A260.10, amends A73.1) | `test_hand` spike_seen: the spike on the starter at least 70 px at the opening camera (53 before) |
| snap in / out | 48 / 64 px (plan row 7) | `test_hand` snap |
| palette closes after work on the body | 0.5 s (plan row 13) | `test_hand` palette |
| rail reach | 24 px (plan row 14, `pick_node`) | `test_hand` rail |
| arc press band | 24 px (plan row 16) | `test_hand` arc |
| shiver | 0.3 s (A260.17) | `test_hand` shiver |

## On-screen text
None added. Removed: every instruction in the creator (A256, A260.8).

## Not here
Limits for reshaping (another agent measures them); the body handles stay as they are.
