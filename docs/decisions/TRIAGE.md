# Triage of the checker's warnings (2026-12-06)

`make decisions-check` reports 0 stale citations in code and 544 warnings: 223 in code, tests and tools, the rest in briefs, plans and lore. A warning is a citation of a partly replaced decision without a rule number, so most of them point at a part that still holds.

Method: for the 17 decisions with the most code warnings, the citing lines that mention the replaced topic were read (about 90 lines; the other lines were filtered by keyword and not read one by one). Docs and lore warnings were not triaged.

## Code that contradicts a rule that holds today
| Rule that holds | Where the code says otherwise | Kind |
|---|---|---|
| A156.2, A211.5: every new game starts with bite only | `core/include/cpore/combat.h:196` (starting loadout bite, pounce, spit, roar), and four tests assert the old kit: `godot/game/tests/starter_b_kit.gd`, `click_peck_test.gd:77`, `play_test.gd:277`, `tests/test_combat.c:861` | Behaviour; the tests guard the replaced rule. Changes with GL-2. |
| A211.4: edit at a nest; `edit_anywhere` is a dev setting, off | `godot/game/game.gd:24` has `"edit_anywhere": true` | Behaviour, one default and its tests |
| A211.2: `primigenia` is the creature-stage island; Star massif is a test island | "The shipped island (Star massif)" in `core/include/cpore/island.h:161`, `core/src/islands/star_massif.inc:2`, `tests/test_island_star.c:1`, `tests/test_wasm_island.mjs:76`, `tools/island/freeze.mjs:26` | Wording only, until `primigenia` is in the game |
| A164.3: run is 6 m/s | `core/include/cpore/world.h:102` comment says "starter B runs about 3.2 m/s" | Comment only |
| A211.10: a basic far lob chosen by distance; a bigger gland upgrades range and damage | On the stage every spit is a lob from up to 18 m in every band, with no jet and no choice by distance; the range is the single constant `CB_SPIT_RANGE`, so a gland cannot extend it (`core/src/combat.c:849`, `:1479`). Found by the rule-cards agent; an earlier line of this file wrongly called it consistent. | Behaviour |
| A188.2: win rates of about 45-50 % alone and 75 % with a friend | The fight matrix pre-pass has 0 / 0 / 40 % alone and 60 / 95 / 95 % with one friend (rule-cards result note) | Balance numbers |
| A26.3: the cell's legacy | `core/src/stage_parts.c` and `tests/test_parts_nest.c` cite A32 (an old number) | Wrong citation |

## Read and found consistent
- A39 (walk 2 m/s by Froude number): 24 lines, all about the walk rule that still holds through A164.3.
- A54: the run Froude number 2.2 and the wild run number 1.5 are still what the code does; only the 3.2 m/s comment above is stale.
- A72 and A74 (context attacks): `core/src/combat.c:1666` adds closing speed to knockback for moving attacks, and `tests/test_pack.c:578` and `tests/test_faceoff.c:590` record that close bites lost momentum damage. This matches A211.9.
- A174: `CB_SPIT_RANGE 18.0f` matches A211.14.
- A86 and A99: the 5 km scale and the Star massif climate belong to the test island.

## Noise
- A111 is cited in code for body-parts round 2 and sky round 2; the register's replaced rule is about the start planet. A31 is cited for Garfio taking no initiative; the replaced rule is the 12 % loss rate. These citations are fine.

## Follow-ups (not started)
1. One Sonnet task, comments and citations only: the 3.2 m/s comment, the A32 citation, "shipped island" wording.
2. `edit_anywhere` default off, with its tests (small, gameplay).
3. Bite-only start in every new game (with GL-2).
4. Teach the checker to accept a rule number next to a bare citation without editing 544 places, or accept the warning count as the baseline and fail only when it grows.
