# Fights in the alpha: the combat pass

Decisions: A265 (four changes, no new attacks), A266.3 (fight camera), A266.4 (friends back after death). Tracker test: **AL-14**. Pillars: 2 ("fights are face-offs you read, not chases") and 3 ("the pack is yours").

Worktree `/home/diego/Desarrollo/cpore-wt/combat-pass`, branch `fix/combat-pass`, from `integration/alpha-candidate-5`. Work only there. Do not merge into any other branch and do not push. Before you finish, merge `integration/alpha-candidate-5` again (its agent may still add commits).

## Read first
1. `docs/briefs/alpha-candidate-5-result.md`, above all its section "For the combat pass": it names the file, the function and the numbers behind each change, and the traps.
2. `docs/reviews/hostile-playability-2026-12-22.md` and its second round if present: the faults this pass answers.
3. `AGENTS.md`: machine rules, the on-screen text rule, the rule that every gameplay number cites a source or is marked a starting value with its test.

## Why
The owner played package 7 and said "now the game is actually funny", then got stuck at the mound. The fights still have three holes: nothing teaches the dodge, the mound is a minute of clicking alone, and the spines the player earns change nothing they can feel. Every number below is a **starting value**; the test beside it is what checks it, and the owner's play of package 8 decides.

Commit each change by itself, in this order, so a partial pass is still usable.

## 1. The first fight teaches the dodge (A265.1)
The thief is caught at 3 m. Today it has 45 hp and often dies before it bites once, so there is nothing to dodge.
- When the player reaches it, the thief turns to face them and **warns with a clear gesture** before it strikes. Its first warning lasts 15 ticks (1.5 s), its later ones 10; other foes keep their 6.
- It gets that first bite off: the pack does not kill it before the bite resolves. Choose the smallest lever (the pack holds back during the first warning, or the thief's health) and say which.
- A bite that misses a dodging player already leaves the attacker open for 12 to 17 ticks. On an open foe the player's bite now does **2 times** its damage, so a dodge is plainly the strong move.
- The first time the thief warns, the game shows the dodge control as a drawn key or mouse picture beside the player for as long as the warning lasts. No sentence. It shows again on each warning until the player has dodged once, then never again.
- The word "ABIERTO" over an open foe goes, in every language: the open moment reads from the foe's stagger, a pulse on the target ring and a sound we own.

| Proof (first-timer bot, 60 runs on each of seeds 1, 7, 42) | Number |
|---|---|
| The thief completes at least one bite attempt | at least 95 % of runs |
| The bot that reacts to the picture dodges at least one bite | at least 70 % |
| A bite on an open foe against a normal bite | 2.0 times |
| Length of the fight, median | 6 to 15 s |
| The player dies in this fight | under 2 % |

## 2. The mound is a short pack fight (A265.2)
Today only the player bites the mound: 190 hp, one bite every 40 ticks, about a minute.
- Pack mates that follow the player (siblings and friends) bite the mound with them. A mate that a guard attacks fights the guard instead.
- Derive each mate's bite clock from the tick and the mate's index if you can, so no field is added.

| Proof (bots as above) | Number |
|---|---|
| Mound falls, pack of three, guards alive, median from the first bite | 15 to 25 s |
| Mound falls, player alone | 45 to 70 s (still possible) |
| At least one guard engages during the fight | at least 90 % of runs |
| First-timer dies at the mound | between 3 % and 15 % (the guards are the danger, not a wall) |

- A dead guard lying in front of the mound takes the click meant for the mound today (it becomes an order to eat the body; found by the candidate 5 agent, `review2` seed 7). While the mound stands, a click that hits both goes to the mound. Proof: 0 of 200 clicks on the mound with a body in front give an eat order.

If it costs little: the mound breaks over about half a second instead of in one frame (drawing only).

## 3. The herd before the mound (A265.3)
Done on candidate 5. Keep its test green.

## 4. The spines are felt (A265.4)
The spine part (`pua`) is cosmetic today.
- **The rule.** A creature that bites a body carrying a part marked as thorns takes damage and flinches: 30 % of its own bite, at least 3 hp, and the hurt reaction it already has. The mark lives on the part in `parts.json`; a species' own drawn spines do not count.
- **The fight.** After the player first has control with the spines, a raider comes at them within 20 to 40 s and bites first, without the player looking for it. Use what exists (a straggler, the leader, the raid clock) rather than a new system.
- **The end waits.** The end card or closing film never starts during a fight (already so) and, for a player with spines, not before this fight is over; if the raider cannot reach the player within 60 s the end stops waiting.

| Proof | Number |
|---|---|
| Every species' combat profile before and after this change | identical, except bodies that carry the mark |
| The raider that bites the spined player loses health on that bite | every bite, in a C test |
| The spine fight happens before the end | at least 95 % of bot runs; the end is never blocked for more than 60 s |

## 5. The fight camera (A266.3)
Hostile review 2 measured about 120 degrees in a second at the mound, with the player hidden.

| Proof (the mound fight scripted, plus 20 bot fights) | Number |
|---|---|
| Camera turn rate in a fight | never over 40 degrees per second |
| Player hidden by the mound, a hill or a tree | never longer than 0.3 s |

Raise or pull the camera back rather than swing it.

## 6. Friends back after death (A266.4)
When the player dies and hatches again, the pack they had at the moment of death (siblings and friends still alive) is with them at the nest within 10 s. Nobody has to be sung to again.

## 7. Raider sizes (a small fix from A263.1)
The thief is now drawn at 0.726 so the egg fits its head, which makes it bigger than the mound's guards (0.52). Draw them in order: scout 0.726, guard 0.80, leader 0.90. Drawing only; hit circles stay. Put the before and after side by side in the evidence: the owner confirms in package 8. Check that clicks on the drawn bodies still land (the candidate 5 agent's test: 388 of 388).

## What must not change, and what may
- **No new attack, species, zone or on-screen sentence.** A drawn key picture is allowed in change 1; say in the result note why each thing on screen is needed.
- **Do not bump `CP_STAGE_VERSION`.** It goes to 12 once, on the merged tree; the comment line is in the candidate 5 note.
- **Snapshot.** Avoid new fields. If one is truly needed, take snapshot **28** in the same commit as the layout change and say so in the first line of your report.
- **Event ids.** Next free is **44**. Take it only if the screen needs a new event; say so.
- **Golden.** It will move. Record an interim one with every scenario re-made in the same commit, as candidate 5 did (`4152 d8ed229c5fdfc50f` there). Never re-save `scenarios/creature/after_first_loop` by accident: `first_loop_e2e.gd` seed 1 `friend_first` writes it.
- The proof model and its C tie move with change 2: keep them in step.

## Tests to run before you report
The C tests; the suites your changes touch; the first quest end to end; the chase test of candidate 5 (its numbers must not get worse); 100 bot runs of the whole alpha with deaths per stage. The five suites that were already red on candidate 4 and 5 (camera, verb-target, ui, social, heights) are listed with their counts, not fixed, unless your change is what a red test is about (the camera one may be).

## Evidence
`docs/evidence/combat-pass/` (JPG): the warning gesture frame by frame; an open foe without the word; the pack on the mound; a raider recoiling from the spines; the raiders' sizes before and after. One page for the owner at `build/parts-review/peleas/index.html` (not committed): four clips of at most 10 s each (the first fight, the mound, the spine fight, a death and the pack back), named, with no other text.

## Machine rules (hard)
- The machine is overloaded (load over 100, swap full). Run **one Godot at a time**, with a lock. A timeout or a silent death is load before it is a bug: rerun once before you debug. Report costs as counts, not timings.
- Software GL only: `LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`, or `--headless`. Every Godot run: `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first for a new script.
- Isolated user data for every Godot run: `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` inside this worktree's `build/`. Never write to `~/.local/share/primigenia`.
- Kill only what you started, by the pid you recorded. Never `pkill` (in any form, `pkill -P` included), `killall`, or `kill $(pgrep ...)`.
- No installs, no downloads, no pushes. Never commit build outputs, `feedback/`, `.codex/`, `.kimi-code/`, or anything under `art/reference/`.
- To get a built tree fast, copy `godot/bin` and `godot/.godot` from `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5` (read only there), then rebuild the core.
- Commit as you go; `WIP:` commits are fine. Never leave a dirty tree.

## When you finish
Write `docs/briefs/combat-pass-result.md`: each proof number as measured, the lever you chose where the brief left a choice, what moved (golden, snapshot, event id), what was not checked, and what the merge with `integration/creator` and `ui/cinematics` will need. Then report in plain words for a reader who does not program: the outcome first, numbers with their unit, no file dumps.
