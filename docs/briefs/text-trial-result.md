# Text on trial: result (A256)

**Words on screen, sum of 51 stills: 2024 → 758. Text elements: 802 → 430.** The alpha can still be finished: the bot that follows only the tutorial and the card reaches the end card in seeds 1, 7 and 42. A bot does not read: whether a newcomer understands the pictures needs a person.

Per still, per string, one voice per moment: `docs/briefs/text-audit.md`. Pictures, before | after: `docs/evidence/text-trial/`; owner page `build/parts-review/texto/index.html` (not committed).

## Verdicts in short
| | What |
|---|---|
| Cut | "Tareas", "También", names on the goal mark, signs over egg and reeds, name and keys over the picked creature, "Un nuevo rastro de vida", herd and raid lines while the card says it, "?" rows of the info card, loading phases, song key list and trust text, menu subtitle and "Tu criatura: Starter E", "Pulsa una tecla para continuar" |
| Replaced | "Tarea cumplida" → tick on the card and chime; "E: Editar criatura" → E key and DNA glyph, copper dot for new parts; "Abre Armas", "Pulsa Hecho" → frame and mouse; 60 s reminder → card and mark light up; friendship % → ring; "Haz un aliado" → faint glyph; N sentence → key in the menu |
| Only when needed | "Enviar a casa", card's line while the strip speaks, "ABIERTO" (three times), verb names (pointer over), full strip sentence (after a wait) |
| Shortened | 25 card lines, all strip lines, end card, lineage end, defeat reasons, journal hint, editor's "2 piezas. Quedan 9..." → "2 / 11" |
| Kept | pack names, mound name, damage numbers, refusals (owner: say why, every time), settings, saves, editor names |

## Also fixed
- Song step no longer flashes "{0}".
- At the mound the bottom line no longer says to wait for the herd.
- The strip and a whisper could show together for one tick when a step began.
- The mode ring raised drawing errors when a creature stood beside the camera.
- "Carpeta de notas" no longer runs over its key; the HUD is hidden behind the end card and the lineage end.

## Bolder options for the owner (mocks in the evidence folder)
| Option | Gain | Risk |
|---|---|---|
| No info card (`opcion_sin_ficha`) | 6 words with a creature picked | diet and temper only in the journal |
| No line on the card (`opcion_sin_linea`) | 3-8 words, always | herd, reed and U have no other carrier once the tutorial is off |
| No names in the pack (`opcion_sin_nombres`) | 3 words, always | siblings look alike |
| Menu without tagline and future stages (`opcion_menu`) | 9 counted words and the six stage names | loses the promise of the game |
| Silence "Aún no: espera un momento" while biting (no mock) | the noisiest line in a fight | goes against the decision of 2026-12-22 |

## Owner's decision (2026-12-22)
Verbatim: "yes to the menu and the biting line, no to the rest".
- **Taken, option 4:** menu without tagline and ruler. Name and actions moved up (y 250 → 202); Quit stays at the bottom. Before | after: `docs/evidence/text-trial/dueno_menu.jpg`. **Consequence:** the ruler was also the only way from the menu to the cell stage (Célula is playable, not a future stage); the menu now opens on Criatura and cannot reach it. The mock shows exactly this. The old card menu (`--classic-menu`) is unchanged.
- **Taken, option 5:** "Aún no: espera un momento" no longer shows for a bite (or peck) refused on cooldown. In play this is mostly the **mound**: the creature bite has no cooldown in C, the mound bite has one (`nests.bite_cd`, 40 ticks). Instead of the line the bar over the mound pulses (0.2 s); on keys the skill slot already shook. The second source in fights was a **dash pressed during your own bite** (C answers "busy (cooldown)", which the pointer mode's quiet list did not match): the dash pips now shake, as they already did for a dash without a charge. Before | after at the mound: `docs/evidence/text-trial/dueno_mordisco.jpg` (a still cannot show the pulse). Every other refusal keeps its words.
- Suites after both changes: goals, social-any, play, actions, godot-test, menu, first-quest e2e (tick 8371, hash `70589d78ff8dd7a9`) pass; ui-test has the 1 known red; start screen test and its GL test pass (after the menu commit). first-steps: the seed 7 follow run died once with signal 11 in the engine at the mound ("caller thread can't call propagate_notification() on /root"); run again twice, 65 checks, 0 failures both times; the other five runs passed. Cause not found.
- **Not taken:** options 1-3 (info card, task card line and pack names stay).

## Suites
| Suite | Result |
|---|---|
| first-steps, goals, social-any, godot-test, devtools, play, actions, studio, nest-edit, nest-family, alpha-release, editor-exit, menu, first-loop-valley-check | pass |
| first-quest e2e | pass, tick 8371, hash `70589d78ff8dd7a9` unchanged |
| ui-test | 1 red, known: "Befriend keeps the petals around the target" |
| verb-target | 4 red, known |
| camera | 1 red, known |
| creature | 6 red, known |
| save-fixes | 1 red: "drain_orders: both rewards are paid". Not on the known list; the same failure on the unchanged base |

After the last two small edits (a refusal line restored, a tab tooltip removed) these ran again: first-steps, goals, studio, editor-exit, first-quest e2e, godot-test.
Tests that looked for removed words now look for what replaced them: the tick on the card, the frame on the button, the lit card and mark. The defeat-line and end-card tests expect the new wording.

## Faults seen in the stills
- The task is called "Recupera tu huevo" before the egg is stolen.
- The strip covers part of the nest and of the creature.
- The mound is the busiest moment left (26 words): card, info card, mound name, refusal, pack.
- Key letters beside the skill circles are very faint at 1280x720.
- The E + DNA glyph is the least obvious sign; the task and its strip explain it when it matters.

## Not verified
- The count misses the six stage names on the main menu's ruler (there before and after).
- The mound stills were taken at different moments of the fight (before: arriving; after: in the middle), so 35 → 26 compares unlike things.
- No person has played it. English was not captured. Sizes other than 1280x720 were not captured.
- first-loop e2e and godot-social-test (both red on the base) were not run.
- No release package was exported. By reading `devtools/dev.gd`: "PAUSED · tick" and the other debug overlays are only created in debug builds, `--dev` included.
