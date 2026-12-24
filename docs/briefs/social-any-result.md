# social-any: result

Branch `fix/social-any`, from `integration/alpha-candidate` 905f9ac3. Brief and full audit: `docs/briefs/social-any.md`.

**Verdict: yes, with words when not.** Every attempt to befriend a creature now either starts or says why it cannot. The test makes 125 attempts (89 in the Star valley, 36 in the
first-loop valley): 0 silent. The same kind of run on the base, before any change: 44 of 109 neither started nor
gave a proper reason (a few showed raw English, "Blocked: busy (cooldown)"). That run was an earlier form of the test, so the two totals are not the same list.

Who still says no, always with a message: a creature that is angry with you (Garfio after the first minute, raiders in their ground), asleep, dead, already your friend or family,
one that just walked off or was scared (20 s), and everybody while you are in a fight or down. These are existing rules of the C world; none was added.

## Before and after

| Case | Before | After |
|---|---|---|
| Singer (Rondo, Zanco, Espinodo) chosen on the mode ring | Nothing | The song starts |
| Tab on a creature farther than 22 m | Nothing | Walks up and starts |
| A creature that does not come to you | The song screen stays open, idle | You walk closer and it starts; if it still will not: "no quiere cantar ahora" |
| Two singers side by side | The nearest sang, or the last one you sang to | The one you chose sings (small C change) |
| Something in the way | Pushes against it for ever | Steps aside or goes round |
| No way there | Pushes for ever | Goes as near as it can, then "No puedes llegar hasta Zanco" |
| It walks away as fast as you walk | Chased for ever | "Rondo se aleja de ti" after 10 to 15 s |
| Angry creature, B and click | The click went to the bite | No bite; says it sees you as a threat |
| Herd leader | "Blocked: busy (cooldown)", and the approach ran and scared the herd | Walks up slowly and says what the herd wants now |
| Herd member | Skills that never lead to a friendship | The same, and it says only the leader decides |
| Raider when calm | Skills run | Unchanged |
| Sibling, friend | Skills, or an empty song screen | "ya va contigo" / "ya sois amigos. U: pedirle que te acompañe" |
| In a fight, down | Nothing | "No en mitad de una pelea" / "No puedes: has caído" |
| Dead, too far, sea bells, birds | The click became a walk | Says so |
| Out of breath, stunned, interrupted | A shake or a flash | Says so, every time (some lines were only shown twice) |
| Every walk | "Arrived"; "Blocked: <code>" in English | No "Arrived" (the marker on the ground already shows it); the reason in Spanish or English |

The lines are drawn larger, on a dark strip above the skill bar (`words.tell`): the first pictures showed the old small line on top of the gift icon.

## Texts (Spanish; English beside them in `godot/ui/strings.gd`)

- No puedes llegar hasta {0} · {0} se aleja de ti · {0} está demasiado lejos
- {0} te ve como una amenaza. Un regalo que le guste (G) puede calmarle
- {0} sigue de mal humor. Espera un poco antes de cantar · {0} no quiere cantar ahora
- {0} y tú ya sois amigos. U: pedirle que te acompañe · {0} es de tu familia. U: pedirle que te acompañe · {0} ya va contigo
- {0} ya no vive · {0} está durmiendo · No en mitad de una pelea · No puedes: has caído
- No hay nadie cerca que quiera cantar · {0} se ha alejado · Otra criatura te ha interrumpido
- Flota mar adentro: no te oye · Los pájaros no se paran a escuchar
- Herd: Quédate cerca de {0} y no corras · Llévale un junco a {0} (G) · Espera a que {0} llame y repítelo con 1-4 · La manada está asustada. Espera a que vuelva · Solo la líder de la manada decide
- Movement and orders: No puedes llegar hasta allí · Demasiado empinado · El agua es demasiado profunda · No puedes ir más allá · Alguien te corta el paso · Algo te corta el paso ·
  Aún no: espera un momento · Estás sin aliento · Te han aturdido: espera un momento · No tienes nada que regalar · Eso ya no está ahí · and the rest of the `err_*` rows

## What changed in the code

- `godot/game/stage/social_reach.gd` (new): the walk, which always ends. `stage_ui.social_blocker`: the one question every input asks.
- `core/src/stage_song.c`: "song on" may name its creature (`target` of NOTE -1). 0 is the old behaviour, so old logs and goldens are unchanged. No new event, snapshot 27 and event 44 are still free,
  CP_STAGE_VERSION stays 10. **The library must be rebuilt**, or two singers side by side behave as before.
- `tools/proof/proof_run.py`: gives Godot an absolute user folder (the relative one was ignored and wrote into the player's own).
- `make godot-social-any-test`, `make godot-social-any-evidence`.

## Starting values (checked by the test, no source)

`social_reach.gd`: 1.2 s standing still = blocked, 10 s without getting nearer = running away, 2 minutes in all. `stage_ui.gd`: 2.5 s of an empty song screen, 4 s behind a creature that walks away,
0.6 s of held walk on arrival.

## Suites

| Suite | Exit | Result |
|---|---|---|
| `make -k test` | 0 | all pass (run before the last wording and drawing changes, which are GDScript only) |
| `make proof` | 0 | pass (same) |
| song-test | 0 | all pass, with the new LT10 (a named singer) |
| godot-social-any-test (new), twice in a row | 0 | 129 + 54 checks, 0 failures |
| first-quest e2e | 0 | 27, 0; tick 8371, hash `70589d78ff8dd7a9`, as expected |
| first-loop-valley-check | 0 | 390, 0 |
| godot-test | 0 | 4819, 0 |
| devtools | 0 | 6791, 0 |
| play | 0 | 251, 0 |
| actions | 0 | 555, 0 |
| studio | 0 | 0 failures |
| nest-edit | 0 | 16, 0 |
| run-attack, route-events, nest-family, pointer | 0 | 0 failures |
| godot-social-test (`social_flow.gd`) | 2 | 22, **1 failure, the same on the base** ("three clues complete the chain": it reads species 0, the creature is a Babosa) |
| godot-verb-target-test | 2 | 50, **4 failures, the same four on the base** |
| creature (known red) | 2 | 1646, 6 failures (the leg fingerprints) |
| camera (known red) | 2 | 4, 1 failure |

No golden was recorded again and no threshold was changed. The new test ignores one engine error line, "triangulation failed", from the mode ring drawing an empty arc: it was printed 772 times on
the base too.

## Not verified

- Not played on a real graphics card or by a person. The pictures are software GL.
- "Asleep", "already friends" and "family not with you" were checked by writing the state, not by playing up to it. Acechalunas asleep by day is real.
- The bird line has no test of its own (the sea bell has).
- Windows and packaged builds were not rebuilt.

## For the owner

1. Should raiders be befriendable at all? Today they are when calm, and refuse in their own ground.
2. With B armed, a click on an angry creature no longer bites: it says why it will not listen. F, or Esc and then a click, attacks. In a fight clicks bite as always. Right?
3. The herd: is it fine that only the leader can decide, with a line saying so?
