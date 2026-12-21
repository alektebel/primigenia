extends Node3D
## Water A/B (docs/briefs/water-look.md): a small natural pond in sloping ground with a stream inlet, rocks, reeds, the valley's sky and
## sun, one creature at the edge and one wading. The owner runs it on the RTX with tools/water-ab.sh; agents only capture it on software GL
## (devtools/water_ab/capture.gd).
##
## Keys: 1-4 variant A-D (with Shift: the right side), 0 no water (the cost of the scene alone), TAB split screen (the divider follows the
## mouse), T time of day, W wind, V next fixed view, R a splash, H help. Mouse: drag to orbit, wheel to zoom.

const WaterLook := preload("res://game/island/water_look.gd")
const EnvironmentFactory := preload("res://game/island/environment.gd")
const DayNight := preload("res://game/island/day_night.gd")
const WorldLight := preload("res://game/island/world_light.gd")
const Clouds := preload("res://game/island/clouds.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const GROUND_SHADER := preload("res://devtools/water_ab/ground_ab.gdshader")
const PROPS_SHADER := preload("res://devtools/water_ab/props_ab.gdshader")

const N := 320                  # heightmap cells per side
const CELL := 0.375             # metres per cell: 120 m square
const HALF := N * CELL * 0.5
const LEVEL := 0.0              # the pond's water level
const VARIANTS := ["a", "b", "c", "d"]
const LAYER_BASE := 10          # visual layer of variant i's water: 1 << (LAYER_BASE + i)
const TODS := [
	{"id": "noon", "es": "mediodía", "hour": 12.5, "light": 1.0, "cover": 0.3},
	{"id": "golden", "es": "hora dorada", "hour": 18.25, "light": 0.72, "cover": 0.35},
	{"id": "overcast", "es": "nublado", "hour": 13.0, "light": 1.0, "cover": 1.0},
	{"id": "night", "es": "noche con luna", "hour": 1.0, "light": 0.0, "cover": 0.2},
]
## Fixed views: [name, Spanish, camera position, target].
const VIEWS := [
	["shore", "orilla de cerca", Vector3(8.6, 0.75, 3.6), Vector3(4.6, -0.05, 0.4)],
	["across", "al otro lado", Vector3(-13.0, 1.9, 6.5), Vector3(2.5, -0.2, -1.0)],
	["above", "desde arriba", Vector3(1.0, 15.0, 8.5), Vector3(0.0, -0.5, -1.0)],
	["stream", "el arroyo", Vector3(-2.2, 1.3, -8.2), Vector3(-5.6, 0.5, -14.5)],
]
const DEBUG_VIEWS := [["se_shore", "", Vector3(6.0, 4.0, 7.5), Vector3(5.5, 0.0, 5.0)]]
const WADE_C := Vector2(5.3, 0.6)     # the wader walks an ellipse in the east shallows
const WADE_R := Vector2(1.7, 1.15)
const WADE_SPEED := 0.45              # m/s: a slow walk

var capture := false                 # set by capture.gd before the scene enters the tree: no vsync change, no HUD input
var heights := PackedFloat32Array()
var height_tex: ImageTexture
var noise := FastNoiseLite.new()
var stream_pts: Array = []           # [{p: Vector2, level: float}] centre line, source first
var water := {}                      # variant -> {pond: MeshInstance3D, stream: MeshInstance3D, mats: [ShaderMaterial, ...]}
var left := "b"
var right := "c"
var split := false
var split_x := 0.5
var hide_water := false
var tod := 0
var wind_on := false
var view := 0
var help := true

var env: Environment
var sun: DirectionalLight3D
var day: DayNight
var camera: Camera3D
var sub: SubViewport
var sub_cam: Camera3D
var split_rect: TextureRect
var divider: ColorRect
var label: Label
var help_label: Label
var reeds: MultiMeshInstance3D
var props_mats: Array = []
var ground_mat: ShaderMaterial

var wader: Creature
var wader_ctl
var wader_desc: Dictionary
var wade_s := 0.0
var edge: Creature

var orbit_target := Vector3.ZERO
var orbit_yaw := 0.0
var orbit_pitch := 0.3
var orbit_dist := 10.0
var dragging := false
var frame_ms := 16.7
var gpu_ms := 0.0
var gpu_ms_right := 0.0


func _ready() -> void:
	noise.seed = 7
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	_build_heights()
	_environment()
	_ground()
	_water()
	_rocks()
	_reeds()
	_creatures()
	_camera_and_split()
	_hud()
	set_view(0)
	set_tod(0)
	_apply_variants()
	if not capture:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # so the frame time is the scene's, not the screen's
		Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


# ------------------------------------------------------------------ terrain

## Ground before the stream is carved: a slope rising to the north (-z), low hills toward the edge, a pond basin at the origin whose
## east side is a wide shallow shelf (for wading) and whose middle is about 1.9 m deep.
func base_height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var hb := 0.32 + maxf(0.0, -z) * 0.07 + maxf(0.0, z) * 0.012 + noise.get_noise_2d(x, z) * 0.35 * smoothstep(9.0, 16.0, r)
	hb += 7.0 * smoothstep(34.0, 58.0, r) * (0.7 + 0.3 * noise.get_noise_2d(x * 0.3, z * 0.3))
	var warp := 1.0 + 0.13 * noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7)
	var e := Vector2(x / 9.5, z / 6.8).length() / warp      # < 1 inside the pond
	var s := (e - 1.0) * 7.5                                  # roughly metres from the shoreline (negative inside)
	if s >= 0.0:
		return lerpf(0.02, hb, smoothstep(0.0, 3.2, s))
	var deep := lerpf(1.9, 0.45, smoothstep(-1.0, 6.5, x))    # the east shelf is shallow
	var reach := lerpf(4.0, 1.8, smoothstep(-1.0, 6.5, x))    # metres from the waterline to full depth
	var u := clampf(-s / reach, 0.0, 1.0)
	return 0.02 - deep * u * u * (3.0 - 2.0 * u) * (0.75 + 0.25 * u)


func height_at(x: float, z: float) -> float:
	var u := (x + HALF) / CELL - 0.5
	var v := (z + HALF) / CELL - 0.5
	var i := clampi(int(floor(u)), 0, N - 2)
	var j := clampi(int(floor(v)), 0, N - 2)
	var fx := clampf(u - i, 0.0, 1.0)
	var fz := clampf(v - j, 0.0, 1.0)
	var h00 := heights[j * N + i]
	var h10 := heights[j * N + i + 1]
	var h01 := heights[(j + 1) * N + i]
	var h11 := heights[(j + 1) * N + i + 1]
	# the same triangle split as terrain_maps.gdshaderinc ground_tri
	return h00 + fx * (h10 - h00) + fz * (h11 - h10) if fx >= fz else h00 + fz * (h01 - h00) + fx * (h11 - h01)


func _stream_line() -> void:
	var ctrl := [Vector2(-9.0, -38.0), Vector2(-5.5, -30.0), Vector2(-8.0, -22.0), Vector2(-4.0, -15.0), Vector2(-5.0, -9.5), Vector2(-3.2, -5.6)]
	var pts: Array = []
	for k in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(k - 1, 0)]
		var p1: Vector2 = ctrl[k]
		var p2: Vector2 = ctrl[k + 1]
		var p3: Vector2 = ctrl[mini(k + 2, ctrl.size() - 1)]
		for t in 16:
			var u := t / 16.0
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u))
	pts.append(ctrl[-1])
	var level := INF
	for p in pts:
		level = minf(level, base_height(p.x, p.y) - 0.14)    # never flows uphill
		stream_pts.append({"p": p, "level": maxf(level, LEVEL + 0.03)})
	stream_pts[-1].level = LEVEL + 0.02


func _build_heights() -> void:
	heights.resize(N * N)
	for j in N:
		for i in N:
			heights[j * N + i] = base_height(-HALF + (i + 0.5) * CELL, -HALF + (j + 0.5) * CELL)
	_stream_line()
	# carve the channel: bed 0.3 m under the stream surface in the middle, banks blending back over 1.1 m
	var lo := Vector2(INF, INF)
	var hi := -lo
	for sp in stream_pts:
		lo = lo.min(sp.p)
		hi = hi.max(sp.p)
	for j in N:
		var z := -HALF + (j + 0.5) * CELL
		if z < lo.y - 3.0 or z > hi.y + 3.0:
			continue
		for i in N:
			var x := -HALF + (i + 0.5) * CELL
			if x < lo.x - 3.0 or x > hi.x + 3.0:
				continue
			var best := INF
			var lv := 0.0
			for k in stream_pts.size() - 1:
				var a: Vector2 = stream_pts[k].p
				var b: Vector2 = stream_pts[k + 1].p
				var ab := b - a
				var tt := clampf((Vector2(x, z) - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				var d := Vector2(x, z).distance_to(a + ab * tt)
				if d < best:
					best = d
					lv = lerpf(stream_pts[k].level, stream_pts[k + 1].level, tt)
			if best < 2.4:
				var w := 0.9
				var bed := lv - 0.3 * (1.0 - minf(best / w, 1.0) * minf(best / w, 1.0))
				var bank := lerpf(lv + 0.04, heights[j * N + i], smoothstep(w, w + 1.4, best))
				heights[j * N + i] = minf(heights[j * N + i], maxf(bed, bank) if best > w else bed)
	var img := Image.create(N, N, false, Image.FORMAT_RF)
	for j in N:
		for i in N:
			img.set_pixel(i, j, Color(heights[j * N + i], 0, 0))
	height_tex = ImageTexture.create_from_image(img)


func _ground() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in N:
		for i in N:
			var x := -HALF + (i + 0.5) * CELL
			var z := -HALF + (j + 0.5) * CELL
			verts.append(Vector3(x, heights[j * N + i], z))
			var hl := heights[j * N + maxi(i - 1, 0)]
			var hr := heights[j * N + mini(i + 1, N - 1)]
			var hd := heights[maxi(j - 1, 0) * N + i]
			var hu := heights[mini(j + 1, N - 1) * N + i]
			norms.append(Vector3(hl - hr, 2.0 * CELL, hd - hu).normalized())
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			# triangles (00, 10, 11) and (00, 11, 01): the diagonal of ground_tri
			idx.append_array([a, a + 1, a + N + 1, a, a + N + 1, a + N])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND_SHADER
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # gentle slopes shadowing themselves draw acne stripes; nothing here needs it
	add_child(mi)
	# a ring to the horizon at the hills' height (the heightmap ends 80 m out)
	var ring := PackedVector3Array()
	var rn := PackedVector3Array()
	var ri := PackedInt32Array()
	var segs := 64
	for k in segs + 1:
		var a := TAU * k / segs
		var d := Vector3(sin(a), 0.0, cos(a))
		ring.append(d * (HALF - 2.0) + Vector3(0, 6.0, 0))
		ring.append(d * 3000.0 + Vector3(0, 6.0, 0))
		rn.append(Vector3.UP)
		rn.append(Vector3.UP)
	for k in segs:
		var a := k * 2
		ri.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var ra := []
	ra.resize(Mesh.ARRAY_MAX)
	ra[Mesh.ARRAY_VERTEX] = ring
	ra[Mesh.ARRAY_NORMAL] = rn
	ra[Mesh.ARRAY_INDEX] = ri
	var rmesh := ArrayMesh.new()
	rmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ra)
	var skirt := MeshInstance3D.new()
	skirt.name = "Skirt"
	skirt.mesh = rmesh
	skirt.material_override = ground_mat
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skirt)


# ------------------------------------------------------------------ water

func _stream_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var along := 0.0
	var m := stream_pts.size()
	for q in m:
		var p: Vector2 = stream_pts[q].p
		var pa: Vector2 = stream_pts[maxi(q - 1, 0)].p
		var pb: Vector2 = stream_pts[mini(q + 1, m - 1)].p
		var tng := (pb - pa).normalized()
		var side := Vector2(-tng.y, tng.x)
		if q > 0:
			along += p.distance_to(stream_pts[q - 1].p)
		var lv: float = stream_pts[q].level
		var drop := (float(stream_pts[maxi(q - 1, 0)].level) - float(stream_pts[mini(q + 1, m - 1)].level)) / maxf(pa.distance_to(pb), 1e-3)
		var c := Color(1.0 / 3.0, clampf(drop, 0.0, 1.0), 0.3, 1.0)
		for sgn in [-1.0, 1.0]:
			var s2: Vector2 = p + side * sgn * 1.05
			verts.append(Vector3(s2.x, lv, s2.y))
			uvs.append(Vector2(along / 4.0, sgn))
			cols.append(c)
	for q in m - 1:
		var a := q * 2
		idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _terrain_uniforms(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("height_tex", height_tex)
	mat.set_shader_parameter("MAP_N", N)
	mat.set_shader_parameter("MAP_CELL", CELL)
	mat.set_shader_parameter("MAP_HALF", HALF)


func _water() -> void:
	var tier := 3
	var pond_mesh := PlaneMesh.new()
	pond_mesh.size = Vector2(24.0, 18.0)
	pond_mesh.subdivide_width = 23
	pond_mesh.subdivide_depth = 17
	var smesh := _stream_mesh()
	for i in VARIANTS.size():
		var v: String = VARIANTS[i]
		var pm := WaterLook.material(v, tier)
		var sm := WaterLook.material("d" if v == "d" else "a", tier, true)   # as in the game: only D changes the streams
		_terrain_uniforms(pm)
		_terrain_uniforms(sm)
		var pond := MeshInstance3D.new()
		pond.name = "Pond_" + v
		pond.mesh = pond_mesh
		pond.position = Vector3(0.0, LEVEL, -0.3)
		pond.material_override = pm
		pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pond.layers = 1 << (LAYER_BASE + i)
		add_child(pond)
		var stream := MeshInstance3D.new()
		stream.name = "Stream_" + v
		stream.mesh = smesh
		stream.material_override = sm
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stream.layers = 1 << (LAYER_BASE + i)
		add_child(stream)
		water[v] = {"pond": pond, "stream": stream, "mats": [pm, sm]}


# ------------------------------------------------------------------ props

func _rock_mesh(seed_n: int, radius: float, squash: float) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 18
	sm.rings = 10
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var fn := FastNoiseLite.new()
	fn.seed = seed_n
	fn.frequency = 1.6 / radius
	for k in v.size():
		var p := v[k]
		var d := p.normalized()
		var r := radius * (1.0 + 0.28 * fn.get_noise_3dv(d * radius) + 0.08 * fn.get_noise_3dv(d * radius * 3.0))
		v[k] = Vector3(d.x * r, d.y * r * squash, d.z * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in idx:
		st.add_vertex(v[k])
	st.generate_normals()
	return st.commit()


func _rocks() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PROPS_SHADER
	mat.set_shader_parameter("kind", 0)
	props_mats.append(mat)
	var list := [
		[Vector2(-8.9, 2.6), 0.75, 0.6], [Vector2(-7.6, 4.6), 0.45, 0.7], [Vector2(2.0, -6.9), 0.9, 0.55], [Vector2(8.6, -3.6), 0.6, 0.6],
		[Vector2(-1.6, 0.9), 0.5, 0.75], [Vector2(6.7, 3.1), 0.32, 0.7], [Vector2(-10.5, -2.0), 1.1, 0.5], [Vector2(4.0, -4.9), 0.3, 0.8],
	]
	# two in the stream, so moving water has something to break on
	for frac in [0.55, 0.8]:
		var sp: Dictionary = stream_pts[int(stream_pts.size() * frac)]
		list.append([sp.p + Vector2(0.25, 0.1), 0.32, 0.7])
	for k in list.size():
		var e: Array = list[k]
		var p: Vector2 = e[0]
		var mi := MeshInstance3D.new()
		mi.mesh = _rock_mesh(100 + k, e[1], e[2])
		mi.material_override = mat
		mi.position = Vector3(p.x, height_at(p.x, p.y) - float(e[1]) * 0.25, p.y)
		mi.rotation.y = k * 1.7
		add_child(mi)


func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 4
	var pts: Array = []
	for s in segs + 1:
		var t := float(s) / segs
		var w := 0.016 * (1.0 - t * 0.85)
		pts.append([Vector3(-w, t, 0.0), Vector3(w, t, 0.0), t])
	for s in segs:
		var a: Array = pts[s]
		var b: Array = pts[s + 1]
		for tri in [[a[0], a[1], b[1]], [a[0], b[1], b[0]]]:
			for p in tri:
				st.set_color(Color(p.y, 0, 0))
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(p)
	return st.commit()


func _reeds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var xf: Array = []
	var tries := 0
	while xf.size() < 420 and tries < 40000:
		tries += 1
		var x := rng.randf_range(-12.0, 12.0)
		var z := rng.randf_range(-9.0, 9.0)
		var h := height_at(x, z)
		if h < -0.3 or h > 0.14:
			continue
		var clump := noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0)
		if clump < 0.18 or (x > 1.5 and z > -3.5):   # keep the wader's shallows and the near shore open
			continue
		var tall := rng.randf_range(0.8, 1.6) * (0.75 + clump)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.12, 0.12))
		xf.append([Transform3D(b.scaled(Vector3(1.0, tall, 1.0)), Vector3(x, h - 0.05, z)), rng.randf()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_mesh()
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k][0])
		mm.set_instance_custom_data(k, Color(xf[k][1], 0, 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = PROPS_SHADER
	mat.set_shader_parameter("kind", 1)
	props_mats.append(mat)
	reeds = MultiMeshInstance3D.new()
	reeds.name = "Reeds"
	reeds.multimesh = mm
	reeds.material_override = mat
	add_child(reeds)


# ------------------------------------------------------------------ creatures

func _load_creature(id: String) -> Creature:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
	var c := Creature.new()
	add_child(c)
	c.load_genome(g)
	return c


func _creatures() -> void:
	edge = _load_creature("merodeador")
	var ed := Adapter.loco_describe(edge, 0.8)
	var ectl = Ctl.new(Morph.analyse(ed), func(x, z): return height_at(x, z))
	var ep := Vector3(-10.4, 0.0, 1.2)
	ep.y = height_at(ep.x, ep.z)
	ectl.reset(ep, PI * 0.5)       # facing the water (+x)
	for k in 30:
		ectl.step(1.0 / 60.0, ep, PI * 0.5, Vector3.ZERO)
	Adapter.loco_apply(edge, ectl.pose, ed)
	wader = _load_creature("rondo")
	wader_desc = Adapter.loco_describe(wader, 1.0)
	wader_ctl = Ctl.new(Morph.analyse(wader_desc), func(x, z): return height_at(x, z))
	var p := _wade_pos(0.0)
	wader_ctl.reset(p, _wade_yaw(0.0))
	WaterLook.add_source(wader, 1.0)


func _wade_pos(s: float) -> Vector3:
	var a := s / ((WADE_R.x + WADE_R.y) * 0.5)
	var x := WADE_C.x + cos(a) * WADE_R.x
	var z := WADE_C.y + sin(a) * WADE_R.y
	return Vector3(x, height_at(x, z), z)


func _wade_yaw(s: float) -> float:
	var d := _wade_pos(s + 0.05) - _wade_pos(s)
	return atan2(d.x, d.z)


func _walk(dt: float) -> void:
	wade_s += WADE_SPEED * dt
	var p := _wade_pos(wade_s)
	var v := (_wade_pos(wade_s + 0.05) - p) / 0.05 * WADE_SPEED
	wader_ctl.step(dt, p, _wade_yaw(wade_s), v)
	Adapter.loco_apply(wader, wader_ctl.pose, wader_desc)


# ------------------------------------------------------------------ light, camera, split

func _environment() -> void:
	Clouds.apply("midday")
	var we := WorldEnvironment.new()
	env = EnvironmentFactory.make_environment()
	RenderTier.apply_world_environment(env)
	we.environment = env
	add_child(we)
	sun = EnvironmentFactory.make_sun()
	add_child(sun)
	WorldLight.configure_sun(sun, 3)
	day = DayNight.new()
	day.env = env
	day.sun = sun


func _camera_and_split() -> void:
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.near = 0.05
	camera.far = 4000.0
	add_child(camera)
	camera.make_current()
	RenderTier.apply_viewport(get_viewport())
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	sub = SubViewport.new()
	sub.size = get_viewport().get_visible_rect().size
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sub.msaa_3d = get_viewport().msaa_3d
	RenderTier.apply_viewport(sub)
	add_child(sub)
	sub_cam = Camera3D.new()
	sub_cam.fov = camera.fov
	sub_cam.near = camera.near
	sub_cam.far = camera.far
	sub.add_child(sub_cam)
	sub_cam.make_current()
	split_rect = TextureRect.new()
	split_rect.texture = sub.get_texture()
	split_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	split_rect.stretch_mode = TextureRect.STRETCH_SCALE
	split_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float split = 0.5;\nvoid fragment() { if (UV.x < split) { discard; } }\n"
	var cm := ShaderMaterial.new()
	cm.shader = sh
	split_rect.material = cm
	split_rect.visible = false
	layer.add_child(split_rect)
	divider = ColorRect.new()
	divider.color = Color(1, 1, 1, 0.85)
	divider.size = Vector2(2, 4000)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.visible = false
	layer.add_child(divider)
	RenderingServer.viewport_set_measure_render_time(sub.get_viewport_rid(), true)


func _hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	label = Label.new()
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)
	help_label = Label.new()
	help_label.anchor_top = 1.0
	help_label.anchor_bottom = 1.0
	help_label.position = Vector2(16, -150)
	help_label.add_theme_font_size_override("font_size", 15)
	help_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	help_label.add_theme_constant_override("outline_size", 4)
	help_label.text = "1-4: variante A-D (Mayús+1-4: lado derecho)   0: sin agua (coste de la escena sola)\n" + \
		"TAB: pantalla partida (la línea sigue al ratón)   T: hora del día   W: viento   V: siguiente vista fija\n" + \
		"R: onda (algo sale a la superficie)   Ratón: arrastrar para girar, rueda para acercar   H: ocultar ayuda\n" + \
		"Con pantalla partida la escena se dibuja dos veces: mide el coste con TAB apagado."
	layer.add_child(help_label)


func set_view(i: int) -> void:
	view = posmod(i, VIEWS.size())
	var v: Array = VIEWS[view] if i < VIEWS.size() or i >= VIEWS.size() + DEBUG_VIEWS.size() else DEBUG_VIEWS[i - VIEWS.size()]
	var pos: Vector3 = v[2]
	orbit_target = v[3]
	var d := pos - orbit_target
	orbit_dist = d.length()
	orbit_yaw = atan2(d.x, d.z)
	orbit_pitch = asin(clampf(d.y / orbit_dist, -1.0, 1.0))
	_place_camera()


func _place_camera() -> void:
	var dir := Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch))
	var pos := orbit_target + dir * orbit_dist
	pos.y = maxf(pos.y, height_at(pos.x, pos.z) + 0.25)
	camera.global_position = pos
	camera.look_at(orbit_target)
	sub_cam.global_transform = camera.global_transform


func set_tod(i: int) -> void:
	tod = posmod(i, TODS.size())
	var t: Dictionary = TODS[tod]
	Clouds.apply({"tod": clampf((float(t.hour) - 6.0) / 13.0, 0.0, 1.0), "cover": t.cover, "fog": 0.0})
	day.force_hour = t.hour
	day.force_light = t.light
	day.k = t.light
	day.update_now()
	sun.shadow_enabled = true
	if t.id == "overcast":
		# no overcast in the game yet: dim and soften the sun, grey the sky globals (a stand-in to judge the water under a flat light)
		sun.light_energy *= 0.22
		sun.light_angular_distance = 8.0
		var grey := Vector3(0.62, 0.65, 0.68)
		RenderingServer.global_shader_parameter_set("sky_zenith", grey * 0.85)
		RenderingServer.global_shader_parameter_set("sky_mid", grey)
		RenderingServer.global_shader_parameter_set("sky_horizon", grey * 1.08)
		RenderingServer.global_shader_parameter_set("sky_glow", Vector3.ZERO)
		RenderingServer.global_shader_parameter_set("sun_vis", 0.15)
		RenderingServer.global_shader_parameter_set("sun_color", Vector3(0.62, 0.64, 0.66))
		RenderingServer.global_shader_parameter_set("fog_color", grey)
	else:
		sun.light_angular_distance = 0.5 if RenderTier.is_hq() else 0.0


func set_wind(on: bool) -> void:
	wind_on = on
	for v in water:
		for m in water[v].mats:
			m.set_shader_parameter("wind", 0.85 if on else 0.0)
	for m in props_mats:
		m.set_shader_parameter("wind", 0.85 if on else 0.0)
	ground_mat.set_shader_parameter("wind", 0.85 if on else 0.0)


func set_variants(l: String, r: String) -> void:
	left = l
	right = r
	_apply_variants()


func set_split(on: bool, x := -1.0) -> void:
	split = on
	if x >= 0.0:
		split_x = x
	_apply_variants()


func _apply_variants() -> void:
	var base := (1 << LAYER_BASE) - 1
	var lbit := 0 if hide_water else 1 << (LAYER_BASE + VARIANTS.find(left))
	var rbit := 0 if hide_water else 1 << (LAYER_BASE + VARIANTS.find(right))
	camera.cull_mask = base | lbit
	sub_cam.cull_mask = base | rbit
	split_rect.visible = split
	divider.visible = split
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if split else SubViewport.UPDATE_DISABLED
	(split_rect.material as ShaderMaterial).set_shader_parameter("split", split_x)
	divider.position.x = split_x * get_viewport().get_visible_rect().size.x - 1.0


func splash() -> void:
	WaterLook.splash(Vector3(-1.5, LEVEL, -0.8), 1.0)


func _level_at(x: float, z: float) -> float:
	return LEVEL if height_at(x, z) < LEVEL + 0.02 else NAN


func _process(delta: float) -> void:
	_walk(delta)
	Clouds.set_time(Time.get_ticks_msec() / 1000.0)
	var pack := WaterLook.ripple_pack(delta, camera.global_position, [], _level_at)
	for v in water:
		for m in water[v].mats:
			WaterLook.apply_ripples(m, pack)
	if sub.size != Vector2i(get_viewport().get_visible_rect().size):
		sub.size = get_viewport().get_visible_rect().size
	sub_cam.global_transform = camera.global_transform
	frame_ms = lerpf(frame_ms, delta * 1000.0, clampf(delta * 4.0, 0.0, 1.0))
	gpu_ms = lerpf(gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1)
	if split:
		gpu_ms_right = lerpf(gpu_ms_right, RenderingServer.viewport_get_measured_render_time_gpu(sub.get_viewport_rid()), 0.1)
	_update_label()


func _update_label() -> void:
	if label == null:
		return
	var t: Dictionary = TODS[tod]
	var lines := []
	if hide_water:
		lines.append("Sin agua (para medir lo que cuesta la escena sola)")
	elif split:
		lines.append("Izquierda: %s" % WaterLook.NAMES[left])
		lines.append("Derecha:   %s" % WaterLook.NAMES[right])
	else:
		lines.append("Agua: %s" % WaterLook.NAMES[left])
	lines.append("%s · viento %s · vista: %s" % [t.es, "sí" if wind_on else "no", VIEWS[view][1]])
	var gpu := "GPU %.2f ms" % gpu_ms if gpu_ms > 0.0 else "GPU: sin medida en este renderizador"
	if split and gpu_ms_right > 0.0:
		gpu += " + %.2f ms (lado derecho)" % gpu_ms_right
	lines.append("Fotograma %.1f ms (%d fps) · %s · %s" % [frame_ms, Engine.get_frames_per_second(), gpu, RenderingServer.get_current_rendering_method()])
	label.text = "\n".join(lines)
	help_label.visible = help


func _unhandled_input(event: InputEvent) -> void:
	if capture:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_4:
			var v: String = VARIANTS[k - KEY_1]
			hide_water = false
			if event.shift_pressed:
				right = v
			else:
				left = v
			_apply_variants()
		elif k == KEY_0:
			hide_water = not hide_water
			_apply_variants()
		elif k == KEY_TAB:
			set_split(not split, get_viewport().get_mouse_position().x / get_viewport().get_visible_rect().size.x)
		elif k == KEY_T:
			set_tod(tod + 1)
		elif k == KEY_W:
			set_wind(not wind_on)
		elif k == KEY_V:
			set_view(view + 1)
		elif k == KEY_R:
			splash()
		elif k == KEY_H:
			help = not help
		elif k == KEY_ESCAPE:
			get_tree().quit()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			orbit_dist = maxf(orbit_dist * 0.9, 1.0)
			_place_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			orbit_dist = minf(orbit_dist * 1.1, 80.0)
			_place_camera()
	elif event is InputEventMouseMotion:
		if split:
			split_x = clampf(event.position.x / get_viewport().get_visible_rect().size.x, 0.02, 0.98)
			(split_rect.material as ShaderMaterial).set_shader_parameter("split", split_x)
			divider.position.x = event.position.x - 1.0
		if dragging:
			orbit_yaw -= event.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.004, -0.05, 1.45)
			_place_camera()
