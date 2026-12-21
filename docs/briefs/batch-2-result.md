# batch-2 integration result

Branch `integrate/batch-2` (worktree `cpore-wt/batch-2`). Not merged into main, not pushed. Decision A250 (owner approved the batch and gave corrections).
Contents: `integrate/all-fixes` (main + welded-mouth editor fix + parts round 3) + main's later docs + `tools/look-tuner` + `art/ears` + `art/feet` (merged by the coordinator) + `art/species-variety-1` (round 2) + `fix/spine-vertebrae` + `art/eyes` (merged in that order by me). Tag `batch-2-noeyes` = the branch before the eyes merge (fallback if the eyes must come out).

## Worktree setup (so nobody repeats it)
A worktree has none of the ignored build products. Needed, in this order:
1. `cp -a ../all-fixes/build build` (1.5 GB; C objects, `libcpore.a`, test binaries, the island files). Do NOT copy only a godot-cpp checkout into `build/`.
2. `cp -a ../all-fixes/godot/bin/. godot/bin/` (three files: debug and release `.so`, windows release `.dll`). Valid because `core/` and `godot/extension/` are identical between the branches (`git diff integrate/all-fixes HEAD -- core godot/extension apps bindings` is empty; the eyes/species/spine merges are GDScript only).
3. `mkdir -p godot/.godot && echo 'res://cpore.gdextension' > godot/.godot/extension_list.cfg`, then `godot --headless --audio-driver Dummy --path godot --import` (creates the `.godot` cache and the ignored `*.import` files; Godot also writes new `*.uid` files, which the repo tracks: commit them).
4. Probe before any suite: a script that prints `ClassDB.class_exists("CporeWorld")` must print `true`.
5. Every Godot run through `timeout` and `| head -c 50000000` (my `build/batch-2/run.sh` does this); suites with `make -o godot <target>` (never `make godot`: it runs scons).
`tools/ship/build.sh` rebuilds the extension in a private godot-cpp copy under `build/ship/work` (that is the sanctioned scons use); it took about 3 minutes.

## Merges and conflicts
| merge | conflicts | resolution |
|---|---|---|
| species-variety-1 | `godot/creature/part_proportions.gd` (both sides appended at the end of the file) | kept both (round-3 `FIT` etc. and the `BEAK_*`/`beak_hr` rule). `exemplars.gd`, `creature_parts.gd`, mesh-hash fixture and `.uid` files merged cleanly |
| fix/spine-vertebrae | `creature_view_real.gd` (a comment), `editor_eye_test.gd`, `test_picking_order.gd` (per-eye pick hunks) | all-fixes' per-eye, welded-head version kept in the three hunks; the spine branch's vertebrae code, tests and Makefile lines merged cleanly, so both behaviours exist (anchors/picking follow the welded head end, spine = fixed-size vertebrae dragged as a chain, no blue handles) |
| art/eyes | `godot/creature/creature.gd` (two hunks, around the part-build call) | kept the eye frame/`ctx` block and the extended `_project_skin` list (`tallo`, `eye_stalk`) from eyes, and the ear's placed mount radius `mount_radius(pt)` and `new_ear` from ears. `creature_parts.gd`, `exemplars.gd`, `part_proportions.gd`, `action_rig.gd`, `action_layer.gd`, `tools/eval/looks/` merged cleanly |
No design choice was needed. Test and fixture edits the merge forced (each is a test that encoded a pre-merge fact):
- `bilateral_mesh_hashes.json` (level 0 radial fixture): the four species keys come from the species branch (rondo `ffce9dfc…` → `9514bac6…`, zanco `925392da…` → `8904bb4c…`, espinodo `2e43d8eb…` → `1bb31543…`, garfio `47433587…` → `9197b22e…`). Nothing else re-recorded; the level-0 keys do not see ears, feet or eyes. `seed:Babosa` and `seed:Zancuda` still fail (known, also on main).
- `studio/tests/test_weld.gd`: Espinodo no longer has a welded `fauces` mouth (pincers now), so its baseline moved to `espinodo_jabali` (same hash `a2c519a8…`, the old body); Garfio's head-anchor hash re-recorded `e8a5cac7…` → `894be19e…`. Weld checks 807/0 as on all-fixes.
- `devtools/look_tuner/tests/look_tuner_test.gd`: the "repeats the built-in values" file now says Garfio cresta scale 0.8 (SP-1's value; was 2.1).
- `creature/tests/test_creature.gd`: the "root on the skin" check skips the new ear (it is placed by `_ear_place`, not at the gene's anchor).
- `studio/tests/test_picking_order.gd`: pressing the first or last vertebra starts an *end* drag by design; with the welded mouth the last vertebra is uncovered and was picked by the test, which expected `node`. Now it expects `end` there.
- `actions/test/run_tests.gd`: the eat-approach check gets 1 cm slack when the mouth already rests within 0.8 m of the food. Garfio's new hunched body with the welded mouth rests at 0.675 m and the head arc ends 3 mm further (0.6753 → 0.6787 m). Behaviour not changed; the check was marginal for every body (Merodeador passes by 3 mm).
- `tools/eval/looks/eye_positions_base.json`: four species re-recorded (below).

## Owner's choices (A250) in the merged result
- Zanco: new biped body and fitted beak (`SPECIES_LOOK["Zanco"]["pico"]["fit"]`). Espinodo: flat pincer design as `espinodo` (look-only motion fix from the species branch); the old boar-headed one is `espinodo_jabali.json`, draw-only, in no table. Garfio: humped body, head unchanged. Rondo: the "fixed" round 2 (main's legs and gait, 729 kg, sunk head).
- No rule changed: Espinodo's slower speed and the smaller starter are NOT applied. `git diff integrate/all-fixes HEAD` over `core/`, `godot/locomotion/`, `godot/extension/` is empty. First-quest hash holds (below).

## Ears: Zanco and Atalaya
- **Zanco has no ear any more**: the owner-approved SP-1 body removed them. Nothing to fix; it is listed in the old-ear switch anyway.
- **Atalaya**: rendered old | new-as-merged and four tries, side/front/three-quarter (`docs/evidence/merge/batch-2/atalaya-ears-old-new.jpg`, `…-pitch-tries.jpg`, `…-looks-tries.jpg`). The new ear is built on the head's own "up", which on the vertical neck points backward, so it lies back as a thin plate. Tries: blending that up towards world up by .5 / .8 / 1.0 (still a blade seen edge-on from the front, a wedge from the side) and forcing the `round`, `small` and `leaf` looks at blend .8 (`leaf` reads as a bat ear from the front and a big wedge from the side; `round` and `small` are small flaps stuck to the cheek). None clearly beats the old ears, which read as tall alert ears from every view. **Result: Atalaya (and Zanco) keep the OLD ear.** Switch: `Oreja.OLD_FOR_NAMED` (default true) and `Oreja.OLD_NAMES = ["Atalaya", "Zanco"]` in `godot/creature/oreja.gd`; `Oreja.is_new(name)` is read in `creature.gd` (3 places) and `creature_parts.gd`. Set it false to give them the new ear. The pitch-blend code was removed again (not kept). `devtools/tools/orejas.gd` has a job key `named_old` (default false: "new" pictures show the new ear).
- Atalaya's meshes are identical to integrate/all-fixes' on the old ear, except the eyes (eyes merge).

## Feet: the cheetah-type foot
There are two: `zanca` foot form B `"paw"` (the page's "B · zarpa de guepardo", `foot_form` in `zanca_leg.gd`) and the older `leg_sprinter` form 2 (cheetah, chosen by `seed % 3`). No genome in `godot/game/data`, `godot/data/creatures`, starters or tests carries `foot_form: "paw"`; `leg_sprinter` is carried by no species (it is offered by the studio's part list, and a built creature with it would get the cheetah foot on 1 seed in 3). Now off by default, code kept: `ZancaLeg.PAW_ON = false` (a `paw` request wears the ratite foot; tools' `form_override` still forces it) and `LegSprinter.CHEETAH_ON = false` (a seed that would pick the cheetah wears the ostrich foot). The Corredor (`b_runner`, `zanca`) uses form A (ratite). `tools/eval/eval_legs.py --configs ratite`: new config fails: none. **Follow-up (not done): polish the edges of the cheetah foot** ("careful on the edges").

## Eyes (art/eyes) merged
Merged last; not blocked. Eye position guard `tools/eval/eye_position_guard.py --run`: after the merge it failed exactly on the four species whose bodies SP-1 changed (both mouth modes), the other nine creatures passed. I looked at the eyes of the four species, the starter and Merodeador at rest and blinking, front and three-quarter (`docs/evidence/merge/batch-2/eyes-cast.jpg`): every eye sits in its socket, none floats or is buried, pairs are symmetric (Zanco's stalk tips carry the eyes and close to a lid). Then re-recorded only those four, both switches, globe centre x/y/z in metres (old → new, left eye; the right is mirrored):
| creature | old | new |
|---|---|---|
| rondo | (-0.195, 0.999, 1.026) | (-0.188, 0.800, 0.799) |
| zanco | (-0.286, 3.266, 0.730) | (-0.292, 4.250, 0.706) |
| espinodo | (-0.203, 0.801, 0.989) | (-0.180, 0.704, 0.858) |
| garfio (skulls off) | (-0.124, 1.188, 0.456) | (-0.218, 1.045, 0.605) |
| garfio (skulls on) | (-0.120, 1.202, 0.472) | (-0.206, 1.016, 0.630) |
Guard after re-record: `eye position guard: ok (13 creatures, both switches)`. Known and accepted (from the eyes brief, unchanged): `clearance` fails for Garfio, Merodeador and Inicial A; Garfio `front` and low-tier `symmetry`; Inicial C faceted patch behind the eye. `ojos.gd` `round2` got a third state `blink` (lids closed) for the sheet.

## Suites on the final tree (exit code; "checks, failures" line). OFF = default, ON = `CPORE_NEW_MOUTH=1`
| target | OFF | ON |
|---|---|---|
| godot-test | 0; 4824 checks, 0 failures | 0; 4856, 0 |
| godot-studio-test | 0; studio 944, editor pass 300, weld 807, spine chain 72000, vertebrae 12002, spine-v 187817, picking order 100, budget 425, bar names 58, all 0 failures | 0; identical numbers |
| godot-nest-edit-test | 0; 20 + 16 (eye), 0 | 0; 20 + 16, 0 |
| godot-editor-exit-test | 0; exit 37, owner case 10, monkey 60290 inputs / 444 sessions / worst 4 Esc, skip 62, all 0 | 0; monkey 60295 / 445 / 4 Esc, 0 |
| godot-play-test | 0; 251, 0 | 0; 251, 0 |
| godot-actions-test | 0; 555, 0 | 0; 555, 0 |
| godot-look-tuner-test | 0; 718, 0 | 0; 718, 0 |
| godot-first-quest-e2e | 0; 27, 0; tick 7398 hash `842cb0e89089d1c4` | 0; 27, 0; same hash |
| godot-alpha-release-test | 0; 32, 0 | 0; 32, 0 |
| godot-creature-test | **2**; 1598 checks, 114 failures | **2**; 1598, 115 |
Picking order is 100 checks here (the spine branch's brief said 88; the all-fixes per-eye checks add the rest). "nest_edit refused: code -11" lines appear in the monkey test, as expected.
Once, mouth switch off: `make -o godot -k test` rc 0 (98178 checks 0 failed; 973122 checks 0 failures; routes 294/294 reached); `make proof` rc 0, "PROOF OK" (editor-screen-tie 48/0, editor-states-tie 185/0, skip tests 62/0, seeded old rules fail as designed); `make eval-notes` rc 0, "EVAL-NOTES OK (4 pass, 0 fail, 0 skipped)". Validators: `eye_position_guard.py --run` ok; `eval_legs.py --configs ratite` rc 0, new configs fail: none; `eval_ears.py --tag b2 --allow-fail` rc 0, draws: "creatures with more merged draws than before: 0" (its E-rule failures: E3 4/36, E4 4/36, E5 18/36, E6 4/36, E7 4/36, E8 4/36, E9 14/36, E10 4/36, E11 2/18, E12 2/36; the 4/36-type counts are Atalaya and Zanco rows, which now wear the old ear; E9 (ear vs other head parts) went from 6 to 14 of 36 with the eyes' new sockets and brows: not looked into). Nothing was rerun because of load.

**Failures versus integrate/all-fixes.** `godot-creature-test` fails on integrate/all-fixes too: I ran `test_creature.gd` on an export of that branch (with the fixtures): 114 failures OFF, 116 ON. On main it is 0 failures. The batch-2 failure sets are identical to all-fixes' (OFF 114 = 114; ON 115 ≤ 116), so none is new. They are "zanca foot on the ground at rest (y = -0.0129 / -0.0326)" and `leg_*`/`foot_*` rows from `v4-glb-parts.json` (feet about 1 to 3 cm below the ground at rest), plus one "fauces root on the skin (0.58)" ON. Introduced between main and all-fixes (round 3 foot scale is my suspect; not bisected). **The coordinator should know: all-fixes has this regression and `make godot-creature-test` stops at its first failing script, so radial/fit/joint-fold after it did not run in this target;** `test_radial` alone: 286 checks, 2 failures (Babosa, Zancuda, known); `test_fit`: "3 of 14 creatures fail" on both all-fixes and batch-2.
Not new either: the two radial failures. Look-tuner, ears and eyes suites are new in this tree and pass.

## Draw calls and mesh hashes
`godot/creature/tools/batch_audit.gd` (hash of every built mesh and merged draw calls, both tiers, 66 genome files: game species, starters, canon) on integrate/all-fixes vs batch-2: files `docs/evidence/merge/batch-2/audit_all_fixes.txt`, `audit_batch2.txt`. **No creature has more draw calls than on all-fixes** (high and low tier): 25 changed, all down (e.g. zanco 39 → 18, espinodo 80 → 63, rondo 50 → 41, garfio 55 → 52, a_grazer 48 → 44; most others −5 from the eyes). Before the eyes merge Garfio was 56 (+1, the four bristle `cresta` with sway); the eyes' −4 takes it to 52.
Hash changed versus all-fixes (everything that changed is explained by a merged branch; all are look-only): the four valley species ← species-1 (+ ears for Rondo, feet for Rondo/Espinodo/Garfio, eyes for all); starters a_grazer, b_runner (ears; b_runner also zanca feet), c_sprawler, d_knuckle, e_first (pata feet), hatchling, flyer, merodeador (pata feet), babosa, acechalunas (pata + ears); canon aceitera, cierzo, tejedora (zanca feet), hondero (ears + feet), lanudo, odrero, saltarroca (ears), trampero, vinagron (pata); and every creature with an eye through art/eyes. Unchanged on all branches: brujula, corona, cuarteta, canon/globo, canon/tragarenas (no eyes, ears or zanca/pata). The sim hashes (first-quest e2e, ship check) did not move.

## Packages (`tools/ship/build.sh`, exit 0, built from `9f53f6dc`; superseded zips of this worktree were replaced by the script)
Folder `build/ship/`.
| package | zip SHA-256 |
|---|---|
| `primigenia-linux.zip` (142,741,330 B) | `f7be6560b13281c99c2c3d0125c9c57401a937f5381a221fbb603df4b9a5f831` |
| `primigenia-linux-bocas.zip` (142,741,561 B, new mouths via `new_mouth.txt`) | `b1069661c7920615de2e8f1862a3707a37e470708144f31f87a95cf6dd463218` |
| `primigenia-windows.zip` (152,388,091 B; mingw was installed, so it was built; not run) | `134877044fd2e9d8989a111aa60cbee511601f7f54c05804ba3c26926e9aaa5b` |
Self-check (headless, software GL, scratch `XDG_DATA_HOME`), both Linux packages exit 0:
`SHIP_CHECK_LOOK new_mouth=false` (linux) and `new_mouth=true` (bocas); both `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39` (identical to all-fixes' packages). Export logs: 0 ERROR lines.

## Evidence
- `docs/evidence/merge/batch-2/cast.jpg`: top: side view of the four species, starter, Corredor, Atalaya, Acechalunas at one camera (Atalaya, much taller, is shot with the camera 30 m away instead of 11 m); middle: three-quarter whole body (feet visible); bottom: three-quarter head close-ups (ears, eyes). Species at their game scales (.8/.75/.65/1.0/.8). Zanco shows no ear (none in its genome).
- `docs/evidence/merge/batch-2/eyes-cast.jpg`: eyes of Rondo, Zanco, Espinodo, Garfio, starter (Inicial E), Merodeador at rest and blinking, front and three-quarter.
- `build/batch-2/valle.mp4` (not committed): 20 s, 4 x 5 s, the four species walking on the zoo course with the real rig and species scales (`sp1_walk.gd`, camera 0.9). Frames deleted.
- Tools added: `godot/creature/tools/batch_audit.gd`, `batch_cast.gd`; scripts and logs in `build/batch-2/` (git-ignored).

## Not verified
- No GPU, no real window, no real mouse; all renders software GL. The packages were not played; the Windows package was not run; the bocas package's real-play path is covered by the ON suites only.
- Low-tier look by eye (cast sheet is high tier only). Species walking at a gallop/run, on slopes, in fights.
- The cause of the 114 `godot-creature-test` failures on all-fixes (not bisected) and the 14/36 ear-vs-head collisions after the eyes.
- Interaction of the new spine vertebrae with welded mouth beyond the tests (no clip).
- Cheetah foot edge polish: not attempted.

## Handoff
- State: done and committed on `integrate/batch-2` (clean tree). Nothing running. Not merged into main, not pushed.
- If the eyes must come out: `git reset --hard batch-2-noeyes` on a copy of the branch loses nothing else, but the suites in the table were run on the full tree. An earlier pass on the noeyes tree (logs in `build/batch-2/logs-noeyes/`, partly interrupted) had the same results except three tests I then fixed (look-tuner Garfio value, picking order end vertebra, Garfio eat with the new mouth ON).
- Next: owner decisions on Garfio's head, Espinodo speed, starter size (A250); follow-ups: cheetah foot edges, `godot-creature-test` regression on all-fixes (zanca feet below ground, `fauces` root), ear E9 collisions, Inicial C eye seam.
- Next free ids: unchanged (no event id, no snapshot).
