# EV-1 result: the prologue can always be finished (model explored in full) and three evals

Branch `eval/prologue-proof`. Brief: `prologue-proof.md`. Tracker test: EV-1.

## Handoff (kept current; read this first if the machine was turned off)
- Part 1 (model, proof, tie-ins, `make proof`): **done and committed**. `make proof` passes (about 45 s).
- Part 2 evals: not started (see the end of this note for the state as it moves).
- Never commit `godot/scenarios/creature/after_first_loop.*` if a test run regenerates it. Never commit `feedback/`.
- Build products live in `build/` (ignored). The Godot extension was built here with `make godot` (needs `_agent/godot-cpp`).

## Part 1

### What was modelled
`tools/proof/prologue_model.py`: the facts the five tasks of `first.json` read (`quest.gd` `holds` and `_remember`) and the events of the C core that change them. 24 rules, each citing the C function it abstracts. State vector (21 numbers): eggs the player holds, raid phase, scouts alive, scout on the raid, where the egg is (player / scout / mound / ground), mound broken, the quest's `egg_back` flag, herd (leader alive, free grazers, ever bonded, bonded outside the pack, of those never in the pack, in the pack), siblings in pack and at home, lifetime and spendable DNA (capped at the thresholds they are compared with), spare DNA sources, evolved, tasks done, lineage lost.

### Size and time
| run | states | transitions |
|---|---|---|
| branch rules, herd left alone (DNA need 100) | 45 498 | 346 904 |
| same, need 60 (A242.11) | 48 813 | 367 570 |
| herd harmed (a grazer or the leader dies, a friend is lost, DNA spent) | 931 447 | 9 175 764 |
| old rule (`--bug=egg-in-mound`), herd left alone | 49 702 | 367 178 |

Exploration is a breadth-first search in plain Python: 1 s for the main run, about 35 s for the harmed-herd run. `make proof` as a whole takes about 45 s.

### Properties proved (in the model, herd left alone; both DNA needs 100 and 60)
- **No dead end**: from every reachable state with the lineage alive, "all five tasks done" is still reachable.
- **No stuck task**: for each of the five tasks and every reachable state where it is open, some sequence of events finishes it.
- Invariants on every reachable state: the pack never holds more than three; the egg is in one place only; a broken mound never keeps an egg; no more eggs than the player ever had; DNA is at least the need whenever the body change opens (the margin at need 100 is 6 DNA: 45 task rewards + 25 mound + 12 + 24 from two friends, the model counts nothing else); a task is never undone, and (C check) a task is never paid twice.
- The **lineage lost** state (third death, no egg left) is reachable by design and is excluded from "dead end": it is the game's own end of a run. Shortest path: die, die, die.

### The old bug (`python3 tools/proof/prologue_model.py --bug=egg-in-mound`, run by `make proof` and required to FAIL)
Shortest path to a dead end for the owner's event: raid fires, the scout reaches the nest and steals the egg, the scout dies carrying the egg. Then the egg stays in the mound, a broken mound does not end the task, and all five tasks are unfinishable (21 266 dead states; the plainest one is only "the mound is broken": under the old rule even that did not close "Get your egg back").

### Findings in the current game (dead ends the model finds when the herd can be harmed; each confirmed on the real core by `tests/test_prologue_tie.c`, not patched)
1. **The herd leader dies** (before the first friend). Path: one event. The leader is the only one the gift and the call go to, and the call needs it alive and watching: with it dead the call is never made in 660 ticks, so no grazer ever bonds. "Make a friend", "A second grazer" and so "Grow with the spines" can never be finished. Real core line: `FINDING leader-dead: ... call_n=0, bonds=0`.
2. **Only two grazers can ever bond.** The herd offers the call only while fewer than two of its members have ever bonded (`stage_nest.c grazer_step`, `bonds<2`), and a bond that breaks or a friend that dies still counts. If either of the two friends dies or the player attacks it (the bond breaks), "A second grazer" can never be finished. Real core line: `FINDING friend-lost: two bonds used, one friend dead -> no call in 800 ticks`.
3. Killing grazers before they bond: three non-leader grazers exist and two are needed, so killing two of them is the same dead end (model path: two `a not yet bonded grazer dies` events).
4. Not a dead end but long: a player who kills both scouts before the raid leaves "Get your egg back" with nothing to do; the task closes only when the mound is broken (the dead-scout rule in `quest.gd _remember` can hardly fire: `fight()` runs before `cp_stage_nest_step` in the same step, which clears a dead scout from the raid, so the public state does not show it; the model leaves that rule out).
5. Spending: a player who spends all DNA in the shop and then uses every other DNA source cannot pay for the spines (8). Extreme; the model treats it as a harm rule.

All of these need a deliberate or clumsy act against the herd or the DNA; nothing in the normal course of play forces them. The brief asks for no patches.

### Tie-in table (real core, `build/prologue_tie`, each line checked by `prologue_model.py --check-tie`)
All 24 rules are tied. 31 cases. Every case prints the real before/after in the model's vocabulary and the model must contain the real after. DNA: the real core also pays a little incidental DNA (a species seen, exploring), so the model's DNA is a lower bound and the check is "real >= model"; every other field must be equal.

| model rule | real check (case) | pass |
|---|---|---|
| raid fires | raid-with-scouts, raid-no-scout | yes |
| scout reaches the nest, steals | steals, last-egg-kept (3 -> 2 eggs, the last egg is kept) | yes |
| scout reaches the mound | reaches-mound | yes |
| player hits the scout | hit | yes |
| scout dies carrying the egg | dies-carrying (egg on the ground, event 35/2) | yes |
| scout dies empty / idle | dies-empty, idle-dies | yes |
| pick up | pickup (event 35/3, 3 eggs again) | yes |
| mound broken | break-egg-in-mound, break-egg-on-scout, break-plain (egg back, pua found, +25) | yes |
| sortie, sortie end | sortie, sortie-end | yes |
| player dies | death-1, death-last | yes |
| herd bond | bond-pack-full, bond-room | yes |
| recruit, disband friend/sibling, rejoin | recruit, disband-friend, disband-sibling, rejoin-sibling | yes |
| friend lost (pack, bond broken by an attack, outside) | friend-dies, friend-attacked, outside-friend-dies | yes |
| grazer dies, leader dies | grazer-dies, leader-dies (+ the two findings) | yes |
| other DNA, spend all | other-dna, spend-all | yes |
| evolve | evolve (pack cleared, three new siblings, the friend waits outside; threshold 100 found by bisection; 7 spendable refuses) | yes |

Numbers asserted equal to the core: 3 eggs, pack of 3, pua cost 8, scout kill 12 DNA, the five raiders' kills pay 108, evolve threshold 100 (read by bisection), bond 6, ally 12.

Completion conditions: `godot/game/tests/prologue_quest_tie.gd` runs the real `quest.gd` on the real first-loop `CporeWorld.state()` schema, with the facts set to each of 48 combinations, against the model's table: 0 failures.

### What is NOT tied, and how strong the tie is
- **The proof is about the abstract model.** The tie-in checks make the model agree with the real core on the transitions I abstracted; they do not prove the C code has no other transition. A real event I did not model (see below) is invisible to the proof.
- The real checks run on **flat ground with the AI off**, a world of the first loop's shape (4 grazers, 5 raiders with 2 scouts, three siblings); creatures are placed by the test where the step needs them, and the raid, herd beats, bonds, pack and death rules are the core's own code. Walking, fighting and terrain are not part of it: "the player can reach the mound / the egg" is an assumption.
- Not modelled: sibling deaths (they only free pack slots); other bonded species (Zanco) taking pack slots; fights as such (a death is a free event); the wild creatures' own movement; eating, digging and fossil finds as DNA (only a lower bound); the day/night cycle; save and load.
- The quest glue `first_quest.gd` (QUEST payment) is replicated in the C test, not run; the quest flag logic in the C test is a replica of `quest.gd _remember`. `quest.gd` itself is checked by the GDScript tie.
- `tot`/`bal` equality is lower-bound only.
- "Eventually" events (the next raid 2400 ticks later, the sortie end) are treated as events that can always be waited for.
