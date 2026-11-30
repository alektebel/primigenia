# CR-1: multi-fighter fights (C, Godot, matrix)

Tracker test **MF1** (docs/plans/combat-roles.md section 6, owner decisions A203). Branch `sim/cr1-multifight`, from `lab/loop-lab-2`.

## What it does
- One combat world with up to **4 wild foes**, the player and 3 friends (8 fighters, `CB_MAX_CREATURES`). `setup.multi` turns it on; `setup.group[i]` (or a raider or grazer nest) ties foes together.
- Foes of the same group within 25 m join with the friends' delay (A108, 2.0-4.4 s, a hash, no RNG). An aggressive creature within 8 m joins on its own. Never: timid species (unless the setup put them in the group), bonded, calmed, hidden, family. Extra foes wait in a **ring** at 12-18 m and step in when a roster slot frees.
- **Tokens** (combat.c): a foe starts a wind-up on a target only when fewer than 2 (the player) or 1 (anyone else) melee, or 1 ranged, are aimed at it, and none began in the last 0.4 s. Pile-on over 2 is 0 % of ticks, spacing breaks are 0 (tests and pre-pass).
- **Lock:** slot 1 of the combat world is always the foe the player is locked on (`w->active`). `CP_STAGE_LOCK` (target 0 = next, or a wild id), an attack or approach order on another foe, and an attack held within 30 degrees of a foe in the strike band all swap that foe into slot 1. When the locked foe dies or leaves, the next fighting foe takes slot 1. Godot: the middle click.
- **Leaves:** died, hp under the temperament line (timid 50 %, territorial 25 %, aggressive never; only while other foes remain), beyond 60 m, **rout** (the group lost half its members or its leader: foes at or under 60 % hp break, the rest fight on; if all break the fight ends in a victory with nobody killed).
- Slot reuse: a dead or departed fighter's combat slot is reused (`cp_combat_reuse`).
- Events 40 `FOE_JOINED`, 41 `FOE_LEFT`. Snapshot **22**. `CP_STAGE_VERSION` 7, but the state hash and the field seal keep mixing `CP_STAGE_HASH_VERSION` 6, so every one-foe world keeps its hash.
- Godot: setup carries `multi` and per-wild `group`; `combat.roster`, `combat.fighters[].aim`; ring on a foe that winds up on you without being the lock and a chevron at the screen edge when it is off screen (`ui/aim_chevrons.gd`).
- Matrix: the 19 scenarios marked needs C run (`apps/fight_matrix.c`); the 26 others and the 20 social ones are byte-identical in the pre-pass.

## Numbers
See the end of this file after the final run.

Result (final): cost per stage tick, bots and glue included, mean / p95: 2 fighters 2.0 / 2.3 us, 4: 3.9 / 4.3, 6: 5.3 / 6.1, 8: 6.9 / 7.6. A nest defends with 3 at a time (CP_FOE_NEST_CAP) and territorial foes do not leave on hp (CP_FOE_TERRITORIAL_HP 0): both are starting values chosen so the first-loop e2e (seeds 1, 7, 42) still wins; FL3 tunes the band. Team setups of the combat grid: CR-0 left no hook, still open.
