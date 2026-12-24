# first-steps: result

Branch `ui/first-steps`, on `integration/alpha-candidate-2` (85e95046). Front end only: no C, no event or snapshot number. Design: `first-steps.md`. Stills: `docs/evidence/first-steps/`.

## What was built
One strip, one short sentence, a mouse or key picture, a skip button. 15 steps: five at the start, ten when each is first needed.

| Step | Spanish text | Ends when | When |
|---|---|---|---|
| move | Haz clic en el suelo para caminar | walked 3 m | start |
| look | Mantén el botón derecho y arrastra para mirar | camera turned | start |
| zoom | Gira la rueda para acercarte o alejarte | wheel turned | start |
| walk | Mantén Alt mientras te mueves para ir despacio | 1.5 m walked slowly | start |
| goal | Tu objetivo está siempre aquí: sigue la marca | 2.5 s on screen, and near the mark or 4 m nearer | start |
| bite | Haz clic en el explorador para morderlo | a bite was ordered | scout within 40 m, or it has the egg |
| sneak | Mantén Alt: si corres, la manada huye | 1.5 m walked slowly there | within 45 m of the leader |
| gift | Haz clic en el líder de la manada / Dale la caña; luego repite su canto con las teclas 1 a 4 | reed handed over | within 15 m, carrying the reed that starts the song |
| song | Repite su canto: pulsa {key} | the leader is a friend | the leader calls |
| home | Tu manada está llena: envía a un hermano a casa | a place is free | a friend waits, pack full |
| join | Pulsa U cerca de tu amigo y vendrá contigo | in the pack | a friend waits, place free |
| edit | Pulsa E para cambiar tu cuerpo | editor open | at the nest, ready to grow |
| weapons | Abre Armas | tab open | in the editor |
| spines | Arrastra las púas hasta tu cuerpo / Ahora, en tu cuerpo | spines on the body | in the editor |
| done | Pulsa «Hecho» para evolucionar / Ahora pulsa «Evolucionar» | evolved | in the editor |

All distances and times are STARTING VALUES (`first_steps.gd`), checked by `first_steps_test`.

## Time before the scout
The scout sets out at tick 700 to 900. With nobody at the keys the five start steps end at tick 530 (seed 1). The test bot, which does not need to read, ends at tick 75. A person's time was not measured.

## Bug found on the way and fixed
A click on the scout did not bite while it was coming: the core calls it neither hostile nor a fighter until somebody bites, so the click opened the creature ring while the card said "click it to bite it". The older bots order the bite directly and did not see it. `stage_ui.gd` `is_foe` now counts a raider out on a sortie.

## Also changed
- "Líder" is masculine everywhere; the reed is "caña" everywhere (it was also "junco").
- "Nuevo: tail spike, pua" uses the editor's own part names in the player's language.
- The bottom line moves down while the gift button is on screen.
- Opening the menu lets go of the answer line, which lay over the settings.
- `studio.gd`: a missing-meta error at every first button press.

## User data
Four `--check-only` runs of mine (13:41:12 and 13:41:24, 2026-12-22) ran without `XDG_DATA_HOME` and wrote logs into the owner's `~/.local/share/primigenia/logs`. Godot keeps five logs, so they probably pushed out up to four older ones. No other file there has changed since 13:00. Nothing was deleted by hand. Later runs were isolated, and now go through a wrapper in `build/guard` that forces it.

## Suites (merged tree, one at a time, isolated user data)
| Suite | Result |
|---|---|
| godot-first-steps-test (new): idle, skip and replay, save and load on seed 1; follow on seeds 1, 7, 42 | 13, 20, 15, 63, 63, 63 checks, 0 failures |
| godot-first-quest-e2e | tick 8371, hash 70589d78ff8dd7a9, twice: unchanged |
| godot-goals-test (7 runs) | 0 failures |
| godot-social-any-test | 129 + 54, 0 failures |
| godot-test | 4889, 0 failures |
| godot-devtools-test | 6791, 0 failures |
| godot-play-test | 251, 0 failures |
| godot-actions, studio, nest-edit, alpha-release, first-loop-valley | pass |
| godot-nest-family-test | 36, 0 failures; one check changed: it expected the raw part id "fire gland" in a Spanish run |
| godot-ui-test | 1663, **1 failure**: "Befriend keeps the petals around the target". The same failure is in the base (d9c2f4a7) |

In `follow` all 15 steps end by being done, never by running out of time, and the prologue is finished on the three seeds. Where the strip says how, the bot uses real clicks and keys; `gift` and `join`, and what lies between steps, use the older goals bot.
Headless has no mouse position, so there the spines go on by click and click; the drag itself was exercised in the software-GL run.

## Seen in the stills, not fixed
- At the very first moment a small copper mote (the DNA effect, older) crosses the task card's title.
- The strip covers the feet of the creature in the first view, and part of the nest at the edit step.
- During the song the small label over the leader overlaps its own marks (older).
- With a creature picked, its name in the low left corner can lie on the bars (older).

## Not verified
A real person playing it, a real graphics card, sound, English on screen, other window sizes, Windows. Alt + click may be taken by some Linux window managers; the step moves on by itself after 12 s if so. The strip's place above the skill keys outside the song has no still.

## Questions for the owner
1. Should the scout wait for the tutorial? Not needed today; the smallest way is in `first-steps.md` and touches the core.
2. Sprint, dodge, breaking the mound and picking reeds are not taught by the strip (the card covers the last three). Fine?
3. Is Y a good key to skip?
