# Review follow-ups, look only: lure, Espinodo tail, Nudillos (SP-1 / PART-1)

Source: `docs/briefs/review-followups.md`, `docs/briefs/espinodo-quills-tail.md` part A, DESIGN A254. Branch `art/review-followups`. Pillar: a valley of different animals (each one readable at a glance).

**Look only.** Nothing the sim reads changes; first-quest e2e stays tick 7398, hash 842cb0e89089d1c4. `core/` is not touched.

## What the sim reads from each data file
| File | Read by the sim |
|---|---|
| `acechalunas.json`, `espinodo.json`, `espinodo_jabali.json` | Nothing. Species stats are the C table (`core/src/stage_world.c`); these bodies are drawn only (`island.gd` `_species_body`). Wild profiles come from the Garfio combat file. |
| `starters/d_knuckle.json` (only if that starter is played) | node `r`/`y`/`z` (radius, stance), part `type`/`level`, leg `f`, `arm_grasper.size`, plan (`cp_stage_genome_form`, `cp_stage_grip_project`). **The skin colours are not read.** C rejects unknown part or skin keys, so no new genome key is added: the hand and the colour zones are chosen by a GDScript look table. |

## Tasks and proof
1. **Acechalunas lure** on the forehead, forward-arching stalk, bulb at 50 / 65 / 80 % of today's diameter (recommend one), sways, glows at night. Proof: `eval-collide` for acechalunas, faults not above `tools/eval/collide-baseline.json`.
2. **Espinodo tail** at 0.7 / 1.0 / 1.3 × body length, tapering, club clear of the rump, short quills at the base, raised threat pose; recommended one applied to both Espinodo files. Proof: `eval-collide` for espinodo, walk clip.
3. **Nudillos**: three colour schemes; front limbs end in knuckle-walking hands (fingers folded under, thumb, short nails); hind feet stay feet; skeleton, contact points and reach unchanged. The leg builder's shared shape code is not edited (`art/legs-standard` owns it).

Each: before | after stills from the same cameras (side, three-quarter, front, game distance), a walk clip, options side by side; page `build/parts-review/repaso/index.html` (Spanish); stills in `docs/evidence/review-followups/`. Suites: godot-test, godot-creature-test, godot-studio-test, godot-play-test, godot-actions-test, godot-first-quest-e2e.
