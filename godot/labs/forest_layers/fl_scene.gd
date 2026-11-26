extends RefCounted
## Builds the lab scene under a parent node: terrain rings, stream, sky, sun, and the layers (grass, flowers, trees with 3 LODs, understorey,
## roots and litter, stream rocks, logs). `cfg` picks the look and the layer mode; `stats` collects instance counts per layer.
const World := preload("res://fl_world.gd")
const FM := preload("res://fl_mesh.gd")
const SH_GROUND := preload("res://shaders/fl_ground.gdshader")
const SH_PLANT := preload("res://shaders/fl_plant.gdshader")
const SH_TREE := preload("res://shaders/fl_tree.gdshader")
const SH_IMP := preload("res://shaders/fl_impostor.gdshader")
const SH_WATER := preload("res://shaders/fl_water.gdshader")
const SH_SKY := preload("res://shaders/fl_sky.gdshader")

const TREE_CHUNK := 80.0
const TREE_HALF := 400.0
# LOD bands (camera distance to the tree's origin, m). LOD0 out == LOD1 in, LOD1 out == impostor in.
const L0_OUT := Vector2(110.0, 140.0)
const L1_OUT := Vector2(300.0, 345.0)
const IMP_OUT := Vector2(1900.0, 2300.0)

var world := World.new()
var root: Node3D
var cfg: Dictionary
var stats := {}
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var _mats := {}
var _rule_tex: ImageTexture
var rtx := false          # Forward+ (the RTX tier): engine lighting instead of the baked look; UNTESTED here (no Vulkan driver for agents)

# ---------------------------------------------------------------- setup

func build(parent: Node, c: Dictionary) -> void:
	cfg = c
	for k in OS.get_environment("FL_OFF").split(","):
		if k != "":
			cfg[k] = false
	root = Node3D.new()
	root.name = "ForestLab"
	parent.add_child(root)
	var t0 := Time.get_ticks_msec()
	_make_rule_map()
	stats["t_rulemap_ms"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	_make_environment()
	_make_terrain()
	stats["t_terrain_ms"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	_make_water()
	if cfg.get("grass", true):
		_make_grass()
		_make_flowers()
	if cfg.get("trees", true):
		_make_trees()
	if cfg.get("layers", true) and cfg.get("trees", true):
		_make_layers()
	stats["t_place_ms"] = Time.get_ticks_msec() - t0

func _make_rule_map() -> void:
	var path := "user://fl_rule_map_%d_%d.png" % [World.SEED, World.MAP_N]
	var img: Image = null
	if FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null:
		img = world.bake_map()
		img.save_png(path)
	_rule_tex = ImageTexture.create_from_image(img)

func _shader_mat(sh: Shader, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func set_world_light(p: Dictionary) -> void:
	for k in p:
		RenderingServer.global_shader_parameter_set(k, p[k])

func _make_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = _shader_mat(SH_SKY)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	rtx = RenderingServer.get_current_rendering_method() == "forward_plus"
	if rtx:
		_rtx_environment()
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.926
		env.tonemap_white = 15.4
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 3.0 if rtx else 1.0
	sun.light_angular_distance = 0.5
	sun.light_color = Color.WHITE
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(cfg.get("shadow_m", 90.0))
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	root.add_child(sun)

## The full RTX-tier lighting of A161: SDFGI, volumetric fog, SSAO/SSIL, glow, aerial-perspective fog, AgX. Values are starting points for the owner's RTX.
func _rtx_environment() -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(cfg.get("rtx_exposure", 1.0))
	env.tonemap_white = 6.0
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.5
	env.sdfgi_energy = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.74, 0.92)
	env.fog_density = float(cfg.get("rtx_fog", 0.0006))
	env.fog_aerial_perspective = 0.7
	env.fog_sky_affect = 0.3
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = float(cfg.get("rtx_vfog", 0.004))
	env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	env.volumetric_fog_length = 200.0
	env.volumetric_fog_gi_inject = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05

func point_sun(dir_to_sun: Vector3) -> void:
	sun.transform = Transform3D(Basis.looking_at(-dir_to_sun.normalized(), Vector3.UP), Vector3.ZERO)

func _make_terrain() -> void:
	ground_mat = _shader_mat(SH_GROUND, {
		"rule_map": _rule_tex, "map_half": World.MAP_HALF,
		"mass": cfg.get("mass", Vector2(250.0, 420.0)),
		"layers": 1.0 if cfg.get("layers", true) else 0.0,
		"tint_red": cfg.get("tint_red", 0.08), "crown_broad": cfg.get("crown_broad", 1.0),
		"meadow_a": cfg.get("meadow_a", Color(0.30, 0.34, 0.05)), "meadow_b": cfg.get("meadow_b", Color(0.42, 0.40, 0.07)),
	})
	var rings := [
		[-100.0, 200.0, 200, 0.0, 0.0],
		[-400.0, 800.0, 200, 190.0, -0.2],
		[-1600.0, 3200.0, 200, 760.0, -0.4],
		[-6400.0, 12800.0, 200, 3000.0, -0.6],
	]
	var tris := 0
	for r in rings:
		var mesh := FM.terrain(world, r[0], r[0], r[1], r[2], r[3], r[4])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = ground_mat
		mi.name = "Terrain"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if r[1] > 300.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
		tris += mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	stats["terrain_tris"] = tris

func _make_water() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = FM.ribbon(world, -400.0, 400.0, 3.4, 160)
	mi.material_override = _shader_mat(SH_WATER)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# ---------------------------------------------------------------- MultiMesh helpers

class Bucket:
	var xf: Array[Transform3D] = []
	var cust: PackedColorArray = PackedColorArray()
	var col: PackedColorArray = PackedColorArray()

func _bucket_add(buckets: Dictionary, chunk: float, p: Vector3, xf: Transform3D, cust: Color, col: Color) -> void:
	var key := Vector2i(int(floor(p.x / chunk)), int(floor(p.z / chunk)))
	var b: Bucket = buckets.get(key)
	if b == null:
		b = Bucket.new()
		buckets[key] = b
	b.xf.append(xf)
	b.cust.append(cust)
	b.col.append(col)

## Turns buckets into MultiMeshInstance3D nodes; returns the instance count.
func _flush(name: String, buckets: Dictionary, mesh: Mesh, mat: Material, use_colors: bool, vis: Vector2, shadow: bool) -> int:
	var total := 0
	for key in buckets:
		var b: Bucket = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = b.xf.size()
		for i in b.xf.size():
			mm.set_instance_transform(i, b.xf[i])
			mm.set_instance_custom_data(i, b.cust[i])
			mm.set_instance_color(i, b.col[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%d_%d" % [name, key.x, key.y]
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis.y > 0.0:
			mi.visibility_range_begin = vis.x
			mi.visibility_range_end = vis.y
		root.add_child(mi)
		total += b.xf.size()
	stats[name + "_instances"] = total
	stats[name + "_nodes"] = buckets.size()
	return total

func _ground(x: float, z: float, sink: float = 0.0) -> Vector3:
	return Vector3(x, world.height(x, z) - sink, z)

# ---------------------------------------------------------------- grass and flowers

func _make_grass() -> void:
	var density: float = cfg.get("grass_density", 22.0)        # tufts per m2 inside the 60 x 60 m patch
	var half := World.PATCH * 0.5
	var layers: bool = cfg.get("layers", true)
	var tuft := FM.tuft(7, 11, 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = World.SEED + 100
	var near := {}
	var cell := 1.0 / sqrt(density)
	var n := int(ceil(2.0 * half / cell))
	var bh: float = cfg.get("grass_h", 0.62)
	for j in n:
		for i in n:
			var x := -half + (float(i) + rng.randf()) * cell
			var z := -half + (float(j) + rng.randf()) * cell
			var w := _grass_weight(x, z, layers)
			if rng.randf() > w:
				continue
			var p := _ground(x, z, 0.03)
			var sh := bh * rng.randf_range(0.65, 1.35) * (0.85 + 0.3 * world.n_patch.get_noise_2d(x, z))
			var sw := sh * rng.randf_range(1.2, 1.9)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sw, sh, sw))
			var warm := 0.5 + 0.5 * world.n_patch.get_noise_2d(x * 1.3 + 40.0, z * 1.3)
			var col := Color(lerpf(0.9, 1.15, warm), lerpf(1.05, 0.98, warm), lerpf(0.8, 0.62, warm), 1.0)
			_bucket_add(near, 10.0, p, Transform3D(basis, p), Color(rng.randf(), rng.randf(), rng.randf(), 0.0), col)
	var gp := {"kind": 0, "fade": Vector4(26.0, 40.0, 0.0, 0.0), "thin": Vector4(9.0, 38.0, 0.32, 0.0),
		"root_col": cfg.get("g_root", Color(0.035, 0.07, 0.012)), "mid_col": cfg.get("g_mid", Color(0.20, 0.28, 0.035)), "tip_col": cfg.get("g_tip", Color(0.50, 0.50, 0.09))}
	_flush("grass_near", near, tuft, _shader_mat(SH_PLANT, gp), true, Vector2(0.0, 75.0), true)
	# far set: bigger tufts, fades in while the near set fades out
	var far := {}
	var fdens: float = cfg.get("grass_far_density", 1.4)
	var fcell := 1.0 / sqrt(fdens)
	var fr := 105.0
	var fn := int(ceil(2.0 * fr / fcell))
	for j in fn:
		for i in fn:
			var x := -fr + (float(i) + rng.randf()) * fcell
			var z := -fr + (float(j) + rng.randf()) * fcell
			if Vector2(x, z).length() > fr:
				continue
			var w := _grass_weight(x, z, layers)
			if rng.randf() > w:
				continue
			var p := _ground(x, z, 0.03)
			var sh := bh * 2.1 * rng.randf_range(0.7, 1.3)
			var sw := sh * rng.randf_range(2.0, 3.0)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sw, sh, sw))
			var warm := 0.5 + 0.5 * world.n_patch.get_noise_2d(x * 1.3 + 40.0, z * 1.3)
			var col := Color(lerpf(0.9, 1.15, warm), lerpf(1.05, 0.98, warm), lerpf(0.8, 0.62, warm), 1.0)
			_bucket_add(far, 24.0, p, Transform3D(basis, p), Color(rng.randf(), rng.randf(), rng.randf(), 0.0), col)
	var fp := gp.duplicate()
	fp["fade"] = Vector4(95.0, 125.0, 22.0, 38.0)
	fp["thin"] = Vector4(60.0, 100.0, 0.5, 0.0)
	_flush("grass_far", far, tuft, _shader_mat(SH_PLANT, fp), true, Vector2(5.0, 175.0), false)

func _grass_weight(x: float, z: float, layers: bool) -> float:
	var cn := world.canopy(x, z)
	var dw := world.water_dist(x, z)
	var w := (1.0 - cn) * smoothstep(1.2, 3.5, dw)
	if layers:
		# light gaps in the forest carry grass too; the shaded floor does not
		w = maxf(w, cn * world.gap_light(x, z) * 0.55 * (1.0 - world.moisture(x, z) * 0.4))
	else:
		w = maxf(w, cn * 0.35)     # today: grass is laid by biome only, also under the canopy
	return clampf(w, 0.0, 1.0)

func _make_flowers() -> void:
	if not cfg.get("flowers", true):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = World.SEED + 200
	var half := 46.0
	var purple := {}
	var pc := 0.4
	var n := int(ceil(2.0 * half / pc))
	for j in n:
		for i in n:
			var x := -half + (float(i) + rng.randf()) * pc
			var z := -half + (float(j) + rng.randf()) * pc
			var f := smoothstep(0.1, 0.5, world.n_flower.get_noise_2d(x, z))
			if f <= 0.0 or rng.randf() > f * 0.9:
				continue
			if world.canopy(x, z) > 0.2 or world.water_dist(x, z) < 3.0:
				continue
			var p := _ground(x, z, 0.02)
			var h := rng.randf_range(0.55, 1.05)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * 0.9, h, h * 0.9))
			var hue := rng.randf()
			var col := Color(0.95, 0.08, 0.5, 1.0).lerp(Color(0.45, 0.12, 0.95, 1.0), hue * hue)
			col = col.lerp(Color(1.0, 0.45, 0.8, 1.0), rng.randf() * 0.25)
			_bucket_add(purple, 12.0, p, Transform3D(basis, p), Color(rng.randf(), rng.randf(), 1.0, 0.0), col)
	var fp := {"kind": 1, "fade": Vector4(46.0, 60.0, 0.0, 0.0), "thin": Vector4(30.0, 50.0, 0.4, 0.0)}
	_flush("flower_spike", purple, FM.spike(9, 5), _shader_mat(SH_PLANT, fp), true, Vector2(0.0, 80.0), false)
	var dais := {}
	var dc := 0.3
	var dn := int(ceil(2.0 * 40.0 / dc))
	for j in dn:
		for i in dn:
			var x := -40.0 + (float(i) + rng.randf()) * dc
			var z := -40.0 + (float(j) + rng.randf()) * dc
			var f := smoothstep(0.05, 0.4, world.n_flower2.get_noise_2d(x * 1.0 + 70.0, z))
			var yel := smoothstep(0.55, 0.8, world.n_flower.get_noise_2d(x * 0.6 - 30.0, z * 0.6)) * 0.5
			var q := maxf(f * 0.55, yel)
			if q <= 0.0 or rng.randf() > q:
				continue
			if world.canopy(x, z) > 0.2 or world.water_dist(x, z) < 3.0:
				continue
			var p := _ground(x, z, 0.02)
			var s := rng.randf_range(0.35, 0.6)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
			var col := Color(1.0, 1.0, 0.96, 1.0)
			if rng.randf() < yel / maxf(q, 0.001):
				col = Color(1.0, 0.72, 0.04, 1.0)
			_bucket_add(dais, 12.0, p, Transform3D(basis, p), Color(rng.randf(), rng.randf(), 1.0, 0.0), col)
	var dp := {"kind": 2, "fade": Vector4(36.0, 50.0, 0.0, 0.0), "thin": Vector4(25.0, 40.0, 0.4, 0.0)}
	_flush("flower_daisy", dais, FM.daisy(9), _shader_mat(SH_PLANT, dp), true, Vector2(0.0, 70.0), false)

# ---------------------------------------------------------------- trees

func _leaf_colour(rng: RandomNumberGenerator, x: float, z: float, conifer: bool) -> Color:
	var mood := world.crown_mood(x, z)
	var r := rng.randf()
	var c: Color
	if conifer:
		c = Color(0.045, 0.16, 0.05).lerp(Color(0.07, 0.24, 0.07), r * 0.6 + mood * 0.4)
	else:
		c = Color(0.06, 0.17, 0.04).lerp(Color(0.14, 0.30, 0.06), r * 0.5 + mood * 0.5)
		c = c.lerp(Color(0.22, 0.26, 0.05), smoothstep(0.7, 1.0, mood) * 0.6)
	var red: float = cfg.get("tint_red", 0.08)
	var q := rng.randf()
	if q < red:
		c = Color(0.22, 0.06, 0.03).lerp(Color(0.2, 0.11, 0.04), rng.randf())
	elif q < red * 1.7:
		c = Color(0.17, 0.14, 0.04)
	var k := float(cfg.get("leaf_k", 1.5)) * (0.35 if cfg.get("night", false) else 1.0)
	return Color(c.r * k, c.g * k, c.b * k)

func _tree_materials(lod_in: Vector2, lod_out: Vector2) -> ShaderMaterial:
	return _shader_mat(SH_TREE, {"kind": 0, "lod": Vector4(lod_in.x, lod_in.y, lod_out.x, lod_out.y)})

## One canopy tree: places LOD0 / LOD1 / impostor instances. `kind`: 0 conifer, 1 broadleaf. Returns the transform used (for roots, litter).
func _tree_instances(buckets: Array, kind: int, p: Vector3, height: float, crown_r: float, col: Color, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var lean := Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(0.0, 0.05))
	var basis := lean * Basis(Vector3.UP, yaw)
	var w := crown_r * 2.0
	var xf := Transform3D(basis.scaled(Vector3(w, height, w)), p)
	var cust := Color(col.r, col.g, col.b, rng.randf())
	_bucket_add(buckets[kind * 3], TREE_CHUNK, p, xf, cust, Color.WHITE)
	_bucket_add(buckets[kind * 3 + 1], TREE_CHUNK, p, xf, cust, Color.WHITE)
	var wc := (w * 1.05) if kind == 0 else (w * 1.15)
	var xi := Transform3D(Basis.IDENTITY.scaled(Vector3(wc, height * (1.0 if kind == 0 else 1.0), 1.0)), p)
	_bucket_add(buckets[kind * 3 + 2], TREE_CHUNK, p, xi, Color(0, 0, 0, 0), col * Color(1.15, 1.15, 1.15, 1.0))

var tree_list: Array = []      # [{p, kind, h, r}] for the layers

func _make_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = World.SEED + 300
	var buckets: Array = []
	for i in 6:
		buckets.append({})
	var conifer_share: float = cfg.get("conifer_share", 0.8)
	var density: float = cfg.get("tree_density", 1.0)
	var cell: float = cfg.get("tree_cell", 4.6)
	var half: float = cfg.get("tree_half", TREE_HALF)
	var n := int(ceil(2.0 * half / cell))
	var count := 0
	for j in n:
		for i in n:
			var x := -half + (float(i) + rng.randf()) * cell
			var z := -half + (float(j) + rng.randf()) * cell
			var cn := world.canopy(x, z)
			if cn <= 0.02 or rng.randf() > cn * density:
				continue
			var mo := world.moisture(x, z)
			var hb := world.height_base(x, z)
			var cs := conifer_share + (0.15 if hb > 200.0 else 0.0) - (0.25 * mo)
			var kind := 0 if rng.randf() < cs else 1
			var h := rng.randf_range(11.0, 20.0) if kind == 0 else rng.randf_range(11.0, 21.0)
			if rng.randf() < 0.03:
				h = rng.randf_range(24.0, 31.0)       # emergent giants
			var cr := h * (0.17 if kind == 0 else 0.24) * rng.randf_range(0.9, 1.15)
			var p := _ground(x, z, 0.1)
			var col := _leaf_colour(rng, x, z, kind == 0)
			_tree_instances(buckets, kind, p, h, cr, col, rng)
			tree_list.append({"p": p, "kind": kind, "h": h, "r": cr})
			count += 1
	# lone firs standing in the meadow (hero positions + a few random)
	var lone: Array = cfg.get("lone_firs", [])
	for L in lone:
		var x: float = L[0]
		var z: float = L[1]
		var h: float = L[2]
		var p := _ground(x, z, 0.1)
		var col := _leaf_colour(rng, x, z, true)
		_tree_instances(buckets, 0, p, h, h * 0.19, col, rng)
		tree_list.append({"p": p, "kind": 0, "h": h, "r": h * 0.19})
		count += 1
	stats["canopy_trees"] = count
	var fir0 := FM.fir(8, 10, 3)
	var fir1 := FM.fir(4, 8, 3)
	var br0 := FM.broadleaf(4, 1, 5)
	var br1 := FM.broadleaf(1, 1, 5)
	var card := FM.card()
	var shadow_range := float(cfg.get("shadow_m", 90.0)) + 60.0
	var m0 := _tree_materials(Vector2(-10.0, -5.0), L0_OUT)
	var m1 := _tree_materials(L0_OUT, L1_OUT)
	var mi_f := _shader_mat(SH_IMP, {"kind": 0, "lod": Vector4(L1_OUT.x, L1_OUT.y, IMP_OUT.x, IMP_OUT.y)})
	var mi_b := _shader_mat(SH_IMP, {"kind": 1, "lod": Vector4(L1_OUT.x, L1_OUT.y, IMP_OUT.x, IMP_OUT.y)})
	var margin := TREE_CHUNK * 0.75
	_flush("fir_lod0", buckets[0], fir0, m0, false, Vector2(0.0, L0_OUT.y + margin), true)
	_flush("fir_lod1", buckets[1], fir1, m1, false, Vector2(L0_OUT.x - margin, L1_OUT.y + margin), false)
	_flush("fir_imp", buckets[2], card, mi_f, true, Vector2(L1_OUT.x - margin, IMP_OUT.y + margin), false)
	_flush("broad_lod0", buckets[3], br0, m0, false, Vector2(0.0, L0_OUT.y + margin), true)
	_flush("broad_lod1", buckets[4], br1, m1, false, Vector2(L0_OUT.x - margin, L1_OUT.y + margin), false)
	_flush("broad_imp", buckets[5], card, mi_b, true, Vector2(L1_OUT.x - margin, IMP_OUT.y + margin), false)

# ---------------------------------------------------------------- the layers beyond the canopy (A121)

func _make_layers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = World.SEED + 400
	var near := Vector2(0.0, 150.0)
	# understorey shrubs and saplings
	var shr := {}
	var sc := 2.3
	var half := 130.0
	var n := int(ceil(2.0 * half / sc))
	for j in n:
		for i in n:
			var x := -half + (float(i) + rng.randf()) * sc
			var z := -half + (float(j) + rng.randf()) * sc
			var cn := world.canopy(x, z)
			if cn < 0.3:
				# forest edge: shrubs on the sunny rim of the clearing
				if cn > 0.02 and rng.randf() < 0.6:
					pass
				else:
					continue
			var mo := world.moisture(x, z)
			var gl := world.gap_light(x, z)
			var q := 0.25 + 0.4 * mo + 0.4 * gl
			if rng.randf() > q:
				continue
			var s := rng.randf_range(0.9, 2.7)
			var p := _ground(x, z, 0.05)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
			var col := Color(0.14, 0.38, 0.08).lerp(Color(0.26, 0.55, 0.10), rng.randf())
			if rng.randf() < 0.07:
				col = Color(0.45, 0.14, 0.06)
			_bucket_add(shr, 40.0, p, Transform3D(basis, p), Color(col.r, col.g, col.b, rng.randf()), Color.WHITE)
	_flush("understorey_shrub", shr, FM.shrub(1, 7), _shader_mat(SH_TREE, {"kind": 0, "lod": Vector4(-10.0, -5.0, 110.0, 150.0)}), false, near, false)
	# tree ferns in the wet, shaded ground
	var tf := {}
	var tc := 5.0
	var tn := int(ceil(2.0 * half / tc))
	for j in tn:
		for i in tn:
			var x := -half + (float(i) + rng.randf()) * tc
			var z := -half + (float(j) + rng.randf()) * tc
			var cn := world.canopy(x, z)
			var mo := world.moisture(x, z)
			if cn < 0.5 or rng.randf() > mo * mo * 0.9:
				continue
			var s := rng.randf_range(2.4, 5.0)
			var p := _ground(x, z, 0.05)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.3, s, s * 1.3))
			var col := Color(0.8, 1.0, 0.7)
			_bucket_add(tf, 40.0, p, Transform3D(basis, p), Color(0.2, 0.5, 0.1, rng.randf()), Color.WHITE)
	_flush("tree_fern", tf, FM.tree_fern(9), _shader_mat(SH_TREE, {"kind": 0, "lod": Vector4(-10.0, -5.0, 110.0, 150.0)}), false, near, false)
	# ground ferns
	var fe := {}
	var fc := 0.85
	var fh := 60.0
	var fn := int(ceil(2.0 * fh / fc))
	for j in fn:
		for i in fn:
			var x := -fh + (float(i) + rng.randf()) * fc
			var z := -fh + (float(j) + rng.randf()) * fc
			var cn := world.canopy(x, z)
			var mo := world.moisture(x, z)
			if cn < 0.4 or rng.randf() > (mo * 0.75 + 0.1):
				continue
			var s := rng.randf_range(0.5, 1.1)
			var p := _ground(x, z, 0.02)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
			_bucket_add(fe, 15.0, p, Transform3D(basis, p), Color(rng.randf(), rng.randf(), 0.7, 0.0), Color(0.9 + rng.randf() * 0.2, 1.0, 0.85, 1.0))
	_flush("fern", fe, FM.fern(9, 2), _shader_mat(SH_PLANT, {"kind": 3, "fade": Vector4(55.0, 70.0, 0.0, 0.0), "thin": Vector4(30.0, 60.0, 0.5, 0.0)}), true, Vector2(0.0, 100.0), false)
	# roots and litter at the canopy trees near the ground view
	var ro := {}
	var li := {}
	var root_mesh := FM.roots(5, 4)
	for t in tree_list:
		var p: Vector3 = t.p
		if absf(p.x) > 90.0 or absf(p.z) > 90.0:
			continue
		var tr: float = 0.05 * float(t.h) * (1.0 if int(t.kind) == 1 else 0.7)
		tr = clampf(tr, 0.25, 1.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tr, tr, tr))
		_bucket_add(ro, 40.0, p, Transform3D(basis, p + Vector3(0, 0.02, 0)), Color(1, 1, 1, 0), Color.WHITE)
		for k in 3:
			var a := rng.randf() * TAU
			var d := rng.randf_range(1.0, 4.0)
			var q := _ground(p.x + cos(a) * d, p.z + sin(a) * d, -0.01)
			var ls := rng.randf_range(1.2, 3.0)
			var lb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(ls, 1.0, ls))
			var lc := Color(1, 1, 1)
			if int(t.kind) == 1:
				lc = Color(1.5, 1.1, 0.7)     # broadleaf litter is warmer
			_bucket_add(li, 40.0, q, Transform3D(lb, q), Color(lc.r, lc.g, lc.b, 0), Color.WHITE)
	_flush("root_flare", ro, root_mesh, _shader_mat(SH_TREE, {"kind": 1, "lod": Vector4(-10.0, -5.0, 60.0, 90.0)}), false, Vector2(0.0, 150.0), false)
	_flush("litter_mat", li, FM.litter(3), _shader_mat(SH_TREE, {"kind": 1, "lod": Vector4(-10.0, -5.0, 40.0, 70.0)}), false, Vector2(0.0, 130.0), false)
	# stream rocks
	var ro2 := {}
	var z := -150.0
	while z < 150.0:
		z += rng.randf_range(0.25, 0.6)
		var sx := world.stream_x(z)
		for k in 2:
			var off := rng.randfn(0.0, 2.6)
			var x := sx + off
			var s := rng.randf_range(0.12, 0.5) * (2.2 if rng.randf() < 0.06 else 1.0)
			var p := _ground(x, z, s * 0.15)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
			var g := rng.randf_range(0.6, 1.0)
			_bucket_add(ro2, 40.0, p, Transform3D(basis, p), Color(g, g * 0.95, g * 0.9, 0), Color.WHITE)
	_flush("stream_rock", ro2, FM.rock(9), _shader_mat(SH_TREE, {"kind": 1, "moss": 0.5, "lod": Vector4(-10.0, -5.0, 150.0, 200.0)}), false, Vector2(0.0, 240.0), true)
	# fallen logs (A121): in the forest, flat ground, away from the stream
	var lg := {}
	var lc2 := 20.0
	var ln := int(ceil(2.0 * 160.0 / lc2))
	for j in ln:
		for i in ln:
			var x := -160.0 + (float(i) + rng.randf()) * lc2
			var zz := -160.0 + (float(j) + rng.randf()) * lc2
			var cn := world.canopy(x, zz)
			if cn < 0.5 or rng.randf() > 0.45 or world.slope(x, zz) > 0.12:
				continue
			var len := rng.randf_range(4.0, 9.0)
			var th := rng.randf_range(0.8, 1.5)
			var yaw := rng.randf() * TAU
			var p := _ground(x, zz, 0.0)
			var up := world.normal(x, zz)
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3(len, th * 1.5, th * 1.5))
			_bucket_add(lg, 60.0, p, Transform3D(basis, p), Color(1, 1, 1, 0), Color.WHITE)
	_flush("fallen_log", lg, FM.log_mesh(2), _shader_mat(SH_TREE, {"kind": 1, "moss": 0.9, "lod": Vector4(-10.0, -5.0, 170.0, 220.0)}), false, Vector2(0.0, 260.0), true)
