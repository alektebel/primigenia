# Brief: hatching, round 2: polish the peck version (C)
Review of d01b3a67: peck is the most believable; keep wriggle and burst selectable but untouched. Today the body is one rigid block.
1. Real limb motion through the rig: neck and head do the pecking inside (egg nudges), the head pushes the cap, forelegs hook the rim, body hauls out, legs unfold one by one, shaky stand, shake dry, first step; blends into the normal standing pose.
   Uses the pose the controller already writes (like actions/dig_anim.gd does); if actor_driver must change, at most 5 lines (anim/slope-leg also works there).
2. Scale: egg fits the folded body; no pop, no scale jump; hatchling size constant after the cap lifts.
3. Camera: face visible from the side; does not jump (island sheet: the last peck frame cut to a close-up of shell). Nest family creatures must not stand in front.
4. Shell: pieces rest on the nest straw, not through it; cracks with thickness; lit properly (egg reads flat grey on the island).
5. The evidence: the "starter" sheet used the red zoo body: use Starter B; a real 2-leg body; legless. Fix the island script's frame gate properly (more frames, not a looser check) and rerun it.
Tests: no joint outside the shell before the cap lifts, none through it after; ends at the exact rest pose. Same suites as round 1.
