# Brief FL3: the raid, the egg and telegraphed attacks (tracker test FL3; plan `docs/plans/first-loop.md` §3)

**Critical C: yes** (stage logic, combat bots). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-3`, branch `sim/first-loop-3`, from main after FL2 merged.

## Tracker test FL3
- **How:** new game, stay near your nest. Within two minutes a raider scout comes for an egg. Bite it; watch for the sidestep before it lunges and dodge. Later, watch the raiders go for the grazers.
- **Pass if:** the scout arrives between 1 and 2 minutes, the egg count drops when it grabs one and comes back when you hit it and pick the egg up; every raider lunge is preceded by a visible sidestep you can dodge; raiders chase the grazers about every 4 minutes until their nest is broken; no grazer dies.

## Design
- **Raid on the player:** `raid_t` counts from tick 0; at a tick drawn once from the nest RNG in 700–1000, one living scout gets a raid goal: walk to the player nest (existing planner), on arrival within 3 m take one egg (`parts.eggs`−1, `eggs_held`+1, refused when `parts.eggs <= 1`: the last egg is never taken), then run home. Event **35 RAID** move 0 started, 1 egg taken.
- **The egg back:** any hit on a scout carrying an egg makes it drop it: an egg node at its position (target id 3300+k, shares the space with FL4's reed node: egg k=0, reed k=1); the player picks it with the eat verb in reach → `parts.eggs`+1 (35/2 dropped, 35/3 returned). A scout that reaches home leaves it in `eggs_held` (returned on break, FL2). Kill or not, the raid ends.
- **Raids on grazers:** every 2400 ticks after the first raid, two scouts (or a guard if one scout is left) walk to the grazer nest; grazers within 20 m scatter (reuse timid flee + leash); a raider in reach of a grazer chips it to at most 70% hp (no grazer dies in the first loop). 35/4. Ends on break.
- **Helping:** a fight the player wins against a raider within 30 m of the grazer nest sets a flag on that nest that FL4 consumes (completes the current beat). Here only the flag and a test.
- **`BOT_TELEGRAPH`** (append to the bot kinds in `apps/combat_bots.h`, before `BOT_KIND_COUNT`; spawns from the raider nest use it, nothing else changes): sidestep with `CB_DODGE` lateral (8 ticks), hold 3 ticks, then `CB_CHARGE`; otherwise bite. Its own RNG (in `CpBot`). The player's dodge during the hold makes the charge miss by the existing dodge rules. Animation: the existing head-down trigger at the hold (GDScript, one line).
- **Balance** (tune only the spawn profiles from FL1 and the bot's hold/sidestep ticks, not combat constants; each with a duel test in `tests/test_nest.c`, 200 seeds): starter alone vs scout ≥ 90% wins; vs guard 40–60%; vs big < 20%; starter + one Rondo friend vs big ≥ 60%; a starter that dodges every telegraph vs guard ≥ 70%.

## Ids and formats
Event **35** (reserved in FL2). No snapshot change (fields exist since FL2); if one is unavoidable, take the next snapshot and say so. `CP_STAGE_VERSION` unchanged.

## Tests first (C)
1. Raid start tick in [700, 1000] on 50 seeds; same tick on replay.
2. Scout takes an egg at the nest; never the last one; hit → egg node; pick → eggs back; scout home → `eggs_held` 1; FL2 break → eggs back.
3. Telegraph: every charge by `BOT_TELEGRAPH` follows a sidestep and a 3-tick hold (scan 1000 fights); bots of every other kind produce identical goldens.
4. Grazer raids every 2400 ticks, none after the break; grazer hp never below 70% from raids.
5. Balance table above, printed.
6. No nests → identical hashes.

## Gates
As FL2. The first-loop e2e now prints `raid`, `fight`, `egg` and checks **first fight 600–1200 ticks** on seeds 1/7/42. Software GL, `--audio-driver Dummy`, `timeout`, `nice`. Commit WIP before stopping.
