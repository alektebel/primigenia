# Plan: face-off combat and faster speeds (A164)

Owner decision A164 (2026-11-26): fights become a face-off, and the game gets faster under one speed multiplier. This plan says what in today's code makes a fight look like running away, what replaces it, the numbers that prove it, and who builds what. Briefs: `docs/briefs/faceoff-1.md` (speeds), `faceoff-2.md` (face-off rules in C), `faceoff-3.md` (wild creatures on the same rules), `faceoff-4.md` (Godot lock-on, island). Every number below is a **starting value** unless a source is named; the test that checks it is in the brief.

## 1. Why a fight looks like escaping today
Everything a fighter does in C moves its body **toward its direction of travel**. Nothing keeps it facing the enemy.
1. **WASD in a fight steers the body.** Godot sends a camera-relative heading (`player_input.gd:162`). `fight()` turns it into `CB_V_MOVE` (`stage_world.c` ~1620), and `plan()` turns the body toward that heading before walking (`combat.c:929-940`, `turn_toward(c, ux, uy)` at 8 rad/s). S, or any key away from the enemy, means the creature turns its back and runs.
2. **The sprint key means flee.** `if(in->sprint&&dist<15.2f)a.verb=CB_V_FLEE` (`stage_world.c:1635`). The fighter turns around and sprints (×1.25) for up to 5 s (`combat.c:1001-1019`).
3. **Wild ranged fighters flee to make room.** `spaced_attack` (`apps/combat_bots.c:116-142`) orders `CB_V_FLEE` whenever the gap is under 85 % of a ranged move's reach. It is re-checked every tick, so a spitter (Espinodo spines, spit) turns its back, runs, turns, shoots, and repeats. That is the loop that looks most like escaping. `BOT_RANDOM` also picks flee one time in seven (`combat_bots.c:325`).
4. **Overshoot after a moving attack.** A missed bite or pounce on the run carries the body on for 12 ticks (1.2 s; 7 ticks after a hit) with a wide turn (`combat.c:860, 919`). The attacker runs past and away from the target.
5. **Leaving means reaching the arena edge.** A fight ends `FLED` only when the player is within one radius of the 40 × 40 m combat frame and more than 8 m away (`stage_world.c:1792`). The only way out is a straight run with your back turned.
6. **Animation has no sideways or backward step.** The legs (`godot/locomotion/`) place feet along the facing, so any sideways motion would slide. C therefore never moves a body except forward.
7. Legitimate cases that **stay** as they are: a timid creature under 50 % hp flees (`stage_world.c:1649`); fear from a roar walks it away (`combat.c:925`). These are meant to read as fleeing.

## 2. The face-off (replaces 1-6)
A per-world switch `fo_on` in the combat world works like `ctx_on`: it does nothing unless the stage turns it on. Arena duels, the tourney and the `combat-*` goldens keep their numbers.
- **Lock-on.** A fight is the lock. Each fighter keeps a lock target (the stage's `foe`; the player locks the active wild one). Its facing turns toward the target every tick at the **lock turn rate**: 4 rad/s for a 0.6 m body, × √(0.6/r) for bigger ones, so a fast circler can still reach a flank and flank damage (×1.25 / ×1.5) stays meaningful.
- **WASD relative to the enemy.** The order stays a heading (the input log format does not change). In a lock, C splits it along the line to the target. Forward closes in at run speed (Shift: sprint, costs the sprint bar). Sideways **circles** the target at 0.5 × run, holding the distance it started at. **Backward is dropped:** S alone holds ground facing the enemy. Exceptions: S within 0.5 s of taking a hit is a **hurt retreat** (a 1 m step back, still facing). S + Shift held for 0.5 s is a deliberate **turn and run** (flee, back turned).
- **Three spacing bands** by surface gap, scaled by the attacker's reach (`r` = reach of its basic move; bite 1.8 m):
  - **grapple:** under 0.5 m, contact moves only (bite, claws, grabs later);
  - **strike:** 0.5 m to 1.1 × r, where every committed attack starts;
  - **circle:** 1.1 × r to 6 m, stalking and strafing, with ranged moves and the pounce from here;
  - beyond 6 m up to the lock range is the **run-in**: charge, the A74 far contexts and the lob. The A72/A74 moving attacks stay, but only here.
- **Committed attacks: wind-up, lunge, recovery.** During the **wind-up** the body may only track the target at 1.5 rad/s and does not move. During the **lunge** (active ticks) it travels a fixed line chosen at the last wind-up tick, with **no turning at all**. During **recovery** it cannot turn or move, which is the punish window. Starting values at 10 Hz (wind-up / active / recovery, lunge metres): bite 3/1/3, 0.8 m; claw 3/1/3, 0.8 m; peck 3/3/4, 4.5 m (unchanged); pounce 8/4/5, 4.8 m; charge 10/5/4, 5 m; tail 3/2/4, no lunge. Readability: no attack has a wind-up shorter than 0.3 s, and engage moves have at least 0.6 s. Mean simple visual reaction time is about 0.25 s (Jain et al. 2015, IJABMR 5(2)), so a 0.3 s bite is readable but hard to dodge, while charges and pounces can be dodged. A miss overshoots for 3 ticks (not 12), slowing down, then the lock turn brings the body back.
- **Dodge is a clear move.** Q/E (and S + dodge = back) is today's `CB_DODGE` dash: 2.2 m in 3 active ticks, facing kept, invulnerable by the existing AVOID rule. It is the only fast backward motion.
- **Leaving.** The lock breaks when the surface gap stays above **24 m** (the 20 m engage range + 4 m of slack) for 10 ticks. The fight then ends `FLED`, recording who left. The arena-edge rule goes. The combat frame re-centres in whole metres when the midpoint drifts more than 5 m, so a chase never hits an invisible wall.
- **Wild creatures obey the same rules.** Their intent should be readable from the body. **Stalk** circles in the circle band, facing the target, and switches direction every 1.5-3 s (bot RNG). **Attack** steps into the strike band and winds up. **Flee** turns its back, and happens only for a timid creature under 50 % hp, fear, or a lost lock. `spaced_attack`'s flee becomes a dodge back plus strafing out.

## 3. Speeds (A164, changes A39/A44/A137)
One multiplier **M** scales every gait. It is the existing `motion.jog_k`, which already multiplies the player's walk and run, the wild (× `wild_k`) and the pack. M = **1.87** puts starter B (r ≈ 0.85 m, hip 0.476 m) at walk √(0.24·g·h) × M = **2.0 m/s**, run √(2.2·g·h) × M = **6.0 m/s**, and sprint = run × 1.5 = **9.0 m/s**. Other bodies keep their Froude number (A39) with the same M. Authored speeds (star, slug, radial) and the combat profile speed are multiplied by M too. In a fight every body moves at its own run speed, replacing the authored 4-5.2 m/s. Acceleration, braking and lateral grip scale by M, so it still takes about 0.9 s to reach speed and turn shapes grow only by M. Input: **run is the default** (free), **Shift = sprint** (drains the sprint bar, the former run bar: 10 per tick, 150 to start), **Alt = walk**. Charges and fight closing use sprint. The animation picks the gait from the physical Froude number (v/M)²/(g·h) and scales stride length and cadence by √M each, so feet do not slide. Jump: airtime is about 0.45-0.56 s (apex 0.8 h), so the jump covers 2.7 m at run and 4 m at sprint, against 0.5 m at today's walk. That is the "in place" look, and the jump stays as it is unless the owner asks for it longer (Q5).

## 4. Measurable checks (fight ring first, then the island)
Measured in C over 200 seeds per matchup (starter vs each species and vs a mirror) in `tests/test_faceoff.c`, and live in the fight ring's counters:
- **Facing away:** share of fight ticks where facing · (direction to target) < 0. Target **≤ 2 %** outside flee, dodge and the 3-tick overshoot. Today's number is measured first as the baseline.
- **Backward motion:** share of ticks moving away from the target faster than 0.5 m/s, excluding flee, dodge, hurt retreat and knockback. Target **≤ 3 %**.
- **Commit:** facing change during a lunge or recovery is exactly **0** for every attack (bitwise). During wind-up it is ≤ 0.15 rad per tick.
- **Readable wind-up:** **100 %** of attacks (player, wild, pack) have a wind-up ≥ 3 ticks, and engage moves ≥ 6. In Godot the wind-up pose starts on the first wind-up tick.
- **Stalk:** a wild creature in stalk mode stays in the circle band for ≥ 70 % of stalk ticks and moves around the target at ≥ 0.4 rad/s.
- **Leaving:** 0 fights end by the old edge rule. A `FLED` end needs the 24 m gap held for 10 ticks.
- **Balance kept:** win rate of starter vs each species within ±10 points of the pre-face-off number, and time per kill 0.7-1.5× the baseline. A108 pack results within ±10 points.
- Speeds: starter B walk/run/sprint 2.0/6.0/9.0 ± 0.1 m/s on flat ground; jump length at run 2.4-3.2 m; foot slide on the L0 scorecard not worse than today.

## 5. FL3 overlap: one system, not two
FL3's `BOT_TELEGRAPH` (sidestep, hold, then charge) is a special case of the face-off wind-up. Rule: **the face-off builds the telegraph and FL3 uses it.** `faceoff-3` adds a per-bot option `sidestep_first` (a sidestep, then a 3-tick hold before any engage move), with no new bot kind. FL3 keeps the raid, egg, grazer raids and balance table, and spawns raiders with `sidestep_first = 1`. Its `BOT_TELEGRAPH` section is dropped. If FL3 is built before `faceoff-3` merges, FL3 builds `BOT_TELEGRAPH` exactly as briefed, and `faceoff-3` turns it into the option and keeps FL3's telegraph test passing. Builders: faceoff-1/2/3 (critical C) use Sonnet 5.5 or Codex sol; faceoff-4 (Godot) uses Sonnet 5.5 or Codex.

## 6. Order
0. Merge `sim/charge-sprint` (A164) and `dev/fight-ring` (finished, waiting).
1. **faceoff-1 speeds** (critical C + Godot input/animation). The face-off is tuned at these speeds.
2. **faceoff-2 face-off rules** (critical C), measured with scripted orders in C.
3. **faceoff-3 wild creatures and telegraph** (critical C bots) plus the fight ring counters.
4. **faceoff-4 Godot lock-on** (camera, input, sideways/back legs, wind-up pose): the ring first, then the island. Its camera and leg work can start once faceoff-2 has frozen the state fields.
Respect the WIP limit (no launch while more than 3 finished branches wait) and the 3-agent cap.

## 7. Ids and formats
- **Events:** none needed. The lock-lost end reuses the `FLED` outcome. If the ring needs its own event, take **37** (34-36 are reserved for FL2/FL3).
- **Snapshot:** faceoff-1 does not change the layout (the `running` byte becomes the gait: 0 run, 1 sprint, 2 walk). faceoff-2/3 add combat creature fields (`fo_on`, lock, mode, retreat and lock-lost timers, lunge line, frame offset) and the bot option to `CpStageBot`, which takes **snapshot 19** (18 stays reserved for FL2). Rule: the second of FL2 and face-off to merge takes the next number above main.
- **`CP_STAGE_VERSION`:** 4 → 5 with faceoff-1 (gait meaning and speeds), → 6 with faceoff-2 (fight rules). The terrain version is unchanged.
- **Goldens:** `world-*.hashes` are regenerated from unchanged logs in a separate "Golden change" commit with the first differing tick. The 9 scenarios are re-saved. `combat-*` goldens must stay byte-identical (`fo_on` off in the arena).

## 8. Questions for the owner (defaults in bold)
1. Multiplier M = **1.87** (starter walk 2.0, run 6.0, sprint 9.0 m/s)?
2. S in a fight: **hold ground facing the enemy** (back off only by dodge or right after a hit), or a slow back-step at walk speed?
3. In a fight, wild creatures move at **their own body's run speed like the player**, or keep today's wild damping (× 0.6, slower than you)?
4. Walk: **hold Alt**, or Alt toggles walk? (Some Linux desktops grab Alt+drag; Ctrl stays free as a spare.)
5. Jump: **keep the height and re-check after the speed change**, or raise it now (apex 0.8 → 1.0 hip height, +12 % airtime)?
