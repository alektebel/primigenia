# Result: review follow-ups, look only (lure, Espinodo tail, Nudillos)

Branch `art/review-followups`, brief `review-followups-look.md`. Owner page: `build/parts-review/repaso/index.html` (Spanish). Stills: `docs/evidence/review-followups/`.

**Priority change (owner, 2026-12-22, via the coordinator):** "lets center on the alpha now. lets finish it". Of the three tasks only the Espinodo tail is in the alpha's valley: it was finished; the lure and Nudillos stay as committed, with nothing new started.

## What changed
1. **Acechalunas lure** (`creature/lure_stalk.gd`, data `acechalunas.json` `t .5/ang π` -> `t .9/ang 0`): a procedural forehead stalk and bulb for this creature only; the catalogue GLB is unchanged for everyone else. Bulb 65 % of today's diameter (recommended; 50 and 80 rendered). Sways through the existing `sway` hook; same glow material.
2. **Espinodo tail** (`espinodo.json`, `espinodo_jabali.json`; `creature/long_tail.gd`): two spine nodes behind the old rump (length 1.0 × body, recommended; 0.7 and 1.3 rendered), three short quills at the base, `long_tail` action capability: the roar lifts the tail; no action drives it downwards (the club sank into the ground in cower, far bite and send-home). Locomotion regions, foot size, part proportions and the size measure (`Profile.body_radius_cm`, stays 92 cm) ignore the tail nodes.
3. **Nudillos** (`creature/knuckle_hand.gd`, `creature/colour_zones.gd`, `skin_common.gdshaderinc`, `d_knuckle.json` and its copy in `studio/model.gd`): front `pata` pair wears a knuckle hand; scheme "lomo plateado" (recommended; "rojizo", "ceniza" rendered), picked by the genome's `skin.cA`, so a repainted creature keeps the player's colours.

The hand and the zones are chosen by creature name in GDScript: the C genome check rejects unknown part and skin keys, so nothing new can go in the genome (this also means `foot_form` cannot be written in a data file today). `art/legs-standard` edits the same leg builder; this branch adds one branch before the `pata` paw and two lines in `_make_leg`; merge not trial-run.

## Sim
Nothing the sim reads changed. Species bodies are not read by the sim; for `d_knuckle` only the three skin colours changed, which the sim does not read. `core/` untouched.

## Checks (on the branch with `claude/v0.1-restore` c2e8b267 merged in)
| Suite | Exit | Lines |
|---|---|---|
| godot-test | 0 | 4824 checks, 0 failures |
| godot-creature-test | 2 | creature 1598/0, realism 64/0, radial 286/2 (old: seed Babosa, seed Zancuda); fit and joint fold run on their own, exit 0 (1392/0) |
| godot-studio-test | 0 | studio 944/0, editor pass 300/0, weld 807/0, and the rest 0 failures |
| godot-play-test | 0 | 251 checks, 0 failures |
| godot-actions-test | 0 | 555 checks, 0 failures |
| godot-first-quest-e2e | 0 | 27/0, tick 7398, hash 842cb0e89089d1c4 |

- eval-collide, Espinodo: 84 faults (baseline 107), none on the tail.
- eval-collide, jabalí (not in the baseline; compared with the same body before the change): 2565 -> 2050, ground 29 -> 13. The club still goes 8-15 cm into the ground in `bite_far`, `fear_cower`, `send_home` (before: 27-31 cm). Ground faults of the legs in `charge` and the turns are up to 5 cm deeper.
- eval-collide, lure and Nudillos (before the merge): acechalunas 395 (baseline 509; lure in the ground only in `bite_gallop`, as jaw and legs are), acechalunas croc and both d_knuckle runs not worse than baseline.
- Mirror check: acechalunas 0.5 mm, Nudillos 0.2 mm; Espinodo quills 22 mm and jabalí horns 141 mm, both as on main (25 and 141).
- Eye position guard: ok.

Mesh fixtures re-recorded: `species:acechalunas` 29f50d7e… -> 69491e42…, `species:espinodo` 1bb31543… -> d402a086…, weld `espinodo_jabali` a2c519a8… -> c9dffbee….

## Later (after the alpha)
- Lure: owner to pick the bulb size; the bulb washes to white in full sun and lights nothing at night.
- Nudillos: owner to pick the colour scheme; thumb and nails read small; the small grasper arms were left as they were.
- Nudillos' hind legs do not step when walking (they stay stretched behind). Found here, identical without any change of this branch. Locomotion task.
- Flat plate under Espinodo's jaw when roaring (already on main; mouth job).
- Jabalí club in the ground in three actions (above).

## Handoff
- Espinodo's tail reaches about 1 m further behind than the collision circle (`island.gd` SPECIES_SCALE comment); the RULE-2 club task should use the real tail length.
- The spine of both Espinodos is sampled more coarsely (same 60 samples over a longer spine): head anchors move up to 12 mm.
- A genome named "Espinodo" or "Espinodo jabalí" with 9 nodes is treated as having a tail; the C grip/form code still reads all nodes (only matters if a player could own that body).
- `tools/media/review_followups.py stills|walk|page` rebuilds the page.
- Not verified: nothing was looked at inside the running game (preview stage only, so not with the new water either); the tail was not watched in a real fight; no trial merge with `art/legs-standard`; the render and island test targets were not run.
