extends "res://lab/blobs/modes/ground.gd"
## Movement mode "fly": the blob has height z. Take off (Space with a run, or a standing jump if fly.takeoff_run_mps = 0), climb Space, descend X, steer with
## WASD (the camera's frame): the blob BANKS into the turn, so the turn radius grows with speed (r = v^2 / (g tan bank), flight_test.gd BANK_MAX_T and
## ROLL_RATE_T). It cannot hover (it keeps at least the stall speed) unless fly.hover = 1. It lands by descending to the ground and runs out the landing.
## Numbers: data/tunables/fly.json, each with its source in flight_mode.gd / flight_test.gd or marked as a starting value.

const G := 9.81

func title() -> String:
	return "fly (Space climb, X descend, WASD bank)"

func kit_id() -> String:
	return "flyer"

func foe_brain() -> String:
	return "flyer"

func aloft(b) -> bool:
	return bool(b.ms.get("fly", false))

## The keys this mode's panel line names in some state: they are the mode's, not the fight style's (Space dash, Q / E dodge), in every state of the mode.
func keys() -> Array:
	return ["Space","X"]

func line(sim, b) -> String:
	if aloft(b):
		return "FLY  %.1f m up, %.0f m/s, bank %d deg.  WASD steer (bigger turns when fast), Space climb, X descend, Shift fast, Alt slow.  Dive from 2 m+ (kit flyer: 1 dive, 2 swoop_grab)" % [b.z, float(b.ms.get("speed", 0.0)), int(round(rad_to_deg(b.bank)))]
	return "FLY  on the ground: run (W) then Space takes off (needs %.0f m/s). Aloft: Space climb, X descend. Dive and swoop_grab need height" % sim.tuning.get_f("fly.takeoff_run_mps")

func status(_sim, b) -> String:
	return ("up %.1f m" % b.z) if aloft(b) else ""

func enter(sim, b) -> void:
	b.ms["speed"] = 0.0
	if b.team == "foe" or sim.tuning.get_i("fly.start_aloft") == 1:
		var spd: float = sim.tuning.get_f("fly.cruise_mps") * b.size_k
		b.ms["fly"] = true
		b.ms["speed"] = spd
		b.z = clampf(6.0, 1.0, sim.tuning.get_f("fly.ceiling_m"))
		b.vel = b.fwd() * spd

func exit(_sim, b) -> void:
	b.ms["fly"] = false
	b.z = 0.0
	b.bank = 0.0

func dash_ok(_sim, _b) -> bool:
	return false

func can_start(sim, b, m: Dictionary) -> String:
	var w := super.can_start(sim, b, m)
	if w != "":
		return w
	if aloft(b) and "dash" in m.flags and not m.get("lab", {}).get("air", false):
		return "run moves need the ground"
	if not aloft(b) and m.get("lab", {}).get("air", false):
		return "needs height (take off: run, Space)"
	return ""

func adjust_intent(_sim, b, ctrl: Dictionary, it: Dictionary) -> void:
	if aloft(b):
		it.move = ctrl.get("move", Vector2.ZERO)
		it.gait = int(ctrl.get("gait", 1))
		it.face = null
		it.dash = Vector2.ZERO

func turn(sim, b, it: Dictionary, dt: float) -> bool:
	if aloft(b):
		return true
	return super.turn(sim, b, it, dt)

func move(sim, b, it: Dictionary, dt: float) -> void:
	var c: Dictionary = it.get("ctrl", {})
	if not aloft(b):
		if bool(c.get("up", false)) and b.controllable() and b.move == "":
			_takeoff(sim, b)
		walk(sim, b, it, dt, 1.0)
		return
	_fly(sim, b, it, c, dt)

func _takeoff(sim, b) -> void:
	var need: float = sim.tuning.get_f("fly.takeoff_run_mps")
	if b.vel.length() < need:
		if b.msg_t <= 0.0:
			b.say("run first (need %.0f m/s)" % need)
		return
	var spd := maxf(b.vel.length(), sim.tuning.get_f("fly.stall_mps") * b.size_k)
	b.ms["fly"] = true
	b.ms["speed"] = spd
	b.ms["t_aloft"] = 0.0
	b.ms["bank_tan"] = 0.0
	b.z = 0.2
	if b.vel.length() > 0.5:
		b.yaw = Shapes.yaw_of(b.vel)

func _fly(sim, b, it: Dictionary, c: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var stall: float = t.get_f("fly.stall_mps") * b.size_k
	if not b.controllable():                                  # stunned out of the sky: it falls, and a fall hurts
		b.ms["peak"] = maxf(float(b.ms.get("peak", b.z)), b.z)
		b.vz -= t.get_f("global.gravity") * dt
		b.z += b.vz * dt
		b.pos += b.vel * dt * 0.5
		b.bank = move_toward(b.bank, 0.0, dt)
		if b.z <= 0.0:
			var h := float(b.ms.get("peak", 0.0))
			b.z = 0.0
			b.vz = 0.0
			b.ms["fly"] = false
			b.ms.erase("peak")
			sim.land_hurt(b, h, true)
		return
	b.ms.erase("peak")
	var want: Vector2 = it.get("move", Vector2.ZERO)
	var gait := int(it.get("gait", 1))
	var vt: float = t.get_f("fly.cruise_mps") if gait == 1 else (t.get_f("fly.max_mps") if gait >= 2 else stall / b.size_k)
	vt *= b.size_k
	if t.get_i("fly.hover") == 0:
		vt = maxf(vt, stall)
	elif want.length() < 0.05:
		vt = 0.0
	if b.slow > 0.0:
		vt *= 0.5
	var spd := move_toward(float(b.ms.get("speed", vt)), vt, t.get_f("fly.accel") * dt)
	b.ms["speed"] = spd
	# bank: the turn the heading wants, within what the bank allows at this speed
	var tan_now := float(b.ms.get("bank_tan", 0.0))
	var tan_want := 0.0
	if want.length() > 0.1 and spd > 0.5:
		var d := Shapes.angle_diff(b.yaw, Shapes.yaw_of(want))
		var cap: float = G * t.get_f("fly.bank_max_tan") / maxf(spd, 1.0)
		var w_des := clampf(d * 3.0, -cap, cap)
		tan_want = spd * w_des / G
	tan_now = move_toward(tan_now, tan_want, t.get_f("fly.roll_rate_tan") * dt)
	b.ms["bank_tan"] = tan_now
	if spd > 0.5:
		b.yaw = wrapf(b.yaw + G * tan_now / spd * dt, -PI, PI)
	b.bank = atan(tan_now)
	b.vel = b.fwd() * spd
	b.pos += b.vel * dt
	# height
	var vz := 0.0
	if bool(c.get("up", false)):
		vz = t.get_f("fly.climb_mps")
	elif bool(c.get("down", false)):
		vz = -t.get_f("fly.sink_mps")
	var limit: float = t.get_f("fly.aloft_s")
	if limit > 0.0:
		b.ms["t_aloft"] = float(b.ms.get("t_aloft", 0.0)) + dt
		if float(b.ms.t_aloft) > limit:
			vz = -t.get_f("fly.sink_mps")
			if b.msg_t <= 0.0:
				b.say("tired: landing")
	b.z = clampf(b.z + vz * dt, 0.0, t.get_f("fly.ceiling_m"))
	b.vz = vz
	if b.z <= 0.0:                                            # touch down: the speed it had is run out on the ground (the ground brake)
		b.ms["fly"] = false
		b.z = 0.0
		b.bank = 0.0
		b.vel = b.vel.limit_length(t.get_f("fly.land_max_mps") * b.size_k)
