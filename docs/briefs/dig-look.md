# Brief: digging look (playtest P4: b32dc3, af08ef)
Owner: "the dig place looks weird" (the dig mark is a flat plank/disc floating on the slope; see also the screenshot of e1a940), "animation for digging as well".
Read .claude/skills/cpore-motion first. Open the notes' screenshots. Visual only: no C change, the dig event and its ~2 s stay as they are.
Files: the dig mark / site nodes and godot/creature, godot/actions animation. Not godot/ui, stage_ui.gd, part_nodes.gd, shard_nodes.gd (branch ui/tags-stamina), no C (climate/m3-sim).
1. Dig mark conforms to the visual ground (Game.visual_ground) on any slope up to the 51.6 degree rest ceiling; no edge floats more than 3 cm. Find what the plank is first.
2. Dig animation while the dig runs: body lowers, forelegs (or the mouth on bodies without forelegs) rake alternately, dirt kicks back. Works on 2, 4, 6+ legs, starts
   and stops cleanly, stops if the dig is cancelled. The owner picks between versions: build 3 clearly different ones behind a dev option, none silently final.
Evidence: side-view sheets (JPG) of each version on three bodies, the mark on 0/25/45 degree slopes; loco scorecard foot_slip/penetration before/after.
Suites: actions, godot-test, play-test, test_loco_score. Tests that fail before for item 1. D-06 (dig stays cosmetic) is open with the owner: do not decide it.
