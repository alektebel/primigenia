# Eyes: fix round (sleepy lids, moved eyes) · PART-1

Branch `art/eyes`. Page: `build/parts-review/ojos/index.html`, top section "Segunda ronda" (antes | Codex | ahora, front and three-quarter, rest and alert; sheets in `docs/evidence/parts-all/ojos/ronda2-<creature>.jpg`).

## 1. Sleepy eyes: fixed
At rest the lids covered 50 %. Now the upper margin sits at the top of the iris and the lower margin at its bottom edge (`REST_TOP = REST_BOTTOM = .84` globe radii, IRIS = .84): **16 % covered**, same for every kind (a heavy brow is the socket's brow ridge, not a lower lid). Alert adds `ALERT_OPEN = .10` per margin (94 % open). Blink, hit and the lid blend shapes are untouched; closed pose still passes `leaks` and `seam` on all 52 cases. I did not add a separate "squint" pose: a partial `lids` value in ActionRig is already that.
Rule `cover` rewritten to 10-25 %, `alert` to 88-98 %, with `source` fields in `tools/eval/looks/eyes.json`. Honest status of the source: the 10-25 % is the coordinator's brief; the anatomy behind the shape (upper margin 1-2 mm below the top of a ~10.5-11 mm cornea, lower margin at the limbus) is human, from memory of Bron/Tripathi, *Wolff's Anatomy of the Eye and Orbit* (1997), not re-checked and not measured on animal photographs. Marked a starting value. The `alert` window just brackets the new value.

## 2. Eyes moved: found, restored, guarded
Positions, eye globe centre vs integrate/all-fixes (in globe radii; `tools/eval/eye_position_guard.py`, baseline `tools/eval/looks/eye_positions_base.json`):
| Cause | Creatures | Moved by Codex | Now |
|---|---|---|---|
| `FLANK` table: re-anchored the shipped eyes of Merodeador (angle .95 -> 1.43 rad), Garfio (angle 1.05 -> 1.52, t .92 -> .90), Inicial A (.95 -> 1.17) "to clear horns", plus a `lift = 1.94` for Garfio's legacy jaw | Merodeador, Garfio, Inicial A | 1.7 r, 2.75 r (2.0 with skulls), .69 r | .12 r, .12-.21 r, .12 r |
| Codex dropped the species `lift .45` ("the eye sat under its hump") of Merodeador | Merodeador (after FLANK removal) | .57 r | .12 r |
| New tallo rise .22 L instead of the old .35 L, and the fit pass shrank the eye (see 4) | Zanco | 1.73 r | .08 r |
| New procedural eye_stalk does not follow the old glb's tip (y = -.47 z, tip 2.5 head radii out) | Babosa | 28 cm | 3.5 mm |
Everything else was .11-.12 r = the deliberate sink (the socket sinks the globe .26 r behind the skin, the old eye .12 r). **Tolerance: .25 globe radii, at least 4 mm; max measured now .21 r (Garfio, skulls on, a welded cap).** The guard covers 13 creatures (12 with eyes + Inicial E's review pair), both mouth switches, and fails on all of Codex's moves (it printed 8 creatures moved before the fix).
**Horn collisions at the genome's own spot, reported, not moved:** Garfio-cuerno (centre-to-horn .10 r, skulls off; .41 r on), Merodeador-cuerno (.10 r), Inicial A-cuerno (.79 r). The original eye had the same overlaps (before: .09, .18, .80). `clearance` therefore still fails on those 3 creatures (40/52). Also still failing: Garfio `front` = 0 with the legacy jaw (was 0 before), Garfio low `symmetry` .023 (limit .02, skulls on). The owner should say whether horns or eyes move.

## 3. Kept
Sockets, clean blink (verified frames), specular .40, pupil kinds, draw calls never up (5 fewer on 11 creatures, Babosa equal), triangles 1672/544 per eye (1896/608 stalk) under 2500/800. Non-eye meshes: identical hashes on all 15 creatures, both tiers, both switches.
Babosa: its eyes are no longer tiny: eyeball diameter .19 m on the .4 m head (the old glb's iris disc was ~.15), at the old tip. Inicial C's faceted skin patch behind the eye: **not fixed** (needs the tangent fallback in `orbit()` reworked; not small).

## 4. Proportions
Two different measurements: (a) the code's `eye_radius` = **globe diameter / head ring diameter** (.17-.34 x species multiplier); (b) the heuristic table you quoted (.34-.46) is the **drawn extent of the whole eye part / head diameter** (`part_proportions.extents`, width). They relate through the socket: the old part (globe plus socket ellipsoid 1.37 r, lids 1.19 r) was ~1.6 x the globe wide, so globe .28-.33 gave part width .39-.56. Measured now (`eye_guard.gd`, high tier, globe/D | part width/D, before -> now):
Rondo .28 -> .29 | .44 -> .86; Zanco .68 -> .69 | 1.66 -> .94; Espinodo .25 -> .25 | .39 -> .70; Garfio .29 -> .29 | .47 -> .60; Acechalunas .44 -> .44 | .69 -> 1.23; Merodeador .32 -> .32 | .53 -> .77; Cria .30 -> .30 | .50 -> .68; A .32 -> .33 | .55 -> .81; B .33 -> .33 | .56 -> .69; C .33 -> .34 | .56 -> .86; D .32 -> .32 | .54 -> .80; Babosa (glb, not comparable) ~.3 -> .48.
**No globe got smaller** after this round (Codex's Zanco was .78 of the old size and Babosa .67; both restored: the fit pass was measuring the cup and lids as if they were the ball). **But by the heuristic's own metric (part width) every classic eye is now wider than before (.60-.86 vs .39-.56; Acechalunas 1.23).** The extra width is the skin skirt that blends into the head (socket and brow), not the ball, so it does not read as a bigger eye in the stills, but it is a number the owner-approved heuristic would flag. Left as is; if the owner wants it, narrow the skirt (`outside` row, 2.06 r) or exempt the skirt from `extents`.

## Verification (final code, `make -o godot`, off and `CPORE_NEW_MOUTH=1`)
All exit 0: godot-test 4718 / 4750; studio 944 + 300 + 807 + 54000 + 43 + 425 + 58 + 45 files; nest-edit 20 + 16; play 251; actions 555; first-quest e2e 27 x2, tick 7398 hash 842cb0e89089d1c4, replay equal (both modes). Logs capped (`head -c 50000000`) in `build/verify/r2-*.log`.
Probe (52 cases): cover 52, alert 52, sink/brow/seam/leaks/clean 52, kind 52, iris 52, pupil 52, side 52, tris 52, draws 52; symmetry 51, front 50, clearance 40 (the pre-existing horn/jaw cases above).

## Not verified / open
GPU render; low tier by eye; Inicial C seam; part width vs heuristic (above); alert vs rest is a subtle difference (+6 % open) by design of the "lids 10-25 %" brief; the old eye has no alert so that row repeats rest in "antes".

## Handoff
All committed on `art/eyes`; temporary worktrees `eyes-base` and `eyes-codex` removed. Nothing merged or pushed. Scripts live in `build/verify/` (untracked), not the shared scratchpad. Next: owner opens the page; decide horns vs eyes (Garfio, Merodeador, A), skirt width, Inicial C seam.
