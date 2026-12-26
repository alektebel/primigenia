extends RefCounted
## One actor of a staged scene (cine_scene.gd): a body, its acting (cine_pose.gd) and its way over the ground. It plays the acts of cine_acts.gd, so that what is judged alone
## on plain ground is what the shot shows. It walks on its own legs: speed and turn come from where it was the frame before.

const Pose := preload("res://game/stage/cine/cine_pose.gd")
const Acts := preload("res://game/stage/cine/cine_acts.gd")
const Tusks := preload("res://game/island/tusk_grip.gd")
const Gait := preload("res://locomotion/loco_gait.gd")
const TEETH_IN := 0.012              # m the lips and teeth press into the shell. STARTING VALUE
const TOUCH := 0.02                  # m. STARTING VALUE
const BACK_T := 0.06                 # s, time constant of the push over the egg
const BACK_TUSKS_T := 0.11           # s, the same for a heavy head. STARTING VALUE
const GRAB_T := 0.12                 # s the last few millimetres between shell and jaws close in

var host: Node3D
var giant: Node3D                    # cine_giant.gd draws itself: it only gets the way
var pose
var where: Callable                  # (name or [x, y, z] of the plan) -> world point, asked every frame: a look follows who it looks at
var look = null
var egg: Node3D                      # what it has in its mouth, or goes for
var egg_r := 0.0
var held := 0.0                      # seconds since the jaws closed on it; 0 = not held
var gap := 0.0                       # m between the shell and where the jaws hold, when they closed (tests)
var _egg_from: Transform3D
var _reach := false
var _queue: Array = []               # [time left, cue]
var _was := Vector3.INF
var _clock := 0.0
var size := 1.0                      # of the body drawn. The driver draws every body full size, so it walks a full-size body through a world blown up by 1 / size, and the result is
var _anchor := Vector3.ZERO          # put in the real one: the feet stay where they stand at any size
var tusks                            # tusk_grip.gd, when it takes things with two tusks and not with jaws

func _init(h: Node3D, resolve: Callable, slow := 1.0) -> void:
	where = resolve
	if h.has_method("walk"):
		giant = h
		host = h.host
		pose = h.pose
	else:
		host = h
		pose = Pose.new(slow)
		size = h.scale.y
		_anchor = h.get_meta(&"cine_anchor", h.global_position if h.is_inside_tree() else h.position)
		pose.scale = size
		host.set_meta(&"hatch_pose", pose)
	host.set_meta(&"cine", true)

## The ground of the blown-up world, for the body of a puppet of this size (cine_scene.gd `_body`).
static func small_ground(real: Callable, k: float, a: Vector3) -> Callable:
	return func(x: float, z: float) -> float: return a.y + (float(real.call(a.x + (x - a.x) * k, a.z + (z - a.z) * k)) - a.y) / k

func _blown(p: Vector3) -> Vector3:
	return _anchor + (p - _anchor) / size

## `skip`: the act is that many seconds old already.
func play(act: String, skip := 0.0) -> void:
	for c in Acts.LIST[act].cues:
		_queue.append([float(c.t) - skip, c])

func head() -> Vector3:
	var c = host.body
	return c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.head_bone).origin

func cue(c: Dictionary) -> void:
	if c.has("to"):
		pose.to(c.to)
	if c.has("glide"):
		for k in c.glide:
			pose.glide(k, float(c.glide[k][0]), float(c.glide[k][1]))
	if c.has("look"):
		look = c.look
	if c.has("kick"):
		pose.kick(c.kick)
	if c.has("rest"):
		pose.rest()
	if c.has("act") and host.layer() != null:
		host.layer().trigger(String(c.act))
	if c.has("back"):
		_back_to = float(c.back)
	match String(c.get("egg", "")):
		"reach":
			_reach = true
			back = _back_to
		"take":
			_reach = false                   # `_goal` stays where the egg lay: `head.reach` going to 0 is the lift
			held = 0.0001
			if tusks != null:
				_open_at = tusks.now()
			_egg_from = hold(JAWS_ON).affine_inverse() * egg.global_transform.orthonormalized()
			gap = _egg_from.origin.length()

var _open_at := 0.0                  # rad the tusks were open when they began to close on it
var egg_scale := Vector3.ONE         # a unit egg is drawn at its height

## It takes an egg this tall: with its tusks when it has them, or its jaws.
func takes(e: Node3D, h: float) -> void:
	egg = e
	egg_r = 0.36 * h
	egg_scale = e.global_basis.get_scale()
	if Tusks.find(host.body) != null:
		tusks = Tusks.new()
		tusks.setup(host.body, size, h)
		if not tusks.ok:
			tusks = null
		else:
			down = TUSKS_DOWN

const TUSKS_DOWN := 0.8              # rad under the horizon the tusks point as they take it. STARTING VALUE

const WARM := 36                     # frames nobody sees, at a cut. STARTING VALUE: 0.6 s, one step of a starter
## A cut: it is where the shot begins, in the pose the shot begins with, and has been for a while (feet planted or in the middle of their stride, neck and tail at rest). `cues`
## are the ones due at the first picture; `way` gives where it was a moment before (seconds, negative). Without this the first picture of a shot shows the pose of the shot before.
func settle(way: Callable, cues: Array) -> void:
	_queue.clear()
	look = null
	_reach = false
	_goal = Vector3.INF
	_gx.clear()
	var state := {}
	for c in cues:
		if c.has("do"):
			play(c.do[1], float(c.do[2]) if c.do.size() > 2 else 0.0)
			for q in _queue.filter(func(r): return r[0] <= 0.0):
				_queue.erase(q)
				state.merge(q[1].get("to", {}), true)
				if q[1].has("look"):
					look = q[1].look
				for k in q[1].get("glide", {}):
					state[k] = q[1].glide[k][0]
		else:
			state.merge(c.pose[1], true)
			if c.pose.size() > 2:
				look = c.pose[2]
	pose.settle(state)
	_was = Vector3.INF
	host.driver.rebase()
	if giant != null:
		giant.cut()
	var n := WARM * (2 if giant != null else 1)
	for i in n:
		_draw(1.0 / 60.0, way.call(float(i - n + 1) / 60.0))
		if giant != null:
			giant._pose(1.0 / 60.0, {})

func step(dt: float, s: Dictionary) -> void:
	var due: Array = []
	for q in _queue:
		q[0] -= dt
		if q[0] <= 0.0:
			due.append(q)
	for q in due:
		if q[1].get("egg", "") == "take" and q[0] > -0.6 and hold(JAWS_ON).origin.distance_to(egg.global_position) > TOUCH:
			continue                     # not yet: the jaws close when they are round it
		_queue.erase(q)
		cue(q[1])
	_draw(dt, s)

func _draw(dt: float, s: Dictionary) -> void:
	if dt <= 0.0:                        # the first picture of a shot is the last one of `settle`: drawn twice in no time, the pose would be put on top of itself
		return
	pose.look_at = where.call(look) if look != null else null
	if _reach and egg != null:
		_goal = egg.global_position
	if giant != null:
		_was = s.pos
		giant.walk(s)                    # cine_director.gd steps it
		return
	_clock += dt
	pose.at = s.pos
	var small := host.has_meta(&"cine_anchor")
	var there: Vector3 = _blown(s.pos) if small else s.pos
	pose.virt = there
	var vel: Vector3 = (s.pos - _was) / dt if _was != Vector3.INF and dt > 0.0 else Vector3.ZERO
	vel.y = 0.0
	_was = s.pos
	if small:
		host.scale = Vector3.ONE             # it is posed at its full size: the ground rule of the neck measures the body as it stands in the tree
	# The world's speed multiplier (motion.jog_k, 2.16) is one value for every body, set at each tick (stage_world.gd). The bodies of a film walk at the speeds its shots say, so it is 1 for
	# them. Without this a film walked to one beat before the first tick and to another after it: the thief stood otherwise and its tusks closed 0.25 m from the egg.
	var world_k: float = Gait.game_k
	Gait.game_k = 1.0
	host.update(dt, {"pos": there, "yaw": s.yaw, "speed": vel.length() / size, "speed_c": vel.length() / size, "vel": vel / size, "sliding": false, "grip_deg": 51.6},
		{"sig": {}, "tick": int(_clock * 10.0), "alpha": fposmod(_clock * 10.0, 1.0), "beat_phase": 0, "lod": 0, "mode": "", "attend": false})
	Gait.game_k = world_k
	if small:
		host.global_position = s.pos + (host.global_position - there) * size
	host.scale = Vector3.ONE * size
	back = lerpf(_back_to, back, exp(-dt / (BACK_T if tusks == null else BACK_TUSKS_T)))
	_bend(smoothstep(0.0, FULL, float(pose.x.get("head.reach", 0.0))))
	if held > 0.0:
		held += dt
		var k := smoothstep(0.0, GRAB_T, held)
		var free := Transform3D(_egg_from.basis.slerp(Basis.IDENTITY, k), _egg_from.origin * (1.0 - k))
		if tusks != null:
			tusks.put(lerpf(_open_at, tusks.ang, k))
		egg.global_transform = hold(JAWS_ON) * free * Transform3D(Basis.from_scale(egg_scale), Vector3.ZERO)

## The neck brings the jaws to the egg, `k` of the way. It works on the skeleton as it has just been posed: the reach of the action files moves the tip of the muzzle on a model
## of the body and keeps the head level, so it never points down into a nest. Damped least squares over the pitch and yaw of every joint of the neck, on where the jaws are AND
## which way the muzzle points and its top: with the place alone the neck folds back on itself and bites from behind.
const DOWN := 0.35                   # rad under the horizon the upper jaw points. STARTING VALUE
var down := DOWN
const JOINT_MAX := 0.7               # rad per joint. STARTING VALUE
const FULL := 0.88                   # of the spring of head.reach from where the neck does all it can: a spring never quite arrives. STARTING VALUE
const HEADING := 0.35                # m of error one rad of wrong heading is worth. STARTING VALUE
var back := 0.0                      # m the jaws stay short of the egg along the muzzle: open in front of it first, then over it
var _back_to := 0.0
var _goal := Vector3.INF
var _gx := PackedFloat32Array()      # pitch of every joint, then yaw
var bent := 0.0                      # rad, the most any joint turned (tests)
var short := 0.0                     # m the grip is from the egg's middle (tests)
var aside := 0.0                     # rad between the muzzle and the way it should point (tests)

func _bend(k: float) -> void:
	if k < 0.002 or _goal == Vector3.INF:
		_gx.clear()
		return
	var c = host.body
	var sk: Skeleton3D = c.skeleton
	var chain: Array = Array(c.neck_bones)
	if not chain.has(c.head_bone):
		chain.append(c.head_bone)
	var n := chain.size()
	if _gx.size() != 2 * n:
		_gx.resize(2 * n)
		_gx.fill(0.0)
	var base: Array = []
	for b in chain:
		base.append(sk.get_bone_pose(b))
	var par := sk.get_bone_parent(chain[0])
	var top: Transform3D = sk.global_transform * sk.get_bone_global_pose(par)
	var off := _hold_off(JAWS_ON)
	for it in 8:
		var f0 := _miss(top, base, off)
		var rows: Array = []
		for j in 2 * n:
			_gx[j] += 0.01
			var f1 := _miss(top, base, off)
			for e in f1.size():
				f1[e] = (f1[e] - f0[e]) / 0.01
			rows.append(f1)
			_gx[j] -= 0.01
		var a: Array = []                # (Jt J + damping) d = -Jt f, plus a pull of every joint back to its rest
		for i in 2 * n:
			var r := PackedFloat64Array()
			for j in 2 * n:
				var q := 0.0
				for e in f0.size():
					q += rows[i][e] * rows[j][e]
				r.append(q + (0.004 if i == j else 0.0))
			var g := -0.001 * _gx[i]
			for e in f0.size():
				g -= rows[i][e] * f0[e]
			r.append(g)
			a.append(r)
		var d := _solve(a)
		for j in 2 * n:
			_gx[j] = clampf(_gx[j] + clampf(d[j], -0.15, 0.15), -JOINT_MAX, JOINT_MAX)
	for i in n:
		bent = maxf(bent, absf(_gx[i]) * k)
		sk.set_bone_pose_rotation(chain[i], (base[i] as Transform3D).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, _gx[n + i] * k) * Quaternion(Vector3.RIGHT, _gx[i] * k))
	aside = (sk.global_transform * sk.get_bone_global_pose(c.head_bone) * off).basis.z.angle_to(_muzzle())
	short = (sk.global_transform * sk.get_bone_global_pose(c.head_bone) * off).origin.distance_to(_goal)

func _muzzle() -> Vector3:
	return Vector3(sin(host.rotation.y) * cos(down), -sin(down), cos(host.rotation.y) * cos(down))

func _miss(top: Transform3D, base: Array, off: Transform3D) -> PackedFloat64Array:
	var q := top
	var n := base.size()
	for i in n:
		q = q * (base[i] as Transform3D) * Transform3D(Basis(Quaternion(Vector3.UP, _gx[n + i]) * Quaternion(Vector3.RIGHT, _gx[i])), Vector3.ZERO)
	q = q * off
	var way := _muzzle()
	var z := q.basis.z.normalized()
	var steep := down + tilt             # it comes along the way the egg will stick out of the jaws
	var e := q.origin - (_goal - Vector3(sin(host.rotation.y) * cos(steep), -sin(steep), cos(host.rotation.y) * cos(steep)) * back)
	var w := (z - way) * HEADING
	return PackedFloat64Array([e.x, e.y, e.z, w.x, w.y, w.z, q.basis.x.normalized().y * HEADING * 0.5])

## Gauss with pivoting; rows of [a ..., b].
static func _solve(a: Array) -> PackedFloat64Array:
	var n := a.size()
	for i in n:
		var p := i
		for r in range(i + 1, n):
			if absf(a[r][i]) > absf(a[p][i]):
				p = r
		var t = a[i]
		a[i] = a[p]
		a[p] = t
		for r in range(i + 1, n):
			var m: float = a[r][i] / a[i][i]
			for k in range(i, n + 1):
				a[r][k] -= m * a[i][k]
	var x := PackedFloat64Array()
	x.resize(n)
	for i in range(n - 1, -1, -1):
		var q: float = a[i][n]
		for k in range(i + 1, n):
			q -= a[i][k] * x[k]
		x[i] = q / a[i][i]
	return x

func _tip() -> Vector3:
	if pose._solver == null:
		return host.global_position + (host.mouth_world() - host.global_position) * host.scale.y
	var p: Vector3 = host.driver.controller.pose.root * ((pose._solver.debug.mouth as Vector3) + Vector3(0.0, pose._solver.go, 0.0))
	return _anchor + (p - _anchor) * size if host.has_meta(&"cine_anchor") else host.global_position + (p - host.global_position) * host.scale.y

## Where an egg sits when the jaws have it by its end, as a dog has a ball that is too big for it: its long axis goes out between them, the front teeth of both jaws are on the shell
## and what is behind them is in the mouth. The wider the jaws, the deeper it sits. The long axis is y of the result. A skull mouth (creature/craneo.gd) knows its own hinge and
## tooth line; for any other body, the tip of the muzzle.
func hold(jaws := -1.0) -> Transform3D:
	var c = host.body
	if tusks != null:
		return (c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.head_bone) * tusks.from_head()).orthonormalized()
	if _skull() == null:
		return Transform3D(Basis(Vector3.UP, host.rotation.y), _tip())
	var sk: Skeleton3D = c.skeleton
	var q: Transform3D = sk.global_transform * sk.get_bone_global_pose(c.head_bone) * _hold_off(_jaw.rotation.x if jaws < 0.0 else jaws)
	return Transform3D(q.basis.orthonormalized(), q.origin) * Transform3D(Basis(Vector3.RIGHT, PI / 2 + tilt), Vector3.ZERO)

const JAWS_ON := 0.57                # rad the jaws are open with an egg between them (the gape of a hyena is 0.8). STARTING VALUE
var tilt := 0.0                      # rad the way out of the jaws points under the muzzle (half of their opening)
var deep := 0.0                      # share of the egg's length behind the front teeth (tests)

## The egg's middle in the frame of the head's bone (z along the muzzle), for jaws this far open.
func _hold_off(jaws: float) -> Transform3D:
	var c = host.body
	if tusks != null:                    # z along the tusks, the origin in the egg's middle
		var q: Transform3D = tusks.from_head()
		return Transform3D(tusks.face_from_head(), q.origin)
	var cr = _skull()
	if cr == null:
		return Transform3D()
	var k: float = host.scale.y
	var b := egg_r / k
	var a := b / 0.72                    # half its length: an egg is 0.72 as thick as it is long (hatch_sequence.gd)
	var zt: float = cr.canine_z + 0.35 * (cr.zn - cr.canine_z)
	var up := Vector3(0.0, cr.yl(zt), zt)
	var lo: Vector3 = cr.hinge + Basis(Vector3.RIGHT, jaws) * (up - cr.hinge)
	var g := (up - lo).length() * 0.5
	var rc := minf(g + TEETH_IN / k, b * 0.999)
	var out := (lo - up).cross(Vector3.RIGHT).normalized()
	if out.z < 0.0:
		out = -out
	var c_in := a * sqrt(1.0 - rc * rc / (b * b))
	deep = (a - c_in) / (2.0 * a)
	tilt = atan2(-out.y, out.z)
	var mid := (up + lo) * 0.5 + out * c_in
	var rest := Transform3D(cr.Hb, cr.hb(cr.hinge) + cr.Hb * (mid - cr.hinge))
	return (c.bone_rest_global(c.head_bone) as Transform3D).affine_inverse() * rest

var _jaw: Node3D
func _skull():
	for e in host.body.parts:
		if e.hooks.has("jaw") and e.node.has_meta("v3_craneo"):
			_jaw = e.hooks.jaw
			return e.node.get_meta("v3_craneo")
	return null
