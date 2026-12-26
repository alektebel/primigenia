# Creator package 1: the part follows the hand

Branch `ui/creator-live-drag`, from f38cd2bc (`fix/creator-solid`). Plan: `docs/plans/creator-smooth.md` on `plan/creator-ref`, section 5, package 1 (rows 1 and 2). Decisions: A260, A261.

**Pillar 6, "Your body, your rules"** (`docs/VISION.md`): the hand feel of the editor is that pillar.

## What
While a part is dragged only the held pair moves; the whole creature is built once, on release. While a part is held nothing is drawn over it.

## Files
`godot/creature/creature.gd` (new functions only), `godot/studio/creature_view_real.gd`, new `godot/studio/tests/test_live_drag.gd`. No on-screen text is added.

## Numbers that prove it (plan, section 5; on the alpha's hatchling and Merodeador; spike, horn, plate; 20 steps)
| | Before (plan, section 2) | Target |
|---|---|---|
| one drag step, median | 88 / 105 ms | under 8 ms |
| worst | 163 ms | under 16 ms |
| first contact | 126 to 136 ms | under 33 ms |
| step against a full build in the same run | 1x | at least 8 times faster |
| body after release against a fresh build | - | the same places and mesh boxes |
| drawn over a held part | ball, two gold rings, green ring, yellow wash | nothing |

Welded mouths, legs and radial bodies change the skin: they keep the full build.
Tests: `test_live_drag.gd`; `test_weld`, `test_picking_order`, `test_interaction`, studio, nest-edit, eval-symmetry, eval-collide, the fuzz bot, goals, first-steps, first-quest e2e (4015 `013f320e700c9997`).
