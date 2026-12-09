extends "res://lab/blobs/modes/ground.gd"
## Movement mode "dig": at the DigGround anchor there is a patch of soft ground (the brown disc). X on it digs in: a wind-up (dig.windup_s) in which the
## blob cannot move and can be hit, then it is UNDERGROUND: slow (dig.speed_mps), unseen by foes (they stop looking for it, dig.foe_sees), and cone and dash
## moves cannot hit it; only a stomp can (sim.UNDER_HITS). X surfaces with a short pop-up (dig.surface_s). The one attack from below is `ambush`:
## its wind-up is a mound growing under the foe, then the blob erupts in a circle that knocks down. `pull_under` is not built.
## Your own dug-in blob is drawn as a dashed outline; a foe's as a moving mound (dig.foe_mound). Numbers: data/tunables/dig.json (starting values).

func title() -> String:
	return "dig (X digs in on soft ground, ambush from below)"

func kit_id() -> String:
	return "digger"

func foe_brain() -> String:
	return "burrower"

func state_of(b) -> String:
	return str(b.ms.get("dig", ""))

func dash_ok(_sim, b) -> bool:
	return not b.under

## The keys this mode's panel line names in some state: they are the mode's, not the fight style's (Space dash, Q / E dodge), in every state of the mode.
func keys() -> Array:
	return ["X"]

func line(sim, b) -> String:
	match state_of(b):
		"in":
			return "DIG  digging in... you are open to hits for %.1f s" % float(b.ms.get("t", 0.0))
		"under":
			return "DIG  UNDERGROUND %.0f s left: slow, unseen, only a stomp can hit you.  1 ambush (rises under a foe), X surfaces" % maxf(0.0, sim.tuning.get_f("dig.max_s") - float(b.ms.get("u_t", 0.0)))
		"out":
			return "DIG  surfacing..."
	if sim.tuning.get_i("dig.anywhere") == 1 or Arena.in_soft(b.pos):
		return "DIG  on soft ground: X digs in (%.1f s open to hits). Underground: slow, unseen. Then 1 ambush under a foe" % sim.tuning.get_f("dig.windup_s")
	return "DIG  walk onto the soft ground (the brown disc, north-east) and press X to dig in"

func status(sim, b) -> String:
	match state_of(b):
		"in": return "digging in"
		"under": return "UNDERGROUND %.0f s" % maxf(0.0, sim.tuning.get_f("dig.max_s") - float(b.ms.get("u_t", 0.0)))
		"out": return "surfacing"
	return ""

func enter(_sim, b) -> void:
	b.ms["dig"] = ""
	b.under = false
	var c := Vector2(float(Arena.SOFT[0]), float(Arena.SOFT[1]))
	if b.team == "foe":
		var slot := int(b.ms.get("slot", 0))
		b.pos = c + Vector2(-2.0 + 2.5 * float(slot), 2.5)
		b.yaw = PI
	else:
		b.pos = c + Vector2(-4.5, 3.0)
		b.yaw = Shapes.yaw_of(Vector2(-1, 0.5))
	b.vel = Vector2.ZERO

func exit(_sim, b) -> void:
	b.under = false
	b.ms["dig"] = ""

func can_start(sim, b, m: Dictionary) -> String:
	var st := state_of(b)
	if st == "in" or st == "out":
		return "busy"
	if b.under and not m.get("lab", {}).get("surface", false):
		return "underground: ambush, or X to surface"
	return super.can_start(sim, b, m)

func adjust_intent(_sim, b, _ctrl: Dictionary, it: Dictionary) -> void:
	var st := state_of(b)
	if st == "in" or st == "out":
		it.move = Vector2.ZERO
		it.dash = Vector2.ZERO

func _surface(sim, b) -> void:
	b.under = false
	b.ms["dig"] = "out"
	b.ms["t"] = sim.tuning.get_f("dig.surface_s")
	b.vel = Vector2.ZERO

func move(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var c: Dictionary = it.get("ctrl", {})
	var st := state_of(b)
	if st == "under" and not b.under:
		b.ms["dig"] = ""                                      # the ambush has erupted (the sim set under = false)
		st = ""
	if st == "":
		if bool(c.get("act", false)) and b.controllable() and b.move == "":
			if t.get_i("dig.anywhere") == 1 or Arena.in_soft(b.pos):
				b.ms["dig"] = "in"
				b.ms["t"] = t.get_f("dig.windup_s")
				b.vel = Vector2.ZERO
				return
			elif b.msg_t <= 0.0:
				b.say("soft ground only (brown disc)")
		walk(sim, b, it, dt, 1.0)
		return
	b.ms["t"] = float(b.ms.get("t", 0.0)) - dt
	match st:
		"in":
			b.vel = Vector2.ZERO
			if not b.controllable():
				b.ms["dig"] = ""                              # a hit while digging in stops it
			elif float(b.ms.t) <= 0.0:
				b.ms["dig"] = "under"
				b.under = true
				b.ms["u_t"] = 0.0
		"out":
			b.vel = Vector2.ZERO
			if float(b.ms.t) <= 0.0:
				b.ms["dig"] = ""
		"under":
			b.ms["u_t"] = float(b.ms.get("u_t", 0.0)) + dt
			if (bool(c.get("act", false)) and b.move == "") or float(b.ms.u_t) > t.get_f("dig.max_s") or not b.controllable():
				_surface(sim, b)
				return
			var want: Vector2 = it.get("move", Vector2.ZERO)
			var gait := int(it.get("gait", 1))
			var spd: float = t.get_f("dig.speed_mps") * b.size_k * (0.5 if gait == 0 else (1.5 if gait >= 2 else 1.0)) * float(it.get("move_k", 1.0))
			var desired: Vector2 = want.limit_length(1.0) * spd if want.length() > 0.05 else Vector2.ZERO
			b.vel = b.vel.move_toward(desired, t.get_f("global.accel") * dt)
			b.pos += b.vel * dt
