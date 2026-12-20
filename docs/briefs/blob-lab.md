# Brief: the blob lab (stage 1: the frame, ground movement, fight styles, all attacks)

Branch `lab/blobs`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, from main.
Pillar: the fight and befriend loop must be fun before it is pretty (VISION; A219, A225). Tracker test: **LAB-1**.

## Why (owner, 2026-12-09)
The owner played the wind-up card and judged the mouth, not the fight. Then: "perhaps a more melee like fighting style is better?", "we can try various fighting and social bonding styles with red-blue blobs ... with all the attacks of the game", "we want to try as well all possible combinations of attacks and befriends, in order to just have the animations made in afterwards. there are range attacks, medium range, other movement types (flying, canopy balancing, running, digging...)".

So: a lab where the fighters are blobs and only the rules exist. The owner switches style, attack kit and movement mode with keys, plays each for a couple of minutes, marks it, and what they pick becomes a table of timings and ranges. The real C combat and the animations are then made to that table. Nothing in this lab is the shipped game.

## Shape
- New folder `godot/lab/blobs/`. Launch: `godot --path godot -- --blob-lab[=<style>[:<kit>[:<mode>]]]` (one new block in `godot/game/main.gd`, next to `--arena=`).
- **GDScript only. No C core, no `Game` stage, no creature rig.** A fixed 60 Hz step (`_physics_process`), plain vectors. It does not need to be deterministic to the bit, but a seed makes a session repeatable enough to replay a case.
- **Same camera and controls as the game.** Use `godot/game/player/chase_camera.gd` and its settings and the game's input actions (`player_input.gd`); walk / run / sprint speeds, turn rates and accelerations are the game's own numbers. Cite where each number comes from in a comment; where the game has no number, mark it "starting value" (AGENTS.md "Numbers").
- **Blobs.** A capsule with a nose cone (facing), red = foe, blue = the player, green = a friend. Size classes small / medium / large. Health as a bar over the blob. A wind-up is shown by the blob swelling and its attack shape drawn on the ground in outline; the active frames fill the shape; recovery greys the blob. This is the whole look. No particles, no rig.
- **Plug-in structure (this matters: other agents add files in parallel after this stage).** One registry, one file per item:
  - `styles/<id>.gd` (a fight style: how input becomes movement and attacks),
  - `moves/<id>.gd` or one data table `moves.json` (an attack: shape, timing, effect),
  - `modes/<id>.gd` (a movement mode: ground, later fly / canopy / dig / swim / climb),
  - `foes/<id>.gd` (a foe brain),
  - `bonds/<id>.gd` (a bonding style, stage 3; leave the registry and one empty example).
  Adding one item must not need an edit to another item. Document the interfaces in `godot/lab/blobs/README.md` with a 20-line example of each.
- **Tunables live in data** (`godot/lab/blobs/data/*.json`) and are editable live: `[` / `]` pick a number of the current move or style, `-` / `=` change it by a step, and the screen shows it. `F5` saves the current numbers as `user://blob_lab/picks/<style>_<kit>_<time>.json`.

## Stage 1 content
### Fight styles (key `F1`..`F4`, or `Tab` to cycle)
1. `duel`: today's rule, re-made in blobs: in range the two lock into a face-off, movement becomes circling, an attack is a committed lunge, dodge is a fixed sidestep (numbers from `core/src/combat.c` `CP_FACEOFF_MOVES` and the dodge row).
2. `melee`: full movement control at all times. Attack on press: a short snap in the facing direction with aim help (turn up to N degrees toward the nearest foe inside a cone; N is a tunable, 0 = none). Hits if the foe is inside the move's shape on an active frame. Avoid by moving; a dash on a key (short, with a cooldown; whether it has invulnerable frames is a tunable, default none).
3. `target`: Spore-like. `T` or click picks a target; the blob keeps facing and closing on it by itself; abilities fire on press when off cooldown and in range; no dodge; damage trade decided by kit and timing.
4. `softlock`: `melee`, plus holding a button keeps the blob facing the nearest foe and strafing around it; releasing gives free movement back.
Hit pause (both stop for a few frames) and pushback on hit are tunables shared by all styles, default on.

### Attacks: all 15 moves of the game table
From `core/src/combat.c` `CP_COMBAT_MOVES` (bite, charge, guard, spit, tail_strike, dodge, claw_swipe, peck, pounce, quill_volley, roar, stomp, curl_up, spine_volley, flame): wind-up / active / recovery ticks (1 tick = 100 ms), reach, arc, damage, status, cooldown, and the flags (dash, ranged, sweep, self, guard, evade). Copy them into `moves.json` with the source line of each; these are the starting values. Each move's shape in blobs:
- close: cone in front (bite, claw_swipe), arc behind or around (tail_strike), full circle (stomp, roar),
- medium: dash along a line that ends on contact (charge, pounce, peck), short cone that stays for its active time (flame),
- ranged: a projectile with travel time that can be sidestepped (spit, quill_volley, spine_volley),
- self: guard, curl_up (damage cut while held), dodge.
The counter rules of `CP_COMBAT_COUNTERS` (a bite interrupts a spit wind-up, a charge breaks a guard ...) are a switch (`C`), default on, so the owner can feel the fight with and without them.

### Kits (key `K` cycles; `1`..`4` fire the four slots)
A kit is four moves. Ship these to start: `bite only`; `biter` (bite, claw_swipe, dodge, guard); `charger` (charge, pounce, stomp, bite); `spitter` (spit, quill_volley, bite, dodge); `tail` (tail_strike, roar, bite, curl_up); `fire` (flame, bite, dodge, guard); and `custom` (a small picker screen: any four of the fifteen). The foe gets its own kit (`Shift+K`), so every kit-against-kit pair can be played.

### Foes (key `O` cycles brain, `P` adds one more foe up to 4, `Shift+P` removes, `I` adds a friend)
`dummy` (stands), `brawler` (closes and attacks), `skirmisher` (keeps medium range, pokes, backs off), `ranged` (keeps far), `coward` (flees at low health), and a reaction-time tunable. Foes obey the same style rules as the player where that makes sense (under `duel` they face off; under `melee` they move freely).

### Arena
Flat ground 40 m across with a few rocks to break line of sight, a slope, and a shallow pond (moves flagged no-water cannot start in it). Leave named anchor nodes `Canopy`, `DigGround`, `Cliff`, `Air` with nothing in them: stage 2 adds the tree, the soft ground and the flying space there.

### Marks (the same idea as the labelling tool)
`G` good, `B` off, `S` cannot tell, for the combination on screen now; after `B` a row `1 too slow  2 too fast  3 unfair  4 cannot read the foe  5 clumsy controls  6 boring` then Enter; `T` a few words. Append-only `user://blob_lab/marks.jsonl`: `{time, build, style, kit, foe_kit, foe_brain, mode, n_foes, verdict, why[], text, seconds_played, numbers_changed{...}, outcome{won, hits_given, hits_taken, time_to_kill}}`. `python3 tools/lab/blob_marks.py stats` prints the table style x kit with good / off counts and the saved picks.

### Screen
Top left: style, kit (four slots with cooldown fill), mode, foe brain and kit. Bottom: the keys of the current style. Plain text, no animation on key presses. A help page on `F1`-hold or `?`.

## Tests (devtools suite, headless)
- Registry: every style, move, mode, foe loads; `moves.json` has the 15 moves and each number equals the C table (parse `core/src/combat.c` in the test, so the copy cannot drift silently).
- A bot plays each style x each shipped kit against `brawler` for 20 s with a fixed seed: no error, somebody takes damage, the mark file gets a line when the bot marks.
- Shapes: a foe inside / outside each move's shape on an active frame is hit / not hit; a projectile misses a foe that sidesteps in time.
- Live tuning: change a number, save, load: equal.
- `blob_marks.py stats` on a fixture.

## Prove
- One still per style with an attack shape on screen (software GL, JPG, `docs/evidence/lab/blobs/`). Look at them before you claim they are readable, and say what you see.
- The bot table: style x kit, time to kill and who won (it only shows the lab works; the owner's hands decide).
- Frame time on software GL for 1 and 4 foes.
- Devtools tests, Godot tests: counts pasted. `python3 tools/loco/eval_gate.py --quick` must not say RULER CHANGED.
- `docs/briefs/blob-lab-result.md`: the command for the owner, the key list, what is not built, what is unverified.

## Not in this stage (do not build, but do not block)
Movement modes other than ground (fly, canopy balancing, dig, swim, climb) and their attacks; bonding styles (repeat the song, mirror, approach and gift, play-fight); fights that turn into bonding. They are stages 2 and 3, each a set of new files in this structure.

## Do not
- Do not touch `core/`, the game's combat, the creature rig, or any file in `tools/loco/eval_protected.txt`.
- Do not copy another game's characters, levels or look. Blobs and outlines only.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first on new scripts. The owner may be playing on this machine: kill only processes you started, by the pid you recorded; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Evidence as JPG. Commit often; commit before stopping; never leave a dirty tree. Work only in your worktree. If you run short of budget, commit what works and say exactly what is missing: a lab with two styles that run beats four that do not.
