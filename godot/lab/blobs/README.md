# Blob lab (stage 1)

A grey-box lab: red and blue capsules fight under four switchable fight styles with all 15 moves of the game's move table. GDScript only (no C core, no
`Game` stage, no rig). The owner plays it, marks what feels good, and the picks become a table of timings and ranges. Nothing here is the shipped game.

    godot --path godot -- --blob-lab[=<style>[:<kit>[:<mode>]]]        e.g.  -- --blob-lab=duel:charger

Press `?` (or `H`) in the lab for the key list. Red = foe, blue = you, green = friend. A blob swells and its attack shape is drawn on the ground in
yellow while it winds up (an inner fill grows to the outline); the active frames fill the shape; recovery greys the blob. Projectiles are balls.

## Layout (one folder per kind, one file per item, the file name is the id)

    styles/<id>.gd    a fight style            modes/<id>.gd   a movement mode          foes/<id>.gd   a foe brain (also: friend)
    bonds/<id>.gd     a bonding style (song mirror gift playfight, base core/bond_base.gd)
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
`J` starts or stops an attempt with the nearest wild blob, the keys a style claims (`1 2 3 Q E L`) go to it only while it needs them, `E` is a dodge unless food is near.
Launch straight into one: `--blob-lab=melee:biter:ground:song`.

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
