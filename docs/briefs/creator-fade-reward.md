# Creator package 3: in, out and the reward

Pillar: the creature is yours (docs/VISION.md): what the player just earned must be seen on their own body.
Plan: `docs/plans/creator-smooth.md` (branch `plan/creator-ref`), rows 9 and 18, section 5 "Package 3". Decisions: A260 (fade of at most 0.2 s; reward clearly visible).
Tracker test advanced: the alpha's creator moment (no row read: the agent did not open the tracker). Branch `ui/creator-fade-reward`, base f38cd2bc.

## Numbers that prove it
- Enter and leave: a fade of at most 0.2 s (12 frames at 60); a click or key on frame 3 acts.
- 50 fast open/close: never left dimmed, paused or deaf.
- After Evolve the newly earned part is at least 40 px wide on screen for at least 1 s at 1280x720 and 1920x1080, measured from its projected mesh.
- Hatch still 3.6 s, still skippable at any moment. First-quest golden unchanged (4015 `013f320e700c9997`).

## Build
- New `godot/game/stage/editor_fade.gd`: the last picture eases out over the new screen; takes no input. Without a picture (headless) a dark veil.
- `stage_ui.gd`: fade on open and on leave; one named hand-over `hand_over_new_body(old, evolved_now)` (the place `ui/cinematics` plugs into).
- `hatch_sequence.gd`: when the new body has a part the old one had not, the camera closes in on it from the side that shows it best and holds; then fades back.
- No on-screen text. Visual only: no C, no sim.
- Files of other packages are not edited.
