extends RefCounted
## The motions the collision checker plays on a body: locomotion by a scripted kinematic path fed to the real locomotion
## controller (G73), actions by the real action layer on the scripted C feed (actions/test/harness.gd). No GDExtension.
##   var m := Motions.new(h)               # h = actions/test/harness.gd instance, creature already built
##   m.play("walk", on_sample)             # on_sample(i, t, info) every 1/30 s after the warm-up; return false to stop
## Locomotion: idle, walk, run, sprint, turn_l/turn_r (in place), walk_turn_l/r + run_turn_l/r (tight arcs), back, side_l/r,
## walk_up/down + run_up/down (12 % slope). Actions: act:<id> for every file of godot/actions/data.

const Clock := preload("res://actions/action_clock.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const Rig := preload("res://actions/action_rig.gd")

const SLOPE := 0.12
const DT := 1.0 / 60.0
const SAMPLE_EVERY := 2          ## 30 samples per second
const WARM := 1.4                ## s of motion before the first sample, so the gait is settled
const FR_WALK := 0.22
const FR_RUN := 1.0
const FR_SPRINT := 2.8

var h
var ground := func(_x: float, _z: float) -> float: return 0.0
var slope := 0.0
var min_cycles := 2.0

func _init(harness) -> void:
	h = harness

static func locomotion_names() -> Array:
	return ["idle", "walk", "run", "sprint", "turn_l", "turn_r", "walk_turn_l", "walk_turn_r", "run_turn_l", "run_turn_r", "back", "side_l", "side_r",
		"walk_up", "walk_down", "run_up", "run_down"]

static func action_names(raw: Dictionary) -> Array:
	var out: Array = []
	for k in raw:
		out.append("act:" + str(k))
	out.sort()
	return out

static func all_names(raw: Dictionary) -> Array:
	return locomotion_names() + action_names(raw)

## Subset for the random bodies (the time budget: 260 bodies).
static func reduced_names() -> Array:
	return ["idle", "walk", "run", "sprint", "turn_l", "walk_turn_r", "back", "walk_up", "run_down", "act:bite", "act:charge", "act:roar", "act:death", "act:sing", "act:tail_strike"]

func speed_for(fr: float) -> float:
	return sqrt(fr * 9.81 * maxf(h.morph.hip_height, 0.1))

func _ground_fn() -> Callable:
	var s := slope
	return func(_x: float, z: float) -> float: return s * z

func _reset_ctl(g: Callable) -> void:
	ground = g
	h.ctl = Ctl.new(h.morph, g)
	h.pos = Vector3.ZERO
	h.yaw = 0.0
	h.vel = Vector3.ZERO
	h.ctl.reset(Vector3.ZERO, 0.0)

## Run the motion; the callback gets (index, time, info) for every sample. Returns the number of samples.
func play(name: String, on_sample: Callable) -> int:
	if name == "static":
		slope = 0.0
		ground = _ground_fn()
		h.pos = Vector3.ZERO
		for k in 3:
			if not bool(on_sample.call(k, k / 30.0, {"planted": [], "ground": ground, "pos": h.pos, "yaw": 0.0})):
				return k + 1
		return 3
	h.layer.idle_on = name == "idle"
	slope = 0.0
	if name.ends_with("_up"):
		slope = SLOPE
	elif name.ends_with("_down"):
		slope = -SLOPE
	_reset_ctl(_ground_fn())
	if name.begins_with("act:"):
		return _play_action(name.substr(4), on_sample)
	return _play_loco(name, on_sample)

func _loco_params(name: String) -> Dictionary:
	var L: float = maxf(h.morph.body_length, 0.3)
	var p := {"v": 0.0, "w": 0.0, "dir": 0.0, "dur": 3.0}
	match name:
		"idle":
			p.dur = 4.0
		"walk", "walk_up", "walk_down":
			p.v = speed_for(FR_WALK)
		"run", "run_up", "run_down":
			p.v = speed_for(FR_RUN)
		"sprint":
			p.v = speed_for(FR_SPRINT)
		"turn_l", "turn_r":
			p.w = 1.3 * (1.0 if name == "turn_l" else -1.0)
			p.dur = 3.5
		"walk_turn_l", "walk_turn_r":
			p.v = speed_for(FR_WALK)
			p.w = clampf(p.v / (0.5 * L), 0.3, 2.2) * (1.0 if name.ends_with("_l") else -1.0)
			p.dur = 4.0
		"run_turn_l", "run_turn_r":
			p.v = speed_for(FR_RUN)
			p.w = clampf(p.v / (1.2 * L), 0.3, 2.2) * (1.0 if name.ends_with("_l") else -1.0)
			p.dur = 4.0
		"back":
			p.v = -0.6 * speed_for(FR_WALK)
		"side_l", "side_r":
			p.v = 0.5 * speed_for(FR_WALK)
			p.dir = (PI * 0.5) * (1.0 if name == "side_l" else -1.0)
		_:
			p.v = -1.0
	return p

func _loco_step(t: float, p: Dictionary) -> void:
	# heading advances at w; the body moves along heading + dir at speed v (negative = backwards)
	h.yaw += p.w * DT
	var ang: float = h.yaw + p.dir
	var v: float = p.v
	h.vel = Vector3(sin(ang) * v, 0.0, cos(ang) * v)
	h.pos += h.vel * DT
	h.pos.y = ground.call(h.pos.x, h.pos.z)

func _info() -> Dictionary:
	var planted: Array = []
	var pose: Dictionary = h.ctl.pose
	if pose.has("contact") and h.desc.has("leg_ids"):
		for j in h.desc.leg_ids.size():
			if bool(pose.contact[j]):
				planted.append(h.desc.leg_ids[j])
	return {"planted": planted, "ground": ground, "pos": h.pos, "yaw": h.yaw}

func _play_loco(name: String, on_sample: Callable) -> int:
	var p := _loco_params(name)
	if float(p.v) == -1.0:
		return 0
	var moving: bool = absf(p.v) > 0.01 or absf(p.w) > 0.01
	var warm := WARM if moving else 0.6
	var dur: float = p.dur
	# at least two stride cycles after the warm-up
	var steps := int(round((warm + dur) / DT))
	var warm_steps := int(round(warm / DT))
	var n := 0
	var extended := false
	var s := 0
	while s < steps:
		_loco_step(s * DT, p)
		h.frame(DT)
		if s >= warm_steps and (s - warm_steps) % SAMPLE_EVERY == 0:
			if not bool(on_sample.call(n, (s - warm_steps) * DT, _info())):
				return n + 1
			n += 1
		s += 1
		if s == steps and not extended and h.ctl.cadence > 0.05 and moving:
			var need := int(round((warm + min_cycles / h.ctl.cadence) / DT))
			if need > steps:
				steps = mini(need, int(round((warm + 8.0) / DT)))
			extended = true
	return n

func _parse_action(id: String) -> Dictionary:
	var set_b := id.ends_with("_b")
	var base := id.trim_suffix("_b")
	var hold := false
	var ctx := 1
	var move := -1
	for k in Clock.MOVE_NAMES:
		var nm: String = Clock.MOVE_NAMES[k]
		if base == nm or base.begins_with(nm + "_"):
			var sfx := base.substr(nm.length())
			move = k
			match sfx:
				"_walk":
					ctx = 2
				"_gallop":
					ctx = 3
				"_far":
					ctx = 4
				"_far_charged":
					ctx = 4
					hold = true
				"_glob":
					hold = true
				"_glob_walk":
					hold = true
					ctx = 2
				"_chain":
					ctx = 1
			break
	return {"move": move, "ctx": ctx, "hold": hold, "b": set_b}

func _play_action(id: String, on_sample: Callable) -> int:
	if not h.layer.actions.has(id):
		return 0
	var act: Dictionary = h.layer.actions[id]
	var drv: Dictionary = act.driver
	var dur: float = clampf(float(act.w + act.a + act.r) * 0.1 * 1.25 + 0.9, 1.4, 5.0)
	h.layer.idle_on = false
	h.layer.clear()
	h.sf.end_fight()
	h.sf.dead[0] = false
	var kind: String = drv.kind
	var warm := 0.5
	var pa := _parse_action(id)
	Clock.attack_set = "b" if pa.b else "a"
	var v := 0.0
	if kind == "c_move" and pa.move >= 0 and pa.ctx == 2:
		v = speed_for(FR_WALK)
	elif kind == "c_move" and pa.move >= 0 and pa.ctx == 3:
		v = speed_for(FR_SPRINT)
	h.dist = 4.0 if pa.ctx != 4 else 9.0
	h.sf.pos[1] = Vector2(0, h.dist)
	h.target_h = 1.2
	h.ctx_extra = {}
	# let the layer settle, then trigger
	var p := {"v": v, "w": 0.0, "dir": 0.0}
	for s in int(warm / DT):
		_loco_step(s * DT, p)
		h.frame(DT)
	h.sf.in_fight = kind != "cosmetic" and kind != "idle"
	match kind:
		"cosmetic":
			h.layer.trigger(id)
		"c_move":
			if pa.move >= 0:
				h.sf.begin(0, pa.move, pa.ctx, pa.hold)
			else:
				return 0
		"stance":
			match id:
				"observe":
					h.ctx_extra = {"mode": "observe"}
				"attend":
					h.ctx_extra = {"attend": true}
				"sing_stance":
					h.ctx_extra = {"mode": "sing"}
				"listen":
					h.ctx_extra = {"mode": "listen"}
		"idle":
			var inst: Dictionary = h.layer._new_inst(act, "idle")
			h.layer.inst.append(inst)
		"c_state", "c_event":
			match id:
				"death":
					h.sf.die(0)
				"stagger":
					h.sf.event(1, 1, 0, 1, 18.0)
					h.sf.interrupt(0, 8)
				"hit":
					h.layer.react("hit", Vector3(0, 0, -1), 16.0, 0)
				_:
					var inst2: Dictionary = h.layer._new_inst(act, "c_state")
					h.layer.inst.append(inst2)
	var steps := int(round(dur / DT))
	var n := 0
	var hit_sent := false
	for s in steps:
		_loco_step(s * DT, p)
		if kind == "c_move" and not hit_sent and pa.move == 0:
			var f: Dictionary = h.sf.fighters[0]
			if f.phase == 1 and f.ptick == f.plen - 1:
				h.sf.event(1, 0, 1, 0, 9.0)
				hit_sent = true
		if kind == "c_move" and pa.move == 1:
			var f2: Dictionary = h.sf.fighters[0]
			if f2.phase == 2 and f2.move == 1:
				h.pos.z += 10.0 / 60.0
				h.vel = Vector3(0, 0, 10.0)
				h.sf.pos[0] = Vector2(0, h.pos.z)
		h.frame(DT)
		if s % SAMPLE_EVERY == 0:
			if not bool(on_sample.call(n, s * DT, _info())):
				return n + 1
			n += 1
	Clock.attack_set = "a"
	return n
