# ALPHA-3 part B: result and handoff


## Final results (2026-12-19)

### 1. "Edición rechazada (-24)" (notes 154540, 154616, 154703, 154715, 154752)
- Cause (VERIFIED in C): `cp_stage_edit` returns CP_STAGE_ERR_NO_DNA (-24) for the first growth of a family nest while lifetime DNA < 100 (GL-0 S2), and also when the cost exceeds the balance. The owner had 63.
- Fix: `godot/studio/ui/studio.gd` `_nest_growth_gap()` / `_nest_refusal_text(rc)`: the line says why in ES and EN ("llevas 63 de 100 ADN en total"); the raw code only goes to the console; Done offers no Evolve that cannot succeed. No gameplay number changed (100 DNA is the owner's call).
- Eyes (154703): cause INFERRED: `parts_db.defaults` gave every non-special part t=.62 (mid body). Eyes (ojo, tallo, eye_triad) now default to the head (t .9) and `add_part/place_part` snap an eye dropped at t>=.7 onto the head band (.86-.94). Not captured visually.

### 2. Can a new player finish "Grow with the spines"?
Numbers at the moment the bot stands at the nest and asks to grow (`first_loop_e2e`, six runs = seeds 1/7/42 x friend_first/nest_first; I added a print line to it):

| seed, order | lifetime DNA | tick |
|---|---|---|
| 1 friend_first | 139 | 5308 |
| 1 nest_first | 139 | 7420 |
| 7 friend_first | 157 | 6132 |
| 7 nest_first | 281 | 5612 |
| 42 friend_first | 150 | 5041 |
| 42 nest_first | **94** | 10169 |

- 5 of 6 scripted runs are above 100; seed 42 nest_first is at 94 and fails the test's own "A205 threshold" check. The first-quest e2e bot has 209 DNA when it edits (balance, 30 spent).
- The quest rewards before this step sum to 45 DNA (egg 10, friend 10, recruit 5, nest 20); everything else (to 100) must come from eating, befriending and fights. The owner's real play stood at 63 when they tried. The bots play optimally and fast, so a normal player will usually be BELOW 100 at that moment: INFERRED from one owner sample (63) plus one bot run at 94; I have no distribution of real players.
- Not changed: the 100. Change made: the task card now adds a line when the step needs lifetime DNA: "You need N more DNA: eat, befriend or win fights." / "Te faltan N ADN: come, haz amigos o gana peleas." (`first_quest.gd` `dna_gap`, string `quest_dna_missing`). The journal's Tareas page keeps the static hint (no state there).
- Test for "one legal edit from the saved state and back to the nest": `nest_edit_test.gd` (20 checks, 0 failures): at 63 DNA a free paint edit applies, a growth is refused in words; after reaching 103 lifetime DNA one legal evolve is accepted and hands back to the nest.

### 3. Spine drawn as balls joined by lines (154616) - report only
It is the editor's spine overlay in `godot/studio/creature_view_real.gd` (around lines 320-372): one vertebra mesh per spine node (a disc with spines, shrunk by `_joint_size`) and one straight 8-sided cylinder of radius .028 between consecutive nodes (`_cord_mat`, fades with `_spine_alpha`). It is a handle overlay by design, not the body. To make it read as one continuous spine: sample a Catmull-Rom curve through the nodes and draw one tapered tube (ArrayMesh, radius from the local spine radius) in place of the cylinders, keep the vertebra pickers for dragging. About half a day of work, mostly the picking/hover code that assumes per-node meshes. I did not read the owner's note text, so what exactly they want (smoother line, or no balls at all) is not confirmed.

### Suites (after merging claude/v0.1-restore)
- `nest_family_test`: 36 checks, 6 failures on this branch AND the same 6 on the base files (model.gd, parts_db.gd, studio.gd restored from the base commit for the run): not mine. (Five say the family has 0 siblings; the sixth, "Evolve is enabled only when the DNA balance covers the cost", fails identically on base.)
- `make godot-test` exit 0; `godot-first-quest-e2e` exit 0 (replay same hash); `godot-play-test` 251 checks 0 failures; `godot-alpha-release-test` 30/0; `godot-nest-edit-test` 20/0; `godot-studio-test` 909/0; `godot-editor-exit-test` 37/0.
- `first_loop_e2e` (not asked, run for the DNA numbers): all six runs exit 1 on pacing checks (FL5 recruit/evolution pacing) and others; I did not compare against base, so I do not know they are pre-existing.
- Changed existing assertion: `parts_nest_test.gd` line 38 (`contains("rechazada")` became "text is not empty and has no raw code").
- `test_stats_tile`: 3 failures also on untouched code.
