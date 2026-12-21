# Skull heads: result of the trial (2026-12-21)

Branch `art/skull-heads` (from `integrate/all-fixes`), not merged. Brief: `docs/briefs/skull-heads.md`. Owner page: `build/parts-review/craneos-reales/index.html` (not committed, 11 MB). Evidence: `docs/evidence/parts-valley/C/skull-heads/`.

## Answer
Real skull meshes **can** be our heads and mouths, and as a bare-bone mask they are more varied than our generated mouths. As a skin-covered head they are **not yet better**: the skin hides most of what makes a skull interesting and the shells leave bone slivers at the muzzle. The big limit is the source: 23 of the 35 skulls have a lower jaw, but always fused to the cranium (closed, torn at the tooth line); 12 are cranium only.

## Garfio: choose a cranium (owner 2026-12-21: "I like garfio but we should give it a cooler cranium ... I like its hump figure")
Garfio's humped genome comes from `art/species-variety-1` (copied to `godot/game/data/garfio_hump.json` as a render fixture, read only; not game data). Five craniums, each bone and skinned, jaw opening, same size and place (`skull_scale` part key 1.7, smilodon 1.3, so the skull is the head's centrepiece; the base is buried in the head dome, no rim shows from the side). Strip: `docs/evidence/parts-valley/C/skull-heads/garfio-choices.jpg` (top bone, bottom skinned; first column is today's wolf mouth). Page: top section "Garfio: elige cráneo".
- **Brown hyena (University of Dundee, CC BY): best.** Real mandible with its own condyle; bone-cracker teeth read at game distance. The scan is slightly open at rest, the orbits are hidden by the head dome.
- **Smilodon (ARS 3D HERITAGE, CC BY):** sabre fangs read at once and change the silhouette most, but the scan is broken (crumpled, blotchy surface) and has no mandible: ours (cat) is added, and shows as a dark wedge.
- **Wolf (low-poly set):** clean, sober; 2,500-triangle facets, generated jaw (dark wedge).
- **Cougar, coyote (low-poly set):** readable, thinner than the head; torn jaw edges (hand split).
- **Skinned is worse for all five:** the lower jaw skin is a smooth orange tube and the teeth are loose slivers. Recommendation: hyena in bone, if Garfio takes one.
- Big scans: chunks joined by parent, decimated to 30,000 triangles, then the usual converter (`tools/skulls/big_probe.py` shows the groups, `convert.py` + `specs.json` entries `hyena`, `smilodon`, `wolf`).

## What was built
- `tools/skulls/convert.py` (+ `skullio.py`, `specs.json`, `inventory.py`, `sheet.py`, `viz.py`): Blender-headless converter. Orients the source to the mouth frame, splits the jaw off by geodesic seed competition (boxes per skull in `specs.json`), scales to a cheek width of 1.28 mouth units, puts the join plane at z = 0 and the occlusal plane at y = 0, optional smooth deformations (`--deform length=,cheek=,jaw_depth=`), finds the hinge, builds two skin shells (13-column rings the body weld takes), decimates to two tiers, bakes vertex occlusion and a tooth flag, writes `godot/creature/assets/skulls/<animal>.skull.json` (base64 arrays; `*.json` is already in the export include filter) and a `<animal>.provenance.md`. Credit added to `tools/ship/CREDITS.txt`.
- `godot/creature/skull_head.gd`: loads those files and builds a mouth with the same frame, jaw hook, meta (`jaw`, `look`, `open`, `weld`, `tris`) and sizing (`part_proportions.mouth_r`) as `fauces.gd`. Looks: `sk_<animal>_<bone|skin>`, animals cougar, coyote, beaver, caribou, bighorn, bear; chosen like any look (genome part key `look`, biology `mouth`, or `Fauces.look_override` in tools). Dispatch is one `if` in `creature_parts.gd`, inside the existing `NEW_MOUTH` branch, so with the switch off nothing runs. `Exemplars.NEW_MOUTH` stays false.
- BONE: bare skull + our bone shader (vertex occlusion, enamel tint for teeth) + a skin collar burying the back end. SKINNED: skull trimmed to what the shell does not hide + welded top shell (`weld` meta like the generated mouths) + a lower-jaw skin shell.
- No lower jaw in the file (bighorn): our generated jaw (`fauces.gd`, look horse, low detail) is built at load time, scaled to the skull, its skin loft turned into bone for the BONE treatment.
- Test `godot/creature/tests/skull_heads_test.gd` (216 checks: every animal x bone/skin x tier, triangle budget, finite vertices, jaw hook, weld columns/stations, draw count).

## Per skull (what works, what is wrong)
| Skull | Host | Bone | Skinned |
|---|---|---|---|
| Cougar (09) | Merodeador | Reads as cat at once; jaw opens on the real hinge. Jaw is a ragged fused fragment. | Smooth head, bone slivers show at the muzzle and the nose cap looks like a hook. |
| Coyote (30) | Garfio | Best of six; long muzzle, legible teeth. | Convincing long muzzle profile and jaw skin; teeth are loose slivers; hooked nose cap. |
| Beaver (17) | Cria | Huge incisor says rodent from afar. | Smooth lump with one tooth; the wide skull is not covered well; jaw small and torn. |
| Caribou (15) | Inicial A | Long deer face, empty sockets, very different from the others. Antlers removed by hand. | Blunt wedge head, usable; jaw is a thin strip, rear ramus glued to the cranium. |
| Bear (32) | Rondo | Small against the wide body, nearly hidden. | Round head with no character, mouth hardly visible. |
| Bighorn (14) | Espinodo | Skull and horns are inside the body; only the snout tip shows. No test of the look. Needs a small-headed body. | Same. Generated jaw works mechanically. |

## Deformation test (coyote, beaver)
Longer snout x1.7: good on the coyote (fox/wolf), the beaver loses its incisor. Deeper jaw x1.6: looks forced (torn tooth edge stretches). Wider cheeks x1.4: one side swells more (the source is not symmetric). Strips: `deform-coyote.jpg`, `deform-beaver.jpg`. Only the snout stretch is worth keeping.

## Costs
- Package: 931,000 bytes for six (115-176 KB each, uncompressed base64 json), plus nothing else (no textures).
- Triangles per mouth (test output): high 673-2,230 (budget 2,500), low 456-754 (budget 800). Old generated mouths: 2,088-2,324 high.
- Draw pieces per mouth before merging: 3-4 (old generated mouths 28-48), so draw calls do not rise.
- Look tuner: the sliders (length, width, depth, canines...) do not apply, the shape is the scan; only build-time stretches exist.
- Authoring: each new skull needs hand-set seed boxes for the jaw split, a join value and sometimes drops (antlers); about 30 minutes each once the tooling exists.

## Known defects
Skinned looks leave bone slivers (the trimmed skull and teeth) above the lip; the nose cap is a flat disc and reads as a hook (the last tweak, a shorter cap, was not re-rendered); eyes are not moved to the orbits (they stay where the genome puts them on the body head); the six-creature page renders were made before that tweak (the Garfio section was rendered after it).

## Suites
Mouth switch off, `make -o godot <target>`, extension library copied from `all-fixes`, `build/` copied from `all-fixes`:
| Suite | switch off | `CPORE_NEW_MOUTH=1` |
|---|---|---|
| godot-test | rc 0, M0 4848 checks, 0 failures | rc 0, M0 4880 checks, 0 failures |
| godot-studio-test | rc 0, 944 checks, 0 failures (weld 807, editor pass 300, budget 425) | rc 0, 944 checks, 0 failures |
| godot-nest-edit-test | rc 0, 20 checks, 0 failures (eye test 16) | rc 0, 20 checks, 0 failures |
| godot-play-test | rc 0, 251 checks, 0 failures | rc 0, 251 checks, 0 failures |
| godot-first-quest-e2e | rc 0, 27 checks, 0 failures, tick 7398 hash 842cb0e89089d1c4 | same, same hash |
| skull_heads_test (9 animals x bone/skin x 2 tiers) | n/a | 324 checks, 0 failures |

The first full run (6 animals) predates the Garfio additions (hyena, smilodon, wolf assets, `skull_scale`, TUNE, a devtool key). After them I reran godot-test (off), first-quest-e2e (off and on) and play-test (on) with the same results above; studio and nest-edit were not rerun after the additions. `mesh_hashes.gd` shows the same two stale-fixture diffs (Babosa, Zancuda) as the base commit `integrate/all-fixes`.

## Handoff
- State: converter, loader, six assets, test and page done and committed; switch stays off; not merged.
- Next if the owner wants this: (1) fix the skinned shell front (cap, bone slivers: raise the shell margin and cut `under` faces by shell distance, not by height); (2) pick a host body per skull whose head is not swallowed (bighorn, bear); (3) mandible clean-up (fill the torn tooth edge, add a coronoid/condyle); (4) orbit anchors for eyes; (5) a look-tuner for build-time stretches.
- Not verified: eyes in orbits, the studio/part editor with these looks, the web studio, a release package, play with the looks on in a real session.
