# Eyes · PART-1 and ED-2

Branch `art/eyes`, from `integrate/all-fixes` at `202946e6`. Pillars 6 and 7, your body and real biology. A245 keeps the eye where the player puts it. Owner review remains open.

## What changed

The two section files describe jaw stations, with no orbital landmarks. The new socket samples the actual head triangles, including the welded cap. Its outer rows take the hit's interpolated normal, pattern coordinates and countershading. They taper into the surface, with a tangent fallback off the edge of a narrow head. The upper ridge projects farther than the lower cheek, whose fullness follows the active skull look. This is an overlapping skin patch. It leaves the indexed pick surface and its inverse intact.

The classic eye, Zanco's `tallo` and Babosa's formerly static `eye_stalk` now share `eye_looks.gd` at joints level above zero. The normal globe centre is 0.26 radii inside the mount surface, with another 0.09 on steep welded caps. Both stalks taper into a closed-back cup. The unchanged allometric and stalk rules still supply radius and fit. The eye root keeps the rig's 15 mm inset. Only the original paired slots at the stock coordinates on Merodeador, Garfio and Inicial A get an extra child transform to clear horns. Moving the gene off that station or angle removes the correction. Garfio's legacy jaw is wider than its head and needs a raised socket. That version protrudes much farther than the wolf-skull version.

A single continuous mesh rolls both margins back under the free edge and pinches at the nasal tear corner. Vertex colour darkens the skin at the rim. Two blend shapes follow the existing blink and hit channel and widen the eye for listen and observe. At rest the lids cover 50.5% of the central diameter. During a hit the existing blink can close them completely. The globe carries its own convex cornea, radial iris fibres, collarette, limbal ring and peripheral muted sclera in one opaque surface. Roughness rises from 0.16 to 0.37 at the edge, with specular 0.82. The old luminous catchlight is gone. The lid shader uses the skin pattern without its emissive fill.

Genome /4 has no eye-colour field. I used the existing name-seeded iris hue with 18% of the genome's pattern pigment (cB) in the inner colour. Explicit creator pupil choices still win. An unknown name uses the existing biology fallback. No C, genome, gameplay, picking or proportion rules changed. All new dimensions and thresholds are visual starting values.

| Pupil | Review creatures | Animal observation used |
|---|---|---|
| Horizontal bar | Rondo, Zanco, Inicial A | Goat and sheep pupils, lateral field of view |
| Vertical slit | Espinodo, Garfio, Acechalunas, Merodeador | Domestic cat and gecko pupils. Espinodo keeps its explicit gene |
| Round | Hatchling, Inicial B, Inicial D, Inicial E | Day-active raptors |
| W | Babosa, Inicial C | Common cuttlefish |

The stalks borrow the taper of a garden snail's optic tentacles and the raised eye cup of a fiddler crab. No external models or images were used. Inicial E ships without eyes. Its review copy alone gets an eye pair at t 0.90, angle 1.0, size 0.30 in both builds.

## Measurements

The generic evaluator was absent. Run `python3 tools/media/eyes.py stats` from an imported worktree, then `python3 tools/eval/eye_probe.py --csv docs/evidence/parts-all/ojos/measurements.csv`. The first command restores the baseline runtime scripts in a temporary project under build. The second applies `tools/eval/looks/eyes.json`. [Raw measurements](../evidence/parts-all/ojos/measurements.csv) cover 13 fixtures × two tiers × both mouth modes, 52 cases per build. Missing measurements fail. In particular the old Babosa mesh has no separate measurable globe and the old lids have no blink or alert blend shapes. The old lid coverage uses central rays against the caps. The new value uses the two free edges.

| Rule | Before passes | After passes | New measurement |
|---|---:|---:|---|
| Globe behind lateral orbital rim, 0.12–0.55 radii | 0 | 52 | 0.38 |
| Brow beyond cheek, 0.15–0.50 radii | 0 | 52 | 0.24–0.305 |
| Rest coverage, 43–60% | 0 | 52 | 50.5% |
| Closed gap ≤0.01 radii | 0 | 52 | <0.00001 |
| Closed lid, 153 central samples per eye | 0 | 52 | 0 exposed |
| Alert opening, 62–85% | 0 | 52 | 68.5% |
| Material kind agrees with declared look | 32 | 52 | Both copies |
| Iris over globe, 0.68–0.92 | 48 | 52 | 0.84 |
| Long pupil axis over iris, 0.25–0.78 | 48 | 52 | 0.37–0.70 |
| No white or emissive eye material | 0 | 52 | Material and shader inspection |
| Mirrored centre error ≤0.02 radii | 47 | 52 | <0.00001 |
| Visible from front ≥10% | 29 | 52 | 11–30% |
| Visible from side ≥20% | 48 | 52 | 29–38% |
| Obstacle clearance ≥1.075 radii | 36 | 52 | Minimum 1.209 |
| Triangle limit | 46 | 52 | 1,672 / 544 ordinary, 1,896 / 608 with stalk |
| No increase in merged surfaces | 52 | 52 | 57 fewer across the 13 fixtures |

Visibility uses the lesser of the two eyes' visible fractions on a 21 × 21 orthographic ray grid against the whole rest animal. Merodeador's high-tier front visibility rose from about 9.5% to 19%. Inicial B and the test pair on E have the narrowest views. Clearance uses triangle distance from the globe centre including a corneal allowance against horns, ears, fauces meshes and the appended muzzle strip. The shared head cap is the attachment surface. The test allows the skin skirt to bury itself in the head. It cannot certify every pose or player edit.

One mesh surface per visible material after the game cache merge, excluding shadow passes, gives 662 → 605 with the switch off and 698 → 641 on, per tier. Babosa ties its old count. Every other fixture drops. These are surface counts, without a GPU profiler.

## Evidence and limits

[Thirteen before/after JPGs](../evidence/parts-all/ojos/cpu/) show front, three-quarter and side views with the skull switch on. Xvfb could not bind a listening socket. These came from the project's headless CPU rasterizer, which approximates lighting and iris shading. The stalk cameras fit the part bounds separately. Babosa's antenna overlaps the eye in the front crop. Some lower socket edges are still discernible, especially on thin heads. I did not verify the actual GL shaders, moving specular highlights, animated seams, low-tier appearance in motion or manual editor play. Run `python3 tools/media/eyes.py shots` on a host with Xvfb for software GL sheets.

## Guards

No existing assertion changed. The Godot commands used software rendering enforcement, headless mode, Dummy audio, nice 10 and timeouts. The extension used a local copy of the shared godot-cpp tree. Local logs live in `build/eyes/`. The long M0 runs took place during visual iteration, before the final socket-depth tuning. The eye probe, fit checks and cached-rig checks cover the tuned geometry. The cap inset adjustment was also checked in the final weld run.

| make target | Mouth off, exit / checks | Mouth on, exit / checks |
|---|---|---|
| godot-test | 0 / 4,718 | 0 / 4,750 |
| godot-studio-test | 0 / 56,577 + 45 web files | 0 / 56,577 + 45 web files |
| godot-nest-edit-test | 0 / 20 + 16 | 0 / 20 + 16 |
| godot-play-test | 0 / 251 | 0 / 251 |
| godot-first-quest-e2e | 0 / 27 × 2 | 0 / 27 × 2 |

The first quest finished at tick 7398 with hash `842cb0e89089d1c4` in both modes. Both replays matched. Studio includes 944 studio, 300 editor, 807 weld, 54,000 spine, 43 picking, 425 budget and 58 bar-name checks. Worst measured welded eye root error was 15.041 mm against the 20 mm limit. The actions suite passed 555 checks. A separate local cache probe checked closed, alert and reset values on both copies and a second independent rig, 64 checks per mouth mode across both tiers.

An extra `creature/tests/test_fit.gd` run went from 3/14 failing to 0/14 off. With skulls it went from 7/14 failing to 5/14. All eye and stalk checks now pass. Hero, giant, spider and seeds 107 and 109 still flag one tooth each with the switch on, also present on the baseline. I left the teeth unchanged. Godot logged sandbox socket denials, shutdown resource warnings and existing M0 diagnostics. Work is uncommitted in this sandbox. No owner gate marked passed.
