# Blob lab befriend: result (A233 brief)

Branch `lab/blobs`, worktree `cpore-wt/blob-lab`. GDScript only, all under `godot/lab/blobs/`. Brief: `docs/briefs/blob-lab-befriend.md`.

## How to launch
- The loop: `godot --path godot -- --blob-lab=x:loop` (first scenario; also the ` list and F12). Copy or gift directly: `--blob-lab=pointer:biter:ground:copy` or `...:gift`, or `--blob-lab=x:pointer` and press N.
- Bot tables and stills: see "Proof" below.

## What was built
1. **Copy** (`bonds/copy.gd`, `data/tunables/copy.json`). Click a calm blob: you walk to 4.5 m, it greets and shows 2 to 4 moves (3 stages, each adds one), you repeat them.
   Gestures as built: step = click 1.5 to 8 m to its side of you (left or right of the line to the creature); dash = right click; bow = hold left on yourself 0.4 s then release; spin = circle the cursor round yourself (0.75 turn, hover only), **and I kept the middle click as a fallback for spin** (tests use both).
   Clicking the creature shows the sequence again (free once per sequence). Wrong or late = miss; hint after 2 misses; 3 misses give up (not hostile); walking 20 m away gives up. A yielded foe starts at stage 2 (head start). Sounds on lanes -6..-11, pops over the creature.
2. **Gift in three steps** (`bonds/gift.gd`, old rules behind `gift.classic` 1). Fetch (3 fruit, click one), calm approach (a fear meter, walk band drawn, sprint/dash in the zone scares), put down (click inside the green ring), back off (orange ring) and it eats. Coach panel with 1-2-3 boxes at the bottom right.
3. **Where you stand** (`core/standing.gd`, `data/tunables/standing.json`): pips over every foe, word next to the cursor over a foe, result panel with "You need to get stronger" + one reason, buttons Retry / Get stronger, Pack foe damage lowered.
4. **Loop** (`experiences/loop.json`, `foes/sentry.gd`, `sim.on_bonded`): four sleeping guards, two calm blobs, friends carry across retries, `bonds.jsonl`.

Shared files touched (so the merge reviewer sees them): `core/bonding.gd` (greet by click, pops, fruit, `on_bonded` call, `pre_step`), `core/bond_base.gd` (new hooks), `core/sim.gd` (`pre_step`, `on_bonded`, `stats.begin`, friends leave sleeping sentries alone), `core/fight_stats.gd`, `core/experience.gd` (`bond`, `carry`), `core/data.gd` (loop first in `SCENARIOS`), `core/marks.gd` (`write_bond`), `styles/pointer.gd` (click gait hook), `blob_lab.gd` (hover foe, result buttons, N in the loop, middle click while copying, bond log), `view/*` (hud banner and pips, bond hud, bond view, audio lanes), `experiences/pack.json` (`impact.foe_dmg_k` 2.75 to 2.0).

## Tunables (starting values; every one has a note)
- `copy.*`: tell_s 0.5, gesture_s 0.6, gap_s 0.5, pause_s 1.5, approve_s 1.0, window_s 2.5, len_start 2, max_len 4, miss_limit 3, hint_after 2, step_m 1.2, dash_m 1.5, greet_m 4.5, step_min_m 1.5, step_max_m 8, bow_s 0.4, bow_r 1.3, spin_turn 0.75, spin_min_r 1.2, spin_max_r 7, away_m 20, hostile 0.
- `gift.*` new: classic 0, fruit_n 3, pick_m 1.3, fruit_click_m 1.0, respawn_s 8, auto_m 12, walk_band_m 2.5, grace_s 0.5, close_s 4, calm_cap 50, eat_trust 35, calm_gain 4.0, offer_trust 50, place_m 5, reach_m 6.
- `standing.*`: pause_s 0.6, crowd_k 0.4, pip_r 0.4, skull_r 3.0, close_frac 0.2, alone_foes 3, hit_k 2.0.
- `sentry.engage_m` 9.
- Pack `impact.foe_dmg_k` 2.0 (was 2.75). Loop preset numbers: `foe_hp_k` 3.0, `impact.foe_dmg_k` 4.0, `bruiser.pause_s` 0.4, `bruiser.stagger_s` 0.6 (tuned to hit the bot targets).

## The strength formula (one, in `core/standing.gd`)
power(b) = health x damage per second. Your dps = bite damage / `pointer.bite_s` (friends: x `friend.bite_k`); a foe's dps = its best damaging move's damage (x `impact.foe_dmg_k` when impact is on) / (windup + active + recovery + `standing.pause_s`).
Side power = (your hp + living friends' hp) x (summed dps). Ratio r = foe power x (1 + `crowd_k` x other fighting foes) / side power. Pips = clamp(ceil(r / 0.4), 1, 5); skull when r >= 3. Words: 1 easy, 2 even, 3-4 tough, 5 or skull deadly ("easy" is my small addition to the brief's even / tough / deadly). Calm wild blobs and yielded foes get no mark.
Loss reasons, first that fits: close (foes had <= 20 % health left), alone vs >= 3 foes with no friends at the start ("befriend first" in the loop, else "bring friends"), a foe hit >= 2x your bite, never dashed (layout 1, took half your health), else "They out-powered you: get stronger". Wins: loop with friends "With friends you beat what you could not alone."; other wins with friends "Your friends did N % of the damage."; else "You won on your own."
Cards carry `foes_start`, `friends_start`, `foe_left_frac`, `hit_k`, `player_hp_max`, `lead`, `reason`, `reason_kind`.

## Bot tables
Copy (perfect / forgetful 20 % wrong / idle): bonded 100 % in 25.2 s, 0 misses (n=4); 100 % in 40.6 s, 2.0 misses (n=8); 0 %, gives up at 23.5 s (n=8).
Gift (calm / rusher / idle): 100 % 25.2 s (n=6); 0 % (gives up ~34 s, "nothing happened"); 0 % (30 s).
Pack (`exp_table`, 20 seeds, foe damage 2.0): careful 100 % won, mash 90 %, opening 100 %, runner 100 %, idle 30 % (survives 78 s median). Mash was 20 % at 2.75, so the mash target (<= 60) is missed as the brief said not to chase; careful stays 100 %. A 40-hit probe: 8 hits in 30 s leave a 225 hp player alive in 6 of 6 seeds (test).
Loop, careful bot, 10 seeds: alone **2 of 10 won** (80 % lose, on the line); with two friends **9 of 10 won**. Full run (perfect copy bot befriends both blobs, then careful fights, 4 seeds): both blobs bonded in 4 of 4 (average 25.4 s each); first try won 1 of 4, then 3 of 3 retries won with the carried friends. In a wider probe (20 seeds each, same numbers) alone 3 of 20 and with friends 18 of 20.
Mash in the loop wins almost never (0 of 20 alone, 0 to 8 of 20 with friends depending on the tuning round).

## Proof
Stills (JPG) in `docs/evidence/lab/blobs/befriend/`: `still_copy_showing`, `still_copy_turn`, `still_gift_1_fetch`, `_2_approach`, `_3_offer`, `_3_back_off`, `still_strength_alone` (pips; the pack foes), `still_strength_friends`, `still_loss_card`, `still_loop_start` (skulls), `still_loop_friends` (orange pips). Made with `tests/befriend_evidence.gd` under xvfb, software GL.
Tests: see the counts at the end of this file.

## Misses and what I could not verify
- The careful bot alone in the loop wins 2 of 10 (3 of 20): it meets the "loses >= 80 %" target only on the line. The careful bot dodges far better than a person, so the numbers needed foe damage 4.0 (Pack uses 2.0) and four guards.
- The mark ratio with two friends reads "tough" (about 1.5) while the careful bot wins 90 %: a person will find it harder than the bot.
- The first try of the full loop is won only 1 of 4: the fight starts when you start, so the 50 s of befriending run the clock and the player's friends are hurt (friends come at `bond.friend_hp`). After a loss, with carry, retries win. Not a failure of the target, but note it.
- Pack mash 90 % (target <= 60): not chased, as the brief says.
- Not verified: real mouse play (feel of the gestures, hold timing, the circle-the-cursor spin by hand), sounds (audio Dummy), the coach and card wording in front of a person, how the tell of 0.5 s reads. Stills show layout only. Not run: `make` targets (they rebuild the C extension); I ran the Godot scripts directly.
- The result panel sits at the left under the status block so it clears the player and the side panels; on small windows it may overlap other text.

## Test counts
- `run_devtools_tests`: **6444 checks, 0 failures** (before this brief: 6222). New file `tests/test_blob_lab_befriend.gd`: 222 checks (copy registry, gestures, rules, greet, bots, lab path; gift basics, fetch, zone, offer, coach, bots; strength formula, pips, words, loss and win cards, Pack 8 hits in 30 s, result buttons; loop setup, sentry, carry, lab path and bonds.jsonl, loop bots).
- `run_m0_tests`: **4269 checks, 0 failures** (unchanged; `res://game/tests/run_m0_tests.gd`).
- Existing tests I had to change: `test_blob_bonds` (copy in the style list and the N cycle; classic gift), `bond_bots`, `test_blob_lab_merged` (classic gift rules), `test_blob_lab_scenarios` (the loop is the first picker row, so the number keys and rows shift by one; titan_flee is the eleventh).
