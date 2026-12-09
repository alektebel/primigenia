# Blob lab experiences: result (branch lab/blobs)

Run: `godot --path godot -- --blob-lab=x:duelist` (also x:brawler, x:hunter, x:pack_leader, x:jaws).
Keys: F6 duelist, F7 brawler, F8 hunter, F10 pack leader, F11 jaws (Shift+F: rules and numbers only), Shift+Tab next experience, Enter result card,
5 / 6 call friends, hold 1 to latch (jaws), X shakes a latched small foe, F5 saves the experience too.

Built: rules (telegraph, punish, sidestep, chain, run_up, stamina, flee, flank, call, latch), the rhythm foe brain, FightStats and the result card
(printed, shown with Enter, appended to user://blob_lab/fights.jsonl), marks carry experience and card, `blob_marks.py fights`, bots (mash, careful, idle).
Stubs: none by design; every number is a starting value. The bots are simple scripts, so a flag can mean a weak bot, not a bad preset.

Bot table (20 seeds; win %, median seconds), docs/evidence/lab/blobs/experiences/bot_table.txt:
- duelist: mash 0, careful 100, idle dies at 23 s. No flags.
- brawler: mash 50, careful 0, idle survives 116 s with 11 fights over 120 s. FLAGS: careful under 20, careful not better than mash, idle survives, fights over 120 s.
- hunter: mash 40, careful 60, idle survives 124 s, 15 fights over 120 s. FLAGS: idle survives, fights over 120 s.
- pack_leader: mash 35, careful 90, idle dies at 57 s, 2 fights over 120 s. FLAG: fights over 120 s.
- jaws: mash 5, careful 30, idle dies at 43 s. No flags.
Not fixed: brawler and hunter foes are skirmisher or coward types that keep range or flee, so an idle player is never pressured; the careful bot is weak
against two fast foes. I would change: brawler foes close in harder (foe_sprint_gap, hp), hunter foes return after fleeing, and the careful bot's brawler logic. I did not tune to hide these.

Tests: devtools 5269 checks, 0 failures (new file test_blob_lab_experiences.gd, 231 checks in the filtered run); make godot-test 4269 checks, 0 failures;
eval_gate --quick: GATE PASS, no RULER CHANGED.
Fixes found by the tests: latched biters are skipped in _collide; the view always adds one invisible triangle so a rule that draws nothing does not error.

Stills (1280x720, software GL) in docs/evidence/lab/blobs/experiences/: still_duelist (foe OPEN green ring after its miss, you dodge ACTIVE), still_brawler
(two foes winding up, yellow shapes, CHAIN counter in the panel), still_hunter (run-up x1.46 while sprinting, bar drained), still_pack_leader (green flank wedge,
ALL ON foe1 call), still_jaws (LATCHED, thrash 47 percent, orange ring), still_card (result card). The jaws still has a cluttered
"latched: let go of the b" label repeated under the kit slots (visible text overlap, not fixed).
