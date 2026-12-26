extends RefCounted
## Acting for the cinematics: a pose on top of the creature's own (gait, breath, gestures), put in by actor_driver.gd through the meta `hatch_pose` before the rig is drawn.
## The channels are those of the action files (actions/action_data.gd) and the same solver turns them into this body. A shot only names where a channel should be; every
## channel goes there on its own spring, so nothing starts or stops at once: hips first, then the head, the tail last. Visual only.

const Solver := preload("res://actions/action_solver.gd")
const ActionData := preload("res://actions/action_data.gd")
const W := {"root": 9.0, "body": 5.0, "neck": 6.5, "head": 6.5, "tail": 4.5, "jaw": 9.0, "lids": 14.0, "shiver": 6.0, "eyes": 22.0, "chew": 6.0}     # 1/s, a starter's body. STARTING VALUES
const SHIVER_HZ := 11.0
const CHEW_HZ := 1.0                 # a cow chews about once a second (55 to 65 a minute); `pace` does not slow it: the giant's jaw is what looks heavy, not slow motion
## Own channels, next to those of the action files: shiver, chew 0..1, eyes.wide 0..1 (the lids draw back), eyes.aim 0..1 (the eyeballs go to the point looked at,
## before the head does), head.reach 0..1 (the jaws go to the egg: cine_puppet.gd).

## The solver's ground rule answers every step of a small, low, quick body with the whole neck: the thief's head flew up twice in one second. Without it here; the rig keeps its own
## rule on the skeleton as it is drawn (loco_rig_adapter.gd, COLL-1). Only the doubles of the cinematics.
class FreeNeck extends "res://actions/action_solver.gd":
	func _ground_clear(_dy: PackedFloat32Array, _dp: PackedFloat32Array, _r: Transform3D, _g: float) -> void:
		pass

var pace := 1.0                      # a giant's springs are slower: about the root of its size (pendulum time grows with the root of the length)
var want := {}
var x := {}
var v := {}
var look_at = null                   # world point the head turns to, as far as the channel head.aim says
var scale := 1.0                     # of the body drawn: the solver works on the unscaled one
var at := Vector3.ZERO               # the body's place (only with a scale)
var virt := Vector3.ZERO             # and where its driver has it (cine_puppet.gd: a small body walks a blown-up world)
var _look: Vector3
var _glides := {}                   # channel -> [from, to, seconds gone, seconds]
var _chew_t := 0.0
var _solver
var _t := 0.0

func _init(slow := 1.0) -> void:
	pace = slow

func to(d: Dictionary) -> void:
	want.merge(d, true)

## A channel that goes to a value in just so many seconds, slow at both ends: the giant's head, which a spring turns too fast at first.
func glide(k: String, to_: float, over: float) -> void:
	_glides[k] = [float(x.get(k, 0.0)), to_, 0.0, over]
	want[k] = to_

## It is already there: the pose a shot opens on (a cut never shows the way to it).
func settle(d: Dictionary) -> void:
	_glides.clear()
	want = d.duplicate()
	x = d.duplicate()
	v.clear()
	look_at = null
	_look = Vector3.ZERO
	_chew_t = 0.0

## Back to the creature's own pose, on the same springs.
func rest() -> void:
	for k in want:
		want[k] = 0.0

## A blow to a channel: it jumps there and comes back.
func kick(d: Dictionary) -> void:
	for k in d:
		v[k] = float(v.get(k, 0.0)) + float(d[k]) * _w(k)
		if not want.has(k):
			want[k] = 0.0

func _w(k: String) -> float:
	return float(W.get(k.get_slice(".", 0), 7.0)) * (1.0 if k == "chew" else pace)

func _step(dt: float) -> void:
	_t += dt
	var n := maxi(1, ceili(dt / 0.01))
	for k in want:
		var w := _w(k)
		var a := float(x.get(k, 0.0))
		var b := float(v.get(k, 0.0))
		for i in n:                      # critically damped, a little under for the tail: it swings past and settles
			b += (w * w * (float(want[k]) - a) - 2.0 * (0.7 if k.begins_with("tail") else 1.0) * w * b) * dt / n
			a += b * dt / n
		x[k] = a
		v[k] = b
	for k in _glides.keys():
		var g: Array = _glides[k]
		g[2] += dt
		x[k] = lerpf(g[0], g[1], smoothstep(0.0, float(g[3]), g[2]))
		v[k] = 0.0
		if g[2] >= float(g[3]):
			_glides.erase(k)
	if look_at != null:
		_look = look_at if _look == Vector3.ZERO else _look.lerp(look_at, 1.0 - exp(-5.0 * pace * dt))

func apply_pose(pose: Dictionary, _desc: Dictionary, _ground: Callable, layer, dt: float, _body) -> void:
	_step(dt)
	if layer == null or not pose.has("act") or not pose.has("root"):
		return
	layer._next_fidget = 9.0         # nobody yawns or scratches in the middle of a shot
	if _solver == null:
		_solver = Solver.new()
		if not is_equal_approx(scale, 1.0):
			_solver = FreeNeck.new()
			var go: float = layer.solver.go
			layer.solver = FreeNeck.new()
			layer.solver.setup(layer.map, go)
		_solver.setup(layer.map, layer.solver.go)
	var ch := ActionData.CHANNELS.duplicate()
	for k in x:
		if ch.has(k) and k != "head.reach":
			ch[k] = x[k]
	var shiver := float(x.get("shiver", 0.0))
	ch["root.side"] += sin(_t * TAU * SHIVER_HZ) * 0.05 * shiver
	ch["root.roll"] += sin(_t * TAU * SHIVER_HZ + 0.8) * 0.02 * shiver
	var chew := float(x.get("chew", 0.0))
	_chew_t = _chew_t + dt * CHEW_HZ if chew > 0.02 else 0.0
	var bite := 0.5 - 0.5 * cos(TAU * _chew_t)
	ch["head.pitch"] += 0.05 * chew * sin(TAU * _chew_t)
	var goals := {}
	if look_at != null:
		goals["head.aim"] = _unscaled(_look)
	var s: Dictionary = _solver.apply(pose, ch, goals, dt, 0.0, 1.0)
	var act: Dictionary = pose.act
	for b in act.bone_dy.size():
		act.bone_dy[b] += s.bone_dy[b]
		act.bone_dp[b] += s.bone_dp[b]
		act.bone_dr[b] += s.bone_dr[b]
	act.parts.jaw = float(act.parts.jaw) + float(ch["jaw.open"])
	act.parts.tremble = float(act.parts.tremble) + float(ch["jaw.tremble"])
	act.parts.jaw += 0.2 * chew * bite
	act.parts["jaw_side"] = 0.11 * chew * sin(TAU * _chew_t + 0.9)
	act.parts["alert"] = clampf(float(act.parts.get("alert", 0.0)) + float(x.get("eyes.wide", 0.0)), 0.0, 1.0)
	if look_at != null:
		act.parts["gaze_at"] = _unscaled(look_at)
		act.parts["gaze"] = clampf(float(x.get("eyes.aim", 0.0)), 0.0, 1.0)
	act.parts.lids = float(act.parts.lids) + float(ch["lids"])
	act.parts.inflate = clampf(float(act.parts.inflate) + float(ch["body.inflate"]), -0.1, 0.1)

func _unscaled(p: Vector3) -> Vector3:
	return p if is_equal_approx(scale, 1.0) else virt + (p - at) / scale
