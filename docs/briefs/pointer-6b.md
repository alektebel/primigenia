# pointer-6b: friends in the slice, and the whole line verified

Tracker test **PF-3** (owner: friends are useful in a fight in the real game). Decision A232.3. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md`.
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-3`, branch `game/pointer-3`. Merge `combat/pointer-6` **into this branch** (local only; no push, nothing into main), rebuild. GDScript only. Read `docs/briefs/pointer-5-result.md` and, after the merge, `pointer-6-result.md` (bridge keys per fighter: `friend_target` = world id of the foe it is ordered onto or −1, `resting` bool).

## Do
1. **Friends in the arena:** `--arena=pointer:F:N` = F foes (1–3) and N friends (0–2) already bonded and in the pack at the start (use whatever the game uses to add a pack member in a fresh world; friends of the starter's own kind or the first-loop grazers, say which). `--arena=pointer:F` keeps meaning no friends. Also `--arena=pointer:raid` = the raider trio (2 scouts and a raider, as pointer-6's table) with 2 friends.
2. **Friend feedback (naive):** a thin line on the ground from each fighting friend to its `friend_target`, in the friend's colour, fading in/out ≤ 250 ms; a small rest mark over a `resting` friend and its health bar visibly refilling; a pop on a friend's hit (small, not the player's number style); a "!" over a friend under 25 % health before it backs off.
3. **The player's click orders them:** nothing to send (the core follows the kept target), but show it: when the player clicks a foe, the friends' lines swing to it.
4. **Opening vs biting:** pointer-5 saw that while the player keeps biting, a foe's missed bite did not open it until the player dashed without biting. Find out from the core's rule (pointer-4-result.md, `wedge` recorded at wind-up start; an opening needs the bite to land on nobody) whether this is the rule working (the player stood in the wedge and got hit) or a bug; write what you find. Do not change C.
5. **A defeat still with a specific reason:** run `--arena=pointer:raid` with no friends (override) and an idle or bite-only script until the player dies; take the still.
6. **The whole line verified:** `make -k test` to completion with a long enough timeout (known `tests/test_routes.c:79` only), `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, the six first-loop routes (expect 410 / 3 pacing / 0 deaths), `python3 tools/loco/eval_gate.py --quick` (read the verdict line itself; no baseline accept; no protected-file edits), `python3 tools/decisions/check.py check`.
7. Tests: extend `pointer_fight_test.gd`: friend lines follow `friend_target`; rest mark from `resting`; `--arena=pointer:2:2` sets up 2 foes and 2 pack friends with pointer mode on. One scripted software-GL run of `--arena=pointer:raid` by ticks (not wall time): no script errors; friends land hits; report win or loss and the friend share of damage.
8. Stills (JPG, `docs/evidence/fight/pointer/`): friends with target lines; a resting friend; the defeat reason.

## Rules
AGENTS.md (UI motion). Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. The owner may have a game or lab window open: do not touch it. No installs. Clean tree at the end.

## Deliver
`docs/briefs/pointer-6b-result.md` and a final message: launch lines, counts for every suite, the answer to item 4, what is unverified.
