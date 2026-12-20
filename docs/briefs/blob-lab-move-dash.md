# Blob lab: left click moves, right click dashes; escaping is easy; friends that fight

Owner, 2026-12-10, after a Pack fight (lost in 35 s; 27 hits given, 12 of 20 attacks avoided, friends landed 4 focus hits): "making a scpae should be easier, now its not. perhaps we should move with the left click and dash/charge with the right one?"

Pillar: core loop playable (A227); lab decides the fight (A226, A231); naive animation (A229). Tracker test: LAB-4.
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`, GDScript in `godot/lab/blobs/` only. No C, no game code, no merge. Read `blob-lab-pointer*.md`, `blob-lab-impact*.md`, `blob-lab-scenarios*.md` first.

## 1. New default mouse layout in the pointer style (`pointer.layout` 1; the old layout stays as 0 on a toggle key, recorded in marks and cards as `layout`)
- **Left click on a foe:** target it, run in, auto-bite (unchanged).
- **Left click on the ground: move there.** Holding the left button keeps the blob following the cursor. Moving drops the auto-run to the target but **keeps the target** (ring stays); the blob resumes biting only when the player clicks the foe again or stops within reach of it (tunable `pointer.resume_bite` 1 = resume when in reach and not moving).
- **Right click: dash toward the cursor.** A tap is the dash (the old lunge: fixed length, damages what it crosses, counts as leaving a wedge). **Holding right charges it** (ring grows, up to the charge max) into the long, stronger charge. The dash preview line from blob to cursor is always visible while the right button is down, and faintly otherwise.
- `F` still switches the right-click move between dash, spit and leap.
- The heavy bite stays on hold-left over a foe.
- Camera: middle drag, wheel zoom. WASD unchanged.
- Help overlay first line: "Left click: move, or attack the foe you click. Right click: dash."

## 2. Escaping is easy
- **Dash:** two charges that refill one at a time (1.6 s each, starting value) shown as two pips by the blob; the first 0.15 s of a dash cannot be hit (tunable; 0 turns it off); a dash started while a foe is winding up on you always counts as an opening if you end outside the wedge.
- **Breaking away works:** the player's run speed out of combat reach is a bit above the foes' chase speed (tunable; start +10 %); a foe that has chased for 4 s without landing a hit gives up for 2 s and circles; being hit no longer roots or slows the player (check and remove any such effect, or make it a tunable set to 0).
- **No body trap:** the player is not blocked by foe bodies while moving away from them (soft push only), so a ring of foes cannot pin the blob.
- **Card:** add `escapes` (times the player went from inside any foe's reach to outside all foes' reach for 1.5 s) and `dash_used`.

## 3. Friends that fight (Pack, Titan pack, and any scenario with friends)
In the owner's fight 6 focus calls gave 4 friend hits.
- A friend ordered onto a target runs at full speed and bites on a steady rhythm (same interval as the player's auto-bite, ×1.1); it only breaks off under 25 % health, and comes back at 50 %.
- With no order, each friend picks a different foe and ties it up (that foe attacks the friend, not the player, while the friend is within reach of it).
- Visible: a thin line in the friend's colour from each friend to its target; a small pop on each friend hit; a friend in trouble (under 25 %) shows a pulsing "!" and a sound.
- Card: `friend_hits`, `friend_dmg`, `friends_lost`.
- Find out first why the friends landed so few hits (reach, speed, brain state, target loss) and say it in the note.

## Bots and numbers
- Bots use the new layout (it changes only input mapping; `pointer_careful` and `pointer_opening` should behave as before). Add `pointer_runner`: fights until under 40 % health, then escapes and must survive 15 s more. Report its survival rate per scenario: target ≥ 80 % in duel, pair, swarm, pack (escape must be possible).
- Rerun the bot table for all ten scenarios. Pack target: careful ≥ 85 %, mash ≤ 60 %, friend damage 30–50 % of all damage dealt. One tuning round; report misses as they are.

## Proof
- Lab tests + `run_devtools_tests` + `run_m0_tests` counts. New tests: left ground click moves and deals no damage; right click dashes; hold right charges; two dash charges and refill; dash start invulnerable window; chase give-up; runner can leave a ring of six; friend focus lands at least N hits in 10 s; layout 0 replays a previous fixture card exactly.
- Bot tables and 3 JPG stills (move, dash preview, friends with target lines) in `docs/evidence/lab/blobs/move-dash/`.
- `docs/briefs/blob-lab-move-dash-result.md`.

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. The owner may have a lab window open: do not touch it. No installs. Commit after each of the three parts; clean tree at the end.
