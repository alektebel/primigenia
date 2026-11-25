# Brief: legs on slopes (playtest 7b0a41 "going uphill is weird look at its leg"; e165fe shoulders are out of scope)
Read .claude/skills/cpore-motion first, open the note's screenshot and reload its scenario (feedback/notes in /home/diego/Desarrollo/cpore, read only).
1. Reproduce on Starter B walking and running uphill, downhill and across 10/20/30/40 degrees on Star massif and the zoo ramps. Say what is wrong (which joint, degrees, cm). The dig work found
   legs folding over the back on ramps (godot/devtools/zoo/dig_probe.gd, test_dig_joints.gd): reuse that probe for walking and running.
2. Measure first, all bodies (starter, hero, hexapod, mite, 8 legs): worst depth of foot, knee, belly, tail, snout below visual_ground, joints over the spine, pole flips, hip pitch against slope, leg stretch. Max, not p95.
   Save as a table: it is also the first data for the owner's body/ground crossing question.
3. Fix the visual posture (body pitch to slope, hip heights, stride and reach per leg length). No C change, no speed change, flat-ground gait unchanged (loco scorecard: 0 regressed).
Files: godot/creature, actor_driver, zoo. Not dig_anim.gd, not C. Evidence: before/after sheets and side-by-side clip frames. Suites: actions, godot-test, play-test, devtools, loco score. Tests fail before.
