# Attribution — Creature Creator algorithms

The procedural body mesh in `src/bodymesh.c` ports algorithms from
**Daniel Lochner's Creature Creator** (MIT License, Copyright 2020 Daniel Lochner):

- Skinned cylinder + hemisphere topology (`CreatureController.Setup`)
- Cosine blend-shape inflate along bones
- Neighbor-bleed weight add/remove
- Build / Paint / Test mode loop (studio UX)

Original: https://github.com/daniellochner/SPORE-Creature-Creator
MIT fork used for reference: https://github.com/Dev-Sona/Creature-Creator

Not affiliated with EA/Maxis Spore.

## Licence check (2026-12-20)
Read from the GitHub API on 2026-12-20: the original repository `daniellochner/SPORE-Creature-Creator` now reports **GPL-3.0** (last push 2023-01-18); the fork `Dev-Sona/Creature-Creator` (last push 2021-02-01, forked from the original under its earlier name) reports **MIT**. So the project was MIT when that fork was taken and was relicensed later. Our port was written against the MIT snapshot (the fork above) and stays under MIT terms with the notice above. **Do not port anything further from the original repository as it is today** (GPL-3.0 would not fit this project's MIT licence). Not checked: the exact commit of the original at which the licence changed. The port lives in `studio-sdl/` only and is not part of the Godot game that ships.
