# Result: alpha candidate (branch integration/alpha-candidate, trial only, not merged, not pushed)

**Verdict: healthy enough for the owner to play.** All six branches are in. No game-rule or play suite fails. The red checks are listed below: each one is either already red on main or about looks, with its cause found. Based on `claude/v0.1-restore` c2e8b267; main has since moved to 3bd079ec (docs only), not merged here.

## Merges
| # | Branch | Conflicts |
|---|---|---|
| 1 | fix/game-shows-changes | none |
| 2 | art/zanco-balance | none |
| 3 | art/review-followups | none |
| 4 | art/legs-standard | none |
| 5 | art/mouth-teeth (4272e933) | `creature.gd` (two places), `loco_rig_adapter.gd`, `eye_positions_base.json` (note text), `CREDITS.txt`. Both sides added code in the same spot: both kept. In the adapter the long-tail clamp and the jaw-bone argument now go together |
| 6 | rules/espinodo-starter (5bf7dcbf) | `test_weld.gd`: each branch had recorded the creature it changed; each keeps its own value |

After merges 5 and 6 every script was compiled. Only `sky_lut_probe.gd` fails (a test probe with a parse error; the file is identical on main). Merges 1 to 4 were not compiled one by one. The library was rebuilt with a private godot-cpp copy.

## Added here
- **A renamed creature keeps its mouth.** The genome had no place for an identity, so it gets an optional look-only key, `species`. The editor writes it on a rename; the C, GDScript and web checks accept it (one line in `core/src/stage_genome.c`; the sim does not use it). `MOUTH_V3=0` still turns the new mouths off. Test `godot/creature/tests/test_species_mouth.gd`, 41 checks, in `godot-creature-test`. A creature renamed **before** this build has no key and stays with the old mouth.
- **Fight bench** (`beat_cards.gd`, developer tool): it opened new mouths with the old mouth's formula, which made two devtools checks fail. The art/mouth-teeth note does not list that suite. Fixed; no threshold changed.
- `godot/game/tests/alpha_candidate_evidence.gd`: the capture script.

## Suites
| Suite | Exit | Checks, failures | Main |
|---|---:|---|---|
| `make -k test` | 0 | all pass; raid duels 100/100/63/77/51.5/70; bot reach 199,552, 0 | |
| `make proof` | 0 | passes | passes |
| devtools | 0 | 6791, 0 (2 failures before the bench fix) | 6791, 0 |
| godot-test | 0 | 4819, 0 | 4824, 0 (rules branch 4829; no test file missing, difference not traced) |
| creature: test_creature | 1 | 1646, **6 new** (below) | no such check |
| creature: realism, species mouth, fit, joint fold | 0 | 64/0, 41/0, 14 creatures/0, 1392/0 | |
| creature: radial | 1 | 286, 2 (Babosa, Zancuda) | same 2 |
| studio | 0 | 944, 300, weld 1667, 72000, 11795, 183557, 98, 425, 58: all 0 | |
| play / actions / nest-edit | 0 | 251/0, 555/0, 20+16/0 | same |
| look-tuner | 0 | 831, 0 | |
| stale-creature / alpha-release | 0 | 5/0, 32/0 | alpha-release 32/0 |
| first-quest e2e | 0 | 27, 0; **tick 8371, `70589d78ff8dd7a9`**, replay equal, as expected from the rules branch | 7398 |
| first-loop-valley-check | 0 | passes | |
| water-test | 0 | 45, 0 | |
| camera | 2 | 4, 1 (snaps, 1961) | same check fails (1883) |
| movement scorecard | 0 | 11 of 8152 values differ from main, all in the third decimal (test bodies, not the game's species) | |
| symmetry | 0 | 0 asymmetric parts | |
| balance | 1 | 7 of 17 bodies fail | 7 of 17 on the Zanco branch, not all the same |

**The 6 creature failures** are the leg fingerprints recorded on art/legs-standard (skeleton, joints, reach). Garfio, Merodeador and Rondo pass with `MOUTH_V3=0`: the new mouth adds a jaw bone. Espinodo, the jabalí and the starter changed body on purpose (tail, 80 %): main's body files on this code give the recorded value. **Not re-recorded**: do that when the merge is approved.

**Balance**: Zanco passes. New failures: Rondo running (.14 -> .22) and Garfio running (.19 -> .35), limit .20 (a starting value). D. Knuckle now passes. It measures the drawing only.

## Collisions (`eval-collide`, 286 bodies; the gate exits 1)
Total **54,245**, baseline 59,175.

| Body | Baseline | Main today | Candidate |
|---|---:|---:|---:|
| starter (80 %, new mouth, new legs) | 497 | 497 | **482** (461 on the rules branch) |
| Rondo | 542 | | 390 |
| Zanco | 5 | | 5 |
| Espinodo | 107 | | 83 |
| Garfio | 4068 | 4661 | 745 |
| Merodeador | 1712 | | 232 |
| Flyer (not in the valley) | 1759 | | 1784 |
| a_grazer:horse | 1465 | 1534 | 3221 |
| zanco:horse | 1146 | 1480 | 2567 |
| d_knuckle:bear | 2401 | 2401 | 3346 |
| babosa:rodent | 1925 | | 1994 |

- The last four, and most random and bank bodies over their baseline, are measured with a review switch that puts on mouths the game does not draw. The excess on the `:horse` and `:bear` rows is almost all mouth faults.
- The 60 bank bodies with the mouths the game draws: main 3560, candidate **3335** (4 bodies worse, by 1 to 4 faults). The random bodies were not re-run that way.
- The checker skips the new mouth's lining (a decision of art/mouth-teeth), which lowers the numbers of the four bodies with new mouths.
- Baseline not updated.

## What the stills show (`docs/evidence/alpha-candidate/`)
Software drawing, the real valley. For close-ups the animals were moved to a meadow, the grass hidden and the camera placed by hand.
- **Good:** heads, legs and tails sit where they should; the starter's parts fit together at the new size; Espinodo's tail stays off the ground in the stills; raiders and the fight work.
- **Garfio:** a white tooth tip shows through the skin above the closed lip.
- **Starter:** very white in direct sun (it already was); thin forelegs; teeth hardly visible with the mouth open; no eyes (it starts without them).
- **Zanco:** tiny head between the eye stalks (no beak chosen yet).
- **Fights:** siblings overlap the enemy's body; the game camera shows the fight from far away.
- **Pond:** straight, milky edge; grass pokes through the water.
- **Rondo's nest** is still a flat bright-green placeholder. Dust puffs are plain squares. "Arrived" and "Blocked: unreachable" appear in English in the Spanish game.
- **There is no Merodeador raider in the valley.** The five raiders are Espinodo bodies. The Merodeador stills show it as the player's creature.

## Package (Linux only)
- `build/ship/primigenia-linux/` and `build/ship/primigenia-linux.zip` (143 MB), built from d94e600c. Later commits are docs and stills only.
- `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`, twice, exit 0. This equals main's hash: the check does not exercise the changed rules, so it does not prove they are inside.
- Run on a virtual screen: menu, new game, nest and editor open with the new starter; no errors in its log.
- Built with a local copy of `tools/ship/build.sh` without the Windows and `-bocas` steps (`build/tmp/ship_linux.sh`, not committed).
- Saves from earlier versions cannot be continued (stage version 10).

Owner page: `build/parts-review/alfa-candidata/index.html` (not committed).

## Not verified
A real graphics card or display; a person playing; Windows; the six first-loop runs (`godot-first-loop-e2e`: on the rules branch 14 of 24 runs miss a time window, on main 12 of 24); the whole loop inside the package.

## A slip
Two groups of runs wrote in `~/.local/share/primigenia`, which was off limits: the first Godot runs (imports, compile checks, the new test), started without an isolated user folder, and the runs inside `make proof` (09:12 to 09:14: `tools/proof/proof_run.py` passes its isolated folder as a relative path, which Godot seems to ignore, so any `make proof` probably writes there; not fixed here). They left log files and small `test-user/` and `test-feedback/` folders. Godot keeps only the last five logs, so older ones are gone. No save or setting has a changed date. Nothing there was cleaned up.

## For the owner
1. Play the package, then approve or reject the six merges.
2. Garfio's tooth tip: fix before the alpha, or accept.
3. Still open from the branches: Zanco's beak; the stamina cap in chained fights; Flyer's +25 collisions and the taper rule on stout legs.
