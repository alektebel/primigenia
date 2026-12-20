# ED-2 result: nest editor second pass

Branch `fix/editor-pass-2`. Brief: `editor-pass-2.md`. Tracker test: ED-2. IN PROGRESS.

## Handoff (kept current)
- State: item 2 (spine chain) done and tested (`godot/studio/tests/test_spine_chain.gd`, 600 sequences). Items 1, 3, 4, 5, skip audit (brief item 8, owner correction: "saltar" = skip), proof, tests: not yet.
- Files touched for the spine: `godot/studio/model.gd` (`_close_chain`, `chain_spacing`, `chain_violations`, `_move_node`, `_drag_interior`, `bend_end`, `natural_spacing`, `add_vertebra`, `remove_vertebra`, `begin`), `godot/studio/creature_view_real.gd` (`_build_handles` only: disc length; constant `DISC_FILL`). `godot/creature/creature.gd` is NOT touched.
- Worktree needs `godot/bin/*.so` and `godot/.godot` copied from another worktree (`../eval-notes/godot/...`); both are untracked/ignored.

## Item 2: spine contiguity
Before (evidence `docs/evidence/editor-pass-2/spine-*-before.jpg`): the model clamped segments to absolute .3 .. 1.95 and `natural_spacing` to .4 .. 1.2, but the starter's segments are .17 .. .22: extending an end produced .4 segments next to .2 ones (a gap twice the body's own), a vertebra drag inside the starter was refused silently (`d < .3`), removing vertebrae left a 2.32 segment on the Merodeador, and the drawn discs had a fixed .13 length unrelated to the segment.
Invariant (`Model.chain_violations`, enforced by `_close_chain` at the end of every spine edit): with s = median segment length, every segment is .5 s .. 1.5 s (so no gap wider than 1.5 s, no doubled vertebra closer than .5 s, never below .06 absolute), and neighbouring segments turn less than about 110 degrees (no fold-back). Drawn discs are 90 % of the shorter neighbouring segment, so neighbours touch within 10 %.
