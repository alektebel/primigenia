# Blob lab: an angry titan that is very hard to befriend (scenario `titan_angry`)

Owner, 2026-12-12: "añade un caso con un titan que esta enfadado de entrada y es muy complicado de befriendear". Pillar: befriend and fight are the core loop (VISION, A218, A227, A233). Tracker test: LAB-3. Naive visuals (A229).
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`, GDScript in `godot/lab/blobs/` only. No C, no game code, no merge. Read the README, `rules/titan.gd`, the three titan scenarios in `blob_lab.gd`, `core/bonding.gd`, `bonds/copy.gd`, `bonds/gift.gd`, `core/standing.gd` and `docs/briefs/blob-lab-befriend-result.md` first. **Do not change `bonds/song.gd`** (the owner is designing song themselves) and do not change how copy and gift behave in the other scenarios.

Pointer style, layout 1, impact on, like every scenario.

## The case
One titan, angry from the first second: it attacks on sight, shows a skull for the player alone, and cannot be greeted while angry. Fruit props lie around the arena. No friends at the start (a variant with two friends is listed below). The scenario goes in the picker after `titan_flee`.

Befriending it is possible but takes three stages, each shown on screen (one coach line at a time, and an **anger meter** over the titan):
1. **Tire its anger.** Anger starts full. It falls when one of its strikes misses because the player left the strike area in time (start: −12 per missed strike), and slowly while the player stays out of reach without hitting it (start: −1 per second beyond its reach). It rises when the player or a friend hits it (start: +15 per hit) and jumps to full if it is hit while eating.
2. **Feed it.** Below half anger it notices fruit: the player picks one up and puts it down near it, then backs off (the gift verbs as they are). It eats: anger −25 per fruit. While it eats it does not attack. A fruit put down above half anger is trampled (coach line says why).
3. **Greet it.** At zero anger it turns wary instead of angry: ring colour changes, it stops attacking and watches. Now a left click on it starts **copy**, harder than usual: sequences of 4, 5 and 6 gestures, window 2.0 s per gesture. One failed sequence and it is angry again at 40 % anger (stage 1 again, fruit do respawn). Three sequences done: it is a friend, and the win card says "You befriended what you could not beat."

Other ways it can end: the player dies (loss card with a reason from this scenario: "It was still angry: dodge its strikes to tire it" / "Feed it before you greet it"); the player kills it (allowed; the card records it as a kill, not a bond); the player leaves the arena edge (flee, as `titan_flee`).

All numbers above are starting values in a new tunables file `data/tunables/titan_angry.json`. Aim: a careful player needs roughly 2–4 minutes and several tries.

Variant `titan_angry:2` (or however presets take a parameter here): the same with two friends at the start. Friends hold back (do not attack) while anger is falling and the player has not attacked in the last 5 s, so they do not undo the calming; say how you did it.

## Bots and numbers
In `tests/`: a `patient` bot (dodges, feeds, copies perfectly), a `greedy` bot (greets or feeds too early), a `fighter` bot (only attacks), an `idle` bot. Table: bonded %, deaths %, seconds, fruit used, copy misses, over 20 seeds. Targets: patient bonds ≥ 70 % in 120–240 s; greedy bonds ≤ 10 %; fighter and idle never bond. One tuning round; report misses as they are.

## Logs
Fight cards record `scenario: titan_angry`; the attempt is appended to `user://blob_lab/bonds.jsonl` with bond `titan_angry`, bonded, seconds, misses, reason, plus fruit used and anger resets.

## Proof
Lab tests + `run_devtools_tests` + `run_m0_tests` counts (run the Godot scripts directly; `make` rebuilds the C extension). New tests: anger falls on a dodged strike and rises on a hit; fruit above half anger is trampled; greeting is refused while angry; a failed sequence resets to 40 %; three sequences bond it; other scenarios' copy and gift are unchanged (existing tests still pass untouched; list any assertion you had to change and why).
JPG stills in `docs/evidence/lab/blobs/titan_angry/`: angry with meter, eating, wary, copy your-turn, win card, loss card. `docs/briefs/blob-lab-angry-titan-result.md`.

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. **The owner has a lab window open right now from this worktree: do not touch it, and never kill a Godot process you did not start.** No installs. Commit after each part; clean tree at the end.
