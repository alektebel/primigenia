extends RefCounted
## Three candidate hatches (brief docs/briefs/hatch-anim.md, DESIGN A73), picked with the F10 option "hatch" (default `current`).
## Visual only: the C sim is paused by the caller; this file moves the shell and the host's transform, never gameplay.
##
## The egg is built FROM the body: an ellipsoid that holds the curled creature (rest AABB), cut into shell pieces. Pieces end lying on the
## ground in a ring OUTSIDE the creature's footprint, so no leg or joint ends inside a shell piece. The creature is never scaled from zero
## (it starts curled at ~0.5-0.6) and the last frame is exactly the host's rest transform: the driver then resumes from the pose it had.
##
## wriggle (A)  pip cracks spread, a gap opens at the head, the snout pushes through, the body squeezes out wet and narrow, then it
##              shakes itself dry. Basis: hatching animals emerge head first and wet (reptile / songbird hatchlings, the shake is
##              what wet mammals and birds do to dry off; Spore's hatch is the model the owner knows).
## burst (B)    the egg rocks, bulges and the whole shell splits along one seam into two halves that fall away; the hatchling pops
##              out, tumbles onto its side, kicks, rights itself with an overshoot and stumbles to its feet. Basis: eggs of
##              turtles/lizards split along one slit; newborn hoofed animals fall out and have to right themselves.
## peck (C)     real pipping: the hatchling's egg-tooth taps a ring of pip holes (taps in bursts with rests, birds do this over many hours,
##              compressed here), rests, then the cap is pushed off like a lid; the lower shell crumbles when the body clears it,
##              and the first steps wobble (precocial chicks stumble in the first minutes).
## Timings are compressed to the same 3.6 s budget as the old hatch; the old one stays as `current`.

const DURATION := 3.6
const UP := Vector3.UP

var seq: Node3D
var host: Node3D
var version := "wriggle"
var rest: Transform3D
var egg_h := 0.8
var cam_dir := Vector3(0, 0, 1)        # world direction from the egg to the camera (front-right of the creature)
var t_open := 1.5                      # when the shell first opens (camera shake mark)

var _root: Node3D
var _pieces: Array = []
var _cracks: Array = []                # {node, t}
var _holes: Array = []                 # {node, t}
var _taps: Array = []
var _mat: StandardMaterial3D
var _wet: StandardMaterial3D
var _wet_meshes: Array = []
var _drops: CPUParticles3D
var _dust: CPUParticles3D
var _drops_fired := false
var _dust_fired := false
var _rng := RandomNumberGenerator.new()
var _aabb: AABB
var _c: Vector3
var _e: Vector3
var _ax := 0.3
var _ay := 0.4
var _az := 0.3
var _k0 := 0.55
var _fx := 0.3
var _fz := 0.3
var _phi_cam := 0.0
var _hold_set := false

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _eo(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

## Builds egg, cracks and pieces for `h` (the player's ActorHost). Call once, before the first step.
func setup(parent: Node3D, h: Node3D, ver: String) -> void:
	seq = parent
	host = h
	version = ver
	_rng.seed = 7301 + ver.length()
	rest = host.global_transform
	rest.basis = Basis(UP, host.rotation.y)
	var body: Node3D = host.get("body")
	_aabb = body.call("rest_aabb") if body != null and body.has_method("rest_aabb") else AABB(Vector3(-0.3, 0, -0.5), Vector3(0.6, 0.8, 1.0))
	if _aabb.size.length() < 0.05:
		_aabb = AABB(Vector3(-0.3, 0, -0.5), Vector3(0.6, 0.8, 1.0))
	_c = _aabb.get_center()
	var half := _aabb.size * 0.5
	_k0 = {"wriggle": 0.55, "burst": 0.6, "peck": 0.5}.get(version, 0.55)
	var fit := 1.5
	_ax = maxf(half.x * _k0 * fit, 0.09)
	_az = maxf(half.z * _k0 * fit, 0.11)
	_ay = maxf(half.y * _k0 * fit, maxf(_ax, _az) * 0.95)   # an egg is never wider than tall
	_e = Vector3(0, _ay, 0)
	_fx = half.x + 0.06
	_fz = half.z + 0.06
	egg_h = 2.0 * _ay
	var fwd := rest.basis * Vector3(0, 0, 1)
	var right := rest.basis * Vector3(1, 0, 0)
	cam_dir = (fwd * 0.72 + right * 0.69).normalized()
	_phi_cam = atan2(0.69, 0.72)
	_root = Node3D.new()
	_root.name = "HatchEgg"
	seq.add_child(_root)
	_root.global_transform = Transform3D(rest.basis, rest.origin)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.86, 0.80, 0.66)
	_mat.roughness = 0.72
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.72, 0.3)
	_mat.emission_energy_multiplier = 0.0
	match version:
		"wriggle":
			_build_wriggle()
		"burst":
			_build_burst()
		_:
			_build_peck()
	_build_wet(body)
	_dust = _particles(14, 0.7, 1.3, 0.012 + 0.02 * _ay, Color(0.93, 0.89, 0.78))
	_root.add_child(_dust)
	_dust.position = Vector3(0, _ay * 1.5, 0)
	_drops = _particles(26, 0.8, 2.4, 0.008 + 0.014 * _ay, Color(0.8, 0.9, 0.95, 0.7))
	_root.add_child(_drops)
	_drops.position = Vector3(0, _ay, 0)
	_apply_pose(0.0)
	_step_pieces(0.0)

# ---------------------------------------------------------------- shell geometry

func _surf(th: float, ph: float) -> Vector3:
	var f := 1.0 - 0.10 * cos(th)           # an egg: blunt below, narrower above
	return Vector3(_ax * f * sin(th) * sin(ph), _ay * cos(th), _az * f * sin(th) * cos(ph))

func _nrm(p: Vector3) -> Vector3:
	return Vector3(p.x / (_ax * _ax), p.y / (_ay * _ay), p.z / (_az * _az)).normalized()

## One shell piece: the patch th0..th1 (0 = top), ph0..ph1 (0 = the creature's front, +z). Returns the piece dict.
func _piece(th0: float, th1: float, ph0: float, ph1: float, nl: int, nph: int) -> Dictionary:
	var cen_p := _surf((th0 + th1) * 0.5, (ph0 + ph1) * 0.5)
	if th0 < 0.01:
		cen_p = _surf(th1 * 0.35, (ph0 + ph1) * 0.5) * 0.5
	if th1 > PI - 0.01 and th0 > 0.3:
		cen_p = _surf((th0 + PI) * 0.5, (ph0 + ph1) * 0.5) * 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array = []
	for i in nl + 1:
		for j in nph + 1:
			var th := lerpf(th0, th1, float(i) / nl)
			var ph := lerpf(ph0, ph1, float(j) / nph)
			var p := _surf(th, ph)
			verts.append(p - cen_p)
			st.set_normal(_nrm(p))
			st.add_vertex(p - cen_p)
	var w := nph + 1
	for i in nl:
		for j in nph:
			var a := i * w + j
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + w)
			st.add_index(a + 1)
			st.add_index(a + w + 1)
			st.add_index(a + w)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	_root.add_child(mi)
	var n := _nrm(cen_p)
	mi.position = _e + cen_p
	var d := {"node": mi, "p0": _e + cen_p, "n": n, "verts": verts, "th0": th0, "th1": th1, "ph": (ph0 + ph1) * 0.5,
		"pry_t0": 99.0, "pry_t1": 99.0, "fall_t0": 99.0, "fall_t1": 99.0, "pry_ang": 0.4, "pry_lift": 0.0,
		"hinge": _e + _surf(th1, (ph0 + ph1) * 0.5), "bowl": false, "az": NAN, "lone": false}
	_pieces.append(d)
	return d

func _build_wriggle() -> void:
	t_open = 1.3
	var bands := [[0.0, 0.36 * PI], [0.36 * PI, 0.68 * PI], [0.68 * PI, PI]]
	for b in bands:
		for g in 6:
			var ph0 := deg_to_rad(g * 60.0 - 30.0)
			_piece(b[0], b[1], ph0, ph0 + deg_to_rad(60.0), 4, 4)
	# the gap opens at the head: front pieces first, then the rest in order of distance from the head
	for p in _pieces:
		var nn: Vector3 = p.n
		var score := nn.dot(Vector3(0, 0.5, 0.6))
		var low: bool = p.th0 > 1.0
		var order := (1.0 - score) * 0.5      # 0 = first
		p.pry_t0 = 1.3 + order * 0.35
		p.pry_t1 = p.pry_t0 + 0.28
		p.fall_t0 = 1.95 + order * 0.5 + (0.25 if low else 0.0)
		p.fall_t1 = p.fall_t0 + 0.5
		p.pry_ang = 0.5 + 0.3 * (1.0 - order)
	_cracks_from(Vector3(0, 0.6, 0.8), 4, 0.5, 1.25)

func _build_burst() -> void:
	t_open = 1.5
	for s in 2:
		var d := _piece(0.0, PI, 0.0 if s == 0 else PI, PI if s == 0 else TAU, 8, 8)
		d.bowl = true
		d.pry_t0 = 1.5
		d.pry_t1 = 1.78
		d.fall_t0 = 1.78
		d.fall_t1 = 2.4
		d.pry_ang = 0.95
		d.hinge = _e + Vector3(0, -_ay, 0)
		d.az = (0.5 if s == 0 else -0.5) * PI
	# the seam along the meridian x = 0 shows first as a hairline, then the egg bulges and gives way
	for k in 2:
		_seam(PI * k, 0.55 + 0.35 * k, 1.35 + 0.1 * k)

func _build_peck() -> void:
	t_open = 2.15
	# cap above the pip ring, five crumbling flanks, one base cup
	var cap := _piece(0.0, 0.46 * PI, 0.0, TAU, 5, 12)
	cap.lone = true
	cap.az = _phi_cam + 0.5
	cap.pry_t0 = 2.1
	cap.pry_t1 = 2.4
	cap.fall_t0 = 2.4
	cap.fall_t1 = 2.95
	cap.pry_ang = 0.62
	cap.hinge = _e + _surf(0.46 * PI, _phi_cam + PI)
	for g in 5:
		var ph0 := deg_to_rad(g * 72.0 - 36.0)
		var f := _piece(0.46 * PI, 0.78 * PI, ph0, ph0 + deg_to_rad(72.0), 3, 4)
		f.pry_t0 = 2.75 + g * 0.05
		f.pry_t1 = f.pry_t0 + 0.2
		f.fall_t0 = f.pry_t1
		f.fall_t1 = f.fall_t0 + 0.45
		f.pry_ang = 0.35
	var cup := _piece(0.78 * PI, PI, 0.0, TAU, 3, 10)
	cup.lone = true
	cup.az = _phi_cam + PI * 0.8
	cup.pry_t0 = 2.9
	cup.pry_t1 = 3.05
	cup.fall_t0 = 3.05
	cup.fall_t1 = 3.5
	cup.pry_ang = 0.2
	# the ring of pips (the egg-tooth), tapped one after another with rests between bursts
	var holes := 10
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.10, 0.06)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in holes:
		var ph := _phi_cam - deg_to_rad(125.0) + deg_to_rad(250.0) * float(i) / (holes - 1)
		var p := _surf(0.46 * PI, ph)
		var sm := SphereMesh.new()
		var rr := 0.012 + 0.05 * _ay * 0.35
		sm.radius = rr
		sm.height = rr * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		var m := MeshInstance3D.new()
		m.mesh = sm
		m.material_override = dark
		m.position = _e + p * 1.005
		m.scale = Vector3(1.0, 0.7, 1.0)
		m.visible = false
		_root.add_child(m)
		var ti := 0.4 + i * 0.14 + (0.2 if i >= 4 else 0.0) + (0.3 if i >= 7 else 0.0)
		_holes.append({"node": m, "t": ti})
		_taps.append(ti)

func _cracks_from(dir: Vector3, n: int, t0: float, t1: float) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.2, 0.13, 0.07)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ph_c := atan2(dir.x, dir.z)
	for k in n:
		var ph := ph_c + (k - (n - 1) * 0.5) * 0.45
		var th := 0.22 + 0.1 * k
		var prev := _surf(th, ph)
		for s in 7:
			th += 0.16 + 0.04 * _rng.randf()
			ph += _rng.randf_range(-0.12, 0.12)
			var cur := _surf(th, ph)
			_segment(prev, cur, t0 + (t1 - t0) * (float(k) / n * 0.7 + float(s) / 7.0 * 0.5), dark)
			prev = cur

func _seam(ph: float, t0: float, t1: float) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.2, 0.13, 0.07)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var prev := _surf(0.05, ph)
	var n := 9
	for s in n:
		var th := 0.05 + (PI - 0.1) * float(s + 1) / n
		var cur := _surf(th, ph + _rng.randf_range(-0.05, 0.05) * (1 if s < n - 1 else 0))
		_segment(prev, cur, lerpf(t0, t1, float(s) / n), dark)
		prev = cur

func _segment(a: Vector3, b: Vector3, t: float, mat: Material) -> void:
	var len := a.distance_to(b)
	if len < 0.001:
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.008 + 0.012 * _ay, 0.008 + 0.012 * _ay, len)
	var m := MeshInstance3D.new()
	m.mesh = bm
	m.material_override = mat
	m.transform = Transform3D(Basis.looking_at(b - a, UP), _e + (a + b) * 0.5 * 1.006)
	m.visible = false
	_root.add_child(m)
	_cracks.append({"node": m, "t": t})

func _particles(n: int, life: float, speed: float, size: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = UP
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.3
	if col.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.mesh = m
	return p

## A thin glossy overlay on the creature's meshes while it is wet (removed again at the end). Not on the shell, not saved.
func _build_wet(body: Node) -> void:
	if version == "peck" or body == null:
		return
	_wet = StandardMaterial3D.new()
	_wet.albedo_color = Color(0.75, 0.85, 0.8, 0.0)
	_wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet.roughness = 0.08
	_wet.metallic_specular = 1.0
	_wet.metallic = 0.0
	_wet.clearcoat_enabled = true
	_collect_meshes(body)
	for m in _wet_meshes:
		(m as MeshInstance3D).material_overlay = _wet

func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		_wet_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)

# ---------------------------------------------------------------- the creature's pose

## Key rows: t, kx, ky, kz, roll deg, nose-up deg, yaw deg, curl (1 = box centre at the egg centre), ox, oy, oz (fractions of the egg
## semi-axes), wet 0..1. Eased between rows; the last row is the identity.
func _keys() -> Array:
	var k := _k0
	match version:
		"wriggle":
			return [
				[0.0, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.9],
				[1.2, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.9],
				[1.6, 0.50, 0.58, 0.72, 0, 8, 0, 1.0, 0, 0, 0.18, 0.9],
				[1.95, 0.55, 0.62, 0.85, 0, 14, 0, 0.8, 0, 0.0, 0.30, 0.9],
				[2.35, 0.68, 0.72, 1.02, 0, 6, 0, 0.4, 0, 0.0, 0.2, 0.8],
				[2.7, 0.92, 0.84, 1.05, 0, 0, 0, 0.1, 0, 0, 0.05, 0.5],
				[3.0, 1.05, 0.94, 1.0, 0, 0, 0, 0.0, 0, 0, 0, 0.25],
				[3.35, 1.0, 1.0, 1.0, 0, 0, 0, 0.0, 0, 0, 0, 0.0],
				[DURATION, 1, 1, 1, 0, 0, 0, 0.0, 0, 0, 0, 0.0]]
		"burst":
			return [
				[0.0, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.8],
				[1.45, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.8],
				[1.75, 0.72, 0.76, 0.76, 68, 0, 0, 0.6, 0.2, 0.3, 0, 0.8],
				[2.05, 0.9, 0.82, 0.9, 86, 0, 12, 0.2, 0.3, 0.0, 0.1, 0.7],
				[2.35, 1.0, 0.86, 1.0, 76, 0, 16, 0.0, 0.1, 0, 0.0, 0.5],
				[2.75, 1.04, 1.06, 1.0, -10, 0, 0, 0.0, 0, 0, 0, 0.3],
				[3.05, 0.98, 0.98, 1.0, 5, 0, 0, 0.0, 0, 0, 0, 0.1],
				[3.35, 1.0, 1.0, 1.0, 0, 0, 0, 0.0, 0, 0, 0, 0.0],
				[DURATION, 1, 1, 1, 0, 0, 0, 0.0, 0, 0, 0, 0.0]]
		_:
			return [
				[0.0, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.0],
				[2.15, k, k, k, 0, 0, 0, 1.0, 0, 0, 0, 0.0],
				[2.6, 0.6, 0.68, 0.66, 0, 22, 0, 0.8, 0, 0.18, 0.1, 0.0],
				[3.0, 0.86, 0.9, 0.95, 0, 8, 0, 0.35, 0, 0.05, 0.0, 0.0],
				[3.25, 1.0, 1.0, 1.0, 0, 0, 0, 0.0, 0, 0, 0, 0.0],
				[DURATION, 1, 1, 1, 0, 0, 0, 0.0, 0, 0, 0, 0.0]]

func _row(tt: float) -> Array:
	var keys := _keys()
	if tt <= keys[0][0]:
		return keys[0].slice(1)
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if tt <= b[0]:
			var u := _ss(0.0, 1.0, (tt - a[0]) / maxf(b[0] - a[0], 0.0001))
			var out: Array = []
			for j in range(1, a.size()):
				out.append(lerpf(float(a[j]), float(b[j]), u))
			return out
	return keys[keys.size() - 1].slice(1)

func _apply_pose(tt: float) -> void:
	var r := _row(tt)
	var kv := Vector3(r[0], r[1], r[2])
	var roll := deg_to_rad(r[3])
	var nose := deg_to_rad(r[4])
	var yaw := deg_to_rad(r[5])
	var cur: float = r[6]
	var off := Vector3(r[7] * _ax, r[8] * _ay, r[9] * _az)
	var wet: float = r[10]
	var env_shake := 0.0
	var extra_roll := 0.0
	var extra_yaw := 0.0
	var extra_z := 0.0
	var extra_nose := 0.0
	match version:
		"wriggle":
			var w := _ss(1.5, 1.7, tt) * (1.0 - _ss(2.55, 2.8, tt))        # the wriggle: yaw and roll alternate as it squeezes
			extra_yaw = sin(tt * 13.0) * 0.2 * w
			extra_roll = sin(tt * 10.0 + 1.0) * 0.14 * w
			extra_z = sin(tt * 9.0) * 0.04 * _az * w
			env_shake = _ss(2.75, 2.85, tt) * (1.0 - _ss(3.1, 3.45, tt))
		"burst":
			var kk := _ss(1.0, 1.45, tt) * (1.0 - _ss(1.45, 1.5, tt))        # it kicks inside just before the split
			extra_nose = sin(tt * 30.0) * 0.07 * kk
			extra_roll = sin(tt * 21.0) * 0.06 * kk
			var st := _ss(2.7, 2.85, tt) * (1.0 - _ss(2.9, 3.5, tt))         # the stumble after it rights itself
			extra_roll += sin((tt - 2.7) * 15.0) * 0.14 * st
			extra_yaw += sin((tt - 2.7) * 11.0) * 0.1 * st
			env_shake = _ss(3.0, 3.1, tt) * (1.0 - _ss(3.15, 3.5, tt)) * 0.4
		_:
			var tap := 0.0
			for ti in _taps:
				tap += sin(PI * clampf((tt - ti) / 0.12, 0.0, 1.0))
			kv *= 1.0 + 0.012 * tap
			var st := _ss(2.9, 3.0, tt) * clampf((DURATION - tt) / 0.6, 0.0, 1.0)   # first wobbling steps, dying out at the end
			extra_roll = sin((tt - 2.9) * 12.0) * 0.17 * st
			extra_z = sin((tt - 2.9) * 12.0 + 1.2) * 0.1 * _az * st
			extra_nose = sin((tt - 2.9) * 24.0) * 0.05 * st
			extra_yaw = sin((tt - 2.9) * 6.0) * 0.09 * st
	if env_shake > 0.0:                  # shaking itself dry: fast yaw/roll that dies out
		extra_yaw += sin(tt * 36.0) * 0.2 * env_shake
		extra_roll += sin(tt * 27.0) * 0.06 * env_shake
	var rot := Basis(UP, yaw + extra_yaw) * Basis(Vector3(0, 0, 1), roll + extra_roll) * Basis(Vector3(1, 0, 0), -(nose + extra_nose))
	var bas := rot * Basis.from_scale(kv)
	var d := (_e - _c) * cur + off + Vector3(0, 0, extra_z)
	var origin := _c + d - bas * _c
	# never below the ground it stood on: lift by what the tilted, shrunken box would sink
	var min_y := 1e9
	for i in 8:
		var corner := _aabb.position + Vector3(_aabb.size.x * (i & 1), _aabb.size.y * ((i >> 1) & 1), _aabb.size.z * ((i >> 2) & 1))
		min_y = minf(min_y, (bas * corner + origin).y)
	origin.y += maxf(0.0, _aabb.position.y - min_y)
	host.transform = rest * Transform3D(bas, origin)
	if _wet != null:
		_wet.albedo_color.a = 0.22 * wet
	if tt >= DURATION:
		host.transform = rest

# ---------------------------------------------------------------- the shell

func _ground_dy(local: Vector3) -> float:
	if Game.data == null:
		return 0.0
	var w := rest * local
	return Game.visual_ground(w.x, w.z) - rest.origin.y

func _rest_of(p: Dictionary) -> void:
	if p.has("rest_pos"):
		return
	var n: Vector3 = p.n
	var want := Vector3(0, -1, 0) if p.bowl else UP
	var q := Quaternion(n, want) if absf(n.dot(want) + 1.0) > 0.001 else Quaternion(Vector3(1, 0, 0), PI)
	var yaw := _rng.randf_range(0, TAU)
	var rb := Basis(UP, yaw) * Basis(q)
	var miny := 1e9
	var ext := 0.0
	for v in p.verts:
		var w: Vector3 = rb * v
		miny = minf(miny, w.y)
		ext = maxf(ext, Vector2(w.x, w.z).length())
	var az: float = p.az if not is_nan(p.az) else p.ph
	var dir := Vector3(sin(az), 0, cos(az))
	if p.bowl:
		dir = Vector3(sign(dir.x), 0, 0)
		ext = _ay * 1.15
	var rad := Vector2(_fx * dir.x, _fz * dir.z).length() if not p.bowl else _fx * 1.0
	var spot := dir * (rad + ext * (1.0 if not p.lone else 0.9) + 0.04)
	var dy := _ground_dy(Vector3(spot.x, 0, spot.z))
	p["rest_pos"] = Vector3(spot.x, dy - miny + 0.004, spot.z)
	p["rest_basis"] = rb

func _step_pieces(tt: float) -> void:
	for p in _pieces:
		_rest_of(p)
		var node: Node3D = p.node
		var closed: Vector3 = p.p0
		var pos := closed
		var bas := Basis()
		var nn: Vector3 = p.n
		var hinge: Vector3 = p.hinge
		var hd := Vector3(hinge.x - _e.x, 0, hinge.z - _e.z)
		hd = hd.normalized() if hd.length() > 0.001 else Vector3(0, 0, 1)
		var axis := UP.cross(hd).normalized()
		if p.bowl:
			axis = Vector3(0, 0, 1) if (p.az as float) < 0.0 else Vector3(0, 0, -1)
			axis = Vector3(0, 0, -1) if sin(p.az as float) > 0.0 else Vector3(0, 0, 1)
		var pry_rot := Basis(axis, p.pry_ang)
		var pry_pos: Vector3 = hinge + pry_rot * (closed - hinge) + nn * 0.02 * _ay + Vector3(0, p.pry_lift, 0)
		if p.lone and not p.bowl:
			pry_pos += Vector3(0, 0.08 * _ay, 0)
		if tt >= p.pry_t0:
			var u := _eo((tt - p.pry_t0) / maxf(p.pry_t1 - p.pry_t0, 0.01))
			pos = closed.lerp(pry_pos, u)
			bas = Basis().slerp(pry_rot, u)
			if tt < p.fall_t0:          # a loosened piece trembles
				pos += Vector3(0, sin(tt * 40.0 + p.ph * 5.0), 0) * 0.004 * _ay
		if tt >= p.fall_t0:
			var u2 := clampf((tt - p.fall_t0) / maxf(p.fall_t1 - p.fall_t0, 0.01), 0.0, 1.0)
			var rp: Vector3 = p.rest_pos
			var hz := Vector2(pry_pos.x, pry_pos.z).lerp(Vector2(rp.x, rp.z), _eo(u2))
			var y := lerpf(pry_pos.y, rp.y, u2 * u2) + 0.12 * _ay * sin(PI * u2) * (1.0 - u2)
			pos = Vector3(hz.x, y, hz.y)
			bas = pry_rot.slerp(p.rest_basis, _eo(u2 * 1.2))
		node.position = pos
		node.basis = bas
		if tt >= p.fall_t1 and p.has("rest_pos"):
			node.position = p.rest_pos
			node.basis = p.rest_basis

# ---------------------------------------------------------------- per frame

func step(tt: float) -> void:
	if not _hold_set:
		host.set_meta(&"hatch_hold", true)
		_hold_set = true
	tt = minf(tt, DURATION)
	_apply_pose(tt)
	_step_pieces(tt)
	for c in _cracks:
		c.node.visible = tt >= c.t and tt < _crack_end()
	for h in _holes:
		h.node.visible = tt >= h.t
	# the egg: rocks, shakes and bulges before it opens
	var sh := Basis()
	var sc := Vector3.ONE
	match version:
		"wriggle":
			if tt > 0.45 and tt < t_open:
				var u := (tt - 0.45) / (t_open - 0.45)
				sh = Basis(Vector3(0, 0, 1), sin(tt * 17.0) * 0.03 * u) * Basis(Vector3(1, 0, 0), sin(tt * 13.0 + 1.0) * 0.025 * u)
		"burst":
			if tt > 0.4 and tt < t_open:
				var u := (tt - 0.4) / (t_open - 0.4)
				var ph := fmod(tt - 0.4, 0.55) / 0.55
				var amp := 0.05 + 0.17 * u
				sh = Basis(Vector3(0, 0, 1), amp * sin(ph * TAU * 2.0) * (1.0 - _ss(0.55, 0.85, ph)))
				if tt > 1.05:
					var b := _ss(1.05, 1.45, tt)
					sc = Vector3(1.0 + 0.07 * b, 1.0 + 0.04 * b, 1.0 + 0.07 * b)
				_mat.emission_energy_multiplier = _ss(0.9, 1.45, tt) * 1.0
		_:
			var tap := 0.0
			for ti in _taps:
				tap += sin(PI * clampf((tt - ti) / 0.12, 0.0, 1.0))
			sh = Basis(Vector3(0, 0, 1), 0.012 * tap * (1.0 if int(tt * 7.0) % 2 == 0 else -1.0))
			if tt > 1.95 and tt < 2.1:                      # the rest, then two slow rocks before the cap goes
				sh = Basis(Vector3(0, 0, 1), sin((tt - 1.95) / 0.15 * PI) * 0.05)
	if tt >= t_open and version == "burst":
		_mat.emission_energy_multiplier = 0.0
	# the egg rocks about its foot (the root sits on the ground)
	_root.transform = Transform3D(rest.basis * sh * Basis.from_scale(sc), rest.origin)
	if tt >= t_open and (version == "wriggle" or version == "burst") and not _dust_fired:
		_dust_fired = true
		_dust.restart()
		_dust.emitting = true
	if version == "peck" and tt >= 2.15 and not _dust_fired:
		_dust_fired = true
		_dust.restart()
		_dust.emitting = true
	var drop_t := 2.8 if version == "wriggle" else 3.0
	if version != "peck" and tt >= drop_t and not _drops_fired:
		_drops_fired = true
		_drops.restart()
		_drops.emitting = true

func _crack_end() -> float:
	return t_open + 0.35 if version != "burst" else t_open + 0.05

func finish() -> void:
	if host != null and is_instance_valid(host):
		host.transform = rest
		host.remove_meta(&"hatch_hold") if host.has_meta(&"hatch_hold") else null
	for m in _wet_meshes:
		if is_instance_valid(m):
			(m as MeshInstance3D).material_overlay = null
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
