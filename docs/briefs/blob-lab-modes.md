# Brief: blob lab stage 2, movement modes and the attacks that come from them

Branch `lab/blobs-modes`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab-modes`, cut from `lab/blobs` (stage 1). Tracker test **LAB-2**. Decisions A226, A227.
Read `docs/briefs/blob-lab.md`, `docs/briefs/blob-lab-result.md` and `godot/lab/blobs/README.md` first: the lab is a registry of plug-in files and you add files. Another agent is adding bonding styles on `lab/blobs-bonds` at the same time, in `bonds/` and its own data: do not edit shared files beyond what is listed under "Shared edits".

## Why (owner, 2026-12-09)
"we want to try as well all possible combinations of attacks and befriends, in order to just have the animations made in afterwards. there are range attacks, medium range, other movement types (flying, canopy balancing, running, digging...)". The owner must be able to fight in and from each way of moving, as blobs, and mark which combinations are worth animating.

## Modes to add (one file each in `godot/lab/blobs/modes/`, key `M` cycles; each blob has its own mode, the foe's with `Shift+M`)
1. `ground` exists. Add to it only through its tunables if needed.
2. `run`: not a new mode; make sure walk / run / sprint, acceleration, turn radius at speed and stopping distance are live tunables of `ground`, with the game's numbers as starting values (cite them).
3. `fly`: the blob has height. Take off (a short run or a jump, tunable), climb and descend with two keys, bank to turn (turn radius grows with speed), cannot hover unless a tunable allows it, lands with a short run. A shadow on the ground and a thin line from blob to shadow show height. Stamina or a time aloft is a tunable (default: unlimited, so the feel can be judged first). Numbers: the game has `godot/game/player/flight_mode.gd`; start from it and cite.
4. `canopy`: a tree with branches as narrow walkways 4 to 8 m up (build it at the `Canopy` anchor: trunks, 3 to 5 branches of different widths, gaps to jump). Balance: a balance value that drifts with speed, turning and being hit; two keys or the strafe keys correct it; at the limit the blob falls and takes a fall hit. Width of the branch sets how forgiving it is. Jump between branches; drop down on purpose.
5. `dig`: at the `DigGround` anchor a patch of soft ground. A key digs in (a wind-up during which the blob is vulnerable), underground the blob moves slowly, is unseen by foes (a dashed outline for the player only, a moving mound for the foe if a tunable says so), cannot be hit by cone and dash moves, can be hit by stomp; it surfaces with a key (a pop-up that can be an attack, below).
6. `swim`: in the pond: slower, no dash moves start, a dive key goes under for a few seconds.
7. `climb`: at the `Cliff` anchor a wall: the blob sticks and moves on it slowly, can drop, can leap off.

## Attacks that come from a mode (new move files or rows, marked "starting value": the C table has none of these)
- from `fly`: `dive` (a steep stoop along a line that ends on contact, damage grows with height lost), `swoop_grab` (a pass that drags a small foe a few metres), ranged moves fired from the air (spit and volleys keep their rows; the shape is drawn on the ground).
- from `canopy`: `drop_attack` (fall on a foe below, damage by height), ranged from above.
- from `dig`: `ambush` (surface under a foe: a circle with a wind-up shown as a mound; knocks down), `pull_under` is not built (say so).
- from `swim`: `lunge_from_water` (a dash from the water's edge onto the shore).
- from `climb`: `leap_off` (a pounce from the wall).
- Ground moves against a flyer: cones and circles reach only below a height tunable; projectiles lead the target; a flyer in recovery after a dive is on the ground and exposed.
Every ground kit must still work in every mode where the move's flags allow; when a move cannot start in a mode, the slot shows why.

## Foes
Add brains: `flyer` (circles, dives, climbs away), `burrower` (digs, ambushes, digs again), `percher` (stays in the canopy, shoots, drops on you). Up to 4 foes of mixed modes.

## Marks
The mark line already stores `mode`; add `foe_mode`. `blob_marks.py stats` gains a table mode x foe mode x style.

## Shared edits allowed
The registry scan if it needs a hook for per-blob modes; the HUD line that shows the mode; the arena anchors' contents; `blob_marks.py`. Keep each small, and list every shared file you touched in the report so the two branches merge cleanly.

## Tests (devtools suite) and proof
- Each mode loads, a bot moves in it for 10 s without error; fly: height changes, a banked turn has a larger radius at higher speed; canopy: the bot falls when it ignores balance on the narrow branch and does not on the wide one; dig: a cone misses a dug-in blob, a stomp hits; each mode attack hits inside its shape and not outside.
- A bot fight for each (your mode x foe mode) pair that makes sense, 20 s, no error, somebody takes damage.
- One still per mode with an attack shape on screen (software GL, JPG, `docs/evidence/lab/blobs/modes/`). Look at them and say what you see.
- Devtools and Godot test counts; `eval_gate.py --quick` no RULER CHANGED.
- `docs/briefs/blob-lab-modes-result.md`: keys, what is built, what is not, what is unverified.

## Order if you run short
fly, dig, canopy first (the owner named them), then climb, swim. Commit after each mode works. A mode that plays beats two that half work.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first. Others are using this machine: kill only processes you started, by recorded pid; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Do not touch `core/`, the game's combat, the rig, or files in `tools/loco/eval_protected.txt`. Evidence as JPG. Commit before stopping; clean tree. Work only in your worktree.
