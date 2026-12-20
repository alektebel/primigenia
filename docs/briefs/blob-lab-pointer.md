# Blob lab: "pointer" fight — click a foe to attack it, click the ground for a second attack

Owner, 2026-12-09, after playing the five experiences: "I dont like this combat loop. I want to join the latter combat mode that was clicking over enemies to make an attack with making other attack by clicking somewhere."

Pillar: the core loop is playable (A227); the lab decides the fight style (A226); function first, naive animation (A229). Tracker test: LAB-4.
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`. GDScript in `godot/lab/blobs/` only. No C, no game code, no merge.

## What to build
A new style `pointer` and a new experience `pointer` (`--blob-lab=x:pointer`, its own F-key; say which). Mouse-only fighting; the keyboard is optional.

1. **Left click on a foe = attack it.** The foe becomes the target (ring under it). The blob runs to it by itself and bites when in reach, then keeps biting on its own rhythm while that foe is the target (auto-attack, as the game's click-to-attack does). Clicking another foe switches target. Reuse `styles/target.gd` picking (`pick`, `pick_pos`, `target.pick_m`).
2. **Left click on the ground = the second attack, aimed at that point.** Default: a **lunge** along the line from the blob to the click, fixed length (tunable), damaging every foe it crosses, on a cooldown. It also moves the blob, so it is the way out of a foe's bite: a lunge that leaves a foe's wind-up arc counts as an avoided hit on the fight card. It breaks the auto-attack; the target is kept and the blob returns to biting after.
3. **Three variants of the ground click, switchable live with one key** (and saved in marks and fight cards as `ground_move`), so the owner can compare:
   - `lunge` (above),
   - `spit`: a projectile to the clicked point, blob does not move,
   - `leap`: jump to the clicked point (max range tunable), area damage on landing.
4. **Right click = move there** without attacking (cancels the target). Camera drag moves to the middle button only in this style; wheel zoom unchanged. WASD still moves by hand and cancels auto-run while held.
5. **Readable without animation:** target ring; a line and landing mark flashed on a ground click; cooldown ring on the cursor or by the blob; the foe's wind-up telegraph as in the other styles. Naive only.
6. **Foes:** experience `pointer` starts with two foes (one `bruiser`-brain biter, one skirmisher) so both clicks have a use; P / Shift+P still change the count.
7. **Tunables** in `data/tunables/` (starting values, live with `[ ] - =`): auto-bite interval, lunge length / speed / damage / cooldown, spit damage / cooldown / speed, leap range / damage / radius / cooldown, pick radius.
8. **Bots:** a `pointer_careful` bot (targets nearest, lunges out of wind-ups, lunges through two foes in a line) and `pointer_mash` (clicks the foe only). Add the experience to the bot table (20 seeds): mash, careful, idle. Target: careful clearly above mash; idle dies under 60 s; no fight over 120 s. Report the table as is; do not tune foes to hit the target more than one round.
9. Marks (`G/B/V/Y`) and fight cards work as in the other experiences and record `style: pointer`, `ground_move`.
10. Help overlay and README updated. First line of the on-screen help: "Click a foe: attack it. Click the ground: lunge there."

## Also check (the owner's Duelist and Brawler sessions saved 100+ fights with zero input)
The lab restarts and saves a fight card on its own when the player dies. Make a card with no player input at all (no key, no click during the fight) **not** be written to `fights.jsonl`, and do not auto-restart more than once without input: show the result card and wait. Add a test.

## Proof
- `make godot-devtools-test` and the lab's own tests: counts. `make godot-test` count.
- Bot table in `docs/evidence/lab/blobs/pointer/bot_table.txt`.
- Two JPG stills (target ring + bite; ground click line + lunge) in `docs/evidence/lab/blobs/pointer/`.
- Result note `docs/briefs/blob-lab-pointer-result.md`: keys, numbers, what is unverified.

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. The owner may have a lab window open: do not touch it. Commit before stopping; clean tree.

## Addition (owner, 2026-12-09: "I think we should use the mouse more somehow")
Three more mouse uses in the `pointer` style, each behind its own live toggle (keys 7, 8, 9), each recorded in marks and fight cards (`aim_cursor`, `charge`, `swipe`):
a) **Cursor aims the blob** (default ON, key 7). No target: the blob faces the cursor; with a target it faces the target. The bite arc and a thin line blob -> cursor, cut at the lunge length, always show where a ground click would go.
b) **Hold to charge, release to strike** (default ON, key 8) on both left clicks. A tap is the normal bite / lunge. Holding (max `pointer.charge_max_s` 0.6 s) grows a ring: on a foe a heavy bite (more damage, longer recovery); on the ground a longer, stronger lunge. The blob is slower while charging and can be hit. Tunables: charge max time, damage x at full, lunge length x at full, move-speed factor.
c) **Drag across a foe = swipe** (default OFF, key 9). Press on empty ground, drag through foes, release within `pointer.swipe_s` (0.35 s): a wide claw swipe along the stroke, if the blob is within reach, hitting every foe the stroke crosses; light damage, short cooldown. A press-release that crosses no foe stays a ground click. Off by default because it makes a ground click wait for the release (see the result note).
Bots: `pointer_careful` may charge a foe in recovery (it does not); nothing for the swipe.
