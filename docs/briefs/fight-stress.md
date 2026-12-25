# Stress test of the fight

Decision: A270.6 (owner 2026-12-25: "perhaps we can make a stress test on the attacking core loop to see if we can improve it"). Tracker test: **AL-23**. Pillars: 2 ("fights are face-offs you read, not chases") and 3 ("the pack is yours").

Worktree `/home/diego/Desarrollo/cpore-wt/combat-pass`, branch `fix/combat-pass`. This task starts only when the seven changes of `docs/briefs/combat-pass.md` are committed there: testing earlier would measure the old fight. Do not merge into any other branch and do not push.

## What the owner wants to know
Is the fight good, and where is it weakest? The loop is: close in, the foe warns, the player dodges or is bitten, the player bites, the pack bites with them. This task plays that loop many hundreds of times with players of different skill and with players who try to break it, names the three worst faults with their numbers, fixes the ones that are small, and hands the owner five short fights to judge. Bots find what is broken. Only the owner can say what is fun.

It adds no attack, no species and no on-screen text.

## The players (bot policies)
Build them as one bot with settings, so a policy is a line of numbers and not a new script. Ticks are 0.1 s.

| Policy | What it does |
|---|---|
| Clicker | Clicks the foe as fast as the bite allows. Never dodges, never moves away. |
| First-timer | The bot the combat pass already uses: dodges only once the picture has shown it how. |
| Normal | Dodges 60 % of the warnings it can see, 4 ticks after the warning starts. Bites when the bite is ready. |
| Expert | Dodges every warning it can see, 3 ticks after it starts. Holds its bite for the open moment when one is coming within 10 ticks. |
| Runner | Fights like Normal, runs away whenever its health is under half, comes back when the foe turns away. |
| Loner | Fights like Normal after sending every pack mate home. |
| Idle | Walks into the fight and then does nothing. |

The reaction delays are **starting values**: a person's simple reaction to something seen is about 0.25 to 0.3 s, and choosing a key on top of it costs more, so 3 ticks is a fast player and 4 an ordinary one. The owner's own five fights are the check (AL-23).

A warning counts as one the bot "can see" only if the attacker is inside the camera's view for the whole warning. Use the real camera for this where the run has one; where it does not, say so beside the number.

## The fights
1. **The thief**, at the catch, with the siblings.
2. **One raider scout against the player alone**, on open ground.
3. **The mound with its guards**, pack of three.
4. **The mound with its guards**, player alone.
5. **The raider that comes after evolving**, once with the spines and once without them.

Run every policy on every fight: at least 60 runs a cell, 20 on each of the seeds the combat pass used. Where a fight needs no drawing, run it on the core without Godot; it costs far less. Say which numbers came from the core and which from Godot.

## What to measure in every cell
- Win, death, or no end within 120 s.
- Length of the fight: median and the 90th percentile.
- Health the player has left.
- Dodges tried and dodges that worked; bites the player took.
- Share of the player's bites that landed on an open foe.
- Share of the foe's health removed by the pack, by the player and by the spines.
- Dead time: stretches of more than 3 s in which nobody warns, bites or dodges, as a share of the fight.
- Bites the player took with no warning they could see.
- Strikes that pile up: more than two warned strikes aimed at the player inside 5 ticks.
- Clicks that should give a bite and give none within the bite clock plus 5 ticks.

## The questions, and the numbers that answer them
Every number is a **starting value**. AL-23 checks it, and the owner's five fights decide.

| Question | It holds if |
|---|---|
| Does skill pay? | In fights 1, 2 and 5 the Expert loses at most half the health the Clicker loses, and wins at least 20 % sooner (median). |
| Is the dodge worth learning? | Normal beats Clicker on health left in every fight. If Clicker wins as often and as cheaply, the dodge does not pay: fault. |
| Are the spines worth taking? | In fight 5 the spines remove 15 to 35 % of the raider's health, and the fight ends sooner with them than without. Under 15 % they are not felt; over 35 % they win the fight alone. |
| Is the pack yours, and not the player? | Idle wins under 20 % of fights 1 and 3. Loner still can win fight 2 and wins fight 4 in the 45 to 70 s the combat pass set. Fight 3 is at least twice as fast as fight 4. |
| Does it drag? | No cell has a 90th percentile over twice its median. Dead time stays under 20 % of any fight. No fight fails to end. |
| Is a death deserved? | No bite taken without a warning the player could see, in at least 95 % of bites. No death in which the player went from over half health to zero inside 3 s. |
| Can it be broken? | Runner is never better than Expert on both health and time. Running does not reset the foe's health or lose it for good in more than 5 % of runs. |
| Do clicks become bites? | 0 clicks lost. (The owner was stuck at the mound in package 7 because bites landed and nothing showed it.) |

## Then
1. Write the table (policy by fight) and rank the faults: the three that would most change how a fight feels, each with the cell that shows it and one proposed change with the number that would show it fixed.
2. Fix what is a number or a few lines, each fix in its own commit with the cells rerun before and after. Anything that needs a new rule, a new animation or a change to what the brief of the combat pass fixed goes into the report for the owner instead.
3. Rerun every changed cell and the suites of the combat pass.

## The owner's five fights
Bots cannot tell fun from boring. Make the five fights above startable one by one, each in under 10 s from launch, from the dev console or a launch argument, with no new on-screen text. Write the five commands in the result note. The owner marks each fight fun or boring in the tracker (AL-23) or with the in-game note key.

## What must not change
- No stage-version bump. Snapshot 28 and event id 44 only if the combat pass already took them.
- No new attack, species, part or on-screen sentence.
- The seven proofs of the combat pass stay green; if a fix here moves one, say which and why.
- A fix that changes a gameplay number says in its commit which cell measured it.

## Machine rules (hard)
One Godot at a time, behind a lock. Software GL only or `--headless`; every Godot run with `--audio-driver Dummy`, `timeout`, `nice -n 10`, isolated user data inside this worktree's `build/`. Kill only by the pid you recorded; never `pkill`, `killall` or `kill $(pgrep …)`. No installs, no pushes. Commit as you go; never leave a dirty tree. Give costs as counts, not timings.

## When you finish
`docs/briefs/fight-stress-result.md`: the table, the ranked faults, what was fixed with before and after, what waits on the owner, the five commands, and which numbers came from the core and which from Godot. Then a final report in plain words for a reader who does not program: the outcome first, what you ran and what you inferred.
