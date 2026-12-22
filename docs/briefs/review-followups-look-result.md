# Result: review follow-ups, look only (lure, Espinodo tail, Nudillos)

Branch `art/review-followups`, brief `review-followups-look.md`. Owner page: `build/parts-review/repaso/index.html` (Spanish). Stills: `docs/evidence/review-followups/`.

## What changed
1. **Acechalunas lure** (`creature/lure_stalk.gd`, data `acechalunas.json` `t .5/ang π` -> `t .9/ang 0`): a procedural forehead stalk and bulb for this creature only; the catalogue GLB is unchanged for everyone else. Bulb 65 % of today's diameter (recommended; 50 and 80 rendered). Sways through the existing `sway` hook; same glow material.
2. **Espinodo tail** (`espinodo.json`, `espinodo_jabali.json`; `creature/long_tail.gd`): two spine nodes behind the old rump (length 1.0 × body, recommended; 0.7 and 1.3 rendered), three short quills at the base, `long_tail` action capability: the roar lifts the tail; no action drives it downwards (the club sank into the ground in cower, far bite and send-home). Locomotion regions, foot size and part proportions ignore the tail nodes.
3. **Nudillos** (`creature/knuckle_hand.gd`, `creature/colour_zones.gd`, `skin_common.gdshaderinc`, `d_knuckle.json` and its copy in `studio/model.gd`): front `pata` pair wears a knuckle hand; scheme "lomo plateado" (recommended; "rojizo", "ceniza" rendered), picked by the genome's `skin.cA`, so a repainted creature keeps the player's colours.

The hand and the zones are chosen by creature name in GDScript: the C genome check rejects unknown part and skin keys, so nothing new can go in the genome (this also means `foot_form` cannot be written in a data file today). `art/legs-standard` edits the same leg builder; this branch adds one branch before the `pata` paw and two lines in `_make_leg`; merge not trial-run.

## Sim
Nothing the sim reads changed. Species bodies are not read by the sim; for `d_knuckle` only the three skin colours changed, which the sim does not read. `core/` untouched.

## Checks
- eval-collide, five bodies, all motions, against the baseline (before the last lure and tail fix): 5063 faults vs 5231, none worse. After the fix: acechalunas 395 (baseline 509), lure only in the ground in `bite_gallop` (the jaw and legs are in the ground there too); Espinodo's tail ground faults (3 before the fix) gone in those motions.
- Mirror check: acechalunas 0.5 mm, Nudillos 0.2 mm; Espinodo quills 22 mm and jabalí horns 141 mm, both as on main (25 and 141).
- Eye position guard: ok.
- Mesh hashes changed only for d_knuckle, espinodo, acechalunas (and espinodo_jabali's weld baseline).

## Handoff
- **Not mine, found here:** Nudillos' hind legs do not step when walking (they stay stretched behind), identical without any change of this branch. Needs a locomotion task.
- Espinodo's roar shows a flat plate under the jaw, as before (mouth job).
- Espinodo's tail now reaches about 1 m further behind than the collision circle (`island.gd` SPECIES_SCALE comment); the RULE-2 club task should use the real tail length.
- The spine of both Espinodos is sampled more coarsely (same 60 samples over a longer spine): head anchors move up to 12 mm.
- `tools/media/review_followups.py stills|walk|page` rebuilds the page.
- Not verified: nothing was looked at inside the running game (preview stage only); the lure and tail were not watched during a real fight.
