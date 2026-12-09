extends RefCounted
## Movement mode "ground": walk / run / sprint on the flat with the game's speeds, acceleration and brake; shallow water slows (CB_WATER_SPEED 0.6),
## a slow status halves (CB_SLOW_SPEED 0.5), uphill costs a little. It is also the BASE of the other modes (fly, canopy, dig, swim, climb extend it
## and override what differs). A mode file is one script in modes/; the file name is the id. The calls (all optional except title, move):
##   title() -> String                         the name on screen
##   line(sim, blob) -> String                 ONE line of on-screen text: how to use the mode now (keys and state)
##   kit_id() -> String                        the kit M puts in your hands ("" = keep yours); foe_brain() the brain Shift+M gives the foe
##   lean_keys() -> bool                       true when Q / E are lean keys here
##   enter(sim, blob) / exit(sim, blob)        placing the blob in the arena when the mode is chosen or the fight restarts
##   can_start(sim, blob, move_row) -> String  "" or why a move cannot start here (the slot shows it)
##   move(sim, blob, intent, dt)               integrate pos / vel / z from the intent (intent.ctrl is the raw controls: up, down, lean, jump)
##   turn(sim, blob, intent, dt) -> bool       true when the mode turned the blob itself
##   adjust_intent(sim, blob, ctrl, intent)    after the style: a mode may take over the controls
##   dash_ok(sim, blob) -> bool                may the style's dash key (Space) dash here?
##   on_start(sim, blob, move_id, snap)        a move has just started (a leap picks its direction here)
##   on_hit(sim, blob, attacker, dmg)          this blob was hurt (canopy kicks the balance)
##   status(sim, blob) -> String               a few words under the blob's name on screen (height, balance, UNDER ...)

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")
const UPHILL_K := 1.0          # starting value: speed x (1 - UPHILL_K * slope) going up, never below 0.6 (slope = rise per metre)

var id := ""

func title() -> String:
	return "ground (walk 2 / run 6 / sprint 9 m/s)"

## Keys the mode takes from the fight style (see fly.gd). Ground takes none.
func keys() -> Array:
	return []

func line(sim, _b) -> String:
	var v: float = sim.tuning.get_f("global.run_mps")
	return "GROUND: WASD move, Shift sprint, Alt walk. Run %.0f m/s stops in %.1f m, turn %.1f rad/s (numbers: global.*, ground.turn_speed_k)" % [v, v * v / (2.0 * sim.tuning.get_f("global.brake")), sim.tuning.get_f("global.pivot_rad_s")]

func kit_id() -> String:
	return ""

func foe_brain() -> String:
	return ""

## Does this mode use Q / E as lean keys (so they are not the duel's sidestep)?
func lean_keys() -> bool:
	return false

func enter(_sim, _b) -> void:
	pass

func exit(_sim, _b) -> void:
	pass

func can_start(_sim, b, m: Dictionary) -> String:
	if "no_water" in m.flags and Arena.in_water(b.pos):
		return "no water"
	if b.under and not m.get("lab", {}).get("surface", false):
		return "not while underground"
	return ""

func dash_ok(_sim, _b) -> bool:
	return true

func adjust_intent(_sim, _b, _ctrl: Dictionary, _it: Dictionary) -> void:
	pass

func on_start(_sim, _b, _move_id: String, _snap: Dictionary) -> void:
	pass

func on_hit(_sim, _b, _att, _dmg: float) -> void:
	pass

func status(_sim, _b) -> String:
	return ""

## The turn rate falls with speed when ground.turn_speed_k > 0 (so the turn radius grows with speed); 0 leaves the sim's own turn (A54 pivot).
func turn(sim, b, it: Dictionary, dt: float) -> bool:
	var k: float = sim.tuning.get_f("ground.turn_speed_k")
	if k <= 0.0:
		return false
	var want = it.get("face", null)
	if want == null:
		var mv: Vector2 = it.get("move", Vector2.ZERO)
		if mv.length() > 0.1 and float(it.get("move_k", 1.0)) > 0.0:
			want = Shapes.yaw_of(mv)
	if want == null:
		return true
	var rate := float(it.get("turn_rate", sim.tuning.get_f("global.pivot_rad_s"))) * float(it.get("turn_k", 1.0))
	rate /= 1.0 + k * b.vel.length() / maxf(sim.tuning.get_f("global.run_mps") * b.size_k, 0.1)
	var d := Shapes.angle_diff(b.yaw, float(want))
	b.yaw = wrapf(b.yaw + clampf(d, -rate * dt, rate * dt), -PI, PI)
	return true

## Is a vertical move in progress that the move itself drives (a drop, a dive, a leap)? Then the mode leaves height and horizontal speed alone.
func driven(b) -> bool:
	return b.move != "" and b.phase == Blob.PH_ACTIVE and b.mv.kind in ["drop", "dash", "dodge"]

func move(sim, b, it: Dictionary, dt: float) -> void:
	walk(sim, b, it, dt, 1.0)

## The walking integrator shared by the ground-based modes. `k` scales the speed.
func walk(sim, b, it: Dictionary, dt: float, k: float) -> void:
	var t = sim.tuning
	var want: Vector2 = it.get("move", Vector2.ZERO)
	var gait := int(it.get("gait", 1))
	var base = t.get_f("global.walk_mps") if gait == 0 else (t.get_f("global.sprint_mps") if gait >= 2 else t.get_f("global.run_mps"))
	var spd = base * b.size_k * float(it.get("move_k", 1.0)) * k
	if Arena.in_water(b.pos) and b.z <= 0.0:
		spd *= 0.6
	if b.slow > 0.0:
		spd *= 0.5
	var desired := Vector2.ZERO
	if want.length() > 0.05:
		desired = want.normalized() * minf(want.length(), 1.0) * spd
		if desired.x > 0.0 and b.pos.x > Arena.SLOPE_X0 and Arena.ground_y(b.pos.x, 0.0) < Arena.SLOPE_MAX:
			var slope := Arena.SLOPE_RISE * desired.normalized().x
			desired *= maxf(0.6, 1.0 - UPHILL_K * slope)
	var rate = t.get_f("global.accel") if desired.length() >= b.vel.length() - 0.01 and desired != Vector2.ZERO else t.get_f("global.brake")
	var dv = desired - b.vel
	var maxd = rate * dt
	b.vel = desired if dv.length() <= maxd else b.vel + dv.normalized() * maxd
	b.pos += b.vel * dt
