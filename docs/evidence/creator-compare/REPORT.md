# Creator vs the Spore creator demo (A157)

Date 2026-11-26. Demo: `~/Desarrollo/cpore-refs/spore-captures/creator-werewolf-demo.mp4` (phone recording, 576x1280, 107 s, video only, no audio track; game view is the band y 302..876). Ours: the real editor (`godot/studio/ui/studio.gd`) driven under software GL at 1280x720, 30 fps.

Side-by-sides contain Spore frames and live only in `~/Desarrollo/cpore-refs/spore-captures/compare-2026-11-26/` (`step_1..11_*.jpg`, `overview_*.jpg`, `demo_idle_strip.jpg`). This folder holds our captures only (`01_start.jpg` .. `14_test.jpg`, `replay.json`).

## How ours was captured
- `godot/studio/tests/creator_replay.gd` (the scorecard replay: start, spine hover, part picked, part dropped, spine drag, rotate gizmo): `01`-`03`, `07`-`09`. Its numbers are in `replay.json`.
- A throwaway script (not committed, `build_seq.gd`): the Merodeador spine with all parts removed, then pata x2, arm_grasper x2, pezuna, ojo, fauces, cuerno, placa dropped one by one with `drop_part_at_t`, then paint and test mode: `04`-`06`, `10`, `13`, `14`. The arm and foot angles are my guess, so the odd arm poses are not creator faults.
- Idle: 8 frames 0.8 s apart (`11`, `12`). Pixel diffs are useless here (grass, clouds and the idle turntable move), so the idle verdict below comes from the code constants plus eyeballing.
- Not measured: sound (the demo has none), real-device touch feel, frame time.
- Environment note: this worktree had no `godot/bin/*.so` and no `.godot` import cache. I copied the (git-ignored) debug extension from another worktree and ran `godot --headless --import`. Nothing tracked changed.

## Step by step: what the demo does that ours does not

| Demo step (t) | Demo | Ours | Gap |
|---|---|---|---|
| 1 empty pedestal + spine (0-4 s) | Small purple blob with a dashed spine line and a green end arrow, pedestal in the lower third, 13/255 counter | A big skinned, patterned body (the finished skin is on from frame 1), huge pedestal, left rail + top bar + "Hecho/Cancelar" visible | Our start already looks finished; there is no "clay" state, and UI covers more of the frame. |
| 2 shaping the spine (4-12 s) | Dragging a bulb pulls the whole body into a pose; legs and feet follow and the body ends up standing upright | Vertebra spheres appear on hover and drag (8 spheres at drag in replay, ok), spine chain is soft | Spheres match the reference, but nothing re-poses the limbs or stands the body up; posture stays a four-legged side view. |
| 3-4 legs and arms (6-30 s) | Limbs appear with joint spheres; the camera drops to the feet, then rises for the arms | Legs appear with a yellow ellipse + green ring + blue knee/foot dots | Handles exist. The camera never moves to the work. |
| 5 alive (20-30 s) | The body leans toward the held part, the head follows the cursor, hands reach, weight shifts between feet | Breath scale only: 0.9 % height, 0.4 % width, 3.4 s period; head turns 0.3 s after a part lands and holds 2.6 s | Ours is barely visible. No weight shift, no lean to the held part, no foot planting. |
| 6 part drag and snap (30-60 s) | A real 3D part model follows the cursor, a pale ring and a floor marker show the target, it snaps on contact | A flat thumbnail follows the cursor until it touches the body, then a ring on the body (`part_ring` true in `part_picked`) | The preview is 2D off the body; no floor marker, no magnetic snap. |
| 7 attach (56 s) | Large white puff with sparks, a "Sell For" tooltip, the counter ticks, then the creature reacts | Puff 0.35 s, "+N" popup after 0.3 s, counter pulse, head turn. In `part_dropped` (3 frames after the drop) no puff is visible in the JPG, only the ring | Effect exists in code but is small or already gone; check it at frame 1-2. |
| 8 rotate/scale (54-78 s) | One big translucent ring with arrows and a cube grip around the part | Thin yellow/green rings + bead + "Tamaño 1.34" label | Works, but small and pale next to the demo's gizmo. |
| 9 hands, feet, chest (44-72 s) | Many variants: hands, feet, muscle plates, snout, ears; each part is coloured on its own (orange vs purple) | 50 parts in 9 categories: 8 legs, 2 arms, 1 digging claw, 11 weapons, 10 mouths; one skin for the whole body | Few hand/foot/torso options; no per-part colour. |
| 10 paint/fur (80-95 s) | Swatch palette of materials (hair, scales, wood) painted straight onto the body, fur result | Side panel: 4 patterns (liso, rayas, manchas, veteado), 3 colours, 6 presets | No material/fur swatches, no brush on the body. |
| 11 in the world (96-102 s) | Cut to a dim arena, the finished creature walks and turns, camera orbits | "Hecho" leaves the editor; Test mode shows a stats/animation panel on the same pedestal | No payoff moment. |

## Ranked gaps (by effect on the feel)

1. **The creature does not react to what you hold or place.** Demo: whole-body lean, head tracking and hands reaching toward the dragged part, a flex after the drop. Ours: a head turn 0.3 s after landing. Fix: while `_new_drag` is active drive the neck/spine chain toward the cursor point and add a small shoulder/arm reach; on drop add a squash (scale 0.97 for 120 ms, ease-out). Size M. Home: `creature_view_real.gd::_tick_alive`, `look_at_part`.
2. **The idle is not alive.** Breath is 0.9 % height; no weight shift or foot planting. Fix: add a slow pelvis sway (lateral shift about 1.5 cm over 4-6 s) with counter-rotation of the shoulders, swap the planted foot on the extremes, and raise the breath to 1.5-2 % with a rib/shoulder lift. Measure it with the replay (`frame_ms` is the cost to watch). Size M.
3. **The camera does not follow the work.** Demo: closes in on the feet while adding feet, rises for the head, smooth ease. Ours: `frame_creature()` frames the whole body, and the creature sits small on a huge pedestal. Fix: on `part_placed` and on selection, tween `_target`/`_dist_goal` to the part's AABB (ease-out, 250 ms), return on deselect; shrink the pedestal. Size S-M (the `_target_goal`/`_dist_goal` easing already exists).
4. **Drag preview is a flat thumbnail.** Demo shows the real part in 3D with a floor marker and snap. Fix: instance the part mesh as the ghost while the pointer is off the body (the over-body path already uses the real orientation), add a ground ring under the target and a short magnetic pull in the last 40 px. Size M.
5. **Attach moment is weak.** Puff 0.35 s is gone before the 3-frame capture. Fix: make the puff 0.5 s with a larger sprite and a ring flash on frame 1, add a click/pop sound (we only have `click.ogg`), keep the existing counter pulse. Size S.
6. **Spine pulls do not re-pose the body.** Demo: posture follows the spine, legs stay planted. Fix: after a spine edit re-solve leg feet to the ground (IK already exists for knees/feet handles) and offer an "upright" posture preset for bipeds. Size M-L.
7. **Rotate/scale gizmo is small and pale.** Fix: enlarge the ring to the part radius x 1.4, thicker line, translucent fill, scale cube grip; keep the existing bead hit areas. Size S.
8. **Paint is a side panel, not painting.** Demo: material swatches and per-part colour, fur. Fix: add a per-part colour override (the `regions`/material data model exists), a swatch grid with 8-12 materials including fur/hair, click a part to colour it. Size L.
9. **Part variety is low where it shows most (hands, feet, torso plates, ears).** 2 arms, 8 legs, no hand/foot variants. Fix: art sprint, 4 hands, 4 feet, 3 chest plates, using `cpore-assets`; show the budget cost on each thumbnail. Size L (art).
10. **No payoff when you finish.** Demo cuts to the arena with the creature walking. Fix: after "Hecho" play a 4 s turn-and-walk of the new creature on the pedestal with a slow orbit before returning to the game (reuse Test mode's animation). Size M.

Also worth fixing cheaply (S): the start state. Show the bare spine with a dashed line for the first 2 s of a new creature, and hide the left rail until the first hover, to reduce UI cover on the first frame.

## What already matches
Spine spheres on hover (count 4 on hover, 8 on drag, reference 4 and 3), the green ring and handles on parts, the +N popup, the counter pulse, the 0.3 s head-turn delay (the reference value), a DNA bar (320 here against 255 in the demo), orbit and zoom.
