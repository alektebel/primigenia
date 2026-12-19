# EV-1 result: the prologue can always be finished (model explored in full) and three evals

Branch `eval/prologue-proof`. Brief: `prologue-proof.md`. Tracker test: EV-1.

## Handoff (kept current; read this first if the machine was turned off)
- Everything is committed on `eval/prologue-proof` (not merged, not pushed). Part 1 (`make proof`, about 45 s) and Part 2 (`make eval-clumsy` about 12 min, `make eval-notes`, `make eval-dna`) are all built and were run.
- State of the checks on this branch: `make proof` PASS; `make eval-clumsy` FAIL (8 of 160 runs, see below: a deliberate-harm dead end and lineages lost without dashing); `make eval-notes` FAIL on note 154752 (the editor still prints the core's number); `make eval-dna` PASS.
- Needs the extension built once (`make godot`; `godot/bin/libcpore.linux.template_debug.x86_64.so`). Build products are in `build/` (ignored).
- Never commit `godot/scenarios/creature/after_first_loop.*` if a test run regenerates it. Never commit `feedback/` or the owner's notes (eval-notes only reads them).
- Nothing waits on the owner except the merge decision. Open choices for the owner: whether `make eval-clumsy` should stay red until the two game findings are decided (leader and grazers), and whether a player who never dashes should be able to lose the lineage at the raiders' mound.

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

## Part 2: the three evals

All three run the real C core and the real `quest.gd` (no scene): `godot/game/tests/prologue_lab.gd` builds the first-loop world the way `island.gd` does (same island, seed, roster, lineage install), steps it, and evaluates `quest.gd` every tick, paying the quest rewards through the real QUEST order like `first_quest.gd`. The bots (`prologue_bots.gd`, `prologue_clumsy.gd`) play only through real verbs (GO, HEADING, ATTACK, EAT, GIFT, BEFRIEND, RECRUIT, DASH) and the nest edit; nothing changes the world another way. A run takes about 1.4 s to build and 15 to 60 s to play.

The competent bot is state-driven (not a fixed script): it plays what is missing from the quest, from any state. Its choices came from the lab: it walks into the raiders' hollow with GO and bites the mound with the bite order (like `first_loop_e2e.gd`), it does not flee, because the player's hp never comes back (only a respawn restores it, `stage_world.c`), and a bot that fled at 18 hp never broke the mound (seed 18, 20 000 ticks). When the planner refuses a GO from a steep cell ("unreachable", error -4) it walks by heading and turns 45 degrees each 60 ticks it stands still.

### eval-clumsy (`make eval-clumsy`, 20 seeds per bot, budget 16 000 ticks = about 4 times the competent median)
Pass: every run reaches the last task in the budget and no run ends in a dead-end state of the model (read from the real state: no live herd leader, or fewer live grazers than friends still needed). Median tick is over the runs that reached that task.

| bot (the bad stretch, then the competent bot) | seeds finished | lineage lost | dead end | egg_back | friend | recruit | nest | evolve |
|---|---|---|---|---|---|---|---|---|
| competent (no bad stretch) | 20/20 | 0 | 0 | 1012 | 1978 | 2275 | 3759 | 3886 |
| scout-far (kills both scouts at the mound before the raid) | 20/20 | 0 | 0 | 3899 | 5155 | 5463 | 3901 | 5824 |
| scout-mound (does nothing until the scout is home) | 20/20 | 0 | 0 | 2054 | 3340 | 3644 | 2056 | 4011 |
| dies-in-raid (stands still in the guards' fight until dead once; 1 death) | 20/20 | 0 | 0 | 994 | 1951 | 2257 | 3686 | 3812 |
| ignore-3000 (wanders 3000 ticks) | 20/20 | 0 | 0 | 4005 | 5287 | 5592 | 4007 | 5959 |
| friend-first (the herd ritual before the raid, until tick 1500) | 20/20 | 0 | 0 | 3016 | 3845 | 4142 | 3018 | 4504 |
| never-dash (competent bot with the dash switched off for the whole run) | 13/20 | 7 | 0 | 990 | 1971 | 2273 | 4024 (13/20) | 4147 (13/20) |
| wrong-targets (bites two random grazers or Zanco, the leader included) | 19/20 | 0 | 1 | 2033 | 3319 | 3634 (19/20) | 2241 (19/20) | 4045 (19/20) |

Result: **FAIL, 8 of 160 runs**, both real and both kept (no patch):
1. **wrong-targets seed 1: dead end ("grazers-gone").** The bot bit two grazers dead; with the leader alive but only one other grazer left, "A second grazer" (two grazers in the pack) can never finish. This is the model's finding 3 happening in the real game (run stopped at tick 2150, task done: egg_back, friend).
2. **never-dash: the lineage is lost in 7 of 20 seeds (1, 2, 5, 7, 10, 12, 13) at the raiders' mound,** after egg_back, friend and recruit, with three deaths (the three eggs are the lives). Without dashing, the guards win the mound fight. Not a logical dead end (lineage lost is the designed end), but "never dashes" is a bad player the brief wants to pass and it does not. Whether the competent bot's dash is what saves the other 13 is the likely reason (it dashed 20 to 25 times per run in the runs I printed); not measured per seed.
Other things the runs showed:
- Every other bot finishes, and the slow ones by a wide margin (ignore-3000: about 6000 ticks, 1.5 times the competent run): the chain does not punish time.
- **The player's hp does not regenerate.** After a hard mound fight a player at 18 hp has no way to heal except to die (respawn restores hp, costs an egg). A bot that flees from such a fight cannot ever finish the mound (found as seed 18).
- **A steep cell can refuse GO** ("unreachable", -4): after the bite order walked the player to a grazer (wrong-targets seeds 1 and 4) the player stood on a cell with grade 1.15 to 2.0 where every GO and GO_NEST was refused and a heading toward the mound did not move. Turning the heading by 45 degrees every 60 ticks freed it (seed 4 then finished). A player who only clicks to move would be stuck there until the bite order or a heading moved them.

### eval-notes (`make eval-notes NOTES=<dir>`; default `~/.local/share/primigenia/feedback/notes`; rules in `tools/eval/notes_rules.json`)
| note (time in the folder name) | rule | result |
|---|---|---|
| 154955 | the egg task can be finished from the saved state | PASS: from tick 4135 (egg in the mound, scout dead, 1 egg left) the competent bot breaks the mound and finishes in 568 ticks |
| 155726 | U recruits the bonded creature and the song screen closes | PASS: the existing scene test `recruit_song_test.gd` run on the note's scenario, 4 checks, 0 failures |
| 154752 | the editor refusal shows words and no code | **FAIL**: in that state the core refuses the evolve with -24 (not enough DNA, 63 DNA) and `studio.gd` (`_nest_confirm`, `_nest_apply`) prints the number in 3 refusal lines, for example `"Evolution refused (%d)."`; the status line has words for -24, the toast under it still has the code. Checked on the text of `studio.gd`, not by running the editor |
| 155114 | no bush more than 0.25 m off the ground | SKIPPED, not passed: the branch with a bush-height check is not in this tree (`godot/game/island/bush_ground_check.gd` is the file the rule waits for) |

With the directory missing: prints `SKIP: the notes directory does not exist` and exits 0 (tried with `/nonexistent/dir`). The notes are only read. The ids in the brief are the times in the folder names (`20261219-154955-23d1d8`), found by that part.
Observation, not investigated: `Scenario.state_is_old` (`godot/devtools/scenario.gd`) answered true for all 24 notes, though each restores cleanly with a matching hash; it compares the layout with `int(w.layout())`, and `layout()` returns a hex string.

### eval-dna (`make eval-dna`; reads the runs eval-clumsy just played, or plays them)
The need is read from the core: `prologue_threshold.gd` grants the spines, pays DNA through the real QUEST order and bisects the real nest edit: refused with ERR_NO_DNA below, decided on other grounds at or above. Result on this branch: **100 lifetime DNA** (60 after A242.11 changes the literal in `stage_genome.c`; the eval would read it without edits).

| bot | DNA when "Make a friend" opens (min / median / max) | when "Grow with the spines" opens |
|---|---|---|
| competent | 28 / 28 / 29 | 131 / 244 / 251 |
| scout-far | 67 / 118 / 147 | 142 / 194 / 222 |
| scout-mound | 78 / 170 / 179 | 154 / 246 / 255 |
| dies-in-raid | 29 / 30 / 33 | 143 / 222 / 250 |
| ignore-3000 | 139 / 176 / 189 | 213 / 250 / 260 |
| friend-first | 59 / 175 / 184 | 130 / 246 / 255 |
| never-dash (13 runs got there) | 27 / 28 / 28 | 188 / 211 / 255 |
| wrong-targets (19 runs) | 57 / 183 / 208 | 176 / 260 / 282 |

Weakest player at the body-change task: **130 DNA** (friend-first, seed 8), need 100, margin +30. **PASS.** The other tasks have no DNA gate (`egg_back`, `friend`, `recruit`, `nest`), so the table only shows what the player holds. The margin is larger than the model's 106 because breaking the mound means killing its guards, and every kill pays DNA; with the need at 60 (A242.11) the margin is +70. The players who never opened the task (7 never-dash lineages lost, 1 wrong-targets dead end) are counted in eval-clumsy, not here.

### Existing assertions changed
None. No game file was edited: the change is new files (`tools/proof/`, `tools/eval/`, `tests/test_prologue_tie.c`, `godot/game/tests/prologue_*.gd`), `Makefile` targets and `godot/README.md` rows.

### What I did not verify
- The proof covers the abstract model. Real transitions I did not model stay invisible to it (see "What is NOT tied").
- The eval bots play on greybox seeds 1 to 20 only (the first-loop island); other islands and the seed set of a real player are not covered. 20 seeds per bot is a sample, not an exhaustive search.
- The model's second finding (only two grazers can ever bond, `bonds<2`) is confirmed on the core by the tie test but no clumsy bot reached it (the real runs ended earlier or finished).
- Why 7 never-dash runs died (the dash is the likely cause) was not isolated by changing only the dash.
- The `dies-in-raid` bot died once in the seeds I printed; the table does not show deaths per run.
- `make eval-notes` rule 154752 reads the refusal text from `studio.gd`; the editor was not run. Rule 155114 was not run (its branch is absent).
- Not run: the full `make godot-test` / `make test` suites; I added no code to the game, only new files. `make proof` was rerun after the last model change (PROOF OK).
