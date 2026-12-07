# Decision conflicts to settle

**Settled 2026-12-06 by A211:** the owner accepted every recommended reading below ("yes to all"), and the two code numbers. The register is updated. Kept as the record of what was asked.

These pairs seem to disagree, and DESIGN.md does not say which wins. Each one has a recommended reading. Answer each with "yes" (take the recommendation) or your own reading. The register marks a rule `replaced` only after you answer.

Rule ids look like `A174.3`: decision A174, rule 3 of `register.json`.

## 1. Pack size: 3 or 5 to 8
- A108.1, A137.2, A203.1: up to **3** friends; 3 shared slots; a fight is the player and 3 friends.
- A185.1, A186.1: **5** on the field plus the player, growing to about **8** late.
- **Recommended:** 3 holds for the alpha. When plan/pack-roles ships after the alpha, A185/A186 replace A108.1 and A137.2, and A203.1 is re-planned for bigger packs.

## 2. Which island ships
- A101.1: the frozen Star massif is the shipped island. A99.2: lore wind is NE trade winds (Star massif).
- A162.2, A163.2, A170.3: a hand-made home continent drawn in Terrain3D and exported into C. A173.2 then says the game keeps its procedural terrain.
- A197.2, A200.3, A203.4: a new procedural island `primigenia`, about 8.3 × 8.5 km, with westerly wind (A197.1), and the grey-box valley in its centre. A83.1 and A83.4 (3-4 exits, 3 regions open from the start) clash with A167.1 (a closed valley with one pass).
- **Recommended:** `primigenia` (A197 → A200 → A203) is the creature-stage island. Star massif stays frozen as a test and reference island. The hand-drawn continent is dropped. A83's open-valley layout applies only to Star massif. Then A101.1, A99.2 and A163.2 become `replaced`.

## 3. Flamethrower: one organ or two
- A38.4, A38.5: the first quest's `fire_gland` gives the flamethrower. The code does this today (`core/src/stage_genome.c`).
- A90.1: the flamethrower needs the fire gland **plus** the stomach oil gland, learned from a clue at the volcano.
- **Recommended:** A90 is the rule. The first quest's "fire" step keeps `fire_gland` alone until the oil gland exists, then switches.

## 4. Where the body is edited
- A27.6: edit anywhere (setting `edit_anywhere`, default on; tracker C7). This already replaces A25.2 (nest only).
- A205.2: "worn parts swap freely at any nest". A73.3: the editor's Done button means "back to the nest".
- **Recommended:** in normal play you edit at a nest (A205). `edit_anywhere` becomes a dev setting, default off.

## 5. The start creature and its kit
- A40.1: starter B (lean runner) is the default starter. The code's normal game still gives the A62 kit (bite, pounce, spit, roar; tests `starter_b_kit.gd`, `click_peck_test.gd`).
- A155, A156.1, A156.2, A205.1: start as a simple creature (4 legs, mouth, eyes), bite only. The register already marks A40.2, A61.1 and A62.2 replaced by A156.2.
- **Recommended:** bite-only applies to every new game, not only the first-loop mode. Starter B stays the body, trimmed to legs, mouth and eyes. The kit tests change with GL-2.

## 6. Siblings at the first hatch: 2 or 3
- A170.1: two siblings follow from the hatch and the third keeps the nest.
- A174.3: after **each** evolution you hatch with 3 allies. The code gives 3 at the first hatch too (`test_first_loop.gd`: "A174 authored family positions").
- **Recommended:** 3 follow at every hatch, the first included. A170.1 becomes `replaced` by A174.3.

## 7. Globo: eats you or carries you
- A166.5: the balloon creature snatches you or your friends into the sky to eat you.
- A203.3: Globo lifts and carries the player along its route (an allowed giant stretch).
- **Recommended:** Globo carries the player (a dangerous ride, A203). Eating applies to wild prey and to your friends.

## 8. How many giants in v1
- A88.6: v1 has **one** rogue giant, the guardian of the lasing crystal (with A87.3: the crystal is the end-of-island reward).
- A201.6, A204.4: giants are rare old individuals of species, 6-8 "old ones" per seed, never a progression gate. A196 names several giants (pass Coloso, Globo, Tejedora, the worm).
- **Recommended:** A204 sets the count. A88.6 becomes `replaced`. Whether an old one guards the lasing crystal is still open.

## 9. Momentum damage under face-off
- A72.4: speed adds damage and knockback.
- A164.5 and A184.1: committed attacks stand still. The starter's bite is about 10 % weaker "without momentum damage". `tests/test_pack.c` says close-range momentum attacks went with face-off.
- **Recommended:** momentum damage applies only to charges and gallop strikes (far band). Close bites under face-off have none.

## 10. Far spit: by distance or by organ
- A69.2: the llama lob is unlocked by a bigger spit gland.
- A72.3, A74.3: the spit button picks the llama lob by distance ("far").
- **Recommended:** a basic far lob comes with the starting spit, chosen by distance. The bigger gland upgrades its range and damage.

## 11. Look: realistic or painted
- A168.1, A172.2: one unified realistic PBR look across biomes. A24.1 and A98.2: one naturalistic style; creatures get the realism layer.
- A180.1, A182.5, A189.1, A189.2: trees are "natural painted", grass and ground are realistic, and creatures use the shared painted light.
- **Recommended:** the A189 mix is the look: painted trees, realistic ground and grass, creatures on the painted light. A172.2 is read as "one look", not "realistic everywhere".

## 12. Look-dev in three.js or in Godot
- A35.1: look-dev happens in a three.js lab and is ported to Godot.
- A168.3, A175.1: realism rounds run in Godot on the RTX. The browser page is only a sketch tool.
- **Recommended:** A168.3 replaces A35.1 for look work. The three.js labs stay for gait, attack and other picks.

## Numbers where DESIGN and code disagree
These are not decision pairs. The register keeps the number as DESIGN states it.
- A166.2 says the speed multiplier is `jog_k 1.87`. `core/include/cpore/world.h` has `CP_STAGE_GAME_K 2.16` (A164). The tests use 2.16.
- A174.4 says the far spit reaches 11 m today, with about 16 m as the target. The code has `CB_LOB_REACH = CB_SPIT_RANGE = 18 m` (play-1128, after A174). The owner chose this in play, but no DESIGN entry records it.
- `core/src/stage_parts.c` and `tests/test_parts_nest.c` cite **A32** for the cell's legacy. That rule is A26.3; A32 is motion. This is an old number from before renumbering.
