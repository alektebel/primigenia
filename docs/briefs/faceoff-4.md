# Brief faceoff-4: lock-on in Godot, sideways legs, then the island (tracker test FO3; plan `docs/plans/faceoff.md` §2, §4)

**Critical C: no** (GDScript only; C is done by faceoff-2/3). Builder: Sonnet 5.5 or Codex. Worktree `/home/diego/Desarrollo/cpore-wt/faceoff-4`, branch `game/faceoff-lock`, from main. The camera and legs steps can start once faceoff-2 has frozen its state fields; the island step needs faceoff-3.

## Tracker test FO3
- **How:** fight ring first: fight a Garfio with WASD only, then with dodges (Q/E, S + dodge). Then on the island: attack a Rondo, an Espinodo and a Garfio, and run away from one fight (S + Shift).
- **Pass if:** the fight looks like attacking, not escaping. Both creatures face each other. A/D circles the enemy. S holds ground. Dodges are quick, clear hops. Attacks wind up, lunge and recover. Leaving takes a deliberate turn and run and ends at about 24 m. The legs step sideways and backwards without sliding.

## Design
- **Lock-on camera** (the chase camera, `godot/game/camera*`): when a fight starts, the camera moves behind the player on the player-target line, offset 25° to the side and framing both (ease-out, ≤ 250 ms, A UI motion rule). It returns to the free camera when the fight ends. The player can still orbit with the mouse. A small marker sits on the locked target. The input stays a camera-relative heading: with the lock camera, W = toward the enemy, which matches C's split.
- **Input** (`player_input.gd`): no new verb. In a fight, `strafe_latch` uses the lock line instead of the camera yaw at key change, so A/D circle instead of drawing a straight line. S + dodge sends dodge dir 4. S + Shift sends the sprint latch (faceoff-2 reads it). `legend.json` and the help overlay describe the fight keys.
- **Legs** (`godot/locomotion/loco_controller.gd`, `loco_gait.gd`; follow `.claude/skills/cpore-motion`): foot targets follow the **body-frame velocity**, not the facing. Sideways: a lateral sequence with crossed or shuffled steps by body plan (starting value: shuffle for 4+ legs, cross-step for bipeds). Backward: a short-stride walk reversed (hurt retreat and back dodge only). The gait comes from the physical Froude number of the speed's magnitude (faceoff-1).
- **Attack poses** (visual only): the wind-up pose starts on the first wind-up tick, from C's phase/ptick. The head goes down and back, the body crouches, and the weight shifts back, scaled by wind-up length. The lunge follows C's root motion. Recovery is a short stagger or recentre. The existing head-down trigger becomes this pose (FL3's one-line animation hook uses it).
- **Mode cue** for wild creatures: no UI. Stalk is a low head with a slow tail sway, attack is the wind-up pose, and flee is the head up with the tail out. That keeps intent readable from the body (A164).
- **Island:** the same code runs in the stage. Check slopes: the lock camera must not clip the ground on a hill (reuse the free camera's ground collision).

## Ids and formats
None (no C change). If a C field is missing, stop and report; do not edit `core/`.

## Tests
1. Ring scripted fights (from faceoff-3): the Godot counters equal C. The camera keeps both fighters on screen in ≥ 98 % of fight frames, with each fighter's centre inside the middle 80 % of the frame width.
2. Foot slide on the L0 scorecard for sideways and backward motion: ≤ the forward-run slide of main, for 5 bodies.
3. The wind-up pose is visible (head height change ≥ 10 % of hip height) on the first wind-up tick for bite, pounce and charge.
4. Replay hash identical with the lock camera on and off. Input log unchanged in format.
5. Island: 3 scripted fights on Star massif and the grey box (if FL1 merged) with no camera ground clip.

## Gates
godot-test, play-test, devtools, actions, e2e seeds 1/7/42 (replay must match). Evidence: `docs/evidence/faceoff/` JPG: a 6-frame sheet of a ring fight (circle, wind-up, lunge, recovery, dodge, leave), one sideways/backward legs sheet per body, and one island fight sheet. Owner plays on the RTX and rates. Software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only pids you recorded. No installs, no pushes. Commit WIP before stopping.
