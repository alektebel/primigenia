# goals-obvious: result

Branch `ui/goals-obvious` (base 905f9ac3). Front end only: no C, no event or snapshot number, same first-quest replay (tick 8371, `70589d78ff8dd7a9`).

## Verdict
- **Can the alpha be completed? Yes**, seeds 1, 7 and 42, friend first and nest first, before and after this work.
- **Is each step now obvious? On the screen, yes, with three soft spots:** walking with Alt near the herd (said and warned, still easy to forget), the leader standing half hidden in the herd's nest (the mark shows it), and finding the spines inside the editor (the task says "en Armas"; the editor itself does not point at them). No person has tried it yet.

## Play time (bot at 1x, sim at 10 ticks a second)
Before: 6.2 to 7.7 min. Now: 6.2 to 7.0 min. The bot never hesitates, so this is a floor; a person's time is not measured. Editor time is not counted.

| Now: seed, order | Egg | Friend | Second grazer | Nest | Grow | Total |
|---|---|---|---|---|---|---|
| 1 friend first | 2.0 | 1.6 | 0.6 | 2.1 | 0.2 | 6.5 |
| 7 friend first | 2.0 | 1.6 | 0.6 | 1.9 | 0.2 | 6.3 |
| 42 friend first | 1.8 | 1.5 | 0.6 | 2.8 | 0.2 | 6.9 |
| 1 nest first | 2.0 | 1.7 | 0.6 | 1.7 | 0.2 | 6.2 |
| 7 nest first | 2.0 | 1.8 | 0.6 | 1.8 | 0.2 | 6.4 |
| 42 nest first | 1.8 | 2.1 | 1.1 | 1.8 | 0.2 | 7.0 |

The bot also changed (it keeps Alt down beside the herd), so the gain is not all from the UI. It died once at the mound in two of the six runs and went on.

## What the player sees
| Step | Before | Now |
|---|---|---|
| Scout coming | "Detenlo", no direction | "¡Ya viene el explorador! Haz clic en él para morderlo", arrow and distance |
| Egg stolen / dropped | Clear, with "!" | Shorter line, same "!" |
| Friend: go to the herd | "Primer ciclo" and five lines; no place, no key | "Acércate al líder… mantén Alt", arrow to the leader; "También: Destruye el nido saqueador" |
| Friend: reeds | Same long text, English line | "Haz clic en la caña" / "haz clic en él y pulsa G", mark on each |
| Friend: the call | Task card hidden; 1 to 4 dead without B | Card stays: "Responde con las teclas 3 → 1 → 4"; the keys answer at once |
| Friend: full pack | Task card hidden | "Pulsa «Enviar a casa»…", the buttons get a copper edge |
| Friend: join | Task card hidden; U could take the sibling | "pulsa U", mark on the friend; U takes the friend |
| Nest | Never explained while "friend" was open | "Ve al montículo…", then "Haz clic… hasta que se rompa", mark |
| Grow | Read like a missing requirement | "Vuelve a tu nido", then "Pulsa E, añade púas (en Armas) y termina con «Hecho»" |
| Step done | Line could wait behind others, no sound | Line and chime at once, dot fills, next goal already on the card |
| No progress for 60 s | Nothing | The goal is said again, mark and map brighten |
| End | "Gracias por jugar", a new task behind it | "Fin de la alfa", the five things done, play time; no new task until it is closed |

## Dead ends
1. Scout killed on its way in: the egg task stayed open (tick 2233 instead of 1127 in the same run). **Fixed** in `quest.gd`.
2. After that, the herd ignores the player until the mound breaks or the next raid passes. It is a C rule, **left as it is**: the card puts the mound first and says why.
3. Scout leaves with nothing: now sent to the mound. Herd emptied: "Al amanecer llegará otro". **Text only, checked with hand-made states, not in play.**
4. Quit in the seconds before the end card: it now shows on load. **Fixed** (checked through the quest's save data, not a full quit and reload).
5. U stayed armed after recruiting, so the next click near a packmate could send it home. **Fixed.**
6. No eggs left after repeated deaths ends the lineage. By design, it has its own screen. The only way to lose for good that was found.

## Suites (one at a time, own user folder)
| Suite | Exit | Checks | Failures |
|---|---|---|---|
| `godot-goals-test` (new, 7 runs) | 0 | 274 | 0 |
| `godot-test` (with `test_goal_guide.gd`) | 0 | 4889 | 0 |
| `godot-first-quest-e2e` | 0 | 27, tick 8371, `70589d78ff8dd7a9` | 0 |
| `godot-play-test` | 0 | 251 | 0 |
| `godot-devtools-test` * | 0 | 6791 | 0 |
| `godot-actions-test` * | 0 | 555 | 0 |
| `godot-studio-test` * | 0 | several groups | 0 |
| `godot-nest-edit-test` * | 0 | 20 + 16 | 0 |
| `godot-alpha-release-test` * | 0 | 32 | 0 |
| `godot-first-loop-valley-check` * | 0 | 390 | 0 |
| `godot-first-loop-e2e` * | **red** | 6 runs | 6, in 4 of the 6 runs |

\* Run one commit before the last change, which only touched the walking warning in `first_quest.gd` and the new test.

The first-loop e2e reds are five pacing limits and one "beat1 quiet approach" (seed 1 friend first). The same six runs on an untouched copy of the base fail the same checks with the same final hashes, so
they are not from this branch. (That copy also logged a `craneo.gd look_override` script error that this tree does not have; not looked into, probably the copied class cache.)
`make -k test`, `make proof`, the creature and the camera suites were not run: no C was touched.

## Not verified
- A real person. The bot uses the game's handlers, but walks by order instead of mouse clicks, and adds the spines through the editor's model, not by dragging them.
- The sound was never heard (dummy audio). English was checked as strings only, not in stills. Only 1280x720 was looked at.
- Together with `fix/social-any`: git merges the two without conflicts, but the merged game was not run. Run `make godot-goals-test` after merging both.

## Starting values
Reminder 60 s; walk warning 45 m; other goal comes to the front at 25 m when the current one is over 40 m away; mark oval 25 % x 27 % of the screen.

## Questions for the owner
1. Near the herd, should the creature walk by itself, without holding Alt? It is the likeliest thing for a newcomer to get wrong. It would change how the controls work, so it was not done.
2. The game opens with 70 to 90 seconds of waiting for the scout. Keep it?

Evidence: `docs/evidence/goals-obvious/`. Owner page: `build/parts-review/objetivos/index.html` (not committed).
