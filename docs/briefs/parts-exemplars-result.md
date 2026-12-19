# PART-1 · Your body, your rules

## Pipeline

The studio reads the catalogue and slider defaults from PartsDB. CreatureViewReal rebuilds Creature from the edited genome and uses its part indices for picking, hiding and highlighting. Stage/part_nodes draws buried finds. The animal comes from Creature. CreatureParts joins the runtime catalogue to procedural builders and to the manifest. Blender’s sample script makes named primitives and sweeps with material slots. Godot reads GLBs through GLTFDocument, flattens transformed surfaces to cached geometry, maps slots to tissue regions, then clones and uniformly scales by size. That path loses an authored joint hierarchy. Procedural parts can instead create named pivots, separate mesh materials and hooks. Finalize converts each CreatureGeo to an ArrayMesh and computes iris or keratin coordinates.

Creature samples the rest spine at t and signed angle, builds both sides unless centred or single, applies signed roll and tilt and attaches to a spine bone. Local +Z points out, with a 15 mm inset for these radial parts. Classic mouths also retreat 0.3 × size. The foot follows the IK chain and scales with leg width. Absolute size and length can overwhelm the tiny starter. Its file has a 0.2 mouth and two leg pairs, no eye or horn. Add those at catalogue defaults for their tests only.

Skinify supplies local position plus offset and a shading weight. Sharing skin gets the palette and pattern texture, but the body samples arc UVs so the pattern can jump. Use procedural meshes, project collar vertices into the rest tube’s pattern coordinates, and keep the existing attachment and animation hooks. Add two mesh resolutions and seed detail from creature biology. The current eye already has a cornea, iris shader, three pupil shapes and lids. Inspect their visibility at scale. No new genome fields, catalogue edits or downloaded assets.

## Handoff (audit, 2026-12-21 early)

- Done: Godot renders (software GL) of all four parts on three bodies, old vs new (build tree of the parent commit as "before"), in `docs/evidence/parts-exemplars/godot/*-compare.jpg`; species before/after in `docs/evidence/parts-exemplars/species/`; whole-creature cost; suites (godot-test 4731/0, studio 909/0 + editor pass 300/0, nest-edit 20/0, play 251/0, first-quest e2e 27/0 with tick 5968 hash a57d2965db48b3a6, actions 555 with the same 2 known failures).
- Fixes made: eye sunk .12 r instead of .21 r (Rondo's eye was fully hidden); `Exemplars.NEW_MOUTH := false` keeps the old mouth in the game (owner has not approved the new one); skin projection of `fauces` only with the new mouth.
- In progress: two background Godot runs (`part_context.gd -- starter <dir> --wild`) writing valley / nest / wild-group shots to `build/ctx_after` and `build/ctx_before`; may be dead if the machine restarted. Next step: rerun `species_audit.gd` for before (parent-commit tree) and after into `build/sp_*` after the eye change, recompose with the PIL snippets, copy the ctx shots into `docs/evidence/parts-exemplars/godot/`, then write the "Audit" and "Species" sections below this line.
- Not yet written: the Audit and Species sections of this note.

## Handoff (Codex, original)

All four built in sequence and inspected. PART-1 awaits live framebuffer checks and owner review. Do not extend the recipe to the other 46 yet. The local, ignored build/parts-review/parts-exemplars.blend reopened with 16 collections and zero external resources. Rebuild it with the commands below if build/ is cleared. See board.jpg for the CPU render. No display opened.

The five requested targets finished. See verification below for the standalone studio issue. Rebuilt and inspected all 12 part/tier combinations in both scenes. The saved nest and valley views use high. Main advanced by documentation commits only during the run. I incorporated its STATUS text and updated this task row. A Claude reviewer will need to commit the work and bring main into this branch before review. Git cannot create the worktree index.lock (read-only), so all work remains unstaged. The shared godot-cpp generator was read-only. I used GODOT_CPP=/tmp/parts-cpp (local copy) and GODOT=/tmp/parts-godot (software GL, Dummy and temporary XDG paths). These temporary paths may disappear on restart.

## How to read the evidence

I inspected the JPGs in docs/evidence/parts-exemplars. Each turn sheet pairs before then after for starter, thick (1.8× radii), long (0.68× radii, 1.45× z). Columns face +Z, +X, overhead, oblique and below. Rough sheets show the first pass. Variant sheets put three forms over low, medium and high. The latter two share geometry. Counts are indexed triangles and mesh draws per side before shadows. No new textures, shared 48² Turing tile. Every pass starts a fresh Godot process.

**Display limitation.** Xvfb cannot bind either local socket in this sandbox (EPERM). Apart from the Blender board, the images are CPU inspections made inside headless Godot from the actual ArrayMesh arrays. The nest and valley images use the actual editor and player cameras and bodies, with only the creature rasterised. They omit UI, landscape, bone deformation and transparent cornea. Lighting, pattern and iris shading are approximations. They cannot establish final shader quality or a seamless animated join. Live framebuffer captures remain pending. Godot reports resources still in use on exit.

## Eye · ojo

Leopard gecko lids, barn owl round pupil, domestic goat horizontal pupil. About 3 minutes including the first camera test, plus about 2 minutes for shared tooling.

1. Five angles inspected. The old 0.2 m globe swallowed the head. The rough eye cleared it but the lids crossed the tilted iris. Aligned their rest axes, pinched corners, rolled margins with a seeded ripple and added a catchlight. Side and overhead are clearer. Straight ahead the high snout still hides the pupils.
2. Socket, lid, lid_low, Gaze with Globe, Iris, Cornea and Catchlight. Radius 0.53 × mount radius × size^0.72, centre recessed 0.21 radii. Existing pupil override selects round, slit or bar. The Lids pivot preserves the existing ActionRig blink range. After the first closed-eye test showed iris and gleam through the cap, I rounded the pinched surface back out and inspected ojo-blink.jpg at 1.2 radians. Look-at still needs a limited Gaze rotation. Iris roughness .32, cornea .02/specular 1/alpha .07, sclera .35, catchlight .04. Skin shares body shading and arc coordinates.
3. Three tiers, 20 cm pupil studies and both game cameras inspected. At roughly 12 m the pupil cannot be judged.
4. Rebuilt from the procedural scripts and existing materials alone.
5. High/medium 1,928, low 548, seven draws. Old eye 2,652.

## Grip · pata

Eurasian red squirrel hook, tokay gecko toe fan and pads. About 2 minutes.

1. Five angles inspected. The first fan had straight spikes and a flat ankle. Rounded the ankle, shortened the outer digits and brought curved tips down to the pads. The underside now reads well. The ankle still has a visible change of curvature.
2. Palm and three Digit pivots, each with a flexor/sheath, pad and hook. Splay pivots and add distal flexion for grasping. Width w drives scale. Seed selects spread .52/.68/.39 radians and reach 1.6/1.38/1.85 w. Hook turns 1.58 radians, radius .26 w, three growth waves and individual worn ends. Pad #714137 roughness .81/specular .22. Keratin uses the body-tinted brown to ivory shader, gloss .5.
3. Inspected both cameras and three tiers. The old sole dipped 6 mm through the floor. The pads touch y=0 in each measured form. The fan reads in the nest. The valley view cannot resolve the hooks.
4. Fresh builds reuse the normal IK rig and shaders. No asset imports.
5. Full leg including knee and shin 2,168/669 high/low, 14 draws. Optional haunch adds 252/84 and one draw, so at most 2,420/753. The F10 joints today option retains the historical meshes for all four parts for the bilateral fixture. The budgets apply to the new recipes at the normal joint settings.

## Starter jaw · fauces

Broad snout of a blue-tongued skink and short recurved teeth of a juvenile American alligator. About 1½ minutes.

1. Five angles inspected. The old narrow jaws buried most tooth bases and crowns together. The rough pair looked detached at the corner. Added paired hinge folds tapering into thinner gums and tilted the muzzle down. The open line now reads in front and profile. There is still a round cheek boundary in profile.
2. Hinged chin, four lower teeth and gum follow jaw. Five upper teeth, throat, nares and cheeks stay fixed. Width/length pairs .80/1.01, .89/.92, .73/1.14 multiply the muzzle radius (.55 × size with power .22 above mount radius). Individual worn teeth turn .41 radians. Gum #803d37 roughness .38/specular .62, enamel gloss .8, recess #3c1e26 roughness .73. A wider gape needs a deforming corner web.
3. Three tiers and both cameras inspected. The dark gap shows in the editor. Individual teeth disappear at game distance. The 14-creature fit suite passed.
4. Rebuilt in a new process. The proof swings the jaw .42 radians and measures tooth seating.
5. High/medium 2,409, low 746, 16 draws. Old mouth 3,216 and 28.

## Horn · cuerno

Alpine ibex growth bosses and bighorn sheep sweep. About 1 minute.

1. Five angles inspected. The old needle dominated the silhouette. The first spiral disappeared behind the head. Increased its reach, raised the sheath above a burr and flared collar, and added keels, a bevel and a seeded sideways lean. Profile is better. On the thin specimen it is still occluded from directly ahead at the default dorsal mount.
2. Sheath, Burr and Collar. Length min(4.45 × mount radius, 1.35 m) × len. Radius min(.39 × mount radius × size^.72, .24 × length). Curve × 2.95/1.94/3.98 radians with 8/9/10 growth waves. Bone #8e7456 roughness .87/specular .19, keratin gloss .88. Horn should stay rigid on its existing bone.
3. Inspected both cameras and three tiers. The low rings soften. The silhouette is present in the editor but hard to distinguish from behind in the valley.
4. Fresh process builds from the same logarithmic sweep as the claws and teeth. The sweep integrates a rotating tangent with exponentially decreasing speed, decay .48. Axial UVs follow the curve through the polished end.
5. High/medium 2,218, low 666, three draws. Old horn 312 and one.

## Verification

- make godot-test ran 4,683 checks with zero failures.
- make godot-studio-test exited successfully. Its standalone studio project reported 909/0 but could not load res://devtools/test_isolation.gd or CporeWorld. That skipped storage and two UI sections. A temporary copy of test_studio.gd under the full project with just res://data/parts.json redirected to res://studio/data/parts.json ran 944/0. I removed the copy. The editor pass ran 300/0 and Node round trips passed.
- make godot-nest-edit-test ran 20/0 and make godot-play-test ran 251/0.
- make godot-first-quest-e2e ran 27/0. Replay matched at tick 5,968, hash a57d2965db48b3a6.
- make godot-creature-test passed creature 1,600, realism 64, radial 286, fit 14 creatures and 1,392 joint checks. I rechecked the four proof runs after correcting the blink. No existing assertions or fixtures changed.
- Additional make godot-actions-test ran 555 checks with the two failures already recorded in STATUS and first-loop-5-update-result.md. Zancuda spit reached 25.2 rad/s and Garfio charge went to −0.043 m. The jaw and blink checks passed.

Shared materials use the existing 48 × 48 single-channel tile (2,304 bytes at base level), with no incremental texture memory. Skin uses the creature’s cA/cB/cC, wetness and view-dependent specular .03–.45, reaching .5 on the wet snout. The grip keeps the limb shader and local pattern sampling at the ankle. Eye socket, mouth skin and horn collar project onto body arc UVs on bilateral rigs. The horn, hook and tooth use the shared keratin shader with root dirt and warm tip transmission. Roughness starts at .72 − .30 × gloss with fibre variation ±.09 and up to .068 extra polish. The shader uses default specular .5. No free-standing membrane was added. The jaw corner is skin and gum. The Turing projection uses nearest rest rings and can step near the cap. The moving limb does not have a continuous torso UV seam.

Times are rounded active build and preview times. The shared harness, Blender board, blink correction, three-tier checks and suite runtime are additional. Allow a separate live-lighting and animation review for each family before extrapolating these timings.

## Reproduction

Run from the worktree once the GDExtension and Godot imports exist. For a live display capture replace headless with xvfb-run -a before godot and omit --headless, keeping software GL and Dummy. The before switch selects the historical F10 today meshes for the whole animal. Pass --tier=low, --tier=medium or --tier=high after the genome argument to select scene quality. The original rough JPGs were captured between edits.

```sh
export LIBGL_ALWAYS_SOFTWARE=1
parts_godot() {
    nice -n 10 timeout 240 godot --headless --rendering-driver opengl3 --audio-driver Dummy --path godot "$@"
}
for tool in part_cpu part_proof part_context; do
    parts_godot --check-only --script "res://creature/tools/$tool.gd"
done
out="$PWD/build/parts-review"
for id in ojo pata fauces cuerno; do
    for pass in before after; do
        parts_godot --script res://creature/tools/part_proof.gd -- "$id" "$pass" "$out"
    done
    parts_godot --fixed-fps 60 --script res://creature/tools/part_context.gd -- "$id" "$out" "--genome=$out/$id.json"
done
parts_godot --script res://creature/tools/part_proof.gd -- all blender "$out"
timeout 180 nice -n 10 blender -noaudio -b --factory-startup -t 4 --python-exit-code 1 --python tools/blender-mcp/parts_exemplars.py -- "$out"
```

The Blender board is a separate CPU Cycles inspection. Every cell is individually fitted for shape comparison. Collections retain selectable pieces with approximate vertex pigments. The transparent shells are hidden for inspection and the iris triangles subdivided for sampling. No runtime mesh depends on Blender.
