extends Node3D
## A73: "hatch from a new egg". After the nest editor applied a change (Evolve or a free repaint) the world reloads the new body; this
## short cinematic plays at the nest: the camera frames the spot, an egg sits there, wobbles, cracks (shell pieces, a few chips), the
## new creature stands up out of it (curled to standing, a small shake-off) and control returns. About 3.6 s; any key or click skips.
##
## Determinism: purely visual. The C state change (nest_edit / nest_apply) already happened exactly as before. The sim does not run
## while this plays: `stage.paused` stays true (the same pause the editor used), and the owner of this node releases it on `finished`.
## No random numbers from the sim: the shell pieces use a private RNG with a fixed seed.

signal finished
const SkipGate := preload("res://ui/skip_gate.gd")
const EditorFade := preload("res://game/stage/editor_fade.gd")
var gate = SkipGate.new()

## Dev option "hatch" (F10): which hatch plays. `current` is the A73 original and stays the default until the owner picks;
## wriggle / burst / peck are the candidates in hatch_anim.gd (brief docs/briefs/hatch-anim.md).
const VERSIONS := ["current", "wriggle", "burst", "peck"]
static var version := "current"

const DURATION := 3.6
const T_FRAME := 0.55          # camera arrives
const T_WOBBLE := 0.45         # egg starts to rock
const T_CRACK := 1.55          # cracks show and the egg shakes
const T_BURST := 2.15          # shell flies, the creature appears
const T_STAND := 0.75          # curled to standing
const T_SHAKE := 2.8           # shake-off starts
const T_BACK := 3.2            # camera eases back to the chase pose

var island: Node3D
var host: Node3D
var camera: Camera3D
var t := 0.0
var done := false
var skipped := false

var _egg: Node3D
var _egg_mesh: MeshInstance3D
var _egg_mat: StandardMaterial3D
var _cracks: Array = []
var _bowl: MeshInstance3D
var _pieces: Array = []          # {node, vel, spin, rest_y}
var _chips: CPUParticles3D
var _burst: CPUParticles3D
var _base: Vector3
var _egg_h := 0.8
var _cam_from: Transform3D
var _cam_fov := 48.0
var _focus: Vector3
var _dir := Vector3(0, 0, 1)
var _dist := 4.0
var _chase_was := true
var _fam: Node = null
var _fam_was := 0

func _anim_wanted() -> bool:
	return version != "current" and version in VERSIONS
var _burst_done := false
var _hint: Label
var _rng := RandomNumberGenerator.new()
var _anim                         # hatch_anim.gd when a candidate version plays
var _tb := T_BURST                # when the shell gives way (camera knock)

## `force` plays it even headless (tests); otherwise a headless run skips straight to `finished`.
func start(isl: Node3D, force := false) -> void:
	gate.begin()
	island = isl
	host = isl.hosts.get(0)
	camera = isl.camera
	if host == null or camera == null or (DisplayServer.get_name() == "headless" and not force):
		_finish.call_deferred()
		return
	_rng.seed = 73
	_base = host.global_position
	_base.y = Game.visual_ground(_base.x, _base.z) if Game.data != null else _base.y
	_egg_h = clampf(host.height() * 0.8, 0.45, 1.7)
	_cam_from = camera.global_transform
	_cam_fov = camera.fov
	_focus = _base + Vector3.UP * _egg_h * 0.55
	var away := Vector3(_cam_from.origin.x - _focus.x, 0.0, _cam_from.origin.z - _focus.z)
	_dir = away.normalized() if away.length() > 0.01 else Vector3(0, 0, 1)
	_dist = clampf(maxf(_egg_h, host.height()) * 3.3, 2.8, 10.0)
	_chase_was = island.chase_enabled
	_fam = island.get("family") if _anim_wanted() else null
	if _fam != null and _fam is Node:
		_fam_was = (_fam as Node).process_mode
		(_fam as Node).process_mode = Node.PROCESS_MODE_DISABLED        # the siblings stand still: none walks into the lens (restored when it ends)
	island.chase_enabled = false
	island.add_child(self)
	if version != "current" and version in VERSIONS:
		_anim = preload("res://game/stage/hatch_anim.gd").new()
		_anim.setup(self, host, version)
		_egg_h = _anim.egg_h
		_tb = _anim.t_open
		_focus = _base + Vector3.UP * maxf(_egg_h, host.height()) * 0.5
		_dir = _anim.cam_dir
		_dist = clampf(maxf(_egg_h, host.height()) * 3.3, 2.8, 10.0)
	else:
		_build_egg()
	_build_hint()

# --- the reward (docs/briefs/creator-fade-reward.md, A260): what was just earned is seen. When the body has a part it had not, the camera
# leaves the egg as the creature stands, closes in on that part from the side that shows it best, holds, and the play camera fades back.

const REWARD_IN := 0.25           # s, ease-out push in (AGENTS.md: <= 250 ms)
const REWARD_HOLD := 1.1          # s held at the end; the brief asks 1 s
const REWARD_SHARE := 0.12        # the part's width aims at this share of the frame height: 86 px of 720, twice the 40 px bar. Starting value (test_editor_fade.gd)
const REWARD_TALL := 0.55         # and it is never taller than this share of the frame
const REWARD_NEAR := 0.05          # m, the lens may come this close; the camera's near plane shrinks with it (put back at the end)
const REWARD_BODY := 0.6           # the lens stays this share of the creature's height away, so the creature is still in the picture...
const REWARD_LEAST := 0.078        # ...unless that leaves the part under this share of the frame width in pixels of height (56 of 720: 1.4 x the 40 px bar)
const REWARD_ELEVATIONS := [12.0, 30.0]      # degrees above the part; starting values
var reward_types: Array = []      # part types to show; empty: the hatch as before
var _reward := {}                 # the chosen view: {nodes, az, el, r}
var _reward_w := 0.0
var _reward_c := Vector3.ZERO
var _near_was := 0.0

## The types `now` has more of than `old`: kinds never worn before, or else one more of a kind. Empty with no old body.
static func new_parts(old: Dictionary, now: Dictionary) -> Array:
	if old.is_empty():
		return []
	var had := {}
	for p in old.get("parts", []):
		had[String(p.type)] = int(had.get(String(p.type), 0)) + 1
	var has := {}
	for p in now.get("parts", []):
		has[String(p.type)] = int(has.get(String(p.type), 0)) + 1
	var fresh: Array = has.keys().filter(func(t): return not had.has(t))
	if not fresh.is_empty():
		return fresh
	return has.keys().filter(func(t): return has[t] > had.get(t, 0))

func _meshes_of(n: Node, out: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		_meshes_of(c, out)

## Points of a part's meshes, each mesh with its own space, so that they follow the creature as it moves.
func _points(nodes: Array) -> Array:
	var out: Array = []
	for n in nodes:
		var list: Array = []
		_meshes_of(n, list)
		for mi: MeshInstance3D in list:
			var faces: PackedVector3Array = mi.mesh.get_faces()
			var step := maxi(1, faces.size() / 90)
			for i in range(0, faces.size(), step):
				out.append([mi, faces[i]])
	return out

func _world(points: Array) -> PackedVector3Array:
	var w := PackedVector3Array()
	for p in points:
		w.append((p[0] as MeshInstance3D).global_transform * (p[1] as Vector3))
	return w

static func _middle(w: PackedVector3Array) -> Vector3:
	var box := AABB(w[0], Vector3.ZERO)
	for p in w:
		box = box.expand(p)
	return box.get_center()

## The view of each instance of the new parts from around it: the widest one the body does not hide wins.
func _pick_reward() -> void:
	var body = host.get("body")
	if body == null or body.get("parts") == null:
		return
	var instances: Array = []            # [nodes]
	for e in body.parts:
		if String(e.type) in reward_types:
			instances.append([e.node])
	var genome_parts: Array = body.genome.get("parts", []) if body.get("genome") != null else []
	for l in body.get("legs") if body.get("legs") != null else []:
		if l.part_index >= 0 and l.part_index < genome_parts.size() and String(genome_parts[l.part_index].type) in reward_types:
			instances.append([l.upper, l.lower, l.foot])
	if instances.is_empty():
		return
	var scale_was: Vector3 = host.scale
	host.scale = Vector3.ONE            # measured standing, not curled
	var wall: TriangleMesh = null
	var skin = body.get("body_mesh")
	if skin != null and skin.mesh != null:
		wall = skin.mesh.generate_triangle_mesh()
	var tan_half := tan(deg_to_rad(camera.fov) * 0.5)
	var middle_body: Vector3 = host.global_position + Vector3.UP * host.height() * 0.5
	var az_now := atan2(_dir.x, _dir.z)
	var best := -1.0
	var all := _world(_points([body]))       # everything drawn: nothing of it may sit on the lens
	var few := PackedVector3Array()          # a sample is enough, and keeps the choice to one short frame
	for i in range(0, all.size(), maxi(1, all.size() / 300)):
		few.append(all[i])
	for nodes: Array in instances:
		var pts := _points(nodes)
		if pts.is_empty():
			continue
		var w := _world(pts)
		var c := _middle(w)
		var radius := 0.0
		for p in w:
			radius = maxf(radius, p.distance_to(c))
		for el_deg: float in REWARD_ELEVATIONS:
			for k in 24:
				var az := TAU * k / 24.0
				var el := deg_to_rad(el_deg)
				var back := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
				var right := Vector3.UP.cross(back).normalized()
				var up := back.cross(right)
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				for p in w:
					var q := Vector2((p - c).dot(right), (p - c).dot(up))
					lo = lo.min(q)
					hi = hi.max(q)
				var size := hi - lo
				var r := maxf(size.x / (2.0 * tan_half * REWARD_SHARE), size.y / (2.0 * tan_half * REWARD_TALL))
				r = maxf(r, minf(host.height() * REWARD_BODY, size.x / (2.0 * tan_half * REWARD_LEAST)))
				var r_min := radius * 2.0 + REWARD_NEAR
				r = clampf(r, r_min, maxf(_dist, r_min))
				var from := c + back * r
				if Game.data != null and from.y < Game.visual_ground(from.x, from.z) + 0.1:
					continue
				var seen := 1.0
				if wall != null:
					var inv: Transform3D = skin.global_transform.affine_inverse()
					var n := 0
					var clear := 0
					for i in range(0, w.size(), maxi(1, w.size() / 24)):
						n += 1
						var a: Vector3 = inv * from
						if wall.intersect_segment(a, a.lerp(inv * w[i], 0.97)).is_empty():
							clear += 1
					seen = float(clear) / maxi(1, n)
				var gap := r
				for p in few:
					gap = minf(gap, from.distance_to(p))
				seen *= clampf((gap / r - 0.25) / 0.35, 0.05, 1.0)
				var px := minf(size.x / (2.0 * tan_half * r), REWARD_SHARE)
				var away := (c - middle_body).normalized()
				var score := px * seen * seen * (1.0 + 0.2 * maxf(0.0, back.dot(away))) * (1.0 - 0.1 * absf(angle_difference(az_now, az)) / PI)
				if score > best:
					best = score
					_reward = {"nodes": nodes, "az": az, "el": el, "r": r}
	host.scale = scale_was

## Over whatever pose the hatch camera has this frame.
func _reward_camera(tt: float, dt: float) -> void:
	if reward_types.is_empty() or host == null or not is_instance_valid(host):
		return
	var dur: float = _anim.duration if _anim != null else DURATION
	var t0 := minf(_tb + 0.1, dur - REWARD_IN - REWARD_HOLD)
	if tt < t0:
		return
	if _reward.is_empty():
		_pick_reward()
		if _reward.is_empty():
			reward_types = []
			return
		_reward["points"] = _points(_reward.nodes)
		_reward_c = _middle(_world(_reward.points))
		_near_was = camera.near
		camera.near = minf(camera.near, REWARD_NEAR * 0.5)
	_reward_w = _out((tt - t0) / REWARD_IN)
	_reward_c = _reward_c.lerp(_middle(_world(_reward.points)), 1.0 - exp(-14.0 * dt))
	var xf := camera.global_transform
	var fwd := -xf.basis.z
	var c0 := xf.origin + fwd * maxf(0.5, (_focus - xf.origin).dot(fwd))
	var v := xf.origin - c0
	var r0 := maxf(v.length(), 0.001)
	var c := c0.lerp(_reward_c, _reward_w)
	var az := lerp_angle(atan2(v.x, v.z), float(_reward.az), _reward_w)
	var el := lerpf(asin(clampf(v.y / r0, -1.0, 1.0)), float(_reward.el), _reward_w)
	var r := lerpf(r0, float(_reward.r), _reward_w)
	camera.global_transform = Transform3D(Basis(), c + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * r).looking_at(c, Vector3.UP)
	# the flying shell would cross a lens this close: the crumbs go, and so does any piece between the lens and the creature
	if _burst != null:
		_burst.visible = false
	for p in _pieces:
		var n: Node3D = p.node
		n.visible = n.global_position.distance_to(camera.global_position) > float(_reward.r) * 1.3

func _build_egg() -> void:
	_egg = Node3D.new()
	_egg.name = "Egg"
	add_child(_egg)
	_egg.global_position = _base
	var r := _egg_h * 0.36
	_egg_mat = StandardMaterial3D.new()
	_egg_mat.albedo_color = Color(0.82, 0.76, 0.62)
	_egg_mat.roughness = 0.72
	_egg_mat.emission_enabled = true
	_egg_mat.emission = Color(1.0, 0.72, 0.3)
	_egg_mat.emission_energy_multiplier = 0.0
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = _egg_h
	sm.radial_segments = 24
	sm.rings = 14
	_egg_mesh = MeshInstance3D.new()
	_egg_mesh.mesh = sm
	_egg_mesh.material_override = _egg_mat
	_egg_mesh.position = Vector3(0, _egg_h * 0.5, 0)       # rests on the ground, rocks about its foot
	_egg.add_child(_egg_mesh)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.22, 0.15, 0.08)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 3:                       # crack lines on the side facing the camera, shown one after another
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, _egg_h * (0.16 + 0.05 * i), 0.012)
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.material_override = dark
		var side := (i - 1) * r * 0.42
		var up := _egg_h * (0.52 + 0.08 * i)
		var out := _dir * (r * (0.93 if i != 1 else 0.99))
		var tang := _dir.cross(Vector3.UP).normalized() * side
		m.position = Vector3(0, up, 0) + out + tang
		m.basis = Basis(_dir, (i - 1) * 0.55)
		m.visible = false
		_egg.add_child(m)
		_cracks.append(m)
	_chips = _particles(10, 0.55, 1.4, 0.03 * _egg_h + 0.012, Color(0.93, 0.89, 0.78))
	_chips.position = Vector3(0, _egg_h * 0.7, 0)
	_egg.add_child(_chips)
	_burst = _particles(34, 0.9, 3.2, 0.035 * _egg_h + 0.015, Color(0.82, 0.76, 0.62))
	_burst.position = Vector3(0, _egg_h * 0.4, 0)
	_egg.add_child(_burst)

func _particles(n: int, life: float, speed: float, size: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	m.material = mat
	p.mesh = m
	return p

func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45
	add_child(layer)
	_hint = Label.new()
	_hint.text = SkipGate.hint()
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(0.93, 0.89, 0.78, 0.7))
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -26
	layer.add_child(_hint)

func _input(e: InputEvent) -> void:
	if done:
		return
	if gate.wants_skip(e):         # any key, click or gamepad button, Esc always; a key held from before does not
		skipped = true
		get_viewport().set_input_as_handled()
		_finish()

func _process(dt: float) -> void:
	if done:
		return
	t += dt
	_camera(t)
	if _anim != null:
		_anim.step(t)
	else:
		_egg_step(t)
		if t >= T_BURST and not _burst_done:
			_do_burst()
		_pieces_step(dt)
		_creature_step(t)
	_reward_camera(t, dt)
	if _hint != null:
		_hint.modulate.a = clampf(1.0 - (t - 2.6) / 0.4, 0.0, 1.0) * clampf(t / 0.4, 0.0, 1.0)
	if t >= (_anim.duration if _anim != null else DURATION):
		_finish()

static func _out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

## Round 3 (docs/briefs/hatch-anim-3.md): one steady three-quarter front view. The camera is an orbit (centre, azimuth, elevation, distance)
## blended between the island's chase pose and the hatch pose with one smooth ease each way; elevation and azimuth move monotonically, so
## the elevation never goes beyond the larger of the two ends (the hatch view is 16 degrees), and there is no cut: at the very ends the
## camera IS the chase pose. A slow push-in (18 %) runs through the hatch.
const CAM_EL := 16.0                   # degrees, the hatch view's elevation
const CAM_ARRIVE := 2.3
const CAM_RETURN := 2.3
const CAM_PUSH := 0.18

func _orbit_of(xf: Transform3D) -> Array:
	var fwd := -xf.basis.z
	var d := maxf(0.5, (_focus - xf.origin).dot(fwd))
	var c := xf.origin + fwd * d
	var v := xf.origin - c
	var r := v.length()
	return [c, atan2(v.x, v.z), asin(clampf(v.y / maxf(r, 0.001), -1.0, 1.0)), r]

## Round 4 (docs/briefs/hatch-anim-4.md): the camera frames the creature itself, not the egg: the look-at point and the distance follow
## the creature's own box (smoothed), so it fills at least 35 % of the frame height from cap-off to the first step. The distance holds
## until the first stride is done and only then eases back to the chase pose; the azimuth swing starts earlier as before.
const CAM_FRAME := 1.7                 # distance = this x the creature's height (the lens is 48 deg: 0.89 x distance fills the frame)
const CAM_DIST_MIN := 0.8
const CAM_PULL := 1.0                 # the distance eases back to the chase pose over this long at the end
var _cam_c := Vector3.ZERO
var _cam_h := 0.0
var _cam_last := -1.0

func _camera_posed(tt: float) -> void:
	var dur: float = _anim.duration
	var o0 := _orbit_of(_cam_from)
	var bb: AABB = _anim.creature_box()
	var h_t := maxf(bb.size.y, 0.4 * maxf(bb.size.x, bb.size.z)) + 0.12
	var c_t := bb.get_center()
	if _cam_last < 0.0:
		_cam_c = c_t
		_cam_h = h_t
	else:
		var k := 1.0 - exp(-9.0 * clampf(tt - _cam_last, 0.0, 0.1))
		_cam_c = _cam_c.lerp(c_t, k)
		_cam_h = lerpf(_cam_h, h_t, k)
	_cam_last = tt
	var c1: Vector3 = _cam_c
	var a1 := atan2(_dir.x, _dir.z)
	var e1 := deg_to_rad(CAM_EL)
	var r1 := clampf(CAM_FRAME * _cam_h, CAM_DIST_MIN, _dist)
	var wa := smoothstep(0.0, CAM_ARRIVE, tt)
	var w := wa * (1.0 - smoothstep(dur - CAM_RETURN, dur, tt))
	var wr := wa * (1.0 - smoothstep(dur - CAM_PULL, dur, tt))
	if w <= 0.0001 or tt >= dur:
		camera.global_transform = _cam_from
		return
	var c: Vector3 = (o0[0] as Vector3).lerp(c1, w)
	var az := lerp_angle(float(o0[1]), a1, w)
	var el := lerpf(float(o0[2]), e1, w)
	var r := lerpf(float(o0[3]), r1, wr)
	var pos := c + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * r
	camera.global_transform = Transform3D(Basis(), pos).looking_at(c, Vector3.UP)

func _camera(tt: float) -> void:
	if _anim != null and _anim.posed:
		_camera_posed(tt)
		return
	var look := _focus
	var pos := _focus + _dir * _dist + Vector3.UP * _dist * 0.16
	var target := Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	var k := _out(tt / T_FRAME)
	var back := _out((tt - T_BACK) / (DURATION - T_BACK))
	var shake := Vector3.ZERO
	if tt > _tb - 0.6 and tt < _tb + 0.35:        # a small knock at the burst: a decaying sine, no random numbers
		var a: float = 0.02 * _egg_h * (1.0 if tt < _tb else (1.0 - (tt - _tb) / 0.35))
		shake = Vector3(sin(tt * 61.0), cos(tt * 47.0), 0.0) * a
	var cur := _cam_from.interpolate_with(target, k)
	cur.origin += cur.basis * shake
	if back > 0.0 and _anim != null:
		# the way back swings AROUND the egg (a straight blend between the two poses sweeps through the nest: the close-up of shell)
		var fwd_c := -_cam_from.basis.z
		var fc := _cam_from.origin + fwd_c * maxf(0.1, (_focus - _cam_from.origin).dot(fwd_c))
		var a := (target.origin - _focus)
		var b := (_cam_from.origin - _focus)
		var da := a.length()
		var db := b.length()
		var kk := back * back * (3.0 - 2.0 * back)
		var dirv := a.normalized().slerp(b.normalized(), kk) if a.normalized().dot(b.normalized()) > -0.98 else a.normalized().rotated(Vector3.UP, PI * kk)
		var apos := _focus + dirv * lerpf(da, db, kk)
		apos.y = maxf(apos.y, _focus.y + 0.3 * _egg_h)
		var around := Transform3D(Basis(), apos).looking_at(_focus.lerp(fc, kk), Vector3.UP)
		cur = around.interpolate_with(_cam_from, pow(back, 8.0))
	elif back > 0.0:
		cur = cur.interpolate_with(_cam_from, back)
	camera.global_transform = cur

func _egg_step(tt: float) -> void:
	if _burst_done:
		return
	var w := 0.0
	if tt >= T_WOBBLE:
		var u := (tt - T_WOBBLE) / (T_CRACK - T_WOBBLE)
		var amp := 0.05 + 0.12 * clampf(u, 0.0, 1.0)
		# rock, rock, pause: two beats then a rest (period 0.62 s)
		var ph := fmod(tt - T_WOBBLE, 0.62) / 0.62
		w = amp * sin(ph * TAU * 2.0) * (1.0 - smoothstep(0.55, 0.85, ph))
	if tt >= T_CRACK:
		w = 0.16 * sin(tt * 52.0) * (0.6 + 0.4 * sin(tt * 9.0))
		_egg_mat.emission_energy_multiplier = clampf((tt - T_CRACK) / (T_BURST - T_CRACK), 0.0, 1.0) * 1.1
	_egg.basis = Basis(_dir, w)      # roll about the axis towards the camera: it rocks left and right on screen
	for i in _cracks.size():
		_cracks[i].visible = tt >= T_CRACK - 0.35 + i * 0.16
	if tt >= T_CRACK - 0.05 and not _chips.emitting and _chips.one_shot and not _chips.has_meta("fired"):
		_chips.set_meta("fired", true)
		_chips.restart()
		_chips.emitting = true

func _do_burst() -> void:
	_burst_done = true
	_egg_mesh.visible = false
	for c in _cracks:
		c.visible = false
	_egg.basis = Basis()
	# what stays: the lower part of the shell
	var bm := SphereMesh.new()
	bm.radius = _egg_h * 0.36
	bm.height = _egg_h * 0.72
	bm.is_hemisphere = true
	bm.radial_segments = 20
	bm.rings = 8
	_bowl = MeshInstance3D.new()
	_bowl.mesh = bm
	_bowl.material_override = _egg_mat
	_bowl.rotation = Vector3(PI, 0, 0)
	_bowl.scale = Vector3(1.0, 0.42, 1.0)
	_bowl.position = Vector3(0, _egg_h * 0.16, 0)
	_egg.add_child(_bowl)
	_egg_mat.emission_energy_multiplier = 0.0
	for i in 9:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		var rr := _egg_h * _rng.randf_range(0.07, 0.16)
		s.radius = rr
		s.height = rr * 2.0
		s.is_hemisphere = true
		s.radial_segments = 8
		s.rings = 4
		m.mesh = s
		m.material_override = _egg_mat
		m.scale = Vector3(1.0, 0.45, 1.0)
		var a := TAU * (i + _rng.randf_range(-0.3, 0.3)) / 9.0
		m.position = _base + Vector3(cos(a), 0, sin(a)) * _egg_h * 0.14 + Vector3.UP * _egg_h * _rng.randf_range(0.5, 0.9)
		m.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)
		add_child(m)
		var v := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.8, 1.9) * (0.6 + _egg_h) + Vector3.UP * _rng.randf_range(2.0, 3.6)
		_pieces.append({"node": m, "vel": v, "spin": Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9)), "rest": rr * 0.25, "live": true})
	_burst.restart()
	_burst.emitting = true

func _pieces_step(dt: float) -> void:
	for p in _pieces:
		if not p.live:
			continue
		var n: Node3D = p.node
		p.vel.y -= 9.0 * dt
		n.position += p.vel * dt
		n.rotate_x(p.spin.x * dt)
		n.rotate_z(p.spin.z * dt)
		var gy: float = Game.visual_ground(n.position.x, n.position.z) if Game.data != null else _base.y
		if n.position.y <= gy + p.rest:
			n.position.y = gy + p.rest
			p.live = false

func _creature_step(tt: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	if tt < T_BURST:
		host.visible = false          # the island's zoom budget sets it every frame; this node runs after it
		return
	host.visible = true
	var u := _out((tt - T_BURST) / T_STAND)
	# curled: shorter and a little wider, standing up with the ease-out; never from zero
	var sc := Vector3(lerpf(1.1, 1.0, u), lerpf(0.62, 1.0, u), lerpf(1.1, 1.0, u))
	host.scale = sc
	if tt >= T_SHAKE:
		var s := (tt - T_SHAKE) / (T_BACK - T_SHAKE + 0.3)
		var decay := clampf(1.0 - s, 0.0, 1.0)
		host.rotate_y(sin((tt - T_SHAKE) * 34.0) * 0.16 * decay * decay)
		host.rotate_object_local(Vector3(0, 0, 1), sin((tt - T_SHAKE) * 29.0) * 0.05 * decay)

func _finish() -> void:
	if done:
		return
	done = true
	if _reward_w > 0.0 and island != null and is_instance_valid(island):
		EditorFade.play(island)          # from the part back to the play camera, without a jump
	if _anim != null:
		_anim.finish()
	if host != null and is_instance_valid(host):
		host.visible = true
		host.scale = Vector3.ONE
	if _fam != null and is_instance_valid(_fam):
		_fam.process_mode = _fam_was as Node.ProcessMode
	if island != null and is_instance_valid(island):
		island.chase_enabled = _chase_was
	if camera != null and is_instance_valid(camera) and not _cam_from.origin.is_zero_approx():
		camera.global_transform = _cam_from
		camera.fov = _cam_fov
		if _near_was > 0.0:
			camera.near = _near_was
	finished.emit()
	queue_free()
