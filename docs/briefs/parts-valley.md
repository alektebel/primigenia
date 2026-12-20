# PARTS-2: the valley's other parts, and the mouth from a real skull

Pillar: your body. Decision A246. Tracker test: PART-2 (the owner looks at each part beside the old one and approves). Follows PARTS-1 (`docs/briefs/parts-exemplars.md`, result `docs/briefs/parts-exemplars-result.md` on branch `art/parts-exemplars`): **read both first; the recipe, budgets, rules and evidence list there apply here unchanged.** The owner on the PARTS-1 eye, claw and horn (2026-12-20): "a b y c tienen bastante buena pinta, salvo la boca". Only the parts a player can get in the alpha's valley are redone now.

Three lots, each in its own worktree branched from `art/parts-exemplars`, run in parallel:

| Lot | Branch / worktree | Parts |
|---|---|---|
| A | `art/parts-valley-a` / `cpore-wt/parts-valley-a` | `pua` (spine; the growth task requires it, do it first), `tail_spike`, `placa` (armour plate, 8 triangles today), `cresta` (crest) |
| B | `art/parts-valley-b` / `cpore-wt/parts-valley-b` | `romo` (the grazer's blunt butting boss), `jaw_nipper`, `tail_hammer`, `leg_sprinter` |
| C | `art/parts-mouth-skull` / `cpore-wt/parts-mouth-skull` | `fauces` redone from a real skull |

## Rules on top of PARTS-1
- **Do not collide.** Three lots and an audit agent edit the same pipeline. Put each part in its own new file (follow how `godot/creature/exemplars.gd` is organised; one file per part or per lot), and touch shared files (`creature_parts.gd`, `creature.gd`, `creature_cache.gd`, `exemplars.gd`) only with the few lines needed to register your parts. Do not reformat or reorder shared files. Do not edit species data files, `docs/STATUS.md`, or another lot's parts.
- Same eight recipe points: grows out of the body with a skin collar, shaped as the real thing grows, own materials, shows its function, slight seeded wear, visible at default size, 2,500 / 800 triangles, built by script with three variants.
- Original designs from real animals; name the species each part draws on (for example porcupine and hedgehog quills, stegosaur and ankylosaur tail, pangolin and armadillo plates, cassowary casque and iguana crest, muskox and pachycephalosaur boss, ant and stag-beetle mandibles, cheetah and ostrich legs). No part of Spore or another game is copied or imitated.
- If your sandbox cannot run xvfb or commit, make CPU previews, leave the work in the tree and say so; a Claude agent renders it in the game and commits.
- Add your parts to a copy of the review file: `build/parts-review/<lot>.blend`, old part beside the three variants, like PARTS-1's board, and a board JPG in `docs/evidence/parts-valley/<lot>/`.

## Lot C: the mouth from a skull
The PARTS-1 mouth reads as a cartoon smile, not an animal's jaw. Rebuild `fauces` from the CC0 baboon scans in `/home/diego/Desarrollo/cpore-refs/scans/smithsonian/papio-cranium/` and `papio-mandible/` (sources and licence in `docs/RESOURCES.md` on main; the other skulls there are references for tooth shapes; read only, never copy a scan into the repo): cut the muzzle and the mandible, retopologise or decimate to the budget, bake the fine bone and tooth detail into a normal map of at most 512 px, then dress it: gums, a lip line, and a skin collar that takes the body's colour and blends into the head, teeth showing. The jaw hinges where it does on the animal, so it can open. Three variants from the same skull (muzzle longer or shorter, canine size, tooth count). It must be everybody's neutral first mouth: an animal, not a monkey and not a horror prop; say plainly if it reads as uncanny on the starter. The derived mesh may be committed (CC0); credit the scan in `tools/ship/CREDITS.txt`.

## Report
`docs/briefs/parts-valley-<lot>-result.md`: per part what was built and from which animals, parameters, triangle counts, what still looks wrong, minutes per part, and a Handoff section kept current.
