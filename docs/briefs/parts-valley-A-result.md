# PART-2 · Your body · Valley A

## Handoff

Audited by Claude on 2026-12-20; see the Audit section at the end. Built, rendered in Godot, merged with lot B on `art/parts-valley-ab`. Not merged into main. Nothing running.

## Pipeline

PartsDB supplies defaults. CreatureViewReal rebuilds the genome and picks meshes by part index. Stage part_nodes draws the separate buried finds. CreatureParts either flattens transformed GLB surfaces into cached templates with tissue slots and uniform size, or builds procedural CreatureGeo pieces under named pivots. Finalize creates ArrayMeshes and generates missing keratin coordinates. Procedural pieces can share skin or have individual materials. Creature places the group at the signed spine angle, generating the opposite side unless centred or single. The radial frame points +Z out, inset .015 m. Local +Y runs toward the head on the dorsal midline. The tail uses a body frame with no inset and extends along −Z. Bilateral collar vertices sample the rest tube's pattern and countershading through _project_skin. This approximates a continuous join, especially near end caps and during bends. The existing joints level zero keeps the old meshes for comparison.

## Púa · about 2 minutes plus shared setup

1. Inspected five angles on three bodies. The first slender shaft disappeared against the dorsal markings. Added the crested porcupine's pale band and European hedgehog's compact follicle. The raised neck still hides it head-on on starter and thin.
2. Quill0 and optional Quill1/2 seat in Follicle (#764739 roughness .76) and patterned Collar. Length min(5.4r, 1.18 m) × len × 1/.87/1.12, width min(.31r × size^.72, .22 length before form factor), turn .42/.83/.25 radians, 3/3/1 quills. Four growth waves, seeded bevel width, band edge and lean. Keratin #352532 to #ffe6af, gloss .74. Erection would need a follicle pivot.
3. Inspected all three tiers. The nest shows the pale tips. The valley camera cannot resolve individual bands.
4. Fresh processes rebuilt the meshes without imports.
5. High/medium 2,462 and low 675 in five draws, single 1,764/475 in three. Old 30 in one.

## Barbed tail · about 2 minutes

1. Inspected six views. The rough shaft had an abrupt step at the rear cap. Lowered the root into the skin, added a collar and a narrow waist. Stegosaurus stenops inspired the lateral points and Ankylosaurus magniventris the load-bearing terminal bone. Better from above and behind. Paired barbs overlap in profile.
2. Collar, Flexor, Keel and Barb0–2 follow the existing tail pivot. A bending shaft would need additional joints. Keel #956849 roughness .83 specular .21, shared keratin gloss .5. In units of maximum body radius × size / .6, barb reach .82/.7/.94 with .117 root and .94/1.29/.69 radian splay. 3/2/3 barbs, rear one .73 reach and .095 root. Four growth waves and individual seeded wear.
3. Three tiers inspected. The nest shows the lifted point. Valley detail is too small to judge.
4. Fresh builds reuse the normal creator scaling and tail hook.
5. High/medium 2,278 and low 633 in six draws, paired 1,764/502 in five. Old 3,060 in five.

## Placa · about 1½ minutes

1. Inspected five views. Replaced the rough rounded discs with Sunda pangolin scales and nine-banded armadillo bands. Lowered the leading edge and collar after the close preview. The front hides the plate and the thin body's silhouette is subtle. A rounded lip remains along the side.
2. Collar and 3/2/4 separate Scutes. Width .83/.91/.73, stride .59/.86/.48 and lift .57/.76/.46 times mount radius × size^.72. Arched sections with a high midrib, fine flutes and a seed-selected rim nick. Keratin #422732 to #eab878, gloss .63. The free edges overlap. Sliding during bends would require one spine attachment per scute.
3. All tiers inspected. The warm edges read in the nest, the valley loses the overlapping detail.
4. Regenerated in separate processes with no extra assets.
5. High/medium 1,908/1,368/2,448, low 560/400/720, 4/3/5 draws. Old 8 in one.

## Cresta · about 1½ minutes

1. Inspected five views. Rough rays looked like loose needles. Joined broader green iguana spines with a scalloped web inspired by the common basilisk. The profile is clearer. Edge-on it is extremely thin and the neck hides it from the front.
2. Collar stays fixed under the existing sway pivot. Its 5/4/6 Rays support one pleated Web. Height coefficient 2.57/2.92/2.26 times mount radius × size^.72, reduced toward the ends. Half spread .51/.38/.68 radians. Ray root .19 times scaled radius, turn .55 radians, three waves, seeded tip wear and alternating pleat direction. Keratin #852a22 to #ffce56, gloss .69. Existing two-sided backlit membrane, opacity .82 and roughness .94. Independent folding would need the web to follow articulated ray centres.
3. Inspected three tiers and both cameras. The nest shows the amber tips. Valley resolution is insufficient. Reversed the web winding for the one-sided CPU proof.
4. Regenerated the fan from ring centres in fresh processes.
5. High/medium 2,051/1,684/2,418, low 616/504/728 in 7/6/8 draws. Old 90 in five.

## Evidence and limits

I inspected the JPGs in docs/evidence/parts-valley/A. Turn sheets pair old then new for Starter E, thick (1.8× radii), thin (0.68× radii and 1.45× z). Columns show front, side, top, oblique, underside and an extra rear view for the tail. Matching cameras and lights. As in PART-1 the comparison switch changes the whole animal, so mouths and feet also differ. Forms show three name-seeded variants over low, medium and high of the starter. Rough strips show the first pass. The board fits each cell individually and approximates pigments.

Xvfb could not start here. Headless Godot captured the actual meshes with the PART-1 CPU rasteriser. Nest and valley use the scene cameras at about 2.71 and 11.80 m. I checked all three tiers and kept high JPGs. These omit UI, landscape, bone motion and accurate shader lighting, including membrane transmission. Live joins during animation and the final materials need a framebuffer review. The valley views show scale and do not establish detailed readability.

No new textures. All reuse the 48² single-channel pattern (2,304 base bytes). Skin inherits palette, pattern, wetness and view-dependent specular. Keratin uses the shared logarithmic spiral for points, decay .48, roughness .72 − .30 × gloss with fibre and tip polish, specular .5. Draws count meshes per instance before shadows. Timings are rough active modelling and preview minutes, excluding shared setup, board and suites.


## Audit (Claude, 2026-12-20)

**Handoff (audit):** audited and rendered in Godot (software GL). Combined branch `art/parts-valley-ab` (A + B merged) is where the suites run; its results are in the final report of the audit agent and in the commit message there. Next step: owner compares `docs/evidence/parts-valley/A/godot/*` and the board; shape notes below go to the next design round. Nothing running. Not merged into main.

Diff review: no sim, id, cost, anchor or genome change (only `godot/creature/*` visual files, the proof tool and the Blender board script). Meshes are built once per creature build and cached (`CreatureCache` key includes the low-detail flag); nothing is rebuilt per frame. Detail levels switch (high vs low measured in Godot): pua 2,462 / 675, tail_spike 1,764 (max 2,278) / 502, placa 1,368 (max 2,448) / 400, cresta 1,684 (max 2,418) / 504. All within 2,500 / 800. Medium and high share geometry (two real levels). Conflicts with lot B: `creature.gd` (one line, the `_project_skin` part list), `tools/blender-mcp/parts_exemplars.py` (title/row/rotation/label/save name); `creature_parts.gd` merges cleanly. Resolved in `art/parts-valley-ab`.

Godot renders: `docs/evidence/parts-valley/A/godot/` (`<part>-bodies.jpg` old/new on starter, thick, thin, 5 views; `species-chase.jpg`, `species-close.jpg`, `starter-c-sprawler.jpg`, `nest-editor.jpg`). Tool: `godot/creature/tools/part_audit_shots.gd`. The "old" column switches the whole animal to joints level 0, so mouths and feet differ too.

Verdicts (no part code was changed by the audit):
- **pua: ship as is.** Blends on all three bodies; the dark follicle ring is deliberate colour and reads as a socket. Clear improvement on Espinodo (about 0.94 m wide against 0.62 m old). Head-on the neck hides it. Scales with mount radius: on the tiny starter `c_sprawler` it is 0.07 m against 0.12 m old, hard to see at game distance.
- **tail_spike: ship as is, with shape notes.** Reads on Acechalunas and Garfio. The knob is a flat terracotta ball that does not take body colour and looks like a bulb; barbs are shorter than the old forward prongs.
- **placa: ship as is.** Overlapping scutes read well close and mid; much smaller than the old giant diamond (0.07 x 0.11 m against 0.2 x 0.16 m on `c_sprawler`), and no valley species carries it.
- **cresta: ship as is.** Clear improvement in game (Rondo, Acechalunas, Garfio): taller, red rays with a dark web. The web is faint on the starter body.

Cost and open points: see the board counts above. Colour and feel on a real GPU are the owner's to judge.

