# LEG-1 result: the standard leg `pata`

Branch `art/legs-standard`, with `claude/v0.1-restore` (c2e8b267) merged in. Look-only. Not merged; the owner has not seen it.

## Review of the earlier Codex work (commit 9c7f8ae7)
- **Limits:** none loosened. `tools/eval/looks/legs.json` and `collide-baseline.json` are unchanged. `eval_legs.py` only gained a `standard` config and auto-discovery of `pata` creatures.
- **`probe_legs.gd`:** counts the `FlexorAndSheath` mesh as a toe. Without it the standard foot measured toe width 0. That mesh exists only in this foot; `zanca` results are identical before and after.
- **Tests:** only additions (skeleton/joint/contact fingerprint for 12 creatures, at widths default, .05 and .45).
- **Sim:** not touched. **Other leg types:** `grip()` is used only by `pata`; the new `front` flag is read only by `pata` meshes.
- **Wrong:** the geometry was barely visible on screen (straight thigh, stick shin, step at the knee); it had never been rendered; the "after" scorecard had 1 of 35 cases; no result note.

Kept: the foot (toes forward, flat pads), the `front` flag, the fingerprint test. Replaced: the upper and lower leg meshes.

## What the leg is now (`creature_parts.gd`)
- Own muscle profile for thigh and fore upper arm (deeper than wide), one shared knee ring (0.98 of the knee end radius), calf or forearm, hock or wrist, ankle. 14 sides, 7 in the low tier.
- Stout legs (leg width / shin length from .26 to .42) blend to a smooth column. The muscled profile on Rondo and Espinodo read as stacked knobs.
- Triangles: high 2390 (old 2400), low 602 (old 624).

## `eval_legs --types pata`
- All 12 creatures now pass heel share, foot area, toe angle, toe count, toe width and both triangle budgets (the old leg failed the first three on 11 to 12 of them).
- **Taper (min 3.2) passes** on starter E 3.47, starter D 3.47, Merodeador 3.47, Flyer 3.47, Garfio 3.38.
- **Taper fails** on the stout or small ones: Rondo 1.84, Espinodo 1.84, Espinodo jabalí 1.88, Babosa 1.93, Acechalunas 2.00, starter C 2.83, Cría 3.03. This is a choice: a thin cannon on a short thick leg looked wrong. The rule was written for running legs and was not changed.
- The old leg's "passing" taper on some of these (4.3 to 131388) looks like a probe artefact; not investigated.
- Contact height (walk/run) still fails where it failed before, with equal or lower values (Rondo run 11.03 cm, unchanged).

## Collisions (17 `review:` bodies with `pata`, all motions)
`make eval-collide` **exits 2**: total 22164, baseline 22020.

| body | baseline | main's legs on this merge | now |
|---|---|---|---|
| garfio | 4068 | 4661 | 4659 |
| flyer | 1759 | 1759 | 1784 |

The other 15 are no worse. Garfio's excess is inherited from main. Flyer's +25 (1.4 %) is this change: mostly its wing through the wider upper leg, plus forelegs touching each other and the body. Flyer is not one of the alpha valley's creatures. The baseline was not updated.

## Scorecard
`godot-loco-score`, before and after on the same merge: 618 metrics unchanged, 0 improved, 0 regressed (35 cases, zoo bodies). Summaries in `docs/evidence/loco/score/legsstd-{before,after}/`.

## Suites (final code)
| suite | exit | checks, failures |
|---|---|---|
| godot-test | 0 | 4814, 0 |
| godot-creature-test (run with `make -i`, read per script) | scripts below | |
| · test_creature | | 1646, 0 |
| · test_realism | | 64, 0 |
| · test_radial | fails | 286, 2 (seed:Babosa, seed:Zancuda mesh; same 2 with main's leg files) |
| · test_fit | 0 failures | 14 creatures, 0 fail |
| · test_joint_fold | | 1392, 0 |
| godot-studio-test | 0 | 944/0, 300/0, 807/0, 72000/0, 12002/0, 187817/0, 100/0, 425/0, 58/0, 45/0 |
| godot-play-test | 0 | 251, 0 |
| godot-actions-test | 0 | 555, 0 |
| godot-first-quest-e2e | 0 | 27, 0; tick 7398, hash 842cb0e89089d1c4, replay equal |
| godot-nest-edit-test | 0 | 20/0, 16/0 |
| godot-look-tuner-test | 0 | 718, 0 |

No mesh hash fixture was re-recorded (the only one pins joint level `today`, which keeps the old path).

## Creatures using `pata`
starters/e_first, c_sprawler, d_knuckle; rondo, espinodo, espinodo_jabali, garfio, merodeador, acechalunas, babosa, hatchling, flyer.

## Handoff
- Owner page: `build/parts-review/patas/index.html` (git-ignored). Stills: `docs/evidence/legs/`. Tool: `godot/devtools/tools/legs_std_shots.gd`.
- Weak points: the starter's cannons are still thin, the forelegs most; Merodeador's hind leg is a bit knobby close up; Rondo and Espinodo change little.
- Not verified: the legs inside the island/valley itself (only the preview stage), running and climbing by eye, the low tier by eye, the whole-roster `eval-collide` (random and bank bodies were not run).
- Decide before merge: accept Flyer's +25 and the taper failures on stout legs, or send it back. Garfio's baseline gap needs its own task on main.
