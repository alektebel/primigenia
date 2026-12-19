extends "res://lab/blobs/modes/ground.gd"
## Movement mode "canopy": a tree at the Canopy anchor with six branches 4 to 7 m up, narrow walkways of different widths. A BALANCE value (-1..1)
## drifts while you stand, walk and turn on a branch that is narrower than canopy.wide_m; Q / E (lean keys) pull it back (press toward the side you tilt);
## at canopy.limit you slip off and fall (fall hit above 2 m: flight_test SAFE_DROP, 6 hp per metre). A wide branch needs no balance. Space jumps (apex about
## 1.3 m: from a branch to the next one up, or over a 2 to 2.5 m gap), X steps off on purpose, Space at the trunk on the ground climbs up to the lowest branch.
## Attacks: drop_attack (fall on a foe below: the damage grows with the height), projectiles from above.
## Numbers: data/tunables/canopy.json (starting values: the game has no canopy yet).

func title() -> String:
	return "canopy (balance on branches, jump, drop)"

func kit_id() -> String:
	return "percher"

func foe_brain() -> String:
	return "percher"

func lean_keys() -> bool:
	return true

func dash_ok(_sim, b) -> bool:
	return b.z <= 0.0

func branch_of(b) -> int:
	return int(b.ms.get("on", -1))

func is_air(b) -> bool:
	return bool(b.ms.get("air", false))

## The keys this mode's panel line names in some state: they are the mode's, not the fight style's (Space dash, Q / E dodge), in every state of the mode.
func keys() -> Array:
	return ["Space","X","Q","E"]

func line(sim, b) -> String:
	var on := branch_of(b)
	if is_air(b):
		return "CANOPY  in the air (%.1f m up): steer a little, you land on whatever is under you. A fall over 2 m hurts" % b.z
	if on >= 0:
		var br: Dictionary = Arena.BRANCHES[on]
		var bal := float(b.ms.get("bal", 0.0))
		var need: bool = float(br.w) < sim.tuning.get_f("canopy.wide_m")
		var tilt := "steady" if absf(bal) < 0.2 else ("tilting RIGHT: press E" if bal > 0.0 else "tilting LEFT: press Q")
		return "CANOPY  branch %.2f m wide, %.1f m up, balance %+.2f %s.  %s  Space jump, X step off, 3 drop attack" % [br.w, b.z, bal, "(wide: no balance needed)" if not need else "", tilt]
	return "CANOPY  on the ground: walk to the trunk (brown column) and hold Space to climb to the branches. Q / E lean, Space jump, X step off"

func status(_sim, b) -> String:
	var on := branch_of(b)
	if on >= 0 and not is_air(b):
		return "%.1f m  bal %+.2f" % [b.z, float(b.ms.get("bal", 0.0))]
	if b.z > 0.1:
		return "%.1f m" % b.z
	return ""

func _place(b, idx: int, t: float) -> void:
	var br: Dictionary = Arena.BRANCHES[idx]
	b.pos = (br.a as Vector2).lerp(br.b, t)
	b.z = float(br.h)
	b.ms["on"] = idx
	b.ms["air"] = false
	b.ms["bal"] = 0.0
	b.vel = Vector2.ZERO
	var d: Vector2 = br.b - br.a
	b.yaw = Shapes.yaw_of(d)

func enter(_sim, b) -> void:
	b.ms["bal"] = 0.0
	b.ms["on"] = -1
	if b.team == "foe":
		var slot := int(b.ms.get("slot", 0))
		var order := [1, 2, 5, 0]
		_place(b, order[slot % order.size()], 0.7)
		b.yaw = PI
	else:
		_place(b, 0, 0.45)
		b.yaw = Shapes.yaw_of(Vector2(1, 0.4))

func exit(_sim, b) -> void:
	b.ms["on"] = -1
	b.ms["air"] = false

func on_hit(sim, b, att, _dmg: float) -> void:
	var on := branch_of(b)
	if on < 0 or is_air(b):
		return
	var br: Dictionary = Arena.BRANCHES[on]
	var k := _instab(sim, br)
	var along: Vector2 = (br.b - br.a).normalized()
	var lat := Vector2(along.y, -along.x)
	var away: Vector2 = b.pos - att.pos
	var s := signf(away.dot(lat))
	if s == 0.0:
		s = 1.0
	b.ms["bal"] = float(b.ms.get("bal", 0.0)) + s * sim.tuning.get_f("canopy.hit_kick") * k

## 0 on a branch as wide as canopy.wide_m (no balance needed), 1 on the narrowest.
func _instab(sim, br: Dictionary) -> float:
	var wide: float = sim.tuning.get_f("canopy.wide_m")
	return clampf((wide - float(br.w)) / maxf(wide - 0.4, 0.1), 0.0, 1.0)

func move(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var c: Dictionary = it.get("ctrl", {})
	if bool(b.ms.get("trunk_up", false)):
		b.z += t.get_f("canopy.trunk_mps") * dt
		if b.z >= float(Arena.BRANCHES[0].h):
			_place(b, 0, 0.1)
			b.ms["trunk_up"] = false
		return
	if is_air(b):
		_air(sim, b, it, dt)
		return
	var on := Arena.branch_index(b.pos, b.z) if b.z > 0.0 else -1
	b.ms["on"] = on
	if b.z > 0.0 and on < 0:                                 # walked off the end or the side of a branch
		_start_fall(b, Vector2.ZERO, false)
		_air(sim, b, it, dt)
		return
	var jumped: bool = bool(c.get("jump", false)) and b.controllable() and b.move == ""
	if jumped:
		b.vz = t.get_f("canopy.jump_mps")
		b.ms["air"] = true
		b.ms["peak"] = b.z
		b.ms.erase("ignore_h")
		b.ms["on"] = -1
		walk(sim, b, it, dt, 1.0)
		return
	if on < 0 and b.z <= 0.0:
		if bool(c.get("up", false)) and b.pos.distance_to(Arena.TREE_POS) < Arena.TREE_R + b.r + 1.3 and b.controllable():
			b.ms["trunk_up"] = true                          # up the trunk to the lowest branch
			b.vel = Vector2.ZERO
			return
	if on >= 0 and bool(c.get("act", false)) and b.controllable():
		_start_fall(b, b.vel.normalized() * 1.0, false)           # step off on purpose
		return
	walk(sim, b, it, dt, 1.0)
	if on >= 0:
		_balance(sim, b, it, c, on, dt)

func _start_fall(b, push: Vector2, slip: bool) -> void:
	b.ms["air"] = true
	b.ms["peak"] = b.z
	b.ms["ignore_h"] = b.z                                   # the branch it leaves does not catch it again
	b.ms["slip"] = slip
	b.ms["on"] = -1
	b.vz = 0.0
	if push != Vector2.ZERO:
		b.vel += push

func _balance(sim, b, it: Dictionary, c: Dictionary, on: int, dt: float) -> void:
	var t = sim.tuning
	var br: Dictionary = Arena.BRANCHES[on]
	var k := _instab(sim, br)
	var bal := float(b.ms.get("bal", 0.0))
	if k <= 0.0:
		b.ms["bal"] = move_toward(bal, 0.0, 0.6 * dt)
		return
	var spd: float = b.vel.length()
	var ph: float = float(b.ms.get("step_ph", 0.0)) + spd * dt / 1.4 * TAU
	b.ms["step_ph"] = ph
	var yaw_rate := Shapes.angle_diff(float(b.ms.get("prev_yaw", b.yaw)), b.yaw) / maxf(dt, 0.0001)
	b.ms["prev_yaw"] = b.yaw
	var tm: float = sim.time
	var wobble := sin(tm * 1.7 + float(b.id)) + 0.6 * sin(tm * 4.1 + float(b.id) * 2.0)
	var rate: float = t.get_f("canopy.instab") * bal + t.get_f("canopy.sway") * spd * sin(ph) + t.get_f("canopy.turn_k") * yaw_rate * minf(spd, 6.0) / 6.0 + 0.25 * wobble
	rate *= k
	rate -= t.get_f("canopy.fix_rate") * float(c.get("lean", 0.0))
	bal += rate * dt
	b.ms["bal"] = bal
	if absf(bal) >= t.get_f("canopy.limit") and b.controllable():
		var along: Vector2 = (br.b - br.a).normalized()
		var lat := Vector2(along.y, -along.x)
		b.say("slipped")
		_start_fall(b, lat * signf(bal) * 2.0, true)

func _air(sim, b, it: Dictionary, dt: float) -> void:
	var t = sim.tuning
	var g: float = t.get_f("global.gravity")
	var z_prev: float = b.z
	b.ms["peak"] = maxf(float(b.ms.get("peak", b.z)), b.z)
	b.vz -= g * dt
	b.z += b.vz * dt
	var want: Vector2 = it.get("move", Vector2.ZERO)
	var base: float = t.get_f("global.run_mps") * b.size_k
	if b.controllable() and want.length() > 0.05:             # a little steering in the air: it can turn the speed it has, and add up to air_k of a walk
		var sp: float = maxf(b.vel.length(), base * t.get_f("canopy.air_k"))
		b.vel = b.vel.move_toward(want.normalized() * sp, t.get_f("global.accel") * t.get_f("canopy.air_k") * 2.0 * dt)
	b.pos += b.vel * dt
	if b.vz <= 0.0:
		var top := Arena.branch_top(b.pos, minf(z_prev, float(b.ms.get("ignore_h", 99.0)) - 0.3), 0.05)
		var land_z := maxf(top, 0.0)
		if b.z <= land_z:
			b.z = land_z
			b.vz = 0.0
			b.ms["air"] = false
			b.ms.erase("ignore_h")
			b.ms["on"] = Arena.branch_index(b.pos, land_z) if land_z > 0.0 else -1
			b.ms["bal"] = 0.0 if not bool(b.ms.get("slip", false)) else 0.0
			var h := float(b.ms.get("peak", land_z)) - land_z
			var slip := bool(b.ms.get("slip", false))
			b.ms["slip"] = false
			b.ms.erase("peak")
			if h > sim.SAFE_DROP or slip:
				sim.land_hurt(b, h, slip)
			elif land_z <= 0.0:
				b.vel *= 0.5
