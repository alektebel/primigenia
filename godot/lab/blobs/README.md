# Blob lab (stages 1, 2 and 3 merged: fight styles, movement modes, bonding)

A grey-box lab: red and blue capsules fight under four switchable fight styles with all 15 moves of the game's move table. GDScript only (no C core, no
`Game` stage, no rig). The owner plays it, marks what feels good, and the picks become a table of timings and ranges. Nothing here is the shipped game.

    godot --path godot -- --blob-lab[=<style>[:<kit>[:<mode>[:<foe_mode>[:<bond>]]]]]        every part optional (an empty part keeps the default)
    -- --blob-lab=duel:charger                          stage 1: a fight style and a kit
    -- --blob-lab=melee:biter:fly:ground                stage 2: you fly, the foes stand on the ground
    -- --blob-lab=melee:biter:ground:dig:song           both: foes dug in, one extra wild blob, the song style on
    -- --blob-lab=melee:biter:fly::gift                 stage 3: you in fly mode (landed it can bond), foes and the wild blob on the ground, gift style
    -- --blob-lab=melee:biter:ground:song               the old stage 3 form (a bond style in the 4th place) still works

Press `?` (or `H`) in the lab for the key list. Red = foe, blue = you, green = friend. A blob swells and its attack shape is drawn on the ground in
yellow while it winds up (an inner fill grows to the outline); the active frames fill the shape; recovery greys the blob. Projectiles are balls.

## Layout (one folder per kind, one file per item, the file name is the id)

    styles/<id>.gd    a fight style            modes/<id>.gd   a movement mode          foes/<id>.gd   a foe brain (also: friend)
    bonds/<id>.gd     a bonding style (song mirror gift playfight, base core/bond_base.gd)
    rules/<id>.gd     a fight rule (base core/rule_base.gd; live switch <id>.on)   experiences/<id>.json  a whole-fight preset
    moves/<id>.json   one extra move           kits/<id>.json  one extra kit (4 move ids)
    data/moves.json counters.json kits.json    the game's table (starting values, source line of each row)
    data/tunables/<id>.json                    live-tunable numbers: {"<id>.<name>": {v, min, max, step, note}}
    core/   registry, data, tuning, sim, shapes, blob, arena, marks, bot (not plug-ins)      view/   3D look and HUD      tests/

`core/registry.gd` loads `styles modes foes bonds` by scanning the folders; `core/data.gd` merges `moves/*.json`, `kits/*.json` and every
`data/tunables/*.json`. A file starting with `_` is skipped. Adding an item = adding one file. No other item and no registry code is edited.

## The interfaces

Controls (`ctrl`, from the keys or from a foe brain; world space): `{move: Vector2 (len 0..1), gait: 0 walk|1 run|2 sprint, face: float|null, fire: slot|-1,
dodge: -1|0|1, dash: bool, hold: bool, hold_press: bool, pick: id|-1, pick_pos: Vector2|null, cycle_target: bool}`.
Intent (what a style returns): `{move, gait, face, turn_rate, turn_k, move_k, fire, fire_move, dir, dash: Vector2, queue_s}`.

### A fight style (`styles/<id>.gd`, extend the base; override only what differs)

```gdscript
extends "res://lab/blobs/core/style_base.gd"
# "boxer": melee, but every attack also steps 1 m forward.
func title() -> String: return "boxer: melee with a step"
func help() -> Array: return ["1-4 attack and step in"]
func allows(move_id: String) -> bool: return move_id != "dodge"          # a style may forbid moves
func ready(sim, b, move_id: String) -> String: return ""                 # "" now | "range" / "turn" wait a moment | other text = refuse
func adjust_move(sim, snap: Dictionary, b) -> void: snap.lunge = 1.0     # changes the numbers of the move that starts (a copy)
func frame_yaw(sim, b) -> Variant: return null                           # the yaw the move keys are relative to (a lock line), or null
func camera(sim, b) -> Dictionary: return {"fighting": false, "enemy": null}
func intent(sim, b, ctrl: Dictionary) -> Dictionary:                     # the one that matters: controls -> intent
    var it := free_intent(sim, b, ctrl)                                  # helpers: blank(), free_intent(), phase_k(), aim_assist()
    return it
```
Its numbers go in `data/tunables/boxer.json` as `"boxer.step": {"v": 1.0, "min": 0, "max": 3, "step": 0.25, "note": "starting value"}` and are read with
`sim.tuning.get_f("boxer.step")`; `[` `]` and `- =` edit them live and F5 saves them.

### A movement mode (`modes/<id>.gd`; stage 2 adds fly, canopy, dig, swim, climb here)

```gdscript
extends RefCounted
var id := ""
func title() -> String: return "hover"
func can_start(sim, b, move_row: Dictionary) -> String: return ""        # "" or why a move cannot start here
func move(sim, b, it: Dictionary, dt: float) -> void:                    # integrate b.pos / b.vel from the intent (it.move, it.gait, it.move_k)
    b.pos += it.move * 3.0 * dt
```

### A foe brain (`foes/<id>.gd`)

```gdscript
extends RefCounted
const U := preload("res://lab/blobs/core/brain_util.gd")
var id := ""
func title() -> String: return "bully: closes in, attacks when it can"
func ctrl(sim, b, dt: float) -> Dictionary:                              # the same dictionary the keys make; the style turns it into an intent
    return U.engage(sim, b, {"gap_min": 0.0, "gap_max": 1.2, "attack": 0.8, "guard": 0.1, "strafe": false})
```
`engage` params: `gap_min gap_max` (centre-to-surface metres to keep), `strafe`, `attack` (chance per decision), `ranged`, `flee_hp`, `retreat_s`, `guard`.
It decides every `global.foe_reaction_s`. `sim.enemies_of(b)`, `sim.nearest_enemy(b)`, `sim.cs(a, b)`, `sim.gap(a, b)`, `sim.can_start(b, move_id)` are the queries.

### A move (`moves/<id>.json`, or a row in `data/moves.json`) and a kit (`kits/<id>.json`)

```json
{"windup": 4, "active": 2, "recovery": 3, "reach": 2.0, "arc": 1.2, "stamina": 8, "damage": 12, "status": "stun", "status_ticks": 5,
 "flags": [], "cooldown": 20, "role": "basic", "lab": {"kind": "cone"}}
```
Ticks are 100 ms. `status`: none stun bleed slow fear knockdown burn. `flags`: ranged dash dir self guard evade sweep no_water. `lab.kind`: cone back_cone
circle dash projectile (`proj_speed proj_count proj_spread`) guard dodge. Reach is centre to the target's surface (combat.h). A kit file is `["bite", "my_move", "", ""]`.

### A bonding style (`bonds/<id>.gd`, stage 3)

A bond is tried on a wild blob (grey-green, brain `foes/wild.gd`: wanders, looks at you, mood calm / wary / scared / angry) or on a foe that yielded. Trust 0..100 is shown
over the blob; at 100 it becomes a friend (the `friend` brain). The style decides how trust moves and when the blob gives up. `core/bonding.gd` (`sim.bonding`) owns the attempt,
yields, the friend, the food prop and the outcome; the style file is the rules. Keys: `N` cycles off / song / mirror / gift / playfight (the first press also puts a wild blob in the arena),
`J` starts or stops an attempt with the nearest wild blob, the keys a style claims (`1 2 3 Q E L`) go to it only while it needs them, `E` is a dodge unless food is near. With a bond style on, foes that stand on the ground are wild blobs; foes in another mode (or mixed modes) stay what they are and one extra wild blob walks the ground (a wild blob is always a ground blob).
Launch straight into one: `--blob-lab=melee:biter:ground::song` (5th part; the old 4th-part form still works).

```gdscript
extends "res://lab/blobs/core/bond_base.gd"
# "stand": trust rises while you stand near it.  Numbers in data/tunables/stand.json as "stand.<name>".
func title() -> String: return "stand: stay near it"
func line() -> String: return "STAND: stay near the wild blob and trust rises."          # the ONE line on screen, under 170 characters
func claims(bc, att, key) -> bool: return false          # keys it takes ("1".."9", "q", "e", "l"); att is {} when no attempt runs
func key(bc, att, w, key, stamp) -> void: pass           # stamp = press time in the attempt clock (bc.now(frac) from the lab)
func begin(bc, att, w) -> void: pass                     # J pressed: fill att (att.trust, att.t, att.misses exist)
func update(bc, att, w, dt) -> void:                     # every tick: bc.add_trust(att, +/-n); bc.finish("gave_up", "why") or ("scared" / "hostile" / "bonded")
    if bc.sim.gap(bc.sim.player, w) < 4.0: bc.add_trust(att, 4.0 * dt)
func wild_ctrl(bc, att, w, dt): return null             # the wild blob's controls during the attempt (null = its own brain)
func auto_start(bc, w) -> bool: return false             # start by itself (gift does, near a wild blob)
func on_hit(bc, att, w, hit) -> bool: return false       # a hit on the wild blob: true = the style takes it, false = it turns hostile
func on_any_hit(bc, att, hit) -> void: pass              # every hit during the attempt (play-fight takes the damage back here)
func draw(h, bc, att, w) -> void: pass                   # the panel: h._text(pos, str, col, size), h.draw_rect, h.bar(rect, 0..1, col, mark)
```
`<id>.hostile` (0 / 1, a tunable) decides whether a blob that gives up walks away or turns hostile (`hostile_on_give_up`). Shared numbers: `data/tunables/bond.json` (range, yield switch and
threshold `bond.yield_on` / `bond.yield_hp`, head start, friend health). Yield: a foe under `bond.yield_hp` of its health, with a bonding style on, stops fighting (ring white, "yield"); `J` bonds it
at the head start, hitting it finishes it, and after `bond.yield_s` it fights again. The outcome of every attempt is `bc.last = {bond, bonded, seconds, misses, gave_up, turned_hostile, reason, trust}`
and goes into the marks (`bond`, `bond_outcome`); with a bond style on screen `B` gives the six bond reasons.
Test bots for the four styles (perfect, idle, wrong) are in `tests/bond_bots.gd`; `tests/bond_probe.gd` prints their times.

## Numbers

Move numbers are the C table (`core/src/combat.c`, `tools/lab/c_tables.py` parses it, `gen_blob_data.py` wrote the JSON, the test fails if a number drifts).
Speeds, accelerations and turn rates are the game's (A54, A164, A166). Everything else is marked "starting value" in its `note`. Hit pause, pushback, foe
reaction, aim help and dash are tunables; the owner's hands decide them.

## Marks and picks

`G` good, `B` off (then `1`..`6` reasons, Enter), `V` cannot tell, `Y` a few words. Append-only `user://blob_lab/marks.jsonl`. `F5` saves the current numbers
to `user://blob_lab/picks/<style>_<kit>_<time>.json`. `python3 tools/lab/blob_marks.py stats` prints the style x kit table.

## Movement modes (stage 2)

Each blob has its own mode. `M` cycles yours (ground, fly, canopy, dig, swim, climb) and puts the mode's kit in your hands; `Shift+M` sets the foes' mode (kit and brain follow);
`Shift+I` adds a foe in the next mode (up to four, mixed). `Space` = up / jump / take off / stick to a wall, `X` = down / dig / dive / let go, `Q`/`E` = lean (canopy balance).
Start with `--blob-lab=style:kit:mode:foemode`. A mode is `modes/<id>.gd` extending `modes/ground.gd`; its numbers are `data/tunables/<id>.json` and show in the `[ ]` list.
Moves get height and ground rules from a `lab` block in their json (`min_z`, `mode`, `state`, `slope`, `surface`, `swoop`). `python3 tools/lab/blob_marks.py stats` also prints a mode x foe mode x style table.
Brief: `docs/briefs/blob-lab-modes.md`, result: `docs/briefs/blob-lab-modes-result.md`.

## Merged: the keys by context (the one table; the help page `?` shows the part that is true right now)

Priority: while a bond attempt runs, the keys the bond style claims win. Otherwise a movement mode owns the keys its `keys()` lists (those are the keys its panel line names in some state);
the fight style uses only the rest. Nothing in stage 1 was moved; no key was changed, the clashes are settled by context.

| Key | What it does | Context rule |
|---|---|---|
| WASD, Shift / Ctrl, Alt, mouse, Home | move, sprint, walk, camera | always |
| F1 F2 F3 F4, Tab | fight style | always |
| 1 2 3 4 | attack slots | song running: 1 = low note, 2 = high note (3, 4 still attack); mirror running: 1 hop, 2 bow, 3 spin (4 attacks) |
| Q / E | duel: dodge left / right | canopy: lean (the mode owns Q E, no dodge); mirror running: step left / right (bond wins over both); gift with food at hand: E picks up / drops (Q still leans or dodges) |
| Space | melee, softlock: dash; jump / take off / climb / stick | fly, canopy, climb own Space (no dash there); ground, dig, swim keep the dash |
| X | down / dig in and surface / dive and come up / let go / step off | modes only (fly, canopy, dig, swim, climb); no meaning in ground |
| T, F | target pick, softlock hold | their styles |
| K, Shift+K, U | your kit, foe kit, custom picker | always |
| O | foe brain | always (bond: puts `brawler` back for a foe that can yield) |
| P, Shift+P | add, remove a foe | always |
| I, Shift+I | add a friend; add a foe in the next mode | always |
| Z, Shift+Z | foe size, your size | always |
| M, Shift+M | your mode, the foes' mode | always (with a bond style on, a ground foe mode makes wild blobs; another foe mode adds one wild blob) |
| C, R | counters on / off, restart | always |
| N, Shift+N | bond style: off, song, mirror, gift, playfight | always |
| J | start / stop a bond with the nearest wild blob or a foe that yielded | refused with a one-line reason while you are in the air, dug in, under water, or on a wall or branch (z above 0) |
| L | song guide: full, auto, ghost, beat lines | song style on |
| [ ] or PageUp/PageDown, - = or keypad, 0 | pick, change, reset a number | the bond style's numbers first, then `bond.*`, then the modes' and the style's |
| F6 F7 F8 F10 F11 | experience: duelist, brawler, hunter, pack leader, jaws (Shift+F: its rules and numbers only, keep kit and foes) | always |
| Shift+Tab, Enter | next experience; show / hide the result card | always |
| 5, 6 | call the friends: all on my target, back to me | pack leader (call rule on) |
| hold 1 | latch on with the bite; let go before the throw | jaws (latch rule on) |
| X (latched) | shake a latched small foe loose for a finisher (mash) | jaws |
| F5, F9 | save, load the newest pick (F5 also saves the experience as a user file) | always |
| G, V, Y | mark good, cannot tell, a few words | always |
| B (then 1..6, Enter) | mark off with reasons | the six bond reasons while a bond style is on, otherwise the fight reasons |
| ? or H, Esc | help; close it, or quit | always |

What changed in how keys act (not in which key): Space no longer also dashes in fly, canopy and climb (before the merge it did both); a running bond no longer lets a held Q / E lean in canopy;
the bottom key lines are built from the current context (`hint_lines()` in `blob_lab.gd`): the bond's own lines while it runs, `Space dash` and `Q / E dodge` replaced by what the mode makes them,
`E` for the gift food when it is at hand.

### Interactions

- **Bonding in a mode.** Landed in fly mode (or on the ground in any mode) a bond starts and runs. In the air, dug in (also digging in or out), under water, on a wall or a branch it does not start and the
  screen says why in one line (`cannot bond in the air (6 m up): land first`). Taking off, digging in or diving while a bond runs stops it with that reason. The gift style's own start (within 12 m) obeys the same rule.
- **A foe in another mode can yield.** It comes down to the ground when it yields (a flyer lands, a digger surfaces, a swimmer climbs out, a percher drops off its branch; its mode becomes ground) and then `J` bonds it at the head start.
- **A friend made by a bond** starts on the ground and stays in ground mode when you change yours (the friend brain does not fly, dig or climb); it follows and fights.
- **Marks** carry `style`, `kit`, `mode`, `foe_mode`, `bond`, `bond_outcome` and the fight outcome together. `blob_marks.py stats` prints four tables: style x kit, mode x foe mode x style, bond (with bonded / gave up / hostile and mean seconds to bond), and bond x mode x foe mode.
- **The screen.** The status block ends at 204 px; under it one left column (at most 620 px) holds the bond's one line, its status and its note, so the middle of the screen is free for the blobs. The mode line sits above the key lines.
  (The stage 2 "mode line does not show in stills" bug: the HUD is an anchored full-screen control and a scene run by a script has had no layout pass, so its `size` was 0 and everything placed from the bottom was drawn off screen.
  `hud.gd` now lays out against `_sz()`, the viewport size when `size` is 0. The game itself was not affected.)

## Experiences (LAB-4)
Launch: `godot --path godot -- --blob-lab=x:<id>` (`x:duelist`, `x:brawler`, `x:hunter`, `x:pack_leader`, `x:jaws`).
Each fight ends with a result card (also printed, appended to `user://blob_lab/fights.jsonl`); marks carry `experience` and the card.
`python3 tools/lab/blob_marks.py fights` joins fights and marks. Bots: `tests/exp_table.gd` (mash, careful, idle over N seeds); numbers are starting values.

## Pointer (LAB-4: the mouse fights)
**Mouse layout (move-dash brief): `pointer.layout` 1 is the default, key `L` switches to 0 (the old layout, described next).** Layout 1: left click = move there (holding follows the cursor), or attack the foe you click (target ring + auto-bite, hold left over a foe = heavy bite);
moving keeps the target and the bites resume when you stand in reach (`pointer.resume_bite`). Right click = dash toward the cursor (a tap is the lunge, hold right charges it: ring grows, longer and stronger), a bright preview line while the button is down, faint otherwise. `F` still cycles the right-click move (dash / spit / leap).
Escape rules (layout 1 only): two dash charges that refill one at a time (1.6 s; two pips by the blob), the first 0.15 s of a dash cannot be hit (a swallowed hit counts for the opening if you end outside the wedge), a click-move out of every foe's reach is 1.1 x the sprint, a foe that chased 4 s without a hit gives up and circles for 2 s (`core/chase.gd`), a moving blob shoves through foe bodies (`pointer.soft_push`), a hit never slows you (`pointer.hit_slow` 0).
Cards and marks carry `layout`, `escapes` (inside a foe's reach, then outside all for 1.5 s) and `dash_used`; every card carries `friend_hits`, `friend_dmg`, `friends_lost`. Friends (`foes/friend.gd`, `friend.fight_on` 1): an ordered friend runs at full speed and bites every `pointer.bite_s` x `friend.bite_k`; unordered friends each tie up a different foe (it attacks the friend while in reach);
under 25 % health a friend breaks off (pulsing "!", a sound), heals `friend.rest_hps` and returns at 50 %. A thin green line runs from each friend to its target. Bots: `pointer_runner` (fights like careful until under 40 % health, then runs and must live 15 s more; `RUNNER_T=6` makes it run at 6 s whatever its health). Brief and result: `docs/briefs/blob-lab-move-dash*.md`.

### Old layout (pointer.layout 0)
Launch: `godot --path godot -- --blob-lab=x:pointer` (F12 inside the lab; `--blob-lab=pointer` starts the style alone, Tab does not cycle to it). Brief `docs/briefs/blob-lab-pointer.md`, result `-result.md`.
Left click a foe = target it (ring) and auto-bite (`pointer.bite_s`); left click the ground = the second attack at that point (F: lunge / spit / leap, `pointer.ground_move`, saved in marks and cards as `ground_move`);
right click = move there (drops the target); camera drag is the middle button; WASD cancels the run to a point and the run to the target while held. Live switches: 7 cursor aims the blob (line to the cursor cut at the lunge length, bite arc),
8 hold a click to charge and release to strike (heavy bite / longer lunge, slower while charging), 9 drag across foes = claw swipe (off by default). All numbers are `pointer.*` (starting values; `[ ]` and `- =`).
A lunge and a leap go through bodies (`b.rs["ghost"]`, honoured by `sim._collide`). Style hooks added for it: `right_click_moves()`, `status(sim)`, `card_extra(sim)`, `draw(view, sim)` (base `core/style_base.gd`).
Bots (`tests/exp_bots.gd`): `pointer_mash` clicks the nearest foe only; `pointer_careful` lunges through a foe that winds up a hit (or steps aside while the lunge cools down) and lunges through two foes in a line; `idle` never clicks.
**No-input fights are not saved:** a fight in which you gave no key and no click does not go to `fights.jsonl`; the lab restarts once by itself after it, then waits (any key or R). R, F-keys that restart a fight are not input.


## Scenarios (LAB-4: ten goals on the pointer fight)
Brief `docs/briefs/blob-lab-scenarios.md`, result `-result.md`. Pick one with the **` key** (the one left of 1: a list; click, press the number, or Up/Down + Enter; Esc closes), **F12 / Shift+F12** next / previous, or launch `--blob-lab=x:<id>`.
Order and ids: 1 duel, 2 pair, 3 swarm, 4 pack, 5 nest, 6 hunt, 7 ambush, 8 titan, 9 titan_pack, 0 titan_flee. Each preset (`experiences/<id>.json`) adds to the older fields: `scenario`, `goal` (one line, shown large for 7 s), `arena` (`half_z`, `rocks`),
`player_at`, `player_hp` (fraction), `friends_at`, per-foe `at` / `hp` / `name`, `waves`, `nest`, `exit`, `cam_zoom`, `goal_z`. Rules that end or hold a fight: `waves`, `nest`, `hunt`, `ambush`, `titan` (hook `verdict`; also `bot_pick`, `bot_goal`, `danger_dir`, `friend_target`).
Marks and result cards carry `scenario`. Bot tables: `godot --headless --path godot --script res://lab/blobs/tests/exp_table.gd -- <outdir> 20 duel pair ...`; the last run is `docs/evidence/lab/blobs/scenarios/bot_table.txt`; stills with `tests/scenarios_evidence.gd`.
The titan (`rules/titan.gd`, `data/tunables/titan.json`, all `titan.*` starting values): parts body x0.2, legs x1, head x2.5; both legs broken = it topples 4 s; attacks stomp (+ shockwave), sweep, bite_down, charge (a rock stuns it 2 s).

## Befriend (LAB-3: copy, the gift in three steps, where you stand, the loop)
Brief `docs/briefs/blob-lab-befriend.md`, result `-result.md`. Launch: `godot --path godot -- --blob-lab=x:loop` (the first scenario; also `` ` `` and F12), copy or gift directly: `--blob-lab=pointer:biter:ground:copy` (or `:gift`; the pointer style with a wild blob), or `--blob-lab=x:pointer` then `N` (off, song, mirror, gift, playfight, copy).
- **Copy** (`bonds/copy.gd`, `data/tunables/copy.json`): click a calm blob (it walks you to 4.5 m, then it greets), it shows a sequence of 2 to 4 moves, you repeat them. Step: click 1.5 to 8 m to its side of you (left or right). Dash: right click. Bow: hold left on yourself 0.4 s. Spin: circle the cursor round yourself (0.75 turn; middle click also counts). Click the creature once to see the sequence again. 3 misses give up (not hostile); wrong or late is a miss; a hint after 2 misses.
- **Gift** (`bonds/gift.gd`, `data/tunables/gift.json`; `gift.classic` 1 is the earlier E-key rules): 1 fetch a fruit (click it), 2 walk in calmly (a fear meter; sprinting in scares it; a walk band is drawn), 3 put it down inside the green ring by clicking, back off to let it eat. An on-screen coach shows the step.
- **Where you stand** (`core/standing.gd`, `data/tunables/standing.json`): 1 to 5 pips or a skull over every foe, a word (easy, even, tough, deadly) next to the cursor, one formula (see the file's header). The result panel leads with "You need to get stronger" and one reason; buttons Retry (R) and Get stronger (a copy bond and a calm creature, friends stay).
- **Loop** (`experiences/loop.json`, brain `foes/sentry.gd`): four sleeping guards north (wake at `sentry.engage_m`), two calm blobs south; `N` switches copy and gift; friends carry across retries (`sim.on_bonded`, preset flag `carry`); attempts are appended to `user://blob_lab/bonds.jsonl`.

## Impact pass (LAB-4: make the pointer fight feel dynamic)

One master switch: **`.` (period)** turns the whole pass on or off in any style or experience (tunable `impact.on`; the pointer experience starts with it on, the others off). Numbers in
`data/tunables/impact.json` (all starting values; `[ ]` and `- =` edit them live, F5 saves). Marks and fight cards record `impact: 0|1` (and, when on, the best hit counter and the openings).
Sim side (deterministic, `core/impact.gd`, hooked from `core/sim.gd`): hit-stop 60 / 110 / 140 ms (light / heavy or lunge / kill) instead of `global.hit_pause_ms`; knockback 1.2 / 2.5 / 4 m eased out over
0.18 s instead of `global.pushback_m`; a heavy bite or a lunge cancels a foe's wind-up (stagger 0.5 s), a foe thrown into another staggers it; the **opening**: lunge (or leap) out of a foe's wedge so its
attack misses and that foe is open for 0.8 s, the next hit on it is a free x2 heavy hit; the white flash 80 ms; foes' damage x`impact.foe_dmg_k` (2.0, set by the bot table); lunge cooldown `impact.lunge_cd` 1.6 s
(`pointer.lunge_cd` 2.5 s stays for impact off); the pointer auto-bite hops `impact.hop_m` 0.8 m in and eases back; bruiser and brawler step back or circle 0.6 to 1.2 s after each attack
(`foes/*.gd` call `core/brain_util.gd` repo_*; no new attack until it ends). View side (`view/impact_fx.gd`, `view/hud.gd`, `view/view3d.gd`, `blob_lab.gd`): squash and stretch springs, a burst of balls, an arc or a streak,
damage numbers at the contact point (yellow = charged, red = damage to you), camera trauma shake (`impact.shake` 0 = off), zoom punch, 0.25 s slow motion at time scale 0.35 on a kill, the wind-up wedge that turns bright in
its last 100 ms with the body pulling back, the opening ring, the cooldown ring (thicker, flashes when ready), health bars (lost chunk white then drains over 0.4 s, shake on a heavy hit, pulse and a red vignette under 25 %),
your own large bar at the bottom centre, the hit counter x3. Sounds: the project's hit, hurt, death, dodge, spit and click are reused; whoosh, thump and ping are generated in code. Brief `docs/briefs/blob-lab-impact.md`, result `docs/briefs/blob-lab-impact-result.md`.
