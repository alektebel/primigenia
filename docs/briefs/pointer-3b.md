# pointer-3b: join the dash to the slice and make it ready for the owner

Tracker test **PF-1** (owner plays: click to move, click a foe to attack, right click to dash, against one foe in the real game). Decision A232. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md`.
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-3`, branch `game/pointer-3`. Merge `combat/pointer-2` (634b4138, the dash in the core) **into this branch** (local merge only; no push, nothing into main). Read `docs/briefs/pointer-3-result.md` and, after the merge, `docs/briefs/pointer-2-result.md`.

## Do
1. Merge `combat/pointer-2`; rebuild the extension; rerun the four Godot suites.
2. **Dash from the game:** right tap and right hold now really dash. Wire the new bridge keys (`charges`, `refill`, `invulnerable`, `dashing`, `dash_from_x/_z`, `dash_to_x/_z`, `dash_dir_x/_z`): pips fill from real `charges` / `refill` (16 ticks); the lunge visual plays while `dashing`; a brief streak from `dash_from` to `dash_to`. Remove the forced-charges hack used for the still.
3. **Refusals stay quiet:** pointer-2's refusals are `CP_STAGE_ERR_DASH_RESERVED` (−30), `ON_COOLDOWN`, `STAGGERED`, `BUSY`. None may show a "Blocked: …" toast in pointer mode; an empty-pip dash gives a small shake of the pips instead (≤ 150 ms).
4. **Heavy bite hold:** the core does not pause the auto-bite while the player charges a heavy bite. Fix it in GDScript if possible (while the left button is held on the kept target, send no repeat order / send a hold that suspends it, then the heavy bite with the repeat bit on release); if it needs the core, say exactly what and leave it.
5. **Click picking:** a ground click close to a foe attacked it (generous screen pick radius). In pointer mode a click attacks only when the cursor is over the foe's body (its drawn radius plus a small margin, tunable); otherwise it is a ground click.
6. **`--pointer` with a loaded save:** a loaded snapshot keeps its own flag. Leave as is, but make `--arena=pointer` always start a fresh world.
7. **`--arena=pointer`:** add `--arena=pointer:N` for N foes (1–3; Espinodo, then a Garfio, then a second Espinodo) so the owner can try target switching; default 1.
8. Tests: extend `pointer_fight_test.gd`: right tap moves the player ~5 m over 2 ticks and `charges` drops to 1; a third dash is refused with no toast; pips refill; dash through the foe damages it once; heavy hold sends no bite before release; a ground click 1 m beside a foe is a move. One 40 s software-GL arena run with scripted clicks and dashes: no script errors.
9. Suites with counts: `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e` (must not drop), `make -k test` (known `test_routes.c:79` only).
10. Stills (JPG, `docs/evidence/fight/pointer/`): mid-dash with the streak and one pip empty.

## Rules
AGENTS.md (UI motion too). GDScript only unless item 4 proves impossible (then stop and report, do not edit C). Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. Another agent works in `cpore-wt/pointer-4`; the owner may have a game or lab window open: do not touch them. Commit as you go; clean tree at the end.

## Deliver
`docs/briefs/pointer-3b-result.md` and a final message: the two launch lines for the owner, counts, what is unverified, anything needed from the core.
