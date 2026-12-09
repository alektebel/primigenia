# Brief: five combat experiences in the blob lab

Branch `lab/blobs` (this worktree, `/home/diego/Desarrollo/cpore-wt/blob-lab`), on top of the merged stages 1 to 3. Tracker test **LAB-4**. Decisions A228, A229, A226, A227.
Read `docs/briefs/blob-lab-merged-result.md`, `godot/lab/blobs/README.md` and `docs/evidence/loco/labels/README.md` (the owner's past complaints about fights, in their words) first.

## Why (owner, 2026-12-09)
"create up to 5 combat experience variations in order to debug them", "go with the five, keep jaws", and "you dont need to animate everything btw. only the functional attacks per se, maybe with some naive animations". The owner compares whole fights, not single switches, and picks the alpha's fight by 2026-12-12. Blob gestures stay blob-simple: swell, squash, lunge, a line, a flash. Readability is what matters: who attacks, when it lands, how far it reaches.

## What an experience is
A preset file `godot/lab/blobs/experiences/<id>.json` (new registry kind, one file per item, same rule as the others: adding one needs no edit elsewhere) that sets: fight style, tunables overrides, the player's kit, the default foe set (brain, kit, size, count), friends, hit feel (pause, pushback, flash), and a three-line description. Any mechanic an experience needs that does not exist yet is added as a small rule module (`rules/<id>.gd`, also a registry kind) switched on by the preset, so it can be reused by another preset and turned off live.
Keys: `F6`..`F10` jump to experience 1..5 (restart the fight with its defaults); `Shift+F6..F10` apply only its rules and numbers and keep the current kit and foes. If F6-F10 clash with anything, say so and pick the nearest free keys. The HUD shows the experience name and its three lines; the help page lists them. Everything stays live-tunable on top of a preset, and `F5` saves the current state as a new experience file in `user://blob_lab/experiences/` that shows up in the cycle (`Shift+Tab` cycles experiences).
Launch: `--blob-lab=x:<id>`.

## The five (numbers are starting values unless a source is cited; mark each in its file)
1. **duelist**: style `duel`. Foe wind-ups scaled so the shortest foe attack is 600 ms (A222); player bite 300 ms. Sidestep with a short invulnerable window (tunable). A foe that misses is open for its recovery plus a punish bonus (damage x1.5 in that window). One foe by default, `brawler` brain with a clear rhythm (attacks, pause). Kit: bite, dodge, guard, claw_swipe.
2. **brawler**: style `melee`. Player bite wind-up 150 ms, aim help 25 degrees, dash with cooldown and no invulnerability, hit pause 80 ms and pushback 0.6 m on every hit (already tunables), a three-bite chain where the third pushes further. Foes telegraph 500 ms. Two foes by default.
3. **hunter**: style `melee` plus rules `run_up` and `stamina` and `flee`. An attack started above run speed gets damage x(1 + k * speed share) and a longer lunge; pounce and charge only start from a run. Sprint drains stamina, standing or walking refills it, an empty bar means no sprint and slower attacks. A foe under 40 % health flees at its own sprint speed and is worth chasing (a hit from behind on a fleeing foe is a knockdown). Foes: one `skirmisher`, one `coward`. Kit: bite, pounce, charge, dodge.
4. **pack_leader**: style `target` plus rules `flank` and `call`. Attacks fire on cooldowns when in range. Damage x2 from behind the foe (rear 120 degree arc) or when the foe's current target is someone else. Two friends by default; `G`... is taken by marks, so pick a free key (say which) for "all on my target", and another for "back to me". Foes: three, mixed brains. The friend brain must obey the call.
5. **jaws**: style `melee` plus rule `latch`. A bite that lands latches: the biter is carried with the foe, deals damage per second while the bite key is held, the foe thrashes (its movement speeds up and shakes; a thrash meter fills, faster for bigger foes); the foe's throw-off is telegraphed (swell, 400 ms); release before it lands to drop off safely with a short speed burst, or be flung (damage, 1 s stun). Friends can latch too; each latched biter slows a big foe (a large foe with three biters is pinned). A latched small foe can be shaken by the player (mash or hold, tunable) for a finisher. Foes: one large `brawler`. Kit: bite, dodge, claw_swipe, guard. Naive show: the biter blob sticks to the foe's surface, a line marks the hold, the meter is a ring.

## The same numbers after every fight (the debugging part)
On fight end, and with `F8`... no: on a free key you choose, print and show a result card: experience, seconds, won or lost, hits given / taken, damage given / taken, foe attacks started, of those avoidable (the player was in the shape at wind-up start and had at least 250 ms), of those avoided, seconds with no player attack in progress, seconds sprinting, distance moved, longest time between two player hits, and per rule its own counters (latch seconds, flank hits, run-up hits, stamina-empty seconds). Append the same as a line to `user://blob_lab/fights.jsonl`. `python3 tools/lab/blob_marks.py fights` prints a table per experience with means, and joins the owner's marks.

## A bot plays each first
`tools/lab` or a Godot test: for each experience three bots (`mash`: attacks whenever possible; `careful`: avoids what is avoidable then attacks; `idle`: only moves away) x 20 seeds, headless. Report win rate, mean seconds, and flag as **degenerate** in the result note: mash wins over 90 %, careful wins under 20 %, idle survives over 60 s, any fight over 120 s, or an experience where careful is not clearly better than mash. Do not tune to hide a flag; report it and propose the number to change. One round of obvious fixes is fine if you say what you changed.

## Marks
The mark line gains `experience` and the result card's numbers of the last fight. After `B` with an experience on: `1 too slow  2 too fast  3 unfair  4 cannot read the foe  5 clumsy controls  6 boring` (as stage 1).

## Tests (devtools suite)
Each experience loads and sets what its file says; each rule has a unit check (run-up bonus scales with speed; stamina empties and refills; flank from behind doubles and from the front does not; latch holds, damages, and a throw-off flings a biter who did not release; three biters pin a large foe); the keys switch experience; a saved experience reloads equal; the result card numbers add up on a scripted fight; `blob_marks.py fights` on a fixture. Existing lab tests stay green.

## Prove
- The bot table (5 experiences x 3 bots) with the flags.
- One still per experience mid-fight showing its special rule (software GL, JPG, `docs/evidence/lab/blobs/experiences/`). Look at them; say what you see.
- Devtools and Godot test counts; `python3 tools/loco/eval_gate.py --quick` no RULER CHANGED.
- `docs/briefs/blob-lab-experiences-result.md`: the command, the keys, per experience what is built and what is a stub, the flags, what is unverified.

## Order if you run short
The preset mechanism, result card and bots first with duelist and brawler (presets of what exists); then hunter; then jaws; then pack_leader. Commit after each.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first. The owner may open this worktree's lab on their GPU while you work: never kill a process you did not start; kill only by the pid you recorded; never `pkill`, `killall`, `kill $(pgrep ...)`. Keep the tree runnable at every commit. No installs, no pushes. Do not touch `core/`, the game's combat, the rig, or files in `tools/loco/eval_protected.txt`. Commit before stopping; clean tree. Work only in this worktree.
