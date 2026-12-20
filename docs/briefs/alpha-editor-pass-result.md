# ALPHA-4 editor pass: result

## Handoff (kept current)
- Order: 1, 3, 2, 5, 4. Worktree `/home/diego/Desarrollo/cpore-wt/alpha-editor-pass`, branch `game/alpha-editor-pass`.
- Build: `make godot` already run in this worktree (godot/bin, godot/.godot exist, untracked).
- Evidence script: `godot/studio/tests/editor_pass_evidence.gd -- <out> <tag>` (see header for the xvfb command). Checks: `godot/studio/tests/test_editor_pass.gd` (wired into `make godot-studio-test`).
- Items 1, 3, 2, 5, 4 DONE and committed. Item 6 (A244 starter) and the merge + suites remain.

## 1. Spine as one body line
- `creature_view_real.gd`: `spine_curve()` (Catmull-Rom through every node, node k is sample k*TUBE_STEPS exactly), `spine_tube_mesh()` (one 10-sided tapered tube), cylinders removed; node pips 11 px -> 6 px radius (picking unchanged, it does not use SPHERE_PX).
- Stills (same camera, seed Merodeador): `docs/evidence/alpha/editor/spine-hover-{before,after}.jpg`, `spine-node-hot-{before,after}.jpg`. After is clearly better: one smooth yellow line with small pips instead of big balls joined by straight sticks. The seed's spine is only gently curved, so the curve is subtle on it.
- Checks: 38 in `test_editor_pass.gd` (curve through all nodes, rings centred on nodes, still true after moving a node and rebuilding, pips small).

## 3. Category bar that can be read
- `studio.gd`: each tab is now glyph (22 px) + name (14 px, ES/EN) in a 124 px bar, selected tab amber-bordered; was 38 px circles with a tiny part thumbnail. Glyphs from `godot/ui/glyphs`: existing `bite`, `observe`, `dig`, plus six new ones drawn here in the same stroke language (`cat_legs`, `cat_arms`, `cat_weapons`, `cat_wings`, `cat_fins`, `cat_details`, with `.import` files). They are NOT in `Glyphs.NAMES` (the UI test pins that at 35) and NOT yet in `docs/godot/ui-mockups/kit.js`; add them there if the glyph sheet should stay the source.
- A line under the category title says "N piezas / parts" and, when parts are not yet owned, "Quedan N por descubrir: gánalas en peleas, hazte amigo de criaturas o busca huesos y fósiles" (the sources in DESIGN G37/A25). Empty categories say so and their tab dims. In the nest, locked parts are hidden, so the count follows what the nest has discovered.
- Collapsed card is only as tall as the list (to keep the closed HUD under 15 percent at 1024x600).
- Stills: `category-bar-closed-{before,after}.jpg`, `category-bar-open-{before,after}.jpg`, `category-wings-{before,after}.jpg`. After is clearly more readable. The weapons and wings glyphs are both leaf-like at 22 px; names disambiguate them.
- Existing assertion changed: `test_interaction.gd` "parts collapse back to an icon strip (<= 64 px)" is now "category bar (<= 150 px)".
- Checks: `test_editor_pass.gd` (every category has a name, glyph, >= 14 px text in ES and EN; the count line for empty, one-part and partial categories).

## 2. Eyes go where the player puts them (head top included)
- Cause: `parts_db.eye_snap_t` moved any eye dropped at t >= .7 onto a head band (t .86..94) so a top-of-head drop came out on the neck/body line. Now it returns t unchanged: the part keeps the `(t, ang)` that the pick gave. The genome already expresses this (every part is `t` along the spine + `ang` around it, the core anchors it on the skin facing outward, mirrored across the middle plane); no format or core change, determinism untouched. `ang` near the midline (|sin| < MID_MIN_SIN) is still pulled onto the midline, as for every other non-lateral part, so a head-top eye is a single midline eye or a mirrored pair depending on the point.
- Stills: `head-eyes-{before,after}.jpg` (Merodeador; four eyes dropped by the real pick at four head points). After: eyes sit on top and sides of the head where they were dropped; before: all four slid to the same neck band.
- Checks (`test_editor_pass.gd`, 298 total): 50 probe points on two bodies, each picked through `hit_body`, the added eye keeps its point within 5 cm (worst 2.4 cm), a drag away and back lands on the same point, save and reload keeps every part's `t` and `ang`. Existing assertion changed: `nest_edit_test.gd` "an eye dropped near the head snaps onto it" is now "stays where it was put".
- `test_editor_pass.gd` is now run by `make godot-studio-test`.

## 5. Two texts
- `strings.gd` `dominated`: "You beat every {0}: +20 DNA" / "Has vencido a la especie {0}: +20 ADN" (the core awards 20 DNA on a domination, `stage_social.c:296`). The alliance line is unchanged (its DNA is 12 x tier and can be 0 in a family run).
- `interact_mark.gd`: a mark out of reach is now a broken ring (was the same solid ring, dimmer) and hovering it says "Come closer" / "Acércate" (new `come_closer` string); clicks still only act in reach, no text without hover (A238). New `hover_key`.
- Checks in `pointer_fight_test.gd` (runs in the play test): dim mark hoverable, both strings exist in EN and ES, the dominated text. No still for this item (not rendered).

## 4. Placeholder part art (listed, not redone)
- Contact sheet: `docs/evidence/alpha/editor/part-sheet.jpg` (every part in `parts.json`, 50, each alone on the Hatchling, same light and yaw/pitch, distance fitted to the part). Data: `part_sheet.tsv`. Script: `godot/studio/tests/part_sheet.gd` (command in its header). Triangle count = triangles of the part's meshes as the editor draws them (a mirrored pair counts both sides; legs count three segments). The brief's "alpha player can place" is read as every part in the table; the nest hides locked ones.
- Verdicts are from this one sheet at default placement and size, not from the part in play.
- Headlines: 8 parts are fine, 22 rough, 20 placeholder. Of the placeholders, 13 are not visible at all at default placement on the hatchling (arm_grasper, arm_smasher, tail_*, sac_spitter, fire_gland, wings x4, frill_fan, eye_triad): they need either a larger default size or a placement fix before an owner can see what they bought. The four leg GLBs weigh 10 to 35k triangles for a thin stilt, the heaviest in the set (foot_gecko 34.6k).

| part | category | file | triangles | verdict | why |
|---|---|---|---|---|---|
| fauces | mouths | procedural | 3216 | rough | smooth jaw with small teeth, reads as a mouth; flat colour |
| romo | mouths | procedural | 2640 | rough | blunt jaw, no lips or detail |
| pico | mouths | procedural | 524 | fine | clean cone beak |
| ojo | senses | procedural | 5304 | placeholder | a glossy black blob with a ring; no iris or highlight (note 154752) |
| tallo | senses | procedural | 5664 | rough | stalk ending in a ball the colour of the skin; the eye itself is lost |
| antena | senses | procedural | 836 | rough | thin curve with a glowing bulb; fine as a lure, odd as an antenna |
| trompa | mouths | procedural | 1080 | placeholder | thin tube, hardly visible |
| pinzas | mouths | procedural | 1180 | placeholder | one dark curved blade, not a pair of pincers |
| oreja | senses | procedural | 1320 | placeholder | a tall skin-coloured ellipsoid, reads as a growth not an ear |
| pata | legs | procedural | 5568 | rough | tube legs with a flat paw and claws; works |
| zanca | legs | procedural | 4296 | rough | long thin stilt with fan toes |
| pezuna | legs | procedural | 4216 | rough | dark cylinder hoof, flat |
| asta | weapons | procedural | 484 | rough | forked horn, single colour |
| aguijon | weapons | procedural | 2010 | rough | segmented stinger, readable |
| cuerno | weapons | procedural | 312 | fine | smooth curved horn |
| pua | weapons | procedural | 30 | fine | small cone spike |
| maza | weapons | procedural | 804 | placeholder | cream blob with two nubs; reads as a mace head only by name |
| placa | details | procedural | 8 | placeholder | 8 triangles: a flat grey diamond (note 154752) |
| cresta | details | procedural | 90 | rough | spiky tuft, readable, flat shading |
| bulbo | details | procedural | 700 | placeholder | pale glass sphere standing on the back, no relation to the skin |
| aleta | fins | procedural | 26 | rough | 26 triangles: a flat skin-textured sail; fine as a dorsal fin |
| excavadora | digging_claws | procedural | 750 | rough | three spikes, no digging shape |
| eye_stalk | senses | eye_stalk.glb | 2100 | rough | stalk and ball, the eye is not visible |
| eye_triad | senses | eye_triad.glb | 8616 | placeholder | 8.6k triangles and nothing readable at default size on the hatchling |
| jaw_nipper | mouths | jaw_nipper.glb | 3952 | fine | open jaw with teeth, reads clearly |
| horn_crown | weapons | horn_crown.glb | 1656 | fine | five horns in a crown |
| shell_plate | details | shell_plate.glb | 2004 | fine | spiked shell, reads well |
| leg_sprinter | legs | leg_sprinter.glb | 11248 | rough | 11k triangles; thin stilt leg, the geometry is far above what shows |
| leg_sucker | legs | leg_sucker.glb | 28528 | rough | 28k triangles; looks like leg_sprinter at game size |
| arm_grasper | arms | arm_grasper.glb | 9960 | placeholder | not visible at default placement on the hatchling |
| tail_paddle | fins | tail_paddle.glb | 1848 | placeholder | not visible at default placement |
| tail_spike | weapons | tail_spike.glb | 3060 | placeholder | not visible at default placement |
| wing_glider | wings | wing_glider.glb | 7416 | placeholder | a thin sliver on the flank at default size |
| frill_fan | details | frill_fan.glb | 3708 | placeholder | a small bump on the neck at default size |
| beak_crusher | mouths | beak_crusher.glb | 6972 | rough | hooked beak, readable |
| mandible_shear | mouths | mandible_shear.glb | 2152 | rough | pale wedge, ambiguous |
| snout_trumpet | mouths | snout_trumpet.glb | 2838 | rough | flared bell on a stalk, reads as a trumpet |
| tongue_spring | mouths | tongue_spring.glb | 2872 | rough | long stem and pad, readable |
| sac_spitter | weapons | sac_spitter.glb | 7080 | placeholder | not visible at default placement |
| arm_smasher | arms | arm_smasher.glb | 9960 | placeholder | not visible at default placement |
| foot_spring | legs | foot_spring.glb | 10104 | rough | leg with a spring foot; 10k triangles, small at game size |
| foot_hoof | legs | foot_hoof.glb | 9088 | rough | 9k triangles, same silhouette as the other legs |
| foot_gecko | legs | foot_gecko.glb | 34648 | rough | 34k triangles, the heaviest part in the set, toes unreadable at game size |
| lure_lantern | senses | lure_lantern.glb | 1772 | fine | stalk with glowing lure, reads well |
| wing_insect | wings | wing_insect.glb | 13512 | placeholder | a thin sliver on the flank at default size |
| wing_vane | wings | procedural | 9096 | placeholder | a thin sliver on the flank at default size |
| wing_flap | wings | procedural | 7416 | placeholder | a thin sliver on the flank at default size |
| tail_hammer | weapons | tail_hammer.glb | 5580 | placeholder | not visible at default placement |
| espinas_dorsales | weapons | procedural | 90 | fine | row of three spikes |
| fire_gland | weapons | procedural | 3780 | placeholder | not visible (under the jaw, hidden at this angle) |

## 6. The starter is a blank (A244)
- Where it is defined: the first-loop starter is `godot/game/data/starters/e_first.json` (`Game.STARTER`, the studio seed "Starter E" reads the same file). It carried `fauces`, one `ojo` and two `pata`; it had no back spike or tail weapon (the spike in the owner's screenshot is a `placa` in that note's own scenario genome, not the starter). Now: `fauces` + two `pata`. The core's owned-part list (`stage_parts.c`: pico, pata, ojo) is unchanged, so the player still owns the eye and places it from the nest.
- What the eye did in the sim: in the stage (`CP4` genome) nothing the stage reads: `cp_stage_grip_project` ignores it, wild species' `sight` is per species, the player has no eye-driven sight in `stage_*.c`. The land genome's `sight = 260 + 95 * eyes` and lineage `sense` feed the legacy land/lineage pipelines, not the stage. So there was no sight value to preserve (A244.2 had nothing to keep) and no combat, DNA or task value.
- Prologue equal? `first_loop_e2e` seeds 1 (friend_first) and 42 (nest_first), before vs after: raid, fight, egg, friend, recruit, nest, evolve ticks, deaths and bites are identical in both; only the final world hash differs (seed 1: 5453a677... -> 4d9a6c04...; seed 42: 963de9c4... -> 77fba0a6...), because the genome text is part of the hashed state. The first-quest e2e (`make godot-first-quest-e2e`) runs `first_loop=false` (starter B from a saved scenario), so its hash is unchanged (`a57d2965db48b3a6`, tick 5968).
- Updated: `e_first.json` only; the "Starter E" studio seed follows it. Nothing else asserted the eye (checked: test_first_loop, test_hatchling, test_bridge "found ojo" reads the owned parts not the worn ones, prologue_quest_tie, prologue_lab, test_pack_everywhere). Saved scenarios in `godot/scenarios/creature/*` carry their own genome inside the state and are not touched (they replay as saved). New check: `test_editor_pass.t_starter_blank` (starter = fauces + 2 pata, no ojo).
- Stills: `starter-hatchling-{before,after}.jpg` (editor, Starter E, same camera). After: no eye; DNA 85 instead of 90.
- FIXED afterwards (see Follow-up below). Was pre-existing, not mine: `first_loop_e2e` fails its "no script errors" and "replay same final hash" checks before and after this change: `stage_ui.gd:1821 Invalid access to property or key 'text'` (the far marks from `Interact.far` have no `text` key). It is in main after the merge.

## Follow-up (coordinator): far-mark script error
- `Interact.items` now gives every egg-task item the `text` the other items have (`action_name(text_key)`), as its doc comment says; `stage_ui` reads `it.text`. Check: `test_alpha_quest.gd` "every far mark carries its hover text" (fails before, 30 checks 0 failures after).
- `first_loop_e2e` after the fix: "no script errors" passes on both seeds. Seed 1 friend_first: "replay same hash" passes; 4 failures left, all pacing/quest: two grazers share the pack, recruit pacing, evolution pacing, quest records evolution. Seed 42 nest_first (nest never broken, nest=-1): 11 failures, the pacing and broken-mound ones, plus "replay accepts the same nest edit" and "replay same final hash" (that run never reaches the nest edit). I did not run the other four seed/order pairs.
- Reran `make godot-studio-test` (909 + 300 editor-pass, 0 failures) and `make godot-play-test` (251, 0 failures), covering the checks added after the last full run.
