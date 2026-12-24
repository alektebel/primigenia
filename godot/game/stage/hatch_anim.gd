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
const NestArt := preload("res://game/island/nest_art.gd")
const CLUTCH_CLEAR := 0.55             # m from the middle of the clutch to its edge (nest_art.gd CLUTCH_GAP + half an egg)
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
var _dust2_fired := false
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
## Round 2 (docs/briefs/hatch-anim-2.md): the peck version moves the REAL rig. The host keeps running its driver; the driver calls
## apply_pose() (meta `hatch_pose`, 4 lines in actor_driver.gd, the pattern of actions/dig_anim.gd) after the action layer, so the body
## is folded in the egg (sitting up, legs tucked, head down on the chest) and unfolds limb by limb into the controller's own standing pose.
## The creature is never scaled: the egg is fitted around the folded rig (measured), the hatchling keeps its size all along.
var posed := false
var _xf := Transform3D.IDENTITY        # egg frame -> world. The peck egg LIES along the creature's length (blunt end forward, the lid), local +y = forward
var _lie := Basis()
var _fs := -1.0                        # which end is blunt: -1 the top pole (the old upright eggs), +1 the pole at local +y
var ctr := Vector3.ZERO                # egg centre (x, z) in the rest frame
var _tt := 0.0
var _last_t := -1.0
var fit_updates := 0                   # driver updates spent measuring the fold (a twin that never hatched repeats them in the tests)
var _fold_dy := 0.0                    # lift that puts the lowest joint of the folded rig on the floor
var _hip_off := []
var _hips_sig := -1
var _front := []
var _rank := []                        # per leg: 0 = unfolds first .. 1 = last
var _nest_at := Vector2.ZERO
var _nest_k := 0.0
var _mat_in: StandardMaterial3D
var _has_nest := false
const FOLD_PITCH := 0.12               # rad, the sitting-up curl (nose up)
## Round 3 (docs/briefs/hatch-anim-3.md): the lying egg is a bowl plus a small lid; the camera is one steady three-quarter front view; the
## hatchling starts `stride` behind its rest spot, takes one real step with every foot (tripod/diagonal groups) and ends ON the rest pose.
const T_DONE := 4.6                    # after this the pose is the controller's own, untouched
const T_RIM := 2.4
const T_HAUL := 2.55
const T_STAND := 3.2
const T_WALK := 3.65                   # the first stride starts (group A feet, then group B, the body moves forward under them)
const RIM_TH := 0.46 * PI              # upright / unposed egg
const LID_TH := 0.15 * PI              # lying egg: the lid, one piece, a third of the egg's length across at most
const FLANK_TH := 0.33 * PI            # lying egg: the front edge of the first flank band (where the forelegs hook)
const T_FLANK := 1.8                   # the upper flank pieces start to open (round 4: was 2.14-2.52)
const T_OUT := 3.1                     # the lower shell (the bowl) splits and crumbles once the body is out
const LYING_BANDS := [[0.15, 0.33, 6], [0.33, 0.5, 8], [0.5, 0.67, 8], [0.67, 0.84, 6]]   # th (x PI) and pieces around
var duration := DURATION               # the peck on the real rig runs longer (stride + the camera's way back)
var shift := Vector3.ZERO              # world offset of the start spot from the rest spot (behind it by one stride)
var stride := 0.0
var _grp := []                         # per leg: 0 / 1, the foot group that steps first / second
var dbg_feet := []                     # last apply_pose: foot targets and contact flags (for the tests)
var dbg_contact := []
var _dust2: CPUParticles3D
var dbg_drop := 0.0                    # the deepest dip of the body during the stride (m)
var _cam_side := 1.0
var chase_az := PI                     # azimuth (from the creature's front, +x side positive) of the island's chase camera
var land_az := -1.0                    # where the kept shell pieces land (round 3: away from both cameras)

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
	_fx = half.x + 0.06
	_fz = half.z + 0.06
	_has_nest = seq.island != null and seq.island.get("_nest") != null and seq.island.get("props") != null
	if _has_nest:
		_nest_at = seq.island.get("_nest")
		_nest_k = float(seq.island.get("props").nest_scale)
	posed = version == "peck" and _can_pose()
	if posed:
		duration = 5.4
		var lg: Array = host.driver.desc.get("legs", [])
		if not lg.is_empty():
			var sm := 0.0
			for l in lg:
				sm += float(l.upper) + float(l.lower)
			stride = clampf(0.5 * sm / lg.size(), 0.15, 0.30)       # 15-30 cm: about half a leg
			shift = -(rest.basis * Vector3(0, 0, 1)) * stride
		_fs = 1.0
		_lie = Basis(Vector3.RIGHT, PI / 2.0)
		_fit_fold()
		_e = Vector3.ZERO
		egg_h = 2.0 * _az
		_xf = Transform3D(rest.basis * _lie, rest.origin + rest.basis * Vector3(ctr.x, _az, ctr.z))
	else:
		_e = Vector3(0, _ay, 0)
		egg_h = 2.0 * _ay
	var fwd := rest.basis * Vector3(0, 0, 1)
	var right := rest.basis * Vector3(1, 0, 0)
	cam_dir = (fwd * 0.72 + right * 0.69).normalized()
	_phi_cam = atan2(0.69, 0.72)
	if posed:
		_pick_camera()
		_cam_side = 1.0 if sin(_phi_cam) >= 0.0 else -1.0
		var cv: Vector3 = rest.basis.inverse() * (seq.get("_cam_from").origin - rest.origin)      # where the island's chase camera stands
		chase_az = atan2(cv.x, cv.z) if Vector2(cv.x, cv.z).length() > 0.3 else PI
		var best := -1.0
		for i in 126:                      # the shell lands where it is far from BOTH cameras (the hatch view and the chase view it returns to)
			var az := -PI + float(i) * 0.05
			var sc := minf(absf(angle_difference(az, _phi_cam)), absf(angle_difference(az, chase_az)))
			if sc > best:
				best = sc
				land_az = az
	_root = Node3D.new()
	_root.name = "HatchEgg"
	seq.add_child(_root)
	_root.global_transform = _xf if posed else Transform3D(rest.basis, rest.origin + rest.basis * ctr)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.86, 0.80, 0.66)
	_mat.roughness = 0.72
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.72, 0.3)
	_mat.emission_energy_multiplier = 0.0
	_mat_in = StandardMaterial3D.new()
	_mat_in.albedo_color = Color(0.93, 0.80, 0.66)
	_mat_in.roughness = 0.95
	_mat_in.cull_mode = BaseMaterial3D.CULL_DISABLED
	if version == "peck":                  # lit like an egg, not flat grey: warm cream, speckled, a faint warm fill in the shade
		_mat.albedo_color = Color(0.74, 0.62, 0.42)
		_mat.albedo_texture = _speckle()
		_mat.uv1_triplanar = true
		_mat.uv1_scale = Vector3.ONE * (1.6 / maxf(_ay, 0.2))
		_mat.roughness = 0.8
		_mat.metallic_specular = 0.2
		_mat.emission_energy_multiplier = 0.06
		_mat_in.albedo_color = Color(0.80, 0.62, 0.48)
	match version:
		"wriggle":
			_build_wriggle()
		"burst":
			_build_burst()
		_:
			if posed:
				_build_peck_lying()
			else:
				_build_peck()
	_build_wet(body)
	_dust = _particles(14, 0.7, 1.3, 0.012 + 0.02 * _ay, Color(0.93, 0.89, 0.78))
	_root.add_child(_dust)
	_dust.position = Vector3(0, _ay * 1.5, 0)
	_dust2 = _particles(18, 0.6, 0.9, 0.012 + 0.02 * _ay, Color(0.86, 0.8, 0.66))
	_root.add_child(_dust2)
	_dust2.position = Vector3(0, 0, 0)
	_drops = _particles(26, 0.8, 2.4, 0.008 + 0.014 * _ay, Color(0.8, 0.9, 0.95, 0.7))
	_root.add_child(_drops)
	_drops.position = Vector3(0, _ay, 0)
	if not posed:
		_apply_pose(0.0)
	_step_pieces(0.0)

## The camera looks at the creature's face from the side (front, 45 degrees to a side), on the side where nobody stands: a sibling of the
## nest family in front of the lens would hide the hatch.
func _pick_camera() -> void:
	var others: Array = []
	var isl = seq.island
	if isl != null:
		for k in isl.hosts:
			var h = isl.hosts[k]
			if h != host and h is Node3D:
				others.append(h)
		var fam = isl.get("family")
		if fam != null and fam.get("sibs") != null:
			for sb in fam.sibs:
				if sb.host != null and is_instance_valid(sb.host):
					others.append(sb.host)
	var reach := maxf(4.0, egg_h * 3.3)
	var best := 1e9
	for deg in [45.0, -45.0, 65.0, -65.0, 25.0, -25.0, 90.0, -90.0]:
		var a := deg_to_rad(deg)
		var d := rest.basis * Vector3(sin(a), 0, cos(a))
		var pen := absf(deg - 45.0) / 90.0
		for o in others:
			var v: Vector3 = (o as Node3D).global_position - rest.origin
			v.y = 0.0
			if v.length() < reach * 1.5 and v.length() > 0.01 and v.normalized().dot(d) > 0.75:
				pen += 10.0 / (v.length() + 0.5)
		if pen < best:
			best = pen
			cam_dir = d
			_phi_cam = a

# ---------------------------------------------------------------- shell geometry

func _surf(th: float, ph: float) -> Vector3:
	var f := 1.0 + _fs * 0.10 * cos(th)     # an egg: one end blunt, the other narrower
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
	var thick := maxf(0.012, 0.05 * _ay) if version == "peck" else 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array = []
	var inner: Array = []
	var norms: Array = []
	for i in nl + 1:
		for j in nph + 1:
			var th := lerpf(th0, th1, float(i) / nl)
			var ph := lerpf(ph0, ph1, float(j) / nph)
			var p := _surf(th, ph)
			verts.append(p - cen_p)
			norms.append(_nrm(p))
			inner.append(p - cen_p - _nrm(p) * thick)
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
	var mesh: ArrayMesh = st.commit()
	if thick > 0.0:                        # the shell has a wall: a pale inner skin and edge strips (cracks were paper thin before)
		var s2 := SurfaceTool.new()
		s2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in verts.size():
			s2.set_normal(-(norms[q] as Vector3))
			s2.add_vertex(inner[q])
		for i in nl:
			for j in nph:
				var a := i * w + j
				s2.add_index(a)
				s2.add_index(a + w)
				s2.add_index(a + 1)
				s2.add_index(a + 1)
				s2.add_index(a + w)
				s2.add_index(a + w + 1)
		s2.set_material(_mat_in)
		s2.commit(mesh)
		var s3 := SurfaceTool.new()
		s3.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ring: Array = []
		for j in nph + 1:
			ring.append(j)
		for i in range(1, nl + 1):
			ring.append(i * w + nph)
		for j in range(nph - 1, -1, -1):
			ring.append(nl * w + j)
		for i in range(nl - 1, 0, -1):
			ring.append(i * w)
		for r in ring.size():
			var q0: int = ring[r]
			var q1: int = ring[(r + 1) % ring.size()]
			var nrm := ((verts[q1] as Vector3) - (verts[q0] as Vector3)).cross(norms[q0] as Vector3).normalized()
			for v in [verts[q0], verts[q1], inner[q1], verts[q0], inner[q1], inner[q0]]:
				s3.set_normal(nrm)
				s3.add_vertex(v)
		s3.set_material(_mat_in)
		s3.commit(mesh)
		verts.append_array(inner)           # a piece lying down rests on its inner skin as well
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mesh.surface_set_material(0, _mat)
	_root.add_child(mi)
	var n := _nrm(cen_p)
	mi.position = _e + cen_p
	var d := {"node": mi, "p0": _e + cen_p, "n": n, "verts": verts, "th0": th0, "th1": th1, "ph0": ph0, "ph1": ph1, "ph": (ph0 + ph1) * 0.5,
		"pry_t0": 99.0, "pry_t1": 99.0, "fall_t0": 99.0, "fall_t1": 99.0, "pry_ang": 0.4, "pry_lift": 0.0,
		"hinge": _e + _surf(th1, (ph0 + ph1) * 0.5), "bowl": false, "az": NAN, "lone": false,
		"mode": "away", "crumble": 99.0, "keep": false}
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
	# cap above the pip ring (it lands on the side away from the camera), five flanks that crumble outward from the front, a four-part base
	for g in 4:                            # the lid cracks into four petals that open and fall (a one-piece lid was a huge slab on the island)
		var pc := _piece(0.0, RIM_TH, deg_to_rad(g * 90.0 + 45.0), deg_to_rad(g * 90.0 + 135.0), 5, 4)
		pc.pry_t0 = 2.1 + 0.04 * g
		pc.pry_t1 = pc.pry_t0 + 0.3
		pc.fall_t0 = pc.pry_t1
		pc.fall_t1 = pc.fall_t0 + 0.55
		pc.pry_ang = 0.75
	for g in 5:
		var ph0 := deg_to_rad(g * 72.0 - 36.0)
		var f := _piece(RIM_TH, 0.78 * PI, ph0, ph0 + deg_to_rad(72.0), 3, 4)
		f.pry_t0 = T_HAUL + 0.3 * float(g) / 4.0         # the flanks go one after another around the ring
		f.pry_t1 = f.pry_t0 + 0.2
		f.fall_t0 = f.pry_t1
		f.fall_t1 = f.fall_t0 + 0.45
		f.pry_ang = 0.45
	for g in 4:
		var ph0 := deg_to_rad(g * 90.0 - 45.0)
		var c := _piece(0.78 * PI, 0.97 * PI, ph0, ph0 + deg_to_rad(90.0), 2, 4)
		c.pry_t0 = 2.7 + 0.04 * g
		c.pry_t1 = c.pry_t0 + 0.2
		c.fall_t0 = c.pry_t1
		c.fall_t1 = c.fall_t0 + 0.4
		c.pry_ang = 0.3
	# the ring of pips (the egg-tooth), tapped one after another with rests between bursts
	var holes := 10
	var ph_c := atan2(0.9 * sin(_phi_cam), -0.45)      # the ring of pips faces the camera: up and to its side (local +z is down)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.10, 0.06)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in holes:
		var ph := ph_c - deg_to_rad(125.0) + deg_to_rad(250.0) * float(i) / (holes - 1)
		var p := _surf(RIM_TH, ph)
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

## The lying egg, round 3: a small lid (one piece), flank pieces in bands that fall away from the camera, and a lower shell (the bowl) that
## stays whole until the body is out and then splits low and crumbles. Every piece is at most a third of the egg's length. Only the lid and
## four far-side flank pieces are left on the straw at the end, none on the camera's side or behind the creature.
func _build_peck_lying() -> void:
	t_open = T_FLANK + 0.05
	var cs := _cam_side
	var lid := _piece(0.0, LID_TH, 0.0, TAU, 4, 12)
	lid.pry_t0 = T_FLANK
	lid.pry_t1 = T_FLANK + 0.25
	lid.fall_t0 = T_FLANK + 0.25
	lid.fall_t1 = T_FLANK + 0.8
	lid.pry_ang = 0.9
	lid.keep = true
	lid.az = land_az - 0.8                # the lid lands beside the kept pieces
	var keep_az := [land_az - 0.45, land_az - 0.15, land_az + 0.15, land_az + 0.45]
	var ki := 0
	var starts := [T_FLANK, T_FLANK + 0.05, T_FLANK + 0.1, T_FLANK + 0.15]   # round 4: the whole upper shell is open and falling by 2.5 s
	var k := 0
	for bi in LYING_BANDS.size():
		var b: Array = LYING_BANDS[bi]
		var n: int = int(b[2])
		for g in n:
			var cen := (30.0 + 60.0 * g) if n == 6 else 45.0 * g
			var half := 180.0 / n
			var q := wrapf(cen, -180.0, 180.0)
			var ph0 := deg_to_rad(cen - half)
			var pc := _piece(float(b[0]) * PI, float(b[1]) * PI, ph0, ph0 + deg_to_rad(2.0 * half), 3, 4)
			var tb: float = starts[bi]
			k += 1
			if absf(q) < 70.0:                              # the bowl: whole until the body is out, then it tilts out, drops and crumbles
				pc.mode = "drop"
				pc.pry_t0 = T_OUT + 0.03 * bi - (0.4 if bi == 3 else 0.0)      # the tail end goes first: the tail lifts out of it
				pc.pry_t1 = pc.pry_t0 + 0.25
				pc.fall_t0 = pc.pry_t1
				pc.fall_t1 = pc.fall_t0 + 0.4
				pc.pry_ang = 0.3
			elif cs * q > 0.0 and absf(q) < 157.0:         # the camera's side: opens early and drops straight down, crumbling (never lies in front)
				pc.mode = "drop"
				pc.pry_t0 = tb - 0.1 + 0.01 * g
				pc.pry_t1 = pc.pry_t0 + 0.08
				pc.fall_t0 = pc.pry_t1
				pc.fall_t1 = pc.fall_t0 + 0.22
				pc.pry_ang = 0.12             # the petals barely tilt: a wide swing towards the lens fills the frame
			else:                                           # the far side and the top: falls away from the camera
				pc.pry_t0 = tb + 0.01 * g
				pc.pry_t1 = pc.pry_t0 + 0.1
				pc.fall_t0 = pc.pry_t1
				pc.fall_t1 = pc.fall_t0 + 0.3
				pc.pry_ang = 0.45
				pc.az = land_az + (float(k % 5) - 2.0) * 0.3
				if (bi == 1 or bi == 2) and (absf(cs * q + 90.0) < 1.0 or absf(cs * q + 135.0) < 1.0) and ki < 4:
					pc.keep = true
					pc.az = keep_az[ki]
					ki += 1
				else:                                           # round 4: what is not kept drops straight down and crumbles, nothing tumbles past the lens
					pc.mode = "drop"
					pc.pry_t1 = pc.pry_t0 + 0.08
					pc.fall_t0 = pc.pry_t1
					pc.fall_t1 = pc.fall_t0 + 0.22
					pc.pry_ang = 0.12             # the petals barely tilt: a wide swing towards the lens fills the frame
	# the rear cap: part of the bowl
	var rc := _piece(0.84 * PI, PI, 0.0, TAU, 2, 10)
	rc.mode = "drop"
	rc.pry_t0 = T_FLANK + 0.2
	rc.pry_t1 = rc.pry_t0 + 0.25
	rc.fall_t0 = rc.pry_t1
	rc.fall_t1 = rc.fall_t0 + 0.4
	rc.pry_ang = 0.3
	# the ring of pips (the egg-tooth) round the lid's rim, tapped one after another with rests between bursts
	var holes := 10
	var ph_c := atan2(0.9 * sin(_phi_cam), -0.45)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.10, 0.06)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in holes:
		var ph := ph_c - deg_to_rad(125.0) + deg_to_rad(250.0) * float(i) / (holes - 1)
		var p := _surf(LID_TH, ph)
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
		var ti := (0.4 + i * 0.14 + (0.2 if i >= 4 else 0.0) + (0.3 if i >= 7 else 0.0)) * 0.76     # round 4: the taps end at 1.65 s, the lid goes at 1.8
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
	var wd := (0.008 + 0.012 * _ay) * (2.0 if version == "peck" else 1.0)
	bm.size = Vector3(wd, wd, len)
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

# ---------------------------------------------------------------- the folded rig (peck, round 2)

func _can_pose() -> bool:
	var drv = host.get("driver")
	if drv == null or host.get("body") == null or not host.has_method("update"):
		return false
	if drv.get("controller") == null or drv.get("adapter") == null or bool(drv.get("is_placeholder")):
		return false
	return not (drv.get("desc") as Dictionary).has("radial")

func _speckle() -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGB8)
	im.fill(Color(1, 1, 1))
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 150:
		var c := Vector2i(r.randi_range(0, 63), r.randi_range(0, 63))
		var col := Color(0.52, 0.36, 0.24) if r.randf() < 0.6 else Color(0.74, 0.66, 0.52)
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			im.set_pixelv(Vector2i((c.x + d.x) % 64, (c.y + d.y) % 64), col)
	return ImageTexture.create_from_image(im)

func _drive(dt: float) -> void:
	if _last_t < 0.0:
		fit_updates += 1
	host.call("update", dt, {"pos": rest.origin, "yaw": atan2(rest.basis.z.x, rest.basis.z.z), "speed": 0.0, "vel": Vector3.ZERO}, {})

## Round 4: the creature's box (every joint, world space) for the camera to frame.
func creature_box() -> AABB:
	var pts := joint_points()
	var bb := AABB(pts[0], Vector3.ZERO)
	for q in pts:
		bb = bb.expand(q)
	return bb

## Every joint of the rig in world space: skeleton bones, knees, ankles, hips.
func joint_points() -> Array:
	var out := []
	var b: Node3D = host.get("body")
	var sk: Skeleton3D = b.get("skeleton")
	if sk != null:
		for i in sk.get_bone_count():
			out.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	var T: Transform3D = b.global_transform
	for l in b.get("legs"):
		out.append(T * l.hip)
		out.append(T * l.knee)
		out.append(T * l.ankle)
	return out

## 1.0 on the shell surface, < 1 inside, for a point in world space (the shell is the egg ellipsoid with the narrower top).
func egg_norm(world: Vector3) -> float:
	var l: Vector3 = _xf.affine_inverse() * world
	var yr := l.y / _ay
	if absf(yr) >= 1.0:
		return 1.0 + absf(yr)
	var f := 1.0 + _fs * 0.10 * yr
	return sqrt(pow(l.x / (_ax * f), 2) + pow(l.z / (_az * f), 2) + yr * yr)

func _fit_fold() -> void:
	host.set_meta(&"hatch_pose", self)
	host.set_meta(&"hatch_hold", true)
	_hold_set = true
	_fold_dy = 0.0
	# every joint over the whole time the body is inside (the folded pose, each tap of the head, the push at the cap)
	var loc := []
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var tt := 0.0
	while tt < 2.12:
		_tt = tt
		for i in 3:
			_drive(1.0 / 30.0)
		for q in joint_points():
			var l: Vector3 = rest.basis.inverse() * ((q as Vector3) - rest.origin)
			loc.append(l)
			lo = lo.min(l)
			hi = hi.max(l)
		tt += 0.05 if tt > 0.3 else 0.4
	_tt = 0.0
	# The egg lies along the creature: semi-axes ax (width), ay (length, blunt end forward) and az (height). Its centre rests az above the floor.
	var pad := maxf(0.03, 0.22 * minf(_aabb.size.x, _aabb.size.y))
	ctr = Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.z + hi.z) * 0.5)
	_ax = maxf((hi.x - lo.x) * 0.5 + pad, 0.09)
	_az = maxf((hi.y - lo.y) * 0.5 + pad, 0.09)
	var zpad := maxf(pad, 0.2 * _aabb.size.z)         # snout and tail tip stand beyond the last bone
	_ay = maxf((hi.z - lo.z) * 0.5 + zpad, 1.25 * maxf(_ax, _az))
	var dy := 0.0
	for it in 80:                          # grow the egg, one axis at a time (the one the worst joint leans on), until every joint is inside
		_ax = maxf(_ax, 0.62 * _ay)        # an egg, not a sausage: never narrower than 0.62 of its length
		_az = maxf(_az, 0.62 * _ay)
		dy = _az - (lo.y + hi.y) * 0.5
		var worst := 0.0
		var axis := 1
		for l in loc:
			var u := Vector3((l as Vector3).x - ctr.x, (l as Vector3).y + dy - _az, (l as Vector3).z - ctr.z)      # u.y: height above the egg centre
			var yr := u.z / _ay
			var f := 1.0 + 0.10 * clampf(yr, -1.0, 1.0)
			var cxx: float = pow(u.x / (_ax * f), 2)
			var czz: float = pow(u.y / (_az * f), 2)
			var n: float = 9.0 if absf(yr) >= 1.0 else sqrt(cxx + czz + yr * yr)
			if n > worst:
				worst = n
				axis = 1 if (yr * yr > cxx + czz) else (0 if cxx > czz else 2)
		if worst <= 0.92:
			break
		var g := minf(worst / 0.9, 1.1)
		match axis:
			0:
				_ax *= g
			1:
				_ay *= g
			_:
				_az *= g
	_fold_dy = dy
	_tt = 0.0
	for i in 6:                            # back to the folded pose with its final lift, so the first frame is the egg with the curled body in it
		_drive(1.0 / 30.0)

func _legs_info(desc: Dictionary) -> void:
	var legs: Array = desc.get("legs", [])
	if _hips_sig == legs.size():
		return
	_hips_sig = legs.size()
	_front = []
	_rank = []
	_grp = []
	var zs := []
	for l in legs:
		zs.append(float((l.hip as Vector3).z))
	if legs.is_empty():
		return
	for j in legs.size():                  # diagonal pairs (4 legs), alternating sides (2), tripods (6): by the order along each side
		var ahead := 0
		for m in legs.size():
			if int(legs[m].side) == int(legs[j].side) and zs[m] > zs[j]:
				ahead += 1
		_grp.append((ahead + (1 if int(legs[j].side) < 0 else 0)) % 2)
	var zmax: float = zs.max()
	var zmin: float = zs.min()
	for j in legs.size():
		_rank.append(clampf((zmax - zs[j]) / maxf(zmax - zmin, 0.001), 0.0, 1.0) if zmax - zmin > 0.05 else float(j % 2) * 0.5)
	if legs.size() >= 4 and zmax - zmin > 0.05:
		for side in [1, -1]:
			var f := -1
			for j in legs.size():
				if int(legs[j].side) == side and (f < 0 or zs[j] > zs[f]):
					f = j
			if f >= 0:
				_front.append(f)

func _reach(p: Vector3, hip: Vector3, lj: float) -> Vector3:
	var d := p - hip
	var dl := d.length()
	if dl > 0.97 * lj:
		return hip + d / dl * (0.97 * lj)
	if dl < 0.42 * lj and dl > 1e-5:
		return hip + d / dl * (0.42 * lj)
	return p

## The rig pose while the hatch plays, called by actor_driver after the action layer (pattern of actions/dig_anim.gd): the folded body
## unfolds into `pose`, whatever the controller wrote. Past T_DONE it does nothing, so the last frame IS the controller's pose.
func apply_pose(pose: Dictionary, desc: Dictionary, ground: Callable, layer, dt: float, body) -> void:
	var tt := _tt
	if tt >= T_DONE or not pose.has("root") or not pose.has("feet") or desc.has("radial"):
		return
	_legs_info(desc)
	var legs: Array = desc.get("legs", [])
	if dbg_feet.size() != legs.size():
		dbg_feet.resize(legs.size())
		dbg_contact.resize(legs.size())
		dbg_feet.fill(Vector3.ZERO)
		dbg_contact.fill(false)
	var root0: Transform3D = pose.root
	if _hip_off.size() != legs.size():     # where the rig's hips really are (spine bend, girdle) minus the described ones, taken once
		_hip_off = []
		for j in legs.size():
			var off := Vector3.ZERO
			if body != null and j < desc.get("leg_ids", []).size():
				var rl = body.legs[desc.leg_ids[j]]
				off = (body.global_transform * (rl.hip as Vector3)) - root0 * (legs[j].hip as Vector3)
			_hip_off.append(off)
	var kb := 1.0 - _ss(T_HAUL, T_STAND, tt)
	var eo := 1.0 - kb
	var push := _ss(T_FLANK, T_FLANK + 0.3, tt) * (1.0 - _ss(2.45, 2.75, tt))
	var wob := _ss(2.95, 3.1, tt) * (1.0 - _ss(3.1, 3.5, tt))
	var shake := _ss(3.1, 3.2, tt) * (1.0 - _ss(3.3, T_DONE, tt))
	var o := root0.origin + shift_at(tt) + Vector3.UP * (_fold_dy * kb + 0.03 * _az * push)
	o.y -= 0.03 * _ay * wob * absf(sin(tt * 13.0))
	var yaw := sin(tt * 38.0) * 0.16 * shake
	var roll := sin((tt - 3.0) * 13.0) * 0.1 * wob
	var b := Basis(Vector3.UP, yaw) * root0.basis * Basis(Vector3.RIGHT, -FOLD_PITCH * kb) * Basis(Vector3.BACK, roll)
	var hips0 := PackedVector3Array()
	for j in legs.size():
		hips0.append(root0 * (legs[j].hip as Vector3) + (_hip_off[j] as Vector3))
	pose.root = Transform3D(b, o)
	var to_new: Transform3D = pose.root * root0.affine_inverse()
	var tg := []
	var hp := []
	for j in legs.size():
		var lj: float = float(legs[j].upper) + float(legs[j].lower)
		var hip: Vector3 = to_new * hips0[j]
		var cf: Vector3 = pose.feet[j]
		var is_front := j in _front
		var start: float = 2.85 if is_front else 2.85 + 0.25 * float(_rank[j])
		var u := _ss(start, start + 0.3, tt)
		var fold_f := hip - b.y * 0.5 * lj + b.z * lj * (0.18 if is_front else -0.1)
		var from := fold_f
		if is_front:
			var side := float(legs[j].side)
			var rim: Vector3 = _xf * (_surf(0.25 * PI, side * deg_to_rad(72.0)) * 1.02)         # the forelegs hook the bowl's rim, one each side
			from = fold_f.lerp(rim, _ss(T_RIM, T_RIM + 0.3, tt))
		from = _reach(from, hip, lj)
		var home := cf + shift
		var tgt := from.lerp(home, u)
		tgt.y += 0.45 * lj * sin(PI * u)
		var above: float = cf.y - float(ground.call(cf.x, cf.z))
		if u < 1.0:
			tgt.y = maxf(tgt.y, _surface(tgt.x, tgt.z) + above)
		# the first stride: this foot leaves its spot and lands one stride ahead, on the controller's own foot position
		var w0 := T_WALK + (0.0 if int(_grp[j]) == 0 else 0.42)
		var su := _ss(w0, w0 + 0.36, tt)
		if u >= 1.0 and su > 0.0:
			tgt = home.lerp(cf, su)
			tgt.y += 0.3 * lj * sin(PI * su)
		tg.append(tgt)
		hp.append(hip)
		var planted: bool = u >= 1.0 and (su <= 0.0 or su >= 1.0)
		pose.contact[j] = planted
		pose.swing_u[j] = 0.0 if planted else (su if u >= 1.0 else u)
		if j < dbg_feet.size():
			dbg_contact[j] = planted
	# during the stride the body moves forward over planted feet: it sinks as far as the longest leg needs (the knees bend) so no planted foot
	# is dragged by the leg's reach; the feet stay exactly where they are
	var drop := 0.0
	if tt >= T_WALK - 0.2:
		for j in legs.size():
			var lj2: float = float(legs[j].upper) + float(legs[j].lower)
			var d: Vector3 = (tg[j] as Vector3) - (hp[j] as Vector3)
			var hmax := sqrt(maxf(pow(0.95 * lj2, 2) - d.x * d.x - d.z * d.z, 0.0))
			drop = maxf(drop, -d.y - hmax)
	dbg_drop = maxf(dbg_drop, drop)
	if drop > 0.0:
		pose.root = Transform3D(b, o - Vector3.UP * drop)
	for j in legs.size():
		var lj3: float = float(legs[j].upper) + float(legs[j].lower)
		var ft: Vector3 = tg[j]
		if tt >= T_WALK - 0.2:
			ft = _reach(ft, (hp[j] as Vector3) - Vector3.UP * drop, lj3)
		pose.feet[j] = ft
		if j < dbg_feet.size():
			dbg_feet[j] = ft
	if layer != null and pose.has("act") and layer.map != null:        # neck and head: tuck, tap, push the cap, shake
		var tap := 0.0
		for ti in _taps:
			tap += sin(PI * clampf((tt - float(ti)) / 0.12, 0.0, 1.0))
		var total := 0.75 * kb - 0.5 * tap * kb - 1.0 * push + sin(tt * 30.0) * 0.25 * shake
		var hc: Array = layer.map.head_chain
		var arc: PackedFloat32Array = layer.map.head_arc
		var lim: PackedFloat32Array = layer.map.head_limit
		var wsum := 0.0
		for i in hc.size():
			wsum += 0.4 + 0.6 * (float(arc[i]) if i < arc.size() else 0.5)
		var dp = pose.act.bone_dp
		for i in hc.size():
			var bi: int = hc[i]
			var w := (0.4 + 0.6 * (float(arc[i]) if i < arc.size() else 0.5)) / maxf(wsum, 0.001)
			var add := total * w
			if i < lim.size():
				add = clampf(add, -float(lim[i]), float(lim[i]))
			dp[bi] = float(dp[bi]) + add
		pose.act.bone_dp = dp

## Where the hatchling is relative to its rest spot: one stride behind until the walk starts, on it when the walk is over.
func shift_at(tt: float) -> Vector3:
	return shift * (1.0 - _ss(T_WALK + 0.05, T_WALK + 0.8, tt))

## The nest bed under a world xz point: the terrain plus the same cross-section island_props.nest_point builds (straw lies on it).
func _surface(x: float, z: float) -> float:
	var g := rest.origin.y
	if Game.data != null:
		g = Game.visual_ground(x, z)
	if not _has_nest:
		return g
	var d := Vector2(x, z) - _nest_at
	var radius := Vector2(d.x, d.y / 0.82).length()
	var ang := atan2(d.y / 0.82, d.x)
	var rip := 0.04 * sin(5.0 * ang) + 0.022 * cos(9.0 * ang)
	var t := clampf(1.0 - absf(radius / _nest_k - 1.68 - rip) / 0.72, 0.0, 1.0)
	return g + 0.025 * _nest_k + smoothstep(0.0, 1.0, t) * 0.45 * _nest_k

## For the tests: the shell piece a point lies in (by its angles on the egg), or an empty dict.
func piece_at(world: Vector3) -> Dictionary:
	var l: Vector3 = _xf.affine_inverse() * world
	var yr := clampf(l.y / _ay, -1.0, 1.0)
	var th := acos(yr)
	var ph := fposmod(atan2(l.x, l.z), TAU)
	for pc in _pieces:
		if th >= pc.th0 and th <= pc.th1:
			var a0 := fposmod(float(pc.ph0), TAU)
			var span := float(pc.ph1) - float(pc.ph0)
			if span >= TAU - 0.01 or fposmod(ph - a0, TAU) <= span:
				return pc
	return {}

## For the tests: does a joint going p0 -> p1 at time tt cross a shell wall that is still standing?
func crosses_wall(tt: float, p0: Vector3, p1: Vector3) -> bool:
	var n0 := egg_norm(p0)
	var n1 := egg_norm(p1)
	if (n0 - 1.0) * (n1 - 1.0) >= 0.0:
		return false
	var pc := piece_at((p0 + p1) * 0.5)
	return not pc.is_empty() and tt < float(pc.pry_t0)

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

func _rest_of(p: Dictionary) -> void:
	if p.has("rest_pos"):
		return
	var n: Vector3 = p.n
	var want := Vector3(0, -1, 0) if p.bowl else UP
	var q := Quaternion(n, want) if absf(n.dot(want) + 1.0) > 0.001 else Quaternion(Vector3(1, 0, 0), PI)
	var yaw := _rng.randf_range(0, TAU)
	var rb := Basis(UP, yaw) * Basis(q)
	var ext := 0.0
	for v in p.verts:
		var w: Vector3 = rb * v
		ext = maxf(ext, Vector2(w.x, w.z).length())
	var az: float = p.az if not is_nan(p.az) else p.ph
	var dir := Vector3(sin(az), 0, cos(az))
	if p.bowl:
		dir = Vector3(sign(dir.x), 0, 0)
		ext = _ay * 1.3
	var rad := Vector2(_fx * dir.x, _fz * dir.z).length() if not p.bowl else _fx * 1.0
	var spot := dir * (rad + ext * (1.0 if not p.lone else 0.9) + 0.04) - Vector3(ctr.x, 0, ctr.z)
	# rests on the highest bed (straw) under any of its points, so nothing sinks into the nest
	var need := -1e9
	for v in p.verts:
		var w: Vector3 = rb * v
		var wp: Vector3 = rest * (ctr + spot + Vector3(w.x, 0, w.z))
		need = maxf(need, _surface(wp.x, wp.z) + 0.006 - rest.origin.y - w.y)
	p["rest_pos"] = Vector3(spot.x, need, spot.z)
	p["rest_basis"] = rb

## Where a piece of the lying egg ends: flat on the nest bed (outer face up), on the highest straw under any of its points, outside the
## creature's footprint on a ring. Stored in world space as p.rest_xf.
func _rest_of_lying(p: Dictionary) -> void:
	if p.has("rest_xf"):
		return
	var nw: Vector3 = _xf.basis * (p.n as Vector3)
	var q := Quaternion(nw, UP) if absf(nw.dot(UP) + 1.0) > 0.001 else Quaternion(Vector3(1, 0, 0), PI)
	var Rw := Basis(UP, _rng.randf_range(0, TAU)) * Basis(q) * _xf.basis
	var ext := 0.0
	for v in p.verts:
		var w: Vector3 = Rw * v
		ext = maxf(ext, Vector2(w.x, w.z).length())
	var az: float = p.az if not is_nan(p.az) else (atan2(nw.x, nw.z) if Vector2(nw.x, nw.z).length() > 0.3 else float(p.ph) * 1.7 + 1.0)
	az = wrapf(az, -PI, PI)
	if is_nan(p.az) and absf(az) > 2.0:      # nothing lands behind the creature: the chase camera looks from there
		az = signf(az) * 2.0
	var dir := Vector3(sin(az), 0, cos(az))
	var rad := Vector2(_fx * dir.x, _fz * dir.z).length()
	var spot := rest * (dir * (rad + ext * (1.0 if not p.lone else 0.9) + 0.04))
	if _has_nest and _nest_k > 0.0:            # no shell on the clutch (nest_art.gd): it lands to the side of it
		var eggs: Vector2 = _nest_at + NestArt.clutch_at(_nest_k)
		for i in 12:
			if Vector2(spot.x, spot.z).distance_to(eggs) > ext + CLUTCH_CLEAR:
				break
			az += 0.25 * (1.0 if az >= 0.0 else -1.0)
			dir = Vector3(sin(az), 0, cos(az))
			spot = rest * (dir * (Vector2(_fx * dir.x, _fz * dir.z).length() + ext + 0.04))
	var need := -1e9
	for v in p.verts:
		var w: Vector3 = Rw * v
		need = maxf(need, _surface(spot.x + w.x, spot.z + w.z) + 0.006 - w.y)
	p["rest_xf"] = Transform3D(Rw, Vector3(spot.x, need, spot.z))

func _step_pieces(tt: float) -> void:
	for p in _pieces:
		if posed:
			if p.mode == "away":
				_rest_of_lying(p)
		else:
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
		if tt >= p.fall_t0 and posed and p.mode == "drop":     # drops straight down where it is and crumbles away
			var u3 := clampf((tt - p.fall_t0) / maxf(p.fall_t1 - p.fall_t0, 0.01), 0.0, 1.0)
			var P3: Transform3D = _root.global_transform * Transform3D(pry_rot, pry_pos)
			var k3 := 1.0 - _ss(0.35, 1.0, u3)
			node.visible = k3 > 0.03
			node.global_transform = Transform3D(P3.basis.orthonormalized().scaled(Vector3.ONE * k3), P3.origin + Vector3(0, -0.5 * _az * u3 * u3, 0))
			continue
		if tt >= p.fall_t0 and posed:           # the lying egg: from the pried pose to the bed, in world space
			var u2 := clampf((tt - p.fall_t0) / maxf(p.fall_t1 - p.fall_t0, 0.01), 0.0, 1.0)
			var P: Transform3D = _root.global_transform * Transform3D(pry_rot, pry_pos)
			var R: Transform3D = p.rest_xf
			var hz := Vector2(P.origin.x, P.origin.z).lerp(Vector2(R.origin.x, R.origin.z), _eo(u2))
			var yy := lerpf(P.origin.y, R.origin.y, u2 * u2) + 0.12 * _az * sin(PI * u2) * (1.0 - u2)
			node.global_transform = Transform3D(P.basis.orthonormalized().slerp(R.basis, _eo(u2 * 1.2)), Vector3(hz.x, yy, hz.y))
			if u2 >= 1.0:
				node.global_transform = R
			if tt >= p.crumble:                 # what is not kept crumbles to dust on the far side
				var kc := 1.0 - _ss(0.0, 1.0, (tt - p.crumble) / 0.3)
				node.visible = kc > 0.03
				node.global_transform = Transform3D(node.global_transform.basis.orthonormalized().scaled(Vector3.ONE * kc), node.global_transform.origin)
			continue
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
	tt = minf(tt, duration)
	_tt = tt
	if posed:
		var dt := clampf(tt - _last_t, 0.0, 0.1) if _last_t >= 0.0 else 1.0 / 60.0
		_last_t = tt
		if dt > 0.0001 or tt >= duration:
			_drive(maxf(dt, 0.0001))
	else:
		_apply_pose(tt)
	_step_pieces(tt)
	for c in _cracks:
		c.node.visible = tt >= c.t and tt < _crack_end()
	for h in _holes:
		h.node.visible = tt >= h.t and (version != "peck" or tt < T_FLANK)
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
			sh = Basis(Vector3(1, 0, 0) if posed else Vector3(0, 0, 1), 0.012 * tap * (1.0 if int(tt * 7.0) % 2 == 0 else -1.0))
			if tt > T_FLANK - 0.15 and tt < T_FLANK:        # the rest, then a slow rock before the cap goes
				sh = Basis(Vector3(1, 0, 0) if posed else Vector3(0, 0, 1), sin((tt - (T_FLANK - 0.15)) / 0.15 * PI) * 0.05)
	if tt >= t_open and version == "burst":
		_mat.emission_energy_multiplier = 0.0
	# the egg rocks about its foot (the root sits on the ground)
	_root.transform = Transform3D(rest.basis * sh * _lie * Basis.from_scale(sc), _xf.origin if posed else rest.origin + rest.basis * ctr)
	if tt >= t_open and (version == "wriggle" or version == "burst") and not _dust_fired:
		_dust_fired = true
		_dust.restart()
		_dust.emitting = true
	if posed and tt >= T_OUT + 0.3 and not _dust2_fired:
		_dust2_fired = true
		_dust2.direction = Vector3(0, 0, -1)
		_dust2.position = Vector3(0, 0, _az * 0.7)
		_dust2.restart()
		_dust2.emitting = true
	if version == "peck" and tt >= t_open and not _dust_fired:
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
		host.remove_meta(&"hatch_pose") if host.has_meta(&"hatch_pose") else null
	for m in _wet_meshes:
		if is_instance_valid(m):
			(m as MeshInstance3D).material_overlay = null
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
