# Brief: hatching animation (playtest 434d22 "animation of going out of the eggs is not really good"; DESIGN A73 hatching part)
Read .claude/skills/cpore-motion, A73, open the note's screenshot (feedback/notes in /home/diego/Desarrollo/cpore, read only). First describe the current hatch frame by frame and say what is wrong.
Build 3 clearly different versions behind a dev option (F10, option "hatch"), current one kept as default until the owner picks:
 A wriggle: cracks spread, the snout pushes through, the body squeezes out, wet, shakes itself. B burst: the egg rocks, bulges, splits in two, the hatchling tumbles out and finds its legs.
 C slow peck: real pipping (an egg-tooth ring of holes, rest, cap lifted off), then a wobbling first step. Real basis for each in a comment.
All work for the starter, a 4-leg hero, a 6-leg body, a 2-leg body and a legless body at hatchling size; the egg fits the body; the shell stays as pieces; ends exactly in the first walking pose and
the same duration budget as today (do not delay control; a key skips it). Visual only: no C change, no gameplay change. Shell pieces sit on the ground. No joint through the shell or the nest.
Files: hatch/egg/nest visuals and a new anim file. NOT godot/creature posture files or actor_driver (branch anim/slope-leg), not dig_anim, not stage_ui. If actor_driver is unavoidable, at most 5 lines, listed.
Evidence: frame sheets per version and body (JPG) with the current one on top, real-island captures of the starter. Suites: actions, godot-test, play-test, test_entry_loading.
