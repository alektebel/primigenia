# Ears (`oreja`): result

Branch `art/ears` (from `integrate/all-fixes` 202946e6). Owner 2026-12-21: "take care of the ears better, in order to not have them just like two flaps". Look only; the part keeps `{"sing": 1, "p": ["size"]}` and the sim reads nothing new.

## What changed
- `godot/creature/oreja.gd` (new ear, switch `NEW`): one loft from a skirt under the skin to the tip. Root round and welded onto the head (positions and normals follow the head ring), then a cupped lens with a rolled rim, 0-2 inside folds, the ear opening as a dark pit, an edge notch and slight irregularity. Two meshes per ear (outer skin, inner), same as before, so merged draws do not grow.
- `godot/creature/shaders/ear_inner.gdshader`: inner colour pale -> mid -> deep by depth, from the creature's own palette (`mats.skin` cA/cB/cC), light translucency.
- `godot/creature/ear_looks.gd`: the family (round, pointed, long, leaf, small, droop, tufted) with safe ranges per parameter, `BY_NAME` per creature with the reason, `DEFAULT = round` (nest-built creatures). Lengths are in head diameters, clamped per look (`len_lo`..`len_hi`, moved by the `size` gene).
- `godot/creature/creature.gd`: `_ear_place` (placement: upper back quarter of the skull, `t <= .895`, clearance against eyes, horns, crest and the other ear; slides back first, then inward); the ear is handed the true up/forward of the spine frame.
- `godot/actions/action_rig.gd`: `_ear` idle life (slow swivel, independent flicks per ear, fold back when running, flat when hurt/tremble, perk with `display`). Cheap: one rotation per ear per frame.
- Tools: `godot/creature/tools/ear_probe.gd` (headless measurements), `ear_guard.gd` (mesh hashes), `godot/devtools/tools/orejas.gd` (renders), `tools/eval/looks/ears.json` + `tools/eval/eval_ears.py` (rules), `tools/media/orejas.py` (page).

## Page and evidence
`build/parts-review/orejas/index.html` (Spanish; not committed, `python3 tools/media/orejas.py run --workers 2` rebuilds it, about 90 min under load). Contact sheets in `docs/evidence/parts-all/orejas/` (JPG).

## Rules (ears.json, starting values; old ears vs new, 68 ear rows = 10 creatures + family, both tiers)
| rule | old | new |
|---|---|---|
| E1 thickness | ok | ok |
| E2 closed solid | ok | ok |
| E3 cupped | FAIL 68/68 | ok |
| E4 root welded (gap) | FAIL 4/68 | ok |
| E5 skin runs on (normals at the root) | FAIL 68/68 | **FAIL 40/68** |
| E6 inner colour near palette | FAIL 4/68 | ok |
| E7 inner lighter than skin | FAIL 20/68 | ok |
| E8 length per look | FAIL 24/68 | ok |
| E9 no intersection with other head parts | FAIL 13/68 | **FAIL 6/68** (low tier: Hondero, Lanudo, Saltarroca, 3-5% of edges) |
| E10 not an ellipse (front silhouette IoU) | FAIL 68/68 | ok |
| E11 symmetry | FAIL 34/34 | ok |
| E12 tris per ear | FAIL 34/68 | ok |

The "two flaps" rules are E3 and E10: the old ears fail both on every row, the new pass. E1/E2 were relaxed after the first run (thin tips and a two-layer rim made them fail unfairly; the first thresholds were mine and unfounded). E5 stays failing: the root rings take a cylinder's normals from the head ring radius, and on heads that are not cylinders (Zanco, Atalaya, long snouts) the mean |dot| with the real head is .3-.8 against a .8 floor. A visible seam was not seen in the renders, but it is not welded to the true mesh normal.

## Triangles and draws
Per ear <= 2,500 high / 800 low. Per creature high +160 (two ears) to +720 (tufted Hondero with strands) tris; low tier -1,800 to -2,000 (the old low tier was larger than the new). Merged draw calls per creature unchanged for all 20 creature rows (0 above before). Family 9,620 -> 9,780 high; 6,860 -> 4,836 low.

## Guards
- Earless creatures byte-identical: `ear_guard.gd` hashes of every built mesh, base vs branch, all 22 creatures with `ears=0` identical (garfio and aceitera differed only when comparing across two worktrees; with the base `creature.gd`/`creature_parts.gd` put into this worktree the hashes are identical to the branch, so the difference was the worktree, not the code).
- `make godot-first-quest-e2e` ends `hash=842cb0e89089d1c4`.
- Suites (run with `make -o godot`, no scons): `godot-test` exit 0 (1,435 lines; "M0 tests: 4,850 checks, 0 failures"; the 12 `!is_inside_tree` lines come from test_camera, not ears), `godot-studio-test` exit 0 (944 + 300 + 807 + 54,000 + 43 + 425 + 58 + 45 checks, 0 failures), `godot-nest-edit-test` exit 0 (20 + 16 checks, 0 failures), `godot-play-test` exit 0 (251 checks, 0 failures), first-quest e2e exit 0.

## Species table (reasons in `ear_looks.gd`)
Rondo small, Zanco long, Acechalunas leaf, Starter A round, Starter B pointed, Atalaya pointed, Hondero tufted, Lanudo droop, Odrero leaf, Saltarroca round; anything else `round`.

## Not done or not verified
- **Singing / listening perk: not wired.** No action channel for it exists (`ActionRig.apply_parts` has only `still`, `display`, `tremble`, `time` usable for ears); it needs a new channel.
- **Atalaya and Zanco (raised neck): weak.** The ear is built upright relative to the head, then the neck pose tilts it back, so it reads as a thin side blade. Needs the ear to know the head pitch (not available at build time).
- **Droop** reads as a hanging flap from the side, like a round ear from the front: the weakest look.
- `CPORE_NEW_MOUTH=1` collision: checked only by the probe (E9 includes the skull mouth), not by eye on every creature.
- Low-tier look checked by the probe and the guard only, not by eye on all creatures.
- Sing/listen, cheek/ear clearance with the new mouth cheek on all species, and the `.uid` housekeeping are not covered. A generic `tools/eval/eval_looks.py` exists only in the `mouth-teeth` worktree (uncommitted); `eval_ears.py` is a private runner for the same `ears.json`. Move to the generic one when it lands.
- All numbers are starting values judged by eye; the tracker test that checks them does not exist yet.

## Handoff
- State: done, committed on `art/ears`; nothing in flight. Not merged, not pushed.
- Rebuild the page: `python3 tools/media/orejas.py run --workers 2`, then `python3 tools/media/orejas.py page` (per-look and per-creature lines are in `tools/media/orejas_lines.json`).
- Re-run rules: `python3 tools/eval/eval_ears.py --tag x --family --allow-fail` (about 12 min; writes `build/eval-looks/ears-x.json`).
- Re-run guard: `godot --headless --script res://creature/tools/ear_guard.gd` on base and branch, diff the `ears=0` lines.
- Next: tracker test for ears; fix E5 with the real head normal; head pitch for raised-neck creatures; sing/listen channel.
- Build dir caveat: this worktree's `godot/bin` and `build/` are copies from `all-fixes` (no scons).
