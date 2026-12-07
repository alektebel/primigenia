# Brief BITE-1b: a longer wind-up for foes

Owner, 2026-12-07: "lengthen the wind-up, go with your recommendation" (A222). Deadline plan: `docs/plans/alpha.md` first section (settle the wind-up by 9 Dec).
Why: the bite's wind-up is 3 ticks = 300 ms (`core/src/combat.c:57`, face-off row `:118`) and the dodge needs 1 tick to start (`combat.c:61`), so the player has under 200 ms from the first visible sign to press dodge: below human reaction time (about 200-250 ms for a simple visual cue; starting assumption, checked by the owner on the card). The bite cannot be read, only guessed.
Pillar 2: a face-off you can read. Tracker test: **BITE-1 The wind-up reads**.

## The rule (A222; starting values, the owner confirms on the card)
- A **foe's** bite wind-up against the player is **6 ticks = 600 ms**. The player's own bite stays **3 ticks** (A71.1: the press feels immediate).
- Recovery, active tick, reach, lunge and damage do not change.
- Dev-only live choice for the foe wind-up on the beat card: 3 / 5 / 6 / 8 ticks (300 / 500 / 600 / 800 ms), default 6. The value the owner leaves becomes the rule.

## Build
1. **Core (`core/`, critical code):** make wind-up length depend on who bites. Decide the cleanest form after reading `combat.c` (for example a foe wind-up field in the face-off move table, or a per-fighter "telegraph ticks" used when the target is the player or the player's pack). State what you chose and why. Questions you must answer in the result note, from the code: does it apply to foe-versus-ally and ally-versus-foe bites (recommendation: every non-player fighter uses the long wind-up, so the player can also read bites aimed at siblings; say what that does to pack fights); do other foe attacks (spit, charge, volley) keep their own wind-ups (yes: do not touch them).
2. The live choice is a dev parameter set through the existing dev/world param path (see how other dev params reach C). If it has to live in world state, that is a snapshot change: check `docs/STATUS.md` for the next free snapshot number, and say so plainly; prefer a form that does not change the snapshot layout.
3. **Turn during the longer wind-up:** today the attacker turns 1.5 rad/s for 0.3 s (0.45 rad). At 0.6 s that doubles the tracking, which can cancel a sidestep. Keep the total tracking angle about the same (halve the rate for the long wind-up, or stop turning for the last 3 ticks: pick one, say why) and show with a test that a dodge started in the last 300 ms still avoids the bite.
4. **Card (`godot/devtools/arena/`):** add the choice to the wind-up card (a key cycling 300 / 500 / 600 / 800 ms, shown in the LIVE block next to `windup_ms`), and fix the card's rule text and numbers to read the live value. `tell_ms` must be measured again per choice.
5. **Animation:** the wind-up pose must fill the longer time (hold the coiled pose; do not play the same 300 ms and then freeze awkwardly, and do not delay the first visible change). Visual layer only.
6. **Tests and balance.** Update the C tests that pin the 3-tick wind-up (`tests/test_faceoff.c`, `tests/test_combat.c`, others you find) deliberately: each changed assertion is listed in the result note with old and new value; no test is deleted or loosened beyond the number that changed. Re-run the winnability bands (A188.2; the triage found 0/0/40 % alone and 60/95/95 % with a friend against a 45-50 % / 75 % rule): report the bands before and after for 3 and 6 ticks. Do not retune damage or health to hit the bands in this task; just report.
7. Goldens and replay hashes that change: regenerate once, list them.

## Prove it
- `make -o senses-test -k test`: only the known `tests/test_routes.c:79` seed-7 assertion fails.
- Devtools suite and `make godot-test` pass; the event-log identity test of the card is updated so that the log is identical across looks **at the same wind-up choice**.
- Table: for each choice, `windup_ms`, `tell_ms`, the time left to press dodge, and whether a bot that reacts 250 ms after the first visible sign dodges the bite (10 tries each). Expect: fails at 300, succeeds at 600.
- A strip JPG of the 600 ms wind-up in `docs/evidence/beats/bite/`.

## Rules
`AGENTS.md` applies in full. Worktree `/home/diego/Desarrollo/cpore-wt/bite-beat-1`, branch `combat/bite-beat-1`. Software GL only for pictures, `--headless` otherwise, `--audio-driver Dummy`, `timeout`, `nice -n 10`; kill only by recorded pid, never `pkill`/`killall`; no installs, no pushes. The machine is loaded by other agents' suites: use generous timeouts. Write `docs/briefs/bite-windup-length-result.md`. Do not merge.
