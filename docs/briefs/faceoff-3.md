# Brief faceoff-3: wild creatures fight by the same rules, telegraph included (tracker test FO2; plan `docs/plans/faceoff.md` §2, §5)

**Critical C: yes** (combat bots used by the stage). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/faceoff-3`, branch `sim/faceoff-bots`, from main after faceoff-2 is merged.

## Tracker test FO2
- **How:** F10 > tools > fight ring. Fight a Garfio, an Espinodo, a Rondo (hit it under half hp), and "two foes". Watch only the enemy.
- **Pass if:** you can tell what it is about to do from its body alone. Circling while facing you means stalking. A visible wind-up means an attack is coming. A turned back means it is fleeing. Espinodo never turns its back to make room before shooting. The ring counters show facing away ≤ 2 % and wind-ups 100 % ≥ 0.3 s for the wild fighter.

## Design (`apps/combat_bots.c`; only for bots whose fighter has `fo_on`, so the arena bots and goldens are unchanged)
- **A face-off layer around the existing deciders.** `bot_decide` first asks the kind's decider (greedy/counter/spam) **which move** it wants. Then the layer decides **where the body is**:
  - **Stalk** (no attack ready, cooldown, low stamina, or the RNG's patience timer): heading = circle (`CB_V_MOVE` with a lateral heading). Direction switches every 15-30 ticks from the bot RNG. The circle gap is the middle of the circle band (or a ranged move's preferred reach).
  - **Attack:** close to the strike band (forward heading), then order the attack. The wind-up is the telegraph.
  - **Defend:** the counter bot's guard/dodge answers stay.
  - **Flee:** only for the existing timid rule, fear, or a lost lock.
- **`spaced_attack`:** under `fo_on`, the `CB_V_FLEE` branch becomes a back dodge (dir 4) if stamina allows, else a strafe outwards. Ranged moves are thrown from the circle band.
- **`BOT_RANDOM`'s flee pick** under `fo_on` becomes a stalk.
- **Patience** (starting values): a stalk lasts 10-40 ticks before an attack attempt when the attack is ready. Territorial/greedy creatures use the short end and timid ones the long end. Drawn from the bot's own RNG, so no world RNG is touched.
- **`sidestep_first`** (new `CpBot` field, copied in `CpStageBot`): before any engage-role move (charge, pounce, peck), the bot does a lateral dodge (dir 2/6 by `dodge_dir`), then holds 3 ticks facing the target, then orders the move. This **is** FL3's telegraph. Raider spawns set it, and nothing else does by default. If FL3 merged first with `BOT_TELEGRAPH`: make that kind an alias that sets `sidestep_first` on the greedy decider, keep the enum value, and keep FL3's telegraph test passing unchanged.
- **Pack companions** use the same layer (they are bots).
- **Fight ring** (`godot/devtools/ring/`): add counters per fighter: facing-away %, backward-motion %, wind-up length histogram, time in each band, and stalk angular speed. Add an overlay that draws the three band rings around the player and colours the wild fighter's mode (stalk/attack/flee). Export to the session CSV.

## Ids and formats
`CpStageBot` gains `sidestep_first` and the stalk timer, inside **snapshot 19** if faceoff-2 has not merged yet. Otherwise take the next number above main and say so. `CP_STAGE_VERSION` unchanged if it lands in the same release as faceoff-2; otherwise +1. No new event.

## Tests first
1. Wild fighter facing away ≤ 2 % of its fight ticks outside flee and dodge, for each species vs a scripted player, 200 seeds.
2. Stalk: ≥ 70 % of stalk ticks in the circle band, angular speed ≥ 0.4 rad/s.
3. Espinodo/spitters: 0 `CB_V_FLEE` orders from `spaced_attack` under `fo_on` (scan 1000 fights).
4. `sidestep_first`: every engage move follows a lateral dodge and a 3-tick hold (scan 1000 fights). Bots without it are unchanged.
5. Balance as faceoff-2 test 7 (now with the new bots). Print the table. Garfio vs starter around 50 % (the old Garfio rule).
6. `fo_on` = 0: arena goldens and tourney byte-identical.
7. Godot ring: counters equal C over a scripted fight; replay hash identical with overlays on/off.

## Gates
As faceoff-2, plus devtools (ring tests). Evidence: `docs/evidence/faceoff/` JPG sheets, 6 frames per fighter mode, and the counters table. Software GL, `--audio-driver Dummy`, `timeout`, `nice`. Commit WIP before stopping.
