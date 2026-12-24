# Result: mouth v3, stage 0 (skull first, cat look on Merodeador)

Branch `art/mouth-teeth`. Nothing merged or pushed. Page: `build/parts-review/boca-v3/index.html` (not committed; `build/`). Stills: `docs/evidence/parts-valley/C/v3/`.

**Does skull-first work? Yes for the defects it was meant to remove, not yet for beauty.** Teeth rooted on the bone's alveolar edge cross no skin triangle at 12 openings (v2: 10,001 crossing pairs, 24/24 openings fail); the body-to-mouth seam is closed; the jaw is a real bone and the cheek stretches. The head still reads as a big dome over a small low muzzle, and the open lower jaw is too thin.

## Numbers
| Rule | v3 | Limit |
|---|---|---|
| P1 extended (`tools/eval/eval_pierce3.py`, teeth vs ALL head skin incl. body head triangles skinned with the jaw bone, 12 openings 0..full gape, high+low) | **0 crossing pairs, 0/24 fail**; v2: 24/24 fail, 10,001 pairs | 0 |
| J3 ramus height / J4 ramus width / J6 coronoid | .495 / .318 / .429 (ok) | .402-.615 / .241-.346 / .338-.476 |
| **J5 ramus angle** | **83 deg, FAILS by 0.2 deg** (the measuring code rounds to whole degrees; a 40-run sweep of the five bone parameters never reached 82) | 58.65-82.8 |
| J10 span / J11 V angle | .47 / 23 (ok) | .399-.667 / 22.95-34.5 |
| L1 teeth outside closed lips | 0 (14 canine vertices in the declared window, high) | 0 |
| S1 open edges body+mouth | **0** (main's old mouth 22, v2 36) | 0 |
| S2 pattern jump at the join (UV per metre, max over median) | 1.50 high, 1.37 low (median 1.0; old and v2 1.21) | threshold I set: <= 1.6 x median (starting value, nothing older to cite) |
| Triangles, mouth incl. head-skin delta | high 1,768 (teeth+tongue+nose+throat 1,100, lining 378, head skin +290 = 554 added - 264 old cap dropped); low 682 (470, 186, +26) | 2,500 / 800 |
| Draw calls, Merodeador | **125** (main 124, v2 131 high / 122 low) | at most today's: **fails by 1** |
| Eyes, horn: displacement | 0.000 m (anchors use the ideal surface, `_weld_half` is not set) | unchanged |
| Head growth per axis (owner A251.1: up to +20 %) | width 0 %, top 0 %, chin +2.4 % (1.2 cm), length 0 % | <= +20 % |

The felid mandible was **not measured**: the lion skull has no lower jaw, cougar/bobcat/lynx are fused skull+jaw meshes. The mandible numbers are the carnivore range (hyena), as are the J-rule limits; felid cranium proportions were read by eye from the lion sheet (credited in `tools/ship/CREDITS.txt`). The bone mandible is construction geometry built from the same tables, so J3-J6 measure my construction against the range, not an independent animal.

## Suites
Switches off: mesh hash total 1480494132 (unchanged); first-quest tick 7398 hash 842cb0e89089d1c4 (exit 0); `godot-test`, `godot-studio-test`, `godot-nest-edit-test`, `godot-play-test`, `godot-actions-test` all exit 0.

Both switches on: first-quest exit 0 same hash; `godot-test` 0; `godot-nest-edit-test` 0; `godot-play-test` 0 (251/0). Failing:
- `godot-studio-test` exit 2: `test_editor_pass` "Merodeador: the pick maps back to the clicked head point (worst 0.209 m)": the editor's head pick projects onto the old cap; the v3 snout is new vertices it cannot map. `make` stops there, so I ran `test_weld` alone: 6 failures (cache separates mouths, exact last vertex, signed pick round trip, mount distances): it tests the old weld (`_weld_half`), which v3 does not set on purpose.
- `godot-actions-test` exit 2 with 1 failure: "jaw.open = 1 sets the fauces jaw to 0.51 (0.700)": identical with `CPORE_NEW_MOUTH=1` alone (v2), so not from v3 (cat gape is .7, test expects .51).
With the jaw bone first included the actions suite had 3 more failures (bite and roar bone speed 30-40 rad/s > 25): contained by making `ActionRig`'s harness `bone_rotations()` skip the jaw bone.

## What the jaw bone broke, and containment
Every place that assumes all bones are spine bones:
- `actions/action_body_map.gd` `_build`: `head_chain = range(front+1, n)` took the jaw as a head-chain bone. Patched to skip `jaw_bone`.
- `locomotion/loco_rig_adapter.gd` `_bend_spine` loop over all bones would overwrite the jaw pose each frame. Patched to skip it. `_stabilise_head` (`for b in range(hb, nb)`, `tip = nb-1`): safe because `spine_bones` exists, jaw index is last but `tip` uses `spine_bones`; the `range(hb, nb)` adds pitch to the jaw's slot of an array that is then never applied.
- `actions/test/harness.gd` `bone_rotations()` counted the jaw in spine speed limits. Patched.
- Reviewed, no change needed: `creature.gd reset_spine_pose` (closed jaw is rest pose), `pipeline_warmup.gd:156`, `hatch_anim.gd:656` (all bones, includes jaw harmlessly), `studio/creature_view_real.gd weld_pick`, `creature/tools/mesh_hashes.gd` (off: no jaw bone, hashes unchanged).
- Not fixed (v3 only): studio head pick (`test_editor_pass`) and `test_weld`.

## Frank look at the stills
At game distance and closed, v3 reads as a cat mouth: straight lip line, upper canines hanging outside the lower lip through the window, patterned skin running over the face with no seam. It is better than v2 (canines through the cheek) and more believable than main's flat-jawed mouth. It is still not good looking: the muzzle is short, low and small under a huge dome (the owner-liked cranium was not touched; the allowed growth was not used), the mouth line is a hard thin black slit, open the lower jaw is a thin flap like a beak, and the throat is a flat black slab. Teeth are small and thin for a big cat. It is not worse than the current mouth, so no kill criterion triggered.

## Handoff
- State: all committed on `art/mouth-teeth` (WIP commits). Run: `CPORE_NEW_MOUTH=1 MOUTH_V3=1`. Tools: `eval_pierce3.py --mode v2|v3`, `eval_jaw.py --v3`, `creature/tools/v3_metrics.gd`, `v3_shots.gd`, `jaw_dump3.gd`, `pierce_dump3.gd`; `craneo.gd` has `_tune("NAME", default)` env overrides (V3_COR, V3_SIG, V3_DEP, V3_EXT, V3_FLR, V3_GON) used for the J-rule sweep (scripts in `build/v3/`).
- Open: J5 (83 vs 82.8), draws (+1 vs main), studio pick and `test_weld` with v3 on, felid mandible measurement.
- Stage 1 plan changes: (1) use the owner's growth allowance now: widen and deepen the cheek and jaw hull (jowls) so the dome stops dominating, lengthen the muzzle; (2) the lower jaw needs volume behind the chin (mandible body fuller, the flap is the flesh hull following the thin bone offset); (3) merge teeth into two meshes (upper on the head, lower on the jaw) to cut about 22 draws, keeping per-tooth ids as metadata for the tests; (4) the lining needs a throat that tapers (not a sphere) and a softer lip line; (5) the editor pick and the weld test must learn the loft (map clicks onto the station loft, not the old cap); (6) the first loft step must not be a sliver (done: half-linear spacing) and the lip chord needs the shared midpoint vertex (done); (7) measure a felid mandible (needs a model with a separate lower jaw); (8) the plan's "teeth cheek range" must stay in front of the commissure: the cat's cheek teeth I placed only at z>=.06 because the tube has no cavity behind it.
