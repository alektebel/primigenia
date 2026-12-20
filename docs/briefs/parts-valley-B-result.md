# PART-2 · Valley B · Your body

## Handoff

Audited by Claude on 2026-12-20; see the Audit section at the end. Built, rendered in Godot, merged with lot A on `art/parts-valley-ab`. Not merged into main. Nothing running.

Open **build/parts-review/B.blend** locally or [the board](../evidence/parts-valley/B/board.jpg). I reopened the ignored Blender file and verified 16 collections and zero external resources. It uses CPU Cycles with approximate pigments and independent framing per cell. I changed the old nipper's board angle to show the teeth. Use the matched Godot sheets for scale.

## Inspection method

I inspected the JPGs in docs/evidence/parts-valley/B. Each turn sheet pairs historical F10 today above current, for starter E, thick (1.8× radii), then long (0.68× radii and 1.45× z). Columns face the part end, side, top, oblique and underside. The tail looks forward from behind. Mouth close-ups crop the oversized originals, so wide sheets repeat the comparison with both in frame. Rough sheets record the first shape pass. Variants show forms A/B/C above low/medium/high of the default form. Medium and high share geometry. Counts include all indexed triangles and mesh draws per side before shadows.

The harness substitutes the catalogue default for the mouth or second leg pair, or adds the tail. It only changes the specimen name to select biology seed modulo three. No species file, anchor, genome, price, ability or simulation changes. CreatureParts dispatches the new scripts at normal joint settings. The historical branch keeps the GLB and older generators. Creature projects skin on the three fixed mounts into body rest coordinates. The runner reuses the fitted chain, root shading, optional haunch and local moving limb shader. Pattern transitions at the head cap and moving hip need live review. No added texture memory. Skin reuses the 48² single-channel pattern. Bone and dark chitin use the shared keratin shader with gloss .5 and .7, default specular .5 and fibre-dependent roughness.

Xvfb could not start here. I used the exemplar CPU rasteriser inside headless Godot, with the actual rest meshes, cameras and approximate lighting. All three qualities were inspected in the nest and valley, with high saved. The scene views omit the interface, scenery, skinning and final shader effects. They show projection at about 2.7 m and 11.7–11.9 m. They cannot establish an animated seam or final lighting. The valley animal occupies very few pixels. Godot reported outstanding resources on exit. Blender wrote the files before a sandbox audio shutdown warning. A separate headless reopen verified the file.

## Romo · about one minute

1. [Five views](../evidence/parts-valley/B/romo-turn.jpg) and [wide](../evidence/parts-valley/B/romo-wide.jpg). Muskox (Ovibos moschatus) boss and domestic cattle muzzle. The first oval looked like a ball. Split its growth centres, fluted the face, deepened the mantle and tipped the nose down. A rounded boundary remains in profile.
2. Mantle, Shield, Nose, Nares and hinged Chin. Width/depth pairs .94/.72, 1.09/.57, .82/.86 multiply mount radius × size^.65. Seed selects the worn side. Nose #614338 roughness .39 and clearcoat .24, nostrils #27191d roughness .68. The jaw resets to .06 radians. A wider gape would need a stretching corner.
3. Three tiers and both cameras inspected. The shield reads in the nest, the nares disappear in the valley.
4. Rebuilt in fresh processes. Board collections retain separate skin, shield and nose.
5. High 2,148, low 564, five draws. Historical 2,640.

## Jaw nipper · about one minute

1. [Five views](../evidence/parts-valley/B/jaw_nipper-turn.jpg) and [wide](../evidence/parts-valley/B/jaw_nipper-wide.jpg). European stag beetle (Lucanus cervus). The first pincers looked like dark spikes in profile. Spread the blades, added a labrum, condyles and two inner teeth per side, and exposed lighter worn ends. Best from above. The head-on tips still foreshorten.
2. Skin adductors, dark labrum and two independently pivoted sickles. Reach 1.71/1.46/1.95 × mount radius × size^.68, turn 1.61/1.86/1.42 radians. Logarithmic taper, four growth waves and unequal seeded wear. Teeth originate on the sampled blade centreline. ActionRig pinch drives both pivots. After reset the right blade cleared the midline by 3.70/1.68/7.73 mm on the starter. Full bite timing needs live review.
3. Three tiers and both cameras inspected. The silhouette is clear in the nest. The teeth cannot be counted at valley distance.
4. Rebuilt from scripts. The old GLB is needed for the before column only in these comparisons.
5. High 2,388, low 664, six draws. Historical 3,952.

## Tail hammer · about one minute

1. [Five views](../evidence/parts-valley/B/tail_hammer-turn.jpg). Ankylosaurus magniventris. The first handle ran above the original tail tip. Sunk and widened its root around the stump, flattened the paired impact plates, scalloped one edge and lowered the first of four dorsal scutes. The low outline is angular.
2. Handle and Core take skin. Left and Right osteoderm sheaths use outward keratin gradients, scutes use dark horn. Reach .99/.87/1.15 and lateral radius .35/.43/.29 use the existing responsive body scale. The root follows local radius. Retained the tail pivot for a rigid swing. A flexible handle would need additional joints.
3. Three tiers and both cameras inspected. The small club is visible behind the animal in the nest. I cannot distinguish the scutes in the valley.
4. Rebuilt from scripts and inspected the selectable club components in the export.
5. High 2,048, low 512, five draws. Historical 5,580.

## Sprint leg · about one minute

1. [Five views](../evidence/parts-valley/B/leg_sprinter-turn.jpg) and [foot detail](../evidence/parts-valley/B/leg_sprinter-variants.jpg). Common ostrich (Struthio camelus) two-toed stance and cheetah (Acinonyx jubatus) calf taper. The rough shank was straight and the foot had no purchase. Added calf relief, an Achilles tendon and a single broad curved cleat. Overhead the torso hides most of the leg.
2. Existing upper, lower, knee and hip with Calf, Achilles, Hock and Propulsion/Balance pivots. Reach 3.10/2.80/3.46 widths, spread .48/.64/.35 radians. Dark soles, logarithmic nail with .86 radians of turn, three waves and a worn end. The toes could roll at push-off. IK remains unchanged.
3. Three tiers and both cameras inspected. Sole minimum was zero in every measured build. The foot detail shows the two digits clearly. The full leg silhouette changes little on the board or at game distance. I cannot call the distant view clearly better.
4. Fresh rigs rebuilt from the normal fitted pose. Blender includes the entire posed chain.
5. High 2,211, low 621, 13 draws including the haunch. Historical F10 leg 5,592.

Times are rounded active modelling and correction estimates. Shared import, inspection tooling, rendering and suites are additional.


## Audit (Claude, 2026-12-20)

**Handoff (audit):** audited and rendered in Godot (software GL). Combined branch `art/parts-valley-ab` (A + B merged) is where the suites run. Next step: the shape round for `romo`, `jaw_nipper`, `tail_hammer` (list below) and a decision on head-part scale; owner compares `docs/evidence/parts-valley/B/godot/*`. Nothing running. Not merged into main.

Diff review: no sim, id, cost, anchor or genome change. Meshes built once per creature build and cached; detail levels switch (Godot, high / low): romo 2,148 / 564, jaw_nipper 2,388 / 664, tail_hammer 2,048 (max 2,148) / 512, leg_sprinter 2,211 / 621. All within 2,500 / 800. `valley_b_proof.gd` is a near copy of `part_proof.gd` (about 120 duplicated lines); fold it into one tool in the next round. Conflicts with lot A are listed in the A note and resolved in `art/parts-valley-ab`.

Godot renders: `docs/evidence/parts-valley/B/godot/` (`<part>-bodies.jpg`, `species-chase.jpg`, `species-close.jpg`, `nest-editor.jpg`, `jaw_nipper-pinch.jpg` rest/half/wide, `head-seam-starter.jpg`: no part, romo, nipper). The "old" column switches the whole animal to joints level 0.

Verdicts:
- **romo: needs shape work.** Face is not hidden (eyes stay), but the pale boss reads as a bone cap and the head shrinks: Rondo head width 0.66 m old, 0.32 m new; `c_sprawler` 0.26 to 0.07 m. A visible zigzag seam where the plain-skin cap meets the spotted neck (starter).
- **jaw_nipper: needs shape work (confirms your read).** The skin dome dominates and the two teeth per blade cannot be seen; on Acechalunas it is 40 % of the old size and reads as a small beak, less a mouth than before. The pinch rig works (tips meet at rest, open wide with the jaw action). Same cap seam as romo.
- **tail_hammer: needs shape work.** Reads as a club on Espinodo and is larger (0.95 m against 0.75 m), but is pale lumpy bone with a black clump of scutes, a stair-step where plate meets core, and wider than the hips from behind.
- **leg_sprinter: unchanged at game distance.** Two-toed foot with a cleat shows only close up. It now takes the body colour (the old foot was pale) and the sole sits at zero. No species carries it.

Integration fault not fixed (shared pipeline, owner of `creature.gd` is the exemplar audit): parts standing past the head cap get pattern coordinates frozen at the pole (`_body_coords`), so their skin has no spots and a hard edge. Adding the distance past the last node to the arc continues the pattern (tested, spots appear but distorted); not kept because it also changes the PART-1 mouth. Head-part scale also needs a decision: new parts scale with mount radius, old head parts with `p.size`.


## Audit, second pass (Claude, 2026-12-20, cloud job, software GL)

Scope: the in-game check of the four lot B parts on three bodies (starter, thick, thin) in Godot. The renders already exist from the first audit (`docs/evidence/parts-valley/B/godot/<part>-bodies.jpg`, old row above new row, five views each, same camera); I looked at all four again after merging main (6214ec23) and did not re-render, because the merge brought in no change to `godot/creature` part code. **Colour, gloss and feel cannot be judged on software GL; this is shape and placement only.**

Board read against the game:
- **Romo: board "covers the head" is not confirmed, but the head shrinks.** The face and eyes stay visible; the new boss is a small pale bone cap with a dark nose, sitting on a much smaller head than the old oval (old head was about as wide as the neck mass, new one is a third of it). On the thick body it reads as a chef's hat; the pattern stops at the cap edge. Needs shape work: the boss should be sized from the head's own width, not the mount radius. Not a one-line integration bug, so not changed.
- **Jaw nipper: board "worse, pincers hidden under a ball" is contradicted.** The pincers are not hidden: both curved blades show from above, below and in the oblique views, and meet at rest. What is worse is head-on, where a dark horizontal labrum bar looks like sunglasses, and the skin dome around the mount is large. Better than the old part from above and below (the old one was a huge pale bulb with two flat wedges). Needs shape work for the front view; no fix made.
- **Tail hammer: board "better" confirmed in silhouette.** Two paired plates with a dark scute ridge on a handle; clearly a club from every view, larger than the old one and wider than the hips on the thin body seen from behind. Pale, lumpy surface, hard step where plate meets core. Ship as a base; shape polish later.
- **Leg sprinter: board "unchanged" confirmed.** Foot gains two toes and a cleat (best from below and the oblique), the old pale foot becomes body-coloured; leg silhouette is the same at game distance. No species carries it.

Fixes made: none. No part code changed in this pass, so no re-render was needed; the verdicts above stand on the first audit's renders.

### Suites on the combined branch `art/parts-valley-ab` (A + B + main 6214ec23, software GL)
- `make godot-test`: 4757 checks, 0 failures.
- `make godot-studio-test`: 909/0, editor pass 300/0 (standalone `test_studio.gd` still cannot load `test_isolation.gd`/`CporeWorld`, as on main).
- `make godot-nest-edit-test`: 20/0. `make godot-play-test`: 251/0.
- `make godot-first-quest-e2e`: 27/0, tick 5968, hash a57d2965db48b3a6.
- `make godot-actions-test`: 555 checks, 2 failures, the two known ones (Zancuda spit 25.2 rad/s < 25; Garfio charge chain joint -0.043 under rest 0.128).
