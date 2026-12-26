# Result: creator package 3, in, out and the reward

**Verdict: both acceptance numbers are met headless and under software GL. Not checked on the owner's GPU, and the owner has not seen it.**
Branch `ui/creator-fade-reward`, from f38cd2bc. Brief: `creator-fade-reward.md`. Stills: `docs/evidence/creator-fade-reward/{enter,leave,reward}.jpg` (before above, after below).

## Fade
| | before | after |
|---|---|---|
| enter, leave | hard cut | 12 frames at 60 fps (200 ms), the last picture easing out |

A click or key on frame 3 acts. 50 fast openings and closings leave no veil, no pause and no dead input. A frame longer than 1/30 s counts as 1/30, so under 30 fps the fade lasts longer in wall time (it takes no input).

## The new part after Evolve
Width of one instance's projected mesh, in screen pixels, while the body hides less than 70 % of it. "Twice as big" stands in for package 2: the part's `size` x2.

| part (t, ang) | screen | before | before, x2 | after | after, x2 | >= 40 px for |
|---|---|---|---|---|---|---|
| spike (.5, 0) | 1280 | 7 | 10 | 62 | 63 | 1.22 s |
| spike (.5, 1.6) | 1280 | 12 | 14 | 57 | 68 | 1.22 s |
| spike (.2, 0) | 1280 | 1 | 1 | 85 | 69 | 1.18 s |
| horn (.9, .5) | 1280 | 9 | 10 | 60 | 59 | 1.22 s |
| spike (.5, 0) | 1920 | 11 | 15 | 92 | 95 | 1.27 s |
| spike (.5, 1.6) | 1920 | 18 | 20 | 86 | 102 | 1.25 s |
| spike (.2, 0) | 1920 | 1 | 2 | 128 | 103 | 1.22 s |
| horn (.9, .5) | 1920 | 13 | 15 | 89 | 88 | 1.27 s |

How: the hatch stays 3.6 s. From 2.25 s the camera pushes in (0.25 s) on the part, from the side that shows it widest, holds 1.1 s, then the play camera fades back. Flying shell near that lens is hidden. A change with no added part (level, paint) hatches as before. Any key still skips.

## Suites (all 0 failures)
test_editor_fade 112 (and 57 for reward with x2), nest_edit 20, editor_exit 37, editor_exit_owner 10, skip 62, creator_solid 179, goals, first steps, first-quest e2e (4015 `013f320e700c9997`).
One later change to the hatch (the lens-gap check samples fewer points) went in while creator_solid was running. test_editor_fade (both runs), skip and editor_exit were run again on the committed code; the others play the hatch headless, where it ends at once.

## Merging `ui/cinematics`
- `stage_ui.gd` conflicts in `reload`. Keep `hand_over_new_body(old, evolved_now)` and put the cinematic first inside it:
  `if evolved_now and island.cine != null and island.cine.evolve(old): return`
- The editor fade is a child of the island with `PROCESS_MODE_ALWAYS`, so the cinematic disabling `stage_ui` does not stop it.
- **The cinematic would lose the reward as it is** (estimated from its shot table and the part sizes here, not run): the backlit shot on `new_part` lasts 0.8 s at 1.5 m, fov 33 (a back spike about 52 px at 720, a tail spike about 15), and the last shot at about 3 m gives about 24 px. Its last view of the body, or the backlit shot, must show the new part at least 40 px wide for at least 1 s: make `backlit` 1.1 s or more, take its distance from the part's width (at most width x 1215 / 56 m), and view from a side where the body does not hide it.

## Not checked, and limits
- The owner's GPU: the cost of copying the last picture at each open and leave.
- Choosing the view takes 12 to 36 ms once, on this shared machine: up to two dropped frames at 2.25 s of the hatch.
- Only the body counts as hiding the part; nest sticks or plants could cover it. In the stills they do not.
- On the hatchling the view is close: head and tail leave the frame.
- The widths use spikes and a horn. Mouths, eyes, legs and wings were not measured.
- The owner's saved game at "Crece con las púas" was not used; the start is the test valley's starter body.
- The dev hatch versions (F10) get the same push-in; not measured with a new part.

## Changes asked of other files
None.
