# pointer-3 (T3): the playable slice in the game — click to move, click to attack, right click to dash

Pillar: core loop playable (A227). Decisions **A232** (the mouse layout), A229 (naive animation), A233.1 (text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`). Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md` (T3). Tracker test: **PF-1**: the owner clicks to move, clicks a foe to attack and right-clicks to dash against one foe in the real game, on the 14th.
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-3`, branch `game/pointer-3`, cut from `combat/pointer-1` d4b84a4c. **GDScript only** (plus scenes/resources); no C, no `cpore_world.cpp`. No merge, no push.
Read first: `docs/briefs/pointer-1.md`, `pointer-1-result.md` (frozen names: setup key `pointer`; bite order `dir` bits 0–2 = heavy level 0..6, bit 3 = repeat; per-fighter bridge keys `charges`, `refill`, `invulnerable`, `open_ticks`, `repeat`, `kept_target`, `bite_cd`, `heavy`, `pointer`), and `/home/diego/Desarrollo/cpore-wt/pointer-2/docs/briefs/pointer-2.md` (the dash being built in parallel: verb 25 `CP_STAGE_DASH` with `hx`, `hz`, `dir` = charge level 0..6; extra bridge keys `dashing` and the dash start/end points). Until pointer-2 lands the core rejects verb 25: send it anyway and handle the rejection quietly.
Lab reference for look and behaviour (read only): `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/styles/pointer.gd`, `view/`.

## Scope
1. **A way to turn pointer mode on without changing the default game:** a launch argument `-- --pointer` (and a line in the dev console/settings if one exists) sets `setup["pointer"] = 1` in `stage_setup.gd`. Default stays off (T7 flips it). Also a small arena launch for the owner: `-- --arena=pointer` = the starter against one Espinodo on flat ground with pointer mode on (reuse the existing arena plumbing, e.g. `--arena=fight`).
2. **Mouse layout in pointer mode** (find where `stage_ui.gd` and `island.gd` branch; `stage_ui.gd` is ~1400 lines built around arming a verb first — map it before editing and write the map in the note):
   - **Left click on a creature that is hostile or already in the fight:** send LOCK (verb 24) + ATTACK bite with the repeat bit at once; no verb to arm. **Any other creature:** select it / open its card, as today (befriending must still work).
   - **Left button held on a foe:** measure the hold in ms; on release send the bite with heavy level 1..6 (0.1 s per level from 0.15 s, capped at 0.6 s; a tap is level 0). Show a charge ring growing on the foe.
   - **Left click / hold on the ground:** GO / follow the cursor, as the game already does outside fights, now also inside a fight.
   - **Right button:** press starts a charge, release sends DASH toward the cursor's ground point with level 0..6 (same timing as the bite). A right press that drags more than the existing `DRAG_PX` **outside a fight** is still a camera turn. **In a fight** the right button never turns the camera; middle drag does (add it if missing). Wheel zoom unchanged.
   - Keyboard verbs keep working (do not remove them).
3. **Feedback (naive, A229):** a target ring under the kept target (from `kept_target`); two dash pips near the player that fill with `charges` / `refill`; a faint line from the player to the cursor's ground point while the right button is down, cut at the dash length for the current level; a simple lunge for the dash (reuse an existing clip plus a stretch/squash through `action_layer.gd`; no new clip); the player's auto-bite reuses the bite clip.
4. **Interpolation:** the dash moves 2.5 m per 10 Hz tick. Make sure the visual body is interpolated across the tick (it must not teleport); if the existing interpolation already covers it, say so; if not, add it for the player body in pointer mode.
5. **Losing tells you something (A233.1, minimum):** when the player dies in a fight with pointer mode on, the existing defeat screen/message gets one extra plain line: "You need to get stronger: befriend allies or grow before this fight." (Spanish and English strings where the game has both.) No more than that here.

## Tests
- New `godot/game/tests/pointer_fight_test.gd`, added to `run_m0_tests`: with pointer mode on, simulated mouse events produce the right input dictionaries: click on a hostile → LOCK + ATTACK with repeat bit; hold 0.6 s → heavy level 6; click on a non-hostile → selection, no attack; ground click in a fight → GO; right tap → verb 25 with a heading toward the ground point and level 0; right hold → level 6; middle drag orbits; right drag in a fight does not orbit. With pointer mode off: today's behaviour for the same events (no regression).
- One software-GL run of `--arena=pointer` for 30 s with scripted clicks: no script errors; the foe takes damage from auto-bites.
- `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e` counts must not drop (4313 / 4339 / 251 / 27 at the base).
- Three JPG stills in `docs/evidence/fight/pointer/` (target ring; dash line and pips; defeat line).

## Rules
AGENTS.md, including "UI motion" (ease-out, ≤250 ms, no animation from scale 0). Software GL or headless only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a … --rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. The worktree needs its extension built once with the project's make target (no installs). Kill only by recorded pid; never pkill/killall. Other agents work in `cpore-wt/pointer-2` and `cpore-wt/blob-lab`; the owner may have a game window open: do not touch them. Commit WIP as you go; clean tree at the end.

## Deliver
`docs/briefs/pointer-3-result.md`: the map of where the input branches, the launch lines for the owner, counts, what is unverified (feel on a real GPU and mouse is the owner's), and anything in pointer-1's core that got in the way.
