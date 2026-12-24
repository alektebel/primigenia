# first-steps: a short guided start that teaches by doing

> Reflowed on 2026-12-22 by `docs/briefs/review-rules.md` (R1): one start step (walk), then the bite; zoom, slow walk and goal card are gone, look is just in time. The table and the times below are the old ones.

Branch `ui/first-steps`, from `integration/alpha-candidate-2` (d9c2f4a7: `ui/goals-obvious` + `fix/social-any`). Front end only: no C, no event or snapshot number.
Pillar: the first loop of `docs/VISION.md`. Advances the alpha gate of `docs/plans/alpha.md` (a newcomer finishes the prologue unaided).
Owner, 2026-12-22: "Maybe a first step tutorials at the start where the user IS guided through the main things".

## What it is
One strip at the bottom of the screen: a mouse or key picture, one short sentence, a "Saltar tutorial" button. The step ends when the player does the thing (a tick mark, 0.6 s), then the next one.
A step that is already done before its turn is not shown.

| # | Step | Shown when | Ends when |
|---|---|---|---|
| 1 | move | **start** | walked 3 m |
| 2 | look | start | turned the camera with the right button |
| 3 | zoom | start | turned the wheel |
| 4 | walk (Alt) | start | walked 1.5 m slowly |
| 5 | goal (card and mark framed) | start | came nearer to the mark (it is the nest, where the scout comes) |
| 6 | bite | just in time: the scout is near or has the egg | a bite was ordered |
| 7 | sneak (Alt again) | within 45 m of the herd's leader | walked slowly there |
| 8 | give and sing | carrying the reed that makes the leader sing | the reed is handed over |
| 9 | song | the leader sings; the strip shows the next key | the song is answered whole (each key shown in turn) |
| 10 | send home (buttons framed) | a friend waits and the pack is full | a slot is free |
| 11 | join (U) | a friend waits and there is a slot | it is in the pack |
| 12 | edit (E) | at the nest, ready to grow | the editor opens |
| 13 | weapons tab (framed) | in the editor | the tab is open |
| 14 | spines (framed) | in the editor | the spines are on the body |
| 15 | done (framed) | in the editor | evolved |

Why 7 to 15 wait: nothing near the nest can be sung to (siblings refuse, it is a rule), and the editor has no spines until the mound breaks. Step 8 exists because the leader starts singing in the very tick
it gets the reed and gives 4 s per note (`stage_nest.c`, `beat_t > 40`): reading the instruction during the song is too late.

Left out on purpose: sprint (Shift; the prologue never needs it), the mode ring (never needed: the bite is a click and the leader's song puts Befriend on by itself), dodge (fights show no text, A238; the
card already says "clic derecho para esquivar"), breaking the mound and picking reeds (card and mark already say it on the spot).

## Time
The scout sets out at tick 700 to 900 (`stage_nest.c`, `raid_t`), 70 to 90 s at 1x. Each start step insists after 6 s and moves on by itself after 12 s; with the 0.6 s tick mark the five take at most 63 s even if
the player does nothing. So they always fit and the sim is not touched. 6 s, 12 s and 0.6 s are STARTING VALUES (`first_steps_test`: the "idle" run ends before tick 700). The clock is world ticks: it stops when the game is paused.

## One voice at a time
Fight, menu, death, end card: no strip > an answer to the player ("no puedes llegar") > "Tarea cumplida" and other moments > **the strip** > passing whispers, the 60 s reminder, the walk warning, the old hint line.
The song step goes over answers and moments: it has 4 s a note and its own place on screen. While the strip is up the reminder only brightens the marks, and the walk warning makes the strip insist. The task card and the arrow stay: they say what, the strip says how.
The old first-minutes hints (`onboarding.gd`) are off while the tutorial is on.

## Skip, replay, remember
Y or the button: gone at once, for good, with a line that says where to find it. Settings: "Tutorial: No / Sí", and "Repetir tutorial y pistas". Progress is per player (settings file), not per save: loading a game never
repeats a step already done and never loses one.

## No dead ends
Every step has its own limit: first it insists (copper edge, the exact answer), then it moves on. Nothing waits for the tutorial and it takes no input except its own button and Y.

## Tests
Presentation only: it reads the state and sends no order. Under any harness (`TestIsolation.active()`) it is off unless the test sets `first_steps_in_tests`; so bots, replays and suites run as before.
`first_steps_test.gd`: `follow` (a bot whose input is what the strip says, plus the goal card between steps), `idle` (does nothing), `skip`, `replay`, `save` (save and load between steps).

## If the owner wants the scout to wait for the tutorial (not built)
Smallest deterministic form: a stage input "hold the opening raid" sent each tick while the start steps are open; the core adds 1 to `raid_t` on those ticks, with a cap. It would be logged like any input, so replays keep working; games
that never send it hash the same, so no golden moves. It needs an input verb and a C test. Not needed while the steps fit in 63 s.
