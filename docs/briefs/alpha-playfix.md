# ALPHA-3: fixes from the owner's first play of the package (2026-12-19)

Pillar: core loop playable. Decision A240 (fixes from the owner's play only). Tracker test: AL-6 (the prologue can be finished by a new player). The owner played the Linux package for about 20 minutes and left 25 notes in `~/.local/share/primigenia/feedback/notes/20261219-*` (each has `note.json`, `screenshot.jpg`, and `scenario.cpstate` + `scenario.json`: the exact game state, loadable). Read the notes named in your part; never commit them.

**The headline: after about 8000 ticks the owner was still on the first task, "Get your egg back". The prologue was not finished.** Three things stopped progress; they are parts A and B. Part C is what made it look bad.

Rules for all parts: `AGENTS.md`. Software GL or headless only, Dummy audio, `timeout`, `nice -n 10`, kill only your own recorded pids. Reproduce first (load the note's scenario or build the smallest test), then fix, then add a check that fails before and passes after. Run the suites you touch (`make godot-test`, `make godot-first-quest-e2e`, `make godot-play-test`, `make godot-alpha-release-test`; part B also the studio/editor tests). Do not change gameplay numbers. Say in the report what you did not verify. Commit to your branch; do not merge.

## Part A (`game/alpha-fix-quest`): the first task and the friend
1. **The egg task is not readable** (notes 154137, 154955; screenshot 154955 shows the owner at the raider mound at low health, task still "Get your egg back"). Find out from the scenario what the game wanted at that moment (where the scout and the egg were) and why a player could not tell. Then: a clear "!" mark (the existing `godot/ui/interact_mark.gd` style, A238) over the scout that carries the egg and over the dropped egg, visible at distance and at the screen edge when off screen; the task text says what to do next in plain words. If the scout has already reached the mound, the task must still be finishable and say how. No new cutscene.
2. **Recruit is stuck** (note 155726, screenshot: "Zanco is your friend", prompt "U: ask it to join you", the U button lit, song lane still open, nothing happens). Reproduce from the scenario. U must recruit a bonded creature from inside the song screen, or the song screen must close itself on the bond and leave U working. Also note 154234: the befriend screen "doesn't stop well".
3. **Attacking a friend by mistake** (note 154854): in the pointer fight a left click on a pack member or bonded creature must not lock or attack it (it moves there instead).
4. **Death is not clear** (note 154825): when a creature dies it must read as dead at once (the body stops, no fresh "sign of life" mark is spawned on it). Find what the note saw and fix the smallest thing.
5. Report only, no change: what "Espinodo dominated" (note 154929) means in the code and where the text comes from; what the owner could not inspect in note 153713.

## Part B (`game/alpha-fix-editor`): the nest editor refuses the edit
Notes 154540, 154616, 154703, 154715, 154752; screenshot 154752 shows "Edición rechazada (-24)." in the nest editor with ADN 63.
1. Find what error -24 is and which edit caused it (the scenario is saved at the nest). The player must never see a raw code: either the edit is allowed, or the line says why in plain words, ES and EN (not enough DNA, part does not fit there, and so on).
2. "Why is it including eyes?" / "eyes go on the body, I want them on the head": find why eyes are added or placed on the body and make the eye part attach to the head when dropped on or near it.
3. The prologue's "change your body" task must be finishable by a new player with the DNA they have at that point: prove it with a test that makes one legal edit from the saved state and returns to the nest.
4. Report only: the note about the spine drawn as balls joined by lines (154616), with what it would take.

## Part C (`look/alpha-fix-night`): night and floating bushes
1. **Night is too dark** (note 155613; screenshot: the ground is pure black, only tree crowns show). Software GL cannot judge colour, so work from numbers: sample the ground albedo times light at midnight in the valley and raise the night ambient / moonlight so the ground's displayed luminance is clearly above black (propose and state the value; mark it as a starting value for the owner to judge on the RTX). Night must stay night: darker and bluer than day.
2. **Bushes float** (note 155114, screenshot). Find why, fix the placement, and add a check to the test suite that fails when any bush or tree base on the valley is more than a small tolerance above the terrain under it (the owner asked for a validation "so that this can't happen without us knowing"). `look/fix-1128` has an older fix for trees by the water; read it, reuse what applies.
3. Report only: note 155023 (denser grass), with the cost in frame time if known.

## Not in this task (recorded for after the alpha)
A reveal shot when leaving the start zone (153910); wall-like mountains (153932); the small creature's movement (153959); something to do after the prologue (154020); a raid intro where the scout is seen taking the egg (154137, second half); only three verbs F / B / O (154257); hover on the food and stamina bars (154338); default mouth and legs, better part art (154540, 154752); a progress timeline (154942); cold at night (155632).
