# Rule change: Espinodo at 60 % speed, starter at 80 % size (RULE-1)

Decision A251 (owner 2026-12-21: "espinodo 60%, starter 80%"). Tracker test SP-1. Pillar: a valley of different animals; your body, your rules. Critical code (`core/`): Codex or Sonnet 5.5 only. Base: main after `integrate/batch-2` lands. Read `docs/briefs/species-variety-stage1-result.md` (section "Round 2") first: it holds the measured numbers.

## What changes
1. **Espinodo speed ×0.6.** The four wild valley species do not use the speed field of `CP_STAGE_SPECIES` (`core/src/stage_world.c`); they follow a size-based (Froude) law with a 0.6 m radius: walk 1.15 m/s, chase or flee 2.88 m/s, scaled by √radius for raid sizes ×0.7/1.0/1.4. Add a per-species speed factor (default 1.0; Espinodo 0.6) applied to walk, chase and flee, and to every raid size. Expected: about 0.69 and 1.73 m/s at size 1.0. Find every consumer of that speed (steering, chase and flee decisions, herd following, the pack/raid code, any timing the first loop depends on) and check each still behaves: a territorial animal that cannot catch the player must still threaten inside its ground; a fleeing one must not look frozen.
2. **Starter at 80 %.** `godot/game/data/e_first.json` (hashed body text) and whatever the sim reads from it: body length 1.49 → about 1.19 m, sim radius 64 → about 51 cm. Speed follows the size law (about ×0.89), nest reach 1.99 → about 1.86 m. The selection and pick circles have a 0.6 m floor: decide whether the floor should drop and say so. Check everything sized for the old starter: bite and interaction reach against each valley species, whether it can still reach food, the nest, eggs and the first-quest targets, climb limits (grip does not depend on size except bodies over 3 m), the camera framing, and the editor (budget unchanged, the starter must open, edit and save).
3. **Animation follows.** Espinodo's cadence at the new speed (SP-1 round 2 measured stride and step rate; the look-only fix is already merged) and the smaller starter's stride must not slip: run the movement eval for both.

## Determinism
`CP_STAGE_VERSION` 9 → 10 (replays change; no committed binary snapshots). No new event id (next free 44), no snapshot layout change (next 27). The first-quest e2e hash WILL change (tick 7398, `842cb0e89089d1c4` today): record the new tick and hash in the result note and in `docs/STATUS.md`'s ids line, and re-record only the fixtures that legitimately move, listing old → new. Launch hash and island/greybox hashes: state whether each moved and why.

## Proof
- Unit: the speed factor (Espinodo 0.6 ± 0.005 of Rondo's at equal radius, all three raid sizes); starter radius and reach.
- `make -k test`, `make proof` (the prologue task model must still have no dead end: EV-1), `godot-first-quest-e2e` ×2 with equal replay, `godot-play-test`, `godot-actions-test`, `godot-test`, first-loop e2e on seeds 1, 7, 42 (time-box seed 7 and report), `eval-notes`.
- Play checks by bot: the starter can still finish the first quest; time to finish before and after; the starter out-walks Espinodo and is still out-run by Garfio.
- Evidence: one clip of Espinodo walking and chasing at the new speed in the game (not the preview), one of the smaller starter beside each valley species, software GL.

## Not in scope
The boar-headed Espinodo as a second species; the starter's omnivore mouth (mouth rebuild); any other speed.
