# goals-obvious: the prologue says what to do now, where, and when it is done

Branch `ui/goals-obvious`, from `integration/alpha-candidate` (905f9ac3). Front end only, no C change, no new rule.
Pillar: the first loop of `docs/VISION.md` (nest, herd, raid, growth). Advances the alpha gate of `docs/plans/alpha.md` (a newcomer finishes the prologue unaided).
Owner, 2026-12-22: "Can the plan be obviously completed? Can you make It a bit obvious?"

## Audit (before any UI change)

**Can it be completed today? Yes.** Six runs on the unchanged UI (seeds 1, 7, 42; friend first and nest first) reached the end card with no death and no stuck state.
**Is it obvious? No.** The bot knew the way; the screen does not say it.

How it was measured: `godot/game/tests/goals_test.gd bare`, headless, the full game scene, with the real click and key handlers except three things the base UI does not
tell the player (it locks the herd leader before answering, orders the recruit by id instead of pressing U, and adds the spines through the editor's model). The bot reads
its next move from `goal_guide.gd`, which was drafted first as the bot's brain. The sim runs at 10 ticks a second (`stage_world.gd DT = 0.1`), so 600 ticks are one minute at 1x.

### Play time of a bot at 1x, in minutes (time spent on each task)
| Seed, order | Egg | Friend | Second grazer | Nest | Grow | Total |
|---|---|---|---|---|---|---|
| 1 friend first | 2.0 | 2.4 | 0.6 | 2.0 | 0.2 | **7.2** |
| 7 friend first | 2.0 | 2.3 | 1.0 | 1.9 | 0.2 | **7.5** |
| 42 friend first | 1.8 | 2.3 | 0.6 | 2.1 | 0.2 | **6.9** |
| 1 nest first | 2.0 | 1.7 | 0.6 | 1.7 | 0.2 | **6.2** |
| 7 nest first | 2.0 | 1.8 | 0.6 | 1.8 | 0.2 | **6.4** |
| 42 nest first | 1.8 | 2.1 | 1.8 | 1.8 | 0.2 | **7.7** |

About 7 minutes for someone who never hesitates. The time inside the editor and the 5 s before the end card are not counted (the world is paused or finished). How long a person
takes is **not measured**: it needs people. The first 1.2 to 1.5 minutes are waiting for the scout (`raid_t` 700 to 900 ticks).

### Step by step
| Step | What must be done | What the screen says today | Would a newcomer know? | How they learn it is done |
|---|---|---|---|---|
| Egg: wait | Stay by the nest | "Un explorador vendrá pronto… Quédate cerca" | Yes | Moment line and cue when the scout comes |
| Egg: scout comes | Bite it, or let it take the egg | "Detenlo antes de que escape". No mark until it has the egg | Partly: where from? | See dead end 1 |
| Egg: stolen, dropped | Click the scout; pick the egg up | Good text, "!" on the scout and the egg | Yes | "Tarea cumplida", first dot |
| Friend + nest open together | Choose one | Title "Primer ciclo" (says nothing), a five-line hint about the friend only, two sub-lines | No | |
| Friend: approach | Hold Alt and walk to the leader, 75 m away | "acércate despacio". Alt is never named. Which creature is the leader is never shown | No | English line "Beat 1…" |
| Friend: scared | Wait 40 s | English line for 3.5 s, then nothing | No | |
| Friend: reeds, twice | Click the reed 30 m away, back to the leader, G | "comparte dos cañas"; a tiny label on the reed | Partly | English line |
| Friend: the call | Befriend (B) on the leader, then keys 1 to 4 in order | English "Leader calls…" for 3.5 s. **The task card is hidden** (a creature is selected). Without B the keys do nothing | No | |
| Friend: join | Send a sibling home, then U | English "waits for a free pack slot"; the task card is hidden. U can pick the sibling just sent home instead | No | "Tarea cumplida" |
| Second grazer | One more reed, four notes, send home, U | Same | No | Same |
| Nest | Walk to the mound, click it until it breaks | One sub-line; the hint for it is never shown while "friend" is open. The mound has a label when near | Partly | Dot, moment |
| Grow | Go home, E, add the spines, Hecho, confirm | "crece tras ganar 60 ADN total y conseguir las púas": reads like a condition not yet met | Partly | Moment |
| End | | "Gracias por jugar / Este es el final de la alfa". Behind it the card already shows a new task, "Excava" | Mostly | |

Two more things seen in the stills: "Tarea cumplida" waits in a queue behind other lines, so it can come late; and nothing but faint pulses on the small map points anywhere.

### Wandering off, other orders, dead ends
1. **Stale task (confirmed, seed 1, `meet`).** Kill the scout on its way in, before it takes the egg, and the task stays open with "un explorador viene" although nobody comes. The bot
   had to break the mound to go on: the egg task closed at tick 2233 instead of 1177. Doing the right thing well is punished. The card's own text says "detenlo".
   In C the herd also ignores the player until the next sortie or the broken mound (`stage_nest.c opening_raid_resolved`). That is a rule, not touched here: the guide sends the player to the mound.
2. **The scout leaves with nothing** (read in code, not run): generic hint, no place.
3. **Releasing Alt while still moving near the leader scares the herd** (seen in most runs, 40 s lost). Recoverable.
4. **Herd emptied** (grazers killed): a new one comes at dawn (A243.1). Recoverable, but nothing says so.
5. **Quitting in the 5 s before the end card**: the card never shows again (read in code).
6. **The one real way to lose:** no eggs left after repeated deaths ends the lineage. That is designed (A242/A243) and has its own screen.
No other permanently failed step was found. Both orders work.

## What to build (lightest first)
1. `game/stage/goal_guide.gd`: from the public state, one goal per open task: one plain sentence, one place, one thing to click.
2. Task card: title = the goal in front, "También: …" for the other open task. The goal is the nearer task once the player is within 25 m of it, else the first (starting value).
   The card stays visible with a creature selected; the creature card moves below it.
3. `ui/goal_mark.gd`: a small copper diamond over the goal with name and distance; off screen, an arrow on an oval. Same places on the minimap. Hidden in fights and menus.
4. Done beat at once: the dot fills, "Tarea cumplida" goes to the front of the queue, the existing chime, and the next goal is on the card.
5. Reminder after 60 s with no progress (starting value): the goal line again, marks brighten.
6. Leader's call: the leader is put in Befriend by itself so 1 to 4 answer. U prefers the new friend over a sibling sent home.
7. Dead ends: 1 closes the task when the scout dies on its way in; 2, 4 get their own line; 5 shows the card on load.
8. End card: "Fin de la alfa", what was done, play time. "Excava" waits until it closes.

Not here: the English herd lines and the refusal messages (branch `fix/social-any`).

## Proof
`goals_test.gd` without `bare`, both orders, seeds 1, 7, 42, plus `meet`: at every step a non-empty card, a mark on a place that exists and can be walked to, a done beat per task, and the end card.
First-quest e2e stays at tick 8371, hash `70589d78ff8dd7a9`.

## Changed while building (after looking at the stills)
- The creature card stands beside the task card, not under it: the verb bar is under it.
- Only the goal on the card gets a mark in the world; the small map shows both. Two marks were clutter.
- The mark turns into an arrow when the place would sit under a card.
- U and Befriend are put down when their step ends: U stayed armed and the next click near a packmate could send it home.
