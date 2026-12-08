extends RefCounted
## Movement mode "ground": walk / run / sprint on the flat with the game's speeds, acceleration and brake; shallow water slows (CB_WATER_SPEED 0.6),
## a slow status halves (CB_SLOW_SPEED 0.5), uphill costs a little. New modes (fly, canopy, dig, swim, climb) are new files here with the same three calls.
##   title() -> String      can_start(sim, blob, move_row) -> "" or a reason     move(sim, blob, intent, dt)

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const UPHILL_K := 1.0          # starting value: speed x (1 - UPHILL_K * slope) going up, never below 0.6 (slope = rise per metre)

var id := ""

func title() -> String:
	return "ground (walk 2 / run 6 / sprint 9 m/s)"

func can_start(_sim, b, m: Dictionary) -> String:
	if "no_water" in m.flags and Arena.in_water(b.pos):
		return "no water"
	return ""

func move(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var want: Vector2 = it.get("move", Vector2.ZERO)
	var gait := int(it.get("gait", 1))
	var base = t.get_f("global.walk_mps") if gait == 0 else (t.get_f("global.sprint_mps") if gait >= 2 else t.get_f("global.run_mps"))
	var spd = base * b.size_k * float(it.get("move_k", 1.0))
	if Arena.in_water(b.pos):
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
