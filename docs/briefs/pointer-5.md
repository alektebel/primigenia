# pointer-5 (T5): the feel of the pointer fight in the game

Pillar: core loop playable (A227). Decisions **A231.2** (every hit is felt, the fight moves, a ground wedge shows where a bite lands, leaving it opens the foe), A232, A229 (naive animation), A233.1 (a lost fight tells you to get stronger). Text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md` (T5). Tracker test **PF-2** (owner: hits have weight and escaping works in the real game).
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-3`, branch `game/pointer-3`. First merge `combat/pointer-4` (6aa549b0) **into this branch** (local merge only; no push, nothing into main) and rebuild. **GDScript only.** Read `docs/briefs/pointer-3b-result.md` and, after the merge, `pointer-4-result.md` (bridge keys `open_ticks`, `giveup_ticks`, `reposition_ticks`, `chase_ticks`, `in_wedge`, `charging`; events 42 opened and 43 gave up with foe id and position; a dash hit is a HIT with `move` −1; heavy interrupt is `CB_EV_INTERRUPTED`; charging = bite order `dir` bit 4).
Look reference (read only): the lab, `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/core/impact.gd`, `view/`, `data/tunables/impact.json`. Existing game pieces to reuse, not duplicate: `actions/impact_fx.gd`, `action_layer.hit_pause`, `chase_camera.gd`, `ground_marks.gd`, damage numbers and flashes in `stage_ui.gd`, sounds in `godot/audio/sounds/` (hit, hurt, death, dodge, click, block, aggro).

Everything only in pointer mode; pointer off looks exactly as today.

## Scope (in this order; commit after each group)
**A. Finish the controls**
1. Heavy bite hold: send `dir = 8|16` on left press over the kept target (charging), `8|level` on release; the charge ring uses the bridge's `charging`. Test: no bite while held; one heavy bite on release.
2. Dash pips: move them from above the head to the ground ring around the player (two arcs), so they read at the low camera.

**B. Hits are felt**
3. **Hit-stop** tiers through `action_layer.hit_pause` (visual only; never the core): 60 ms light, 110 ms heavy/dash/opening hit, 140 ms kill.
4. **Camera:** the lab's trauma model in `chase_camera.gd` (trauma² shake; add 0.2 light, 0.45 heavy, 0.35 when the player is hit; decay 1.5/s; capped); one setting/dev flag turns shake off. Kill slow motion: `Engine.time_scale` 0.35 for 0.25 s real time, always restored (also on scene exit and on pause).
5. **Flash 80 ms** on the body hit; a small burst at the contact point; damage numbers larger and yellow for heavy, red on the player (reuse what exists).
6. **Knockback reads:** the core now moves bodies on hit; make sure the visual body follows without a snap and add a squash on the body hit (naive).
7. **Sounds:** reuse the existing ones as the lab does (hit pitched down for heavy, hurt, death, dodge for the dash whoosh if nothing better, click for the wind-up tick, a distinct chime for "open" made from an existing sound pitched up or a tiny generated tone). One volume setting. Agents cannot hear: list every cue and its file so the owner can check.

**C. The fight reads**
8. **Wedge on the ground** for each foe in a bite wind-up: reach and arc from the move data (`CporeWorld.moves()`), drawn with `ground_marks.gd` or a decal, filling over the wind-up, bright for the last 100 ms; tinted when `in_wedge` says the player is the one inside.
9. **Opening:** on event 42 / while `open_ticks` > 0 the foe gets a gold ring that shrinks over the 12 ticks, an "OPEN" pop (localised: Spanish "ABIERTO"), the chime; the cursor over an open foe shows it.
10. **Give-up:** on event 43 a small pop over the foe ("…" or a tired icon) so the player sees the chase ended.
11. **Health bars:** the lost chunk stays pale then drains over 0.4 s; red vignette under 25 % player health (≤ 250 ms transitions).
12. **Defeat and strength (A233.1):** the defeat line from pointer-3 picks one reason from the fight ("They were three against you: befriend allies first", "It hits for much more than your bite: grow first", "You never dashed out: right click to escape", "Close: it had N % health left"); and before a fight each hostile creature under the cursor shows one word: even / tough / deadly, from (its health × damage per second, ×1.4 per other foe nearby) against the player's side (the lab's `core/standing.gd` formula; say the exact numbers used). Spanish and English.

Cut order if short: 12's strength word, then 11's vignette, then the slow motion.

## Tests
- Extend `pointer_fight_test.gd` (numbers only; no GPU, no audio): hit-stop tier per event; trauma added and decaying, zero with shake off; `time_scale` back to 1 after a kill and after leaving the scene; wedge vertices from a fighter dictionary; open ring life equals `open_ticks`; defeat reason chosen for four fixture fights; strength word for three fixtures; heavy hold as in A1.
- One 40 s software-GL run of `--arena=pointer:2` with scripted clicks and dashes: no script errors; at least one event 42 seen.
- Suites must not drop: `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`; `make -k test` (known `test_routes.c:79`).
- JPG stills in `docs/evidence/fight/pointer/`: wedge mid wind-up, OPEN ring, heavy hit number, pips on the ground ring, defeat line with a reason.

## Rules
AGENTS.md including "UI motion" (ease-out, ≤ 250 ms for UI, never from scale 0; in-world impact effects above are exempt where a longer time is stated). Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. Another agent works in `cpore-wt/pointer-6`; the owner may have a game or lab window open: do not touch them. No installs. Clean tree at the end.

## Deliver
`docs/briefs/pointer-5-result.md` and a final message: launch lines, the sound cue list, counts, what was cut, what is unverified.
