# PARTS-1: four exemplar body parts (eye, grip claw, starter mouth, horn)

Pillar: your body. Decision A246. Tracker test: PART-1 (the owner looks at the four parts on three bodies and approves the recipe; only then are the other parts redone). Branch `art/parts-exemplars`, worktree `/home/diego/Desarrollo/cpore-wt/parts-exemplars`.

**Why:** the owner on the nest editor (2026-12-19): "we should improve the art of the parts", and on 2026-12-20: "intentemos conseguir partes de cuerpo mas chulas o mas detalladas como el juego original". A review of all 50 parts found 8 fine, 22 rough, 20 placeholder (`docs/briefs/alpha-editor-pass-result.md`, sheet `docs/evidence/alpha/editor/part-sheet.jpg`): the eye is a glossy black blob, the plate is 8 triangles, 13 parts cannot be seen at their default size, legs weigh up to 35k triangles.

**The bar:** the level of detail, charm and readability of a commercial creature editor. **Original designs only.** Do not copy, trace or imitate specific parts of Spore or any other game, and do not look for or use its assets or captures; work from real animals. References are published anatomy and your own knowledge of real species; name the species each part draws on in the result note. Nothing downloaded is committed.

Rules: `AGENTS.md` and `.claude/skills/cpore-assets/SKILL.md` (checkpoints: rough shape, preview, correction, detail, test in Godot; the five checks). No installs, no pushes. Blender 5.3 is installed (`blender -b`, script `tools/blender-mcp/sample_parts.py` shows how today's GLB parts are made): CPU or software rendering only, never the GPU (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a` for anything that opens GL; Cycles on CPU or Workbench). Godot only headless or software GL with `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only processes you started, by recorded pid; never pkill or killall. Evidence as JPG. No gameplay number, part id, cost, anchor rule or genome format changes: this is how parts look, not what they do. Creature bodies stay generated at runtime; only parts are modelled.

## First: read how a part reaches the screen
`godot/studio/parts_db.gd`, `godot/game/stage/part_nodes.gd`, `godot/studio/creature_view_real.gd`, `godot/creature/assets/parts/` and the generator script. Write half a page in the result note: how procedural parts and GLB parts are built, scaled, mirrored, coloured from the body's skin, and attached; what a part can and cannot do today (own material slots? take the body's skin pattern? be sunk into the body? have a rest pose and moving pieces?). Everything below must work inside that, or the note says exactly what small change to the part pipeline is needed and makes it.

## The recipe every part follows
1. **It grows out of the body.** The base is a collar of skin that takes the body's own skin colour and pattern and blends into the surface it sits on; no visible seam or floating base from any angle, on a thin body and on a thick one.
2. **Shaped the way the real thing grows.** Horn, claw, tooth and beak follow a logarithmic spiral with a taper, growth rings near the base, a worn tip.
3. **Its own materials.** Keratin, enamel, bone, wet eye and skin differ in roughness, specular and colour; thin membranes let some light through. Parameters stated in the note.
4. **It shows what it is for.** Muscle and tendon where the force comes from; a joint where it moves.
5. **A little wear and asymmetry**, seeded by the creature so two creatures differ: a chip, a scar, dirt at the base. Subtle.
6. **Visible at its default size on the starter body**, and scaled with the body.
7. **Budget:** at most 2,500 triangles per part instance at the high tier and 800 at the low tier (two levels of detail); no texture larger than 512 px, or none (vertex colour and material parameters preferred). State the count for each.
8. **Made by a script, not by hand,** so it can be rebuilt and varied: length, curve, thickness, count as parameters. Three variants of each part from the same script.

## The four parts
| Part | Today | Wanted |
|---|---|---|
| **Eye** (`ojo`) | glossy black blob with a ring | an eyeball set in a socket of skin with upper and lower lids, a clear cornea bulge with a highlight, coloured iris, and a pupil whose shape is a parameter (round, vertical slit, horizontal bar). Looks right from the front, the side and above, at 20 cm and at game camera distance. Draws on real eyes (for example gecko, goat, owl) |
| **Grip claw** (the claws of the caldera, A245; on the foot of the default leg `pata`, or the existing `foot_gecko` rebuilt) | tube leg with a flat paw | toes that spread, each ending in a curved keratin claw with its sheath and a pad under it; reads at once as "this animal can hold on to rock". Draws on real climbers (for example ibex hoof edges, squirrel and sloth claws, gecko toes) |
| **Starter mouth** (`fauces`, the default mouth of A244) | to check in the sheet | a jaw that belongs to the head: lips or a horny rim, gum line, a row of teeth with individual shapes, the corner of the mouth creasing the skin; neutral enough to be everybody's first mouth |
| **Horn** (`cuerno`) | plain cone | a spiral horn with ridges and rings, a rough bony base under a skin collar, a polished worn tip |

## Evidence (look at every image yourself before going on; say so plainly when one is not clearly better)
- For each part: a turntable sheet (front, side, top, three-quarter), before and after, on three bodies: the starter (`godot/game/data/starters/e_first.json`), a thick body and a thin long one. Same camera and light before and after.
- One sheet of the three variants of each part.
- One shot of each part in the nest editor and one in the valley at game camera distance.
- The five checks of the assets skill, written out per part, with triangle counts.
- Suites: `make godot-test`, `make godot-studio-test`, `make godot-nest-edit-test`, `make godot-play-test`, `make godot-first-quest-e2e`. List every existing assertion changed.

## Report
`docs/briefs/parts-exemplars-result.md`: the pipeline half-page, per part what was built and from which real animals, the parameters, counts, what still looks wrong, what a moving version would need (blink, look-at, claws opening), and how long each part took, so the other 46 can be estimated. Keep a Handoff section current: the machine may be turned off at any time. If you cannot commit, leave the work in the tree and say so.
