extends Node3D
## The egg of the evolution: a real shell in pieces (docs/briefs/cinematics.md). A crack runs round it and up it, the top comes off in six pieces that fly and fall, and the lower
## half stays round the body that stands up. Look only; it is made for the cinematic and goes with it. Every number is a STARTING VALUE judged on the frame sheets.

const SHAPE := 0.36                  # half its thickness over its height, as every egg of the game (hatch_sequence.gd)
const LINE := 0.45                   # where the crack goes round, share of the height
const CAPS := 6
const WALL := 0.05                   # thickness over the half thickness
const CRACK_T := [0.12, 0.62]        # s the crack takes to go round
const FIRST_T := 0.55                # s the first piece comes off
const OPEN_T := 0.8                  # s the rest go
const G := 9.81

var h := 1.0
var _rng := RandomNumberGenerator.new()
var _caps: Array = []                # [node, middle, velocity, spin axis, spin rate, when, when it lands]
var _crack: ShaderMaterial
var _light: OmniLight3D
var _shell_mat: StandardMaterial3D
var _bowl: Node3D
var _teeth := PackedFloat32Array()   # the zigzag of the line, one per degree step
const RIM := 26

func setup(height: float, colour: Color, warm := true) -> void:
	h = height
	_rng.seed = 11
	for i in RIM:                        # a broken edge, not the teeth of a saw
		_teeth.append(_rng.randf_range(-0.055, 0.055) + 0.03 * sin(TAU * i / RIM * 2.0 + 1.0))
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = colour
	_shell_mat.albedo_texture = _speckles()
	_shell_mat.roughness = 0.95
	_shell_mat.metallic_specular = 0.2
	_shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shell_mat.emission_enabled = warm
	_shell_mat.emission = Color(1.0, 0.55, 0.22)
	_shell_mat.emission_energy_multiplier = 0.10
	_bowl = _piece(func(u: float, w: float) -> Vector3: return _at(u * TAU, lerpf(0.0, _line(u * TAU), pow(w, 0.8))), RIM * 2, 12, Vector3.ZERO)
	for k in CAPS:
		var a0 := TAU * k / CAPS
		var mid := _at(a0 + PI / CAPS, 0.76)
		var n := _piece(func(u: float, w: float) -> Vector3:
			var a := lerpf(_side(k, w), _side(k + 1, w), u)
			return _at(a, lerpf(_line(a), 1.0, w)), 12, 8, mid)
		var out := Vector3(mid.x, 0.0, mid.z).normalized()
		var v := out * _rng.randf_range(0.9, 1.5) + Vector3.UP * _rng.randf_range(1.6, 2.4)
		var when := FIRST_T if k == 1 else OPEN_T + 0.03 * _rng.randi_range(0, 3)
		var floor_y := 0.10 * h + _rng.randf_range(0.0, 0.05)
		var fall := (v.y + sqrt(v.y * v.y + 2.0 * G * (mid.y - floor_y))) / G
		_caps.append([n, mid, v, Vector3.UP.cross(out), _rng.randf_range(1.9, 2.4) / fall, when, fall])      # turned over: it lies on its back like a cup
	_cracks()
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.66, 0.34)
	_light.omni_range = 2.2
	_light.position = Vector3.UP * 0.5 * h
	add_child(_light)
	_straw()

## Speckled as a wader's or a gull's egg: brown flecks, more of them at the blunt end.
func _speckles() -> ImageTexture:
	var im := Image.create(256, 160, false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	for i in 420:
		var c := Vector2(_rng.randf() * 256.0, 160.0 * pow(_rng.randf(), 0.8))
		var r := _rng.randf_range(0.7, 3.4)
		var col := Color(0.50, 0.36, 0.25).lerp(Color.WHITE, _rng.randf_range(0.05, 0.6))
		for y in range(int(c.y - r), int(c.y + r) + 1):
			for x in range(int(c.x - r), int(c.x + r) + 1):
				if y >= 1 and y < 160 and Vector2(x, y).distance_to(c) <= r:
					im.set_pixel(posmod(x, 256), y, col)
	im.set_pixel(0, 0, Color.WHITE)
	return ImageTexture.create_from_image(im)

func _at(a: float, y: float) -> Vector3:
	var q := 2.0 * clampf(y, 0.0, 1.0) - 1.0
	var r := SHAPE * sqrt(maxf(0.0, 1.0 - q * q))
	return Vector3(cos(a) * r, y, sin(a) * r) * h

func _line(a: float) -> float:
	var f := fposmod(a / TAU, 1.0) * RIM
	var i := int(f) % RIM
	return LINE + lerpf(_teeth[i], _teeth[(i + 1) % RIM], f - floorf(f))

## The line between two pieces of the top, `w` from the crack to the tip.
func _side(k: int, w: float) -> float:
	var i := k % CAPS
	return TAU * k / CAPS + 0.16 * sin(w * 14.0 + i * 2.1) * (1.0 - w) * minf(1.0, w * 6.0)

## Azimuth in turns, without the jump at the seam of the whole ring.
func _turns(p: Vector3, u: float, nu: int) -> float:
	return u if nu > 40 else atan2(p.z, p.x) / TAU

## A curved sheet with a wall: `f`(across 0..1, up 0..1).
func _piece(f: Callable, nu: int, nw: int, mid: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3.UP * 0.5 * h
	var grid: Array = []
	for inner in 2:
		for j in nw + 1:
			for i in nu + 1:
				var p: Vector3 = f.call(float(i) / nu, float(j) / nw)
				var n := Vector3((p.x) / (SHAPE * SHAPE), (p.y - c.y) / 0.25, p.z / (SHAPE * SHAPE)).normalized()
				st.set_uv(Vector2(_turns(p, float(i) / nu, nu), p.y / h) if inner == 0 else Vector2(0.001, 0.001))
				if inner == 1:
					p -= n * WALL * SHAPE * h
					n = -n
				st.set_normal(n)
				st.add_vertex(p - mid)
	var row := nu + 1
	var back := row * (nw + 1)
	for j in nw:
		for i in nu:
			var q := j * row + i
			for t: int in [q, q + 1, q + row, q + 1, q + row + 1, q + row]:
				st.add_index(t)
			for t: int in [q, q + row, q + 1, q + 1, q + row, q + row + 1]:
				st.add_index(back + t)
	var edge: Array = []
	for i in nu:
		edge.append([nw * row + i, nw * row + i + 1])
		edge.append([i, i + 1])
	for j in nw:
		edge.append([j * row, (j + 1) * row])
		edge.append([j * row + nu, (j + 1) * row + nu])
	for e in edge:
		for t: int in [e[0], e[1], back + e[0], e[1], back + e[1], back + e[0]]:
			st.add_index(t)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _shell_mat
	add_child(m)
	m.position = mid
	return m

## The glowing line: round the egg from the front both ways, then up between the pieces.
func _cracks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strip := func(points: Array, from: float, to: float) -> void:
		for i in points.size() - 1:
			var p: Vector3 = points[i]
			var q: Vector3 = points[i + 1]
			var n := ((p + q) * 0.5 - Vector3.UP * 0.5 * h).normalized()
			var s := (q - p).cross(n).normalized() * 0.011 * h
			var u0 := lerpf(from, to, float(i) / (points.size() - 1))
			var u1 := lerpf(from, to, float(i + 1) / (points.size() - 1))
			for c: Array in [[p - s, u0, 0.0], [q - s, u1, 0.0], [p + s, u0, 1.0], [p + s, u0, 1.0], [q - s, u1, 0.0], [q + s, u1, 1.0]]:
				st.set_uv(Vector2(c[1], c[2]))
				st.add_vertex((c[0] as Vector3) + n * 0.006 * h)
	for dir: float in [1.0, -1.0]:
		var ring: Array = []
		for i in RIM * 2 + 1:
			var a := dir * PI * i / (RIM * 2.0) + front
			ring.append(_at(a, _line(a)))
		strip.call(ring, 0.0, 0.8)
	for k in CAPS:
		var up: Array = []
		for i in 11:
			var a := _side(k, i / 10.0)
			up.append(_at(a, lerpf(_line(a), 0.99, i / 10.0)))
		var d := absf(wrapf(TAU * k / CAPS - front, -PI, PI)) / PI * 0.8
		strip.call(up, d, minf(1.0, d + 0.35))
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform float grow = 0.0;\nvoid fragment() {\n\tif (UV.x > grow) { discard; }\n\tfloat k = 1.0 - abs(UV.y * 2.0 - 1.0);\n\tALBEDO = mix(vec3(0.16, 0.07, 0.02), vec3(1.0, 0.62, 0.24), smoothstep(0.25, 0.9, k) * 0.85);\n}"
	_crack = ShaderMaterial.new()
	_crack.shader = sh
	var m := MeshInstance3D.new()
	m.name = "Crack"
	m.mesh = st.commit()
	m.material_override = _crack
	add_child(m)

var front := 0.0                     # azimuth the crack starts at: the camera's side

func _straw() -> void:
	var stem := BoxMesh.new()
	stem.size = Vector3(0.36, 0.014, 0.018)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.49, 0.26)
	mat.roughness = 1.0
	stem.material = mat
	for i in 46:
		var a := _rng.randf() * TAU
		var r := h * _rng.randf_range(0.27, 0.42)
		var m := MeshInstance3D.new()
		m.mesh = stem
		add_child(m)
		m.position = Vector3(cos(a) * r, h * _rng.randf_range(0.10, 0.17), sin(a) * r)
		m.rotation = Vector3(0, -a + PI / 2 + _rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.35, 0.35))

## "egg": whole, it stirs twice. "hatch": the crack, the first piece, the rest. "bowl": long after.
func show_at(what: String, t: float) -> void:
	var s := t if what == "hatch" else (9.0 if what == "bowl" else -1.0)
	var stir := 0.0
	for b: float in ([0.35, 0.95] if what == "egg" else [0.1, 0.4]):
		var u := (t - b) / 0.32
		if u > 0.0 and u < 1.0 and what != "bowl":
			stir += sin(u * TAU * 1.5) * (1.0 - u)
	rotation = Vector3(0.03 * stir, 0.0, 0.055 * stir)
	_crack.set_shader_parameter("grow", clampf((s - CRACK_T[0]) / (CRACK_T[1] - CRACK_T[0]), 0.0, 1.0))
	_bowl.scale = Vector3(1.06, 0.5, 1.06) if what == "bowl" else Vector3.ONE      # it has broken further down, in a cut
	get_node("Crack").visible = s < OPEN_T
	_light.light_energy = 0.6 + 0.9 * smoothstep(0.1, 0.8, s) if s < OPEN_T else 1.5 * (1.0 - smoothstep(OPEN_T, OPEN_T + 0.9, s))
	_shell_mat.emission_energy_multiplier = (0.22 + 0.16 * smoothstep(0.1, 0.8, s)) * (1.0 - smoothstep(OPEN_T, OPEN_T + 0.6, s))
	for c in _caps:
		var u := clampf(s - float(c[5]), 0.0, float(c[6]))
		var n: Node3D = c[0]
		n.position = (c[1] as Vector3) + (c[2] as Vector3) * u + Vector3.DOWN * 0.5 * G * u * u
		n.basis = Basis((c[3] as Vector3).normalized(), float(c[4]) * u)
