# Feet: a real cursorial leg and foot for `zanca` (Corredor), Reptante toe edges

Branch `art/feet` (from `integrate/all-fixes` 202946e6). Not merged, not pushed. Look only: chain joints, speed, grip and the C sim are untouched.

## Handoff
- Done: new `zanca` lower leg and three foot forms (A ratite default, B paw, C hoof), selectable look-only by part key `foot_form` ("ratite"|"paw"|"hoof") or `ZancaLeg.form_override`; `pata` (Reptante) toe edges; probe, rules, page, suites.
- Not done: toe spread and heel spring (would add animated hooks = draw calls); `pezuna` and `leg_sprinter` redo (see below); no variant is scan-based.
- Nothing running. Page: `build/parts-review/patas/index.html` (not committed; rebuild with `python3 tools/media/patas.py run` then `page`; text from `tools/media/patas_notes.py`).

## What changed
- `godot/creature/zanca_leg.gd` (new): drumstick thigh (via `_upper_limb(..., drum)` in `creature_parts.gd`), calf, Achilles cord to a raised heel, light long cannon with scutes (high tier), feet A/B/C. Foot size = AREA_K[form] x S^2 (S = cube root of body volume per leg; K from ostrich .14, emu .12, cheetah .074, greyhound .078, pronghorn .074, gazelle .058). Shin, heel, tendon and scutes are one mesh (draw calls).
- `creature_leg_chain.gd`: `toe_out` (.05 for zanca, .18 default) and a heel-off pitch cap so the toe tip does not dig in (visual placement only).
- `exemplars.gd`: new `grip()` for `pata` (smooth toe loft, skin sheath + cuticle ring so the claw grows out of a nail bed, soft webs between toe bases, more sides); `_grip_old()` keeps the old code (`GRIP_OLD`, env `PATA_OLD=1`) for before|after.
- Tools: `godot/devtools/tools/patas.gd`, `tools/media/patas.py`, `tools/media/patas_notes.py`, `godot/creature/tools/probe_legs.gd`, `part_hashes.gd`, `tools/eval/eval_legs.py` + `tools/eval/looks/legs.json`. `creature/tests/test_joint_fold.gd` now finds the zanca lower leg by its mesh name (`Shin`, 12 sides, ball first) instead of by index.

## Recommendation
**A, ratite (emu/rhea) for the Corredor.** It is a biped with a long neck and tail: all weight on two feet, so it needs the widest sole per foot (K .12 vs .075 paw, .062 hoof) and bird toes match its body plan. B and C read as quadruped feet on it.

## Rules, old vs new (Corredor; Zanco the same pattern; `build/eval-looks/legs-final.json`)
| rule | old | ratite | paw | hoof |
|---|---|---|---|---|
| taper (thigh/cannon girth >= 3.2, stick) | FAIL 1.99 | 4.4 | 4.4 | 4.4 |
| heel share .2-.5 | FAIL .047 | .33 | .33 | .33 |
| sole area / S^2 .04-.18 (twig foot) | FAIL 0 | .119 | .075 | .062 |
| toe count 2-4 | 3 | 3 | 4 | 2 |
| toe thickness >= .5 w | FAIL .35 | .62 | .60 | .73 |
| toe angle <= 25 deg | FAIL 44.7 | 18.3 | 5.9 | 5.2 |
| triangles per leg high <= 2500 | 1390 | 2241 | 2225 | 1809 |
| triangles low <= 800 | FAIL 966 | 745 | 783 | 679 |
| foot within 1 cm of ground, walk and run (flat and 12 % slope) | run FAIL 1.42 cm | <= .67 mm... see json (max .665 in the column's unit, below 1) | ok | ok |
| slip while planted <= 2 cm | ok | ok (<.03 cm) | ok | ok |
Old fails: taper, heel share, foot area, toe width, toe angle, triangles low, contact run. New: none. Zanco values are in the json (taper 4.13, heel .23).

## Draw calls and meshes
- Draw calls (merged creature, `probe_legs.gd`): Corredor starter 42 -> 42, Zanco 39 -> 39 (high and low). `pata` creatures 50 -> 50.
- Triangles per leg part: see table. `pata`: 2168 -> 2399 high, 669 -> 624 low (limits 2500/800).
- Mesh hashes (`creature/tools/part_hashes.gd`, all 17 creatures, before 202946e6 vs after): the 4 creatures with no `zanca` and no `pata` are byte-identical; the 13 that differ all carry `zanca` or `pata` (`docs/evidence/parts-all/patas/hashes-*.txt`).
- `pata` proportions (Reptante, Rondo, Garfio, Nudillos): foot length/w 4.18->4.10, 4.51->4.42, 4.11->4.06, 3.79->3.77; width +-1.5 %, height equal, toe angle +-.5 deg.

## Suites (this worktree, software GL)
`make godot-test` rc 0, 4994 checks, 0 failures. `godot-studio-test` rc 0 (picking 43, budget 425, bar names 58, validator 45 files, all 0 failures). `godot-nest-edit-test` rc 0 (20 + 16 checks, 0 failures). `godot-play-test` rc 0 (251 checks, 0 failures). `godot-first-quest-e2e` rc 0, both runs end `tick=7398 hash=842cb0e89089d1c4`, replay equal. `creature/tests/test_joint_fold.gd`: 1392 checks, 0 failures (after the test edit and a knee-ring fix; with the unedited test it failed 30 because it assumes the lower tube is mesh 0). `make movement-eval-quick` rc 0 (455 cases, 83 % with some broken check; no baseline run, so no before/after comparison: not verified). Order caveat: the first four suites ran while I was still changing the zanca mesh grouping and knee ring (look-only; the second e2e/hash does not depend on meshes), so a final rerun of `godot-test` after merge is advised.

## Where it still looks wrong (per variant / creature)
- A ratite: best of three; from the front the cannon is thin under a big foot; nails show keratin stripes; no toe spread.
- B paw: reads as a cat glove on a long leg; claws vanish at game distance; per-toe pads dropped in the low tier.
- C hoof: clean from the side, but heavy black boots up close; dewclaws barely visible; low-tier sole is an 8-sided wall.
- Corredor: thigh cannot grow beyond 1.6 x knee end (fit limit); a faint hock lump where calf meets cannon.
- Zanco: still a stilt, leg width is fixed by the torso ratio.
- Reptante/Rondo: claws still slightly faceted close up; webs barely visible from above; red pad still a flat disc.

## Redo list (not done)
- `pezuna`: taper 2.19 and heel share .066 fail the new rules, no toes: lean cannon, raised hock, cloven toes with the same builder.
- `leg_sprinter`: no species carries it and the probe could not build one; judged by code only: hock+spur and a tiny foot, would take the zanca builder.
- Zanco stilts: needs a leg-width rule, not a foot.

## Scans
`~/Desarrollo/cpore-refs/scans/limbs/` held (at 18:45) moa foot (CC BY), allosaurus, megatherium and thescelosaur claws, velociraptor claw replica, mammoth metapodial; no `SOURCES.md` yet. All are bone scans, none of a soft foot or hoof. I inspected the moa foot only (axes and sections) and did **not** build from it. **No variant is scan-based**; all are built from measured proportions. No credit line added to `tools/ship/CREDITS.txt` because nothing from a scan is in the repo.
