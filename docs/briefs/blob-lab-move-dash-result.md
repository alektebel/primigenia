# Blob lab move-dash: result (LAB-4, tracker test LAB-4)

Branch `lab/blobs`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`. GDScript in `godot/lab/blobs/` only (plus the test list in `godot/devtools/tests/run_devtools_tests.gd`). Brief: `docs/briefs/blob-lab-move-dash.md`. Evidence: `docs/evidence/lab/blobs/move-dash/`.

## Keys
- **`L`** (pointer style) toggles the mouse layout: 1 (default) left click moves or attacks the foe clicked, right click dashes, hold right charges; 0 the old layout exactly as before. Recorded as `layout` in marks and cards.
- No other new key. `F` now cycles the right-click move (dash / spit / leap). Middle drag = camera as before. Help first line: "Left click: move, or attack the foe you click. Right click: dash (hold right to charge it)."

## New tunables (`data/tunables/pointer.json`, `friend.json`; all starting values)
`pointer.layout` 1, `resume_bite` 1, `dash_charges` 2, `dash_refill_s` 1.6, `dash_invuln_s` 0.15, `escape_k` 1.1 (x sprint 9 m/s = 9.9 m/s out of reach), `escape_reach_m` 2.5, `escape_s` 1.5, `giveup_chase_s` 4, `giveup_s` 2, `giveup_ring_m` 6, `soft_push` 0.1, `hit_slow` 0.
`friend.fight_on` 1, `bite_k` 1.1, `return_hp` 0.5, `rest_hps` 15, `tie_reach_m` 2.5; `friend.back_off_hp` is 0.25 in the pack preset. The pack preset's `impact.foe_dmg_k` went 1.75 to 2.75 (the tuning round, below).
Layout 1 only: the dash charges, invulnerable start, escape speed, give-up, soft push and no-slow are all off in layout 0 (the test replays the six fixture cards of the pointer brief exactly).
No slow exists on a hit in the lab's moves except the titan's tail strike; with layout 1 it is ignored (`hit_slow` 0). Nothing else roots the player on a hit (knockback only pushes).

## Why the friends landed so few hits (the owner's 4 friend hits from 6 focus calls)
Measured on the pack bot fight (probe, seed 1000, before the change):
1. **Short life, never back.** Friends have 100 hp, the player 225, foes deal x1.75; a friend lost half its health in about 1.5 s of contact and went under 30 %. Back-off had no way out: nothing healed, so a friend under 30 % stayed "weak" for the rest of the fight. Over the fight friends spent 836 of 2112 alive ticks (40 %) weak, 31 % idle, 28 % attacking.
2. **Slow arrival.** They start 15 m from the nearest foe and ran at the run gait (6 m/s) with the melee move slowdown, so the first contact came about 2.5 s in.
3. **Random move choice.** The friend brain used the generic `engage` pick: any kit move that fits the gap, including the claw swipe (long cooldown) at 3 m, with a 0.8 chance per 0.25 s decision; no steady bite rhythm. 
4. Nothing made the foes fight the friends instead of the player, so they were not "tied up" and the friends took the bites meant to be soaked.
Fixes: steady bite on the basic move every 0.88 s, sprint to the target, unordered friends each tie up a different foe, break-off at 25 % with healing at 15 hp/s and a return at 50 %. Friend hits per pack fight went from about 4-7 to 14-15.

## Bot tables (20 seeds 1000..1019, `docs/evidence/lab/blobs/move-dash/bot_table.txt`; layout 1, impact on)
win % / secs / dmg taken / dmg given for mash, careful, idle, opening:
| scenario | mash | careful | idle | opening |
|---|---|---|---|---|
| duel | 0 / 14.7 / 239 / 68 | 100 / 18.4 / 2 / 409 | 0 / 127 / 145 | 60 / 53 / 179 |
| pair | 85 / 20 / 180 | 100 / 21 / 17 | 0 / 100 / 212 | 100 / 29 / 82 |
| swarm | 15 / 16.5 / 225 | 100 / 18.9 / 36 | 0 / 94 / 223 | 100 / 30 / 83 |
| pack | 20 / 23 / 225 | 100 / 27 / 46 | 0 / 66 / 241 | 95 / 36 / 121 |
| nest | 90 / 14 / 40 | 85 / 19.5 / 26 | 0 / 15 / 0 | 70 / 20 / 50 |
| hunt | 0 / 11 / 101 | 80 / 9 / 2 | 0 / 21 / 0 | 15 / 10 / 6 |
| ambush | 0 / 9 / 140 | 100 / 4 / 0 | 60 / 36 / 108 | 100 / 5 / 0 |
| titan | 0 / 35 / 236 | 70 / 63 / 185 | 0 / 90 / 240 | 0 / 61 / 234 |
| titan_pack | 0 / 33 / 235 | 55 / 60 / 168 | 0 / 106 / 232 | 10 / 64 / 221 |
| titan_flee | 0 / 28 / 241 | 100 / 12 / 41 | 0 / 130 / 99 | 100 / 8 / 9 |
Pack (the brief's targets): careful 100 % (target >= 85), **mash 20 % (target <= 60)**, friend damage share of all damage dealt (you + friends): careful 30 %, mash 40 %, opening 33 % (target 30-50; careful sits on the lower edge); friend hits per fight about 14-15.
Tuning round (one): pack foe damage 1.75 to 2.5 / 2.75 / 3.0 and friend rest healing 5 to 15 hp/s. At 1.75 mash won 100 % with the new friends; 2.75 gives mash 20-25 %.

## pointer_runner (fights like careful until under 40 % health, then runs and must live 15 s more)
- **Natural** (`runner_natural/`): it almost never gets under 40 %, because the invulnerable dash start makes careful very hard to hit (duel 2 damage taken in 18 s). It ran in pack 2 of 20 (survived 2), titan 18 of 20 (survived 18), titan_pack 14 of 20 (survived 14); 0 of 20 elsewhere (it won first). Survival over all fights (won first counts as survived): duel 100, pair 100, swarm 100, pack 100, nest 85, hunt 80, ambush 100, titan 100, titan_pack 100, titan_flee 100 (nest and hunt are the scenarios' own losses, not runs).
- **Stress** (`runner_stress/`, `RUNNER_T=6`: it runs at 6 s whatever its health, when the swarm ring and the pair are closed): survived the 15 s in 20 of 20 in duel, pair, swarm and pack (target >= 80 %). Escape is possible.
- Side effect: `idle` (which only walks away) now survives long in several scenarios (duel 127 s median, pair 100, swarm 94, pack 66, titan_flee 130): the bot table's "idle survives over 60 s" flag fires in 7 of 10. That is the escape rules working (foes give up after 4 s), not a fault, but it is a flag.

## Tests
`run_devtools_tests`: **6222 checks, 0 failures** (before: 5980). New file `tests/test_blob_lab_move_dash.gd`: 242 checks (layout, left move, target kept, resume_bite, hold follows, right dash, hold right charge, mouse edges and the L key, charges and refill, invulnerable start, opening from a dash, chase give-up, no body trap, no slow, escape speed, escapes card, runner leaves the ring, layout 0 replays the fixture, friend focus 10 hits in 10 s, tie, weak and rest, card fields). `run_m0_tests`: **4269 checks, 0 failures** (unchanged).
Existing tests changed to run on the old layout (`pointer.layout` 0): pointer (147), impact (226; its idle-dies check and the fixture replay), plus one scenarios check (the pack back-off now heals, the loop is 100 ticks).

## Misses and what I could not verify
- Careful's friend share is 30 %, on the lower edge of 30-50; mash and opening are inside.
- Careful is now almost untouchable (duel 2 damage): the 0.15 s invulnerable start plus two charges make the bot's lunge-through-attacker answer perfect. Mash still loses duel and ambush; careful vs mash in nest is 85 vs 90 (the flag from before). The owner's hands decide if the dash is too strong.
- The natural runner table is mostly "it never needed to run". The 100 % survival is the stress run.
- The idle flag above (7 of 10 scenarios).
- Not verified: real mouse play (press, hold, release timing, hold-left follow, right-hold charge), feel and speed numbers (9.9 m/s escape, 0.15 s invulnerability), the friends' sound, the pulsing "!" (checked to parse, not seen), and the friend target lines (green, thin: in the crowded still they are hard to see; `still_friends.jpg`). Stills were made with software GL; camera and sounds not heard.
- Foes do not re-engage with a smarter plan after giving up: they circle at 6 m then chase again.
- `make` targets not used (they rebuild the C extension); the same godot commands were run directly.
