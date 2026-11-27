class_name FRVeg
extends Node3D
## Vegetation of the forest_real lab: rule-driven MultiMesh scattering (slope, moisture, clearing, stream) on the eroded terrain.
##  - trees: static, chunked 64 m, 3 LODs per chunk cross-faded per instance by a dither in the shader (no popping):
##    Poly Haven fir_sapling (CC0, decimated) conifers + procedural broadleaf crowns, far cone impostors
##  - grass: streamed around the camera (near 0-55 m dense tufts, mid 40-150 m larger sparse tufts), wind + distance shrink
##  - flowers: fireweed / daisy / buttercup patches placed by noise, meadow only
##  - undergrowth: Poly Haven shrub_03, shrub_04, fern_02 (CC0) in the forest, streamed
## MultiMesh was chosen over ProtonScatter: the scatter must rebuild around a moving camera at run time and ProtonScatter is an
## editor-time rule tool; the rules (slope, moisture, clearing, stream) are the same ones it would apply.

const TREE_CHUNK := 64.0
const GRID := 16

var data: FRData
var cam: Camera3D
var stats := {"trees": 0, "grass_near": 0, "grass_mid": 0, "flowers": 0, "undergrowth": 0, "clutter": 0, "props": 0}

var _mutex := Mutex.new()
var _results: Array = []
var _layers: Array = []
var _tree_todo: Array[Vector2i] = []
var _tree_inflight := 0
var _stream_timer := 0.0
var _n_patch_a := FastNoiseLite.new()
var _n_patch_b := FastNoiseLite.new()
var _n_patch_c := FastNoiseLite.new()
var _n_tint := FastNoiseLite.new()
var _n_dens := FastNoiseLite.new()
var _n_clump := FastNoiseLite.new()     # grass clumps: ground shows between them
var _n_seedpat := FastNoiseLite.new()   # patches of seed-head grass
var _n_fine := FastNoiseLite.new()      # fine-scale colour noise (second scale)
var _tree_meshes := {}      # species -> {hi: [Mesh], mid: [Mesh], far: Mesh}
var _lone_firs: Array[Vector3] = []   # x, z, height
var _mat_cache := {}

func build(d: FRData, c: Camera3D) -> void:
	data = d
	cam = c
	for nz in [_n_patch_a, _n_patch_b, _n_patch_c, _n_tint, _n_dens, _n_clump, _n_seedpat, _n_fine]:
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.fractal_octaves = 2
	_n_patch_a.seed = 11
	_n_patch_a.frequency = 0.016   # fireweed: large drifts
	_n_patch_b.seed = 23
	_n_patch_b.frequency = 0.02    # daisies
	_n_patch_c.seed = 37
	_n_patch_c.frequency = 0.03    # buttercups
	_n_tint.seed = 5
	_n_tint.frequency = 0.012
	_n_dens.seed = 91
	_n_dens.frequency = 0.007
	_n_clump.seed = 123
	_n_clump.frequency = 0.45
	_n_seedpat.seed = 7
	_n_seedpat.frequency = 0.03
	_n_fine.seed = 66
	_n_fine.frequency = 0.9
	_pick_lone_firs()
	_make_tree_meshes()
	_make_layers()
	for cz in GRID:
		for cx in GRID:
			_tree_todo.append(Vector2i(cx, cz))
	# nearest chunks to the camera first
	var cp := Vector2(cam.position.x, cam.position.z)
	_tree_todo.sort_custom(func(a, b):
		return (Vector2(-512 + (a.x + 0.5) * TREE_CHUNK, -512 + (a.y + 0.5) * TREE_CHUNK) - cp).length_squared() > (Vector2(-512 + (b.x + 0.5) * TREE_CHUNK, -512 + (b.y + 0.5) * TREE_CHUNK) - cp).length_squared())

# ------------------------------------------------------------------ materials and meshes

func _plant_mat(key: String, base: Color, tip: Color, height: float, fade_s: float, fade_e: float, app_s: float = 0.0, app_e: float = 0.0, vcol: bool = false, wind: float = 0.16) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_plant.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("tip_color", tip)
	m.set_shader_parameter("plant_height", height)
	m.set_shader_parameter("fade_start", fade_s)
	m.set_shader_parameter("fade_end", fade_e)
	m.set_shader_parameter("appear_start", app_s)
	m.set_shader_parameter("appear_end", app_e)
	m.set_shader_parameter("use_vertex_color", vcol)
	m.set_shader_parameter("wind_strength", wind)
	_mat_cache[key] = m
	return m

func _prop_mat(key: String, dir: String, prefix: String, has_arm: bool, moss: float, rough: float) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_prop.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/models/%s/%s_diff_1k.jpg" % [dir, prefix]))
	m.set_shader_parameter("normal_tex", load("res://assets/models/%s/%s_nor_gl_1k.jpg" % [dir, prefix]))
	if has_arm:
		m.set_shader_parameter("arm_tex", load("res://assets/models/%s/%s_arm_1k.jpg" % [dir, prefix]))
	m.set_shader_parameter("use_arm", has_arm)
	m.set_shader_parameter("moss_amount", moss)
	m.set_shader_parameter("roughness_val", rough)
	_mat_cache[key] = m
	return m

func _flat_prop_mat(key: String, col: Color, rough: float, fade_s: float, fade_e: float) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_prop.gdshader")
	m.set_shader_parameter("use_tex", false)
	m.set_shader_parameter("flat_color", col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("moss_amount", 0.0)
	m.set_shader_parameter("contact_span", 0.06)
	m.set_shader_parameter("fade_start", fade_s)
	m.set_shader_parameter("fade_end", fade_e)
	_mat_cache[key] = m
	return m

func _tex_mat(key: String, dir: String, prefix: String, lod_in: Vector2, lod_out: Vector2, tree_h: float, sway: float, flutter: float) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_tree.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/models/%s/%s_diff_1k.jpg" % [dir, prefix]))
	m.set_shader_parameter("normal_tex", load("res://assets/models/%s/%s_nor_gl_1k.jpg" % [dir, prefix]))
	m.set_shader_parameter("arm_tex", load("res://assets/models/%s/%s_arm_1k.jpg" % [dir, prefix]))
	m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("tree_height", tree_h)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("flutter", flutter)
	m.set_shader_parameter("lod_in_start", lod_in.x)
	m.set_shader_parameter("lod_in_end", lod_in.y)
	m.set_shader_parameter("lod_out_start", lod_out.x)
	m.set_shader_parameter("lod_out_end", lod_out.y)
	_mat_cache[key] = m
	return m

func _flat_mat(key: String, col: Color, lod_in: Vector2, lod_out: Vector2, tree_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_tree.gdshader")
	m.set_shader_parameter("use_tex", false)
	m.set_shader_parameter("flat_color", col)
	m.set_shader_parameter("tree_height", tree_h)
	m.set_shader_parameter("sway", 0.0)
	m.set_shader_parameter("lod_in_start", lod_in.x)
	m.set_shader_parameter("lod_in_end", lod_in.y)
	m.set_shader_parameter("lod_out_start", lod_out.x)
	m.set_shader_parameter("lod_out_end", lod_out.y)
	return m

func _leafy_mat(lod_in: Vector2, lod_out: Vector2, far: bool, tree_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_leafy.gdshader")
	m.set_shader_parameter("bark_ah", load("res://assets/pbr/bark_broad_ah.webp"))
	m.set_shader_parameter("bark_nr", load("res://assets/pbr/bark_broad_nr.webp"))
	m.set_shader_parameter("use_bark_tex", not far)
	m.set_shader_parameter("tree_height", tree_h)
	m.set_shader_parameter("far_lod", far)
	m.set_shader_parameter("lod_in_start", lod_in.x)
	m.set_shader_parameter("lod_in_end", lod_in.y)
	m.set_shader_parameter("lod_out_start", lod_out.x)
	m.set_shader_parameter("lod_out_end", lod_out.y)
	return m

# LOD distances (metres, from the camera to the instance): hi fades out 130-170, mid in 110-150 out 340-420, far in 330-410.
const HI_OUT := Vector2(130.0, 170.0)
const MID_IN := Vector2(110.0, 150.0)
const MID_OUT := Vector2(340.0, 420.0)
const FAR_IN := Vector2(330.0, 410.0)

func _conifer_mat(lod_in: Vector2, lod_out: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fr_conifer.gdshader")
	m.set_shader_parameter("bark_ah", load("res://assets/pbr/bark_pine_ah.webp"))
	m.set_shader_parameter("bark_nr", load("res://assets/pbr/bark_pine_nr.webp"))
	m.set_shader_parameter("lod_in_start", lod_in.x)
	m.set_shader_parameter("lod_in_end", lod_in.y)
	m.set_shader_parameter("lod_out_start", lod_out.x)
	m.set_shader_parameter("lod_out_end", lod_out.y)
	return m

func _make_tree_meshes() -> void:
	var fir := {"hi": [], "mid": [], "far": null, "h": []}
	for k in 3:
		var hm := FRMeshes.conifer(200 + k, 2)
		hm.surface_set_material(0, _conifer_mat(Vector2.ZERO, HI_OUT))
		var lm := FRMeshes.conifer(200 + k, 1)
		lm.surface_set_material(0, _conifer_mat(MID_IN, MID_OUT))
		fir["hi"].append(hm)
		fir["mid"].append(lm)
		fir["h"].append(1.0)
	var cone := FRMeshes.cone_tree()
	cone.surface_set_material(0, _flat_mat("cone", Color(0.045, 0.11, 0.045), FAR_IN, Vector2(1e5, 1e5 + 1.0), 12.0))
	fir["far"] = cone
	_tree_meshes["conifer"] = fir
	var bl := {"hi": [], "mid": [], "far": null, "h": [1.0, 1.0]}
	for k in 2:
		var hi := FRMeshes.broadleaf(100 + k, 2)
		hi.surface_set_material(0, _leafy_mat(Vector2.ZERO, HI_OUT, false, 12.0))
		var mid := FRMeshes.broadleaf(100 + k, 1)
		mid.surface_set_material(0, _leafy_mat(MID_IN, MID_OUT, false, 12.0))
		bl["hi"].append(hi)
		bl["mid"].append(mid)
	var far := FRMeshes.broadleaf(100, 0)
	far.surface_set_material(0, _leafy_mat(FAR_IN, Vector2(1e5, 1e5 + 1.0), true, 12.0))
	bl["far"] = far
	_tree_meshes["broadleaf"] = bl

# ------------------------------------------------------------------ trees

func _pick_lone_firs() -> void:
	# composed ones in front of the meadow presets (like the reference frames), then random ones
	_lone_firs.append(Vector3(14.0, 41.0, 11.5))
	_lone_firs.append(Vector3(-12.0, 21.0, 9.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var tries := 0
	while _lone_firs.size() < 16 and tries < 4000:
		tries += 1
		var x := rng.randf_range(-170.0, 210.0)
		var z := rng.randf_range(-70.0, 200.0)
		if data.meadow_w(x, z) < 0.92 or data.slope_deg(x, z) > 12.0:
			continue
		var ok := true
		for t in _lone_firs:
			if Vector2(t.x - x, t.y - z).length() < 34.0:
				ok = false
		if data.ctrl_base(x, z) != 0 or Vector2(x + 8.0, z - 52.0).length() < 22.0 or Vector2(x + 30.0, z - 40.0).length() < 22.0 or Vector2(x - 150.0, z - 95.0).length() < 26.0:
			ok = false   # keep the preset camera spots free
		if ok:
			_lone_firs.append(Vector3(x, z, rng.randf_range(9.0, 15.0)))

var _tree_pos_cache := {}

## Distance to the nearest tree of the (deterministic) tree layout, for placing camera presets clear of trunks.
func nearest_tree(x: float, z: float) -> float:
	var best := 1e9
	var cx0 := int(floor((x + 512.0) / TREE_CHUNK))
	var cz0 := int(floor((z + 512.0) / TREE_CHUNK))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cx := cx0 + dx
			var cz := cz0 + dz
			if cx < 0 or cz < 0 or cx >= GRID or cz >= GRID:
				continue
			var key := Vector2i(cx, cz)
			if not _tree_pos_cache.has(key):
				var r := _gen_tree_chunk(cx, cz)
				var pts := PackedVector2Array()
				for buf in r["bufs"]:
					for i in range(0, buf.size(), 16):
						pts.append(Vector2(buf[i + 3], buf[i + 11]))
				_tree_pos_cache[key] = pts
			for p in _tree_pos_cache[key]:
				best = minf(best, Vector2(p.x - x, p.y - z).length())
	return best

func _put(buf: PackedFloat32Array, pos: Vector3, yaw: float, sxz: float, sy: float, tint: Color, phase: float) -> void:
	var c := cos(yaw)
	var s := sin(yaw)
	buf.append_array([c * sxz, 0.0, s * sxz, pos.x, 0.0, sy, 0.0, pos.y, -s * sxz, 0.0, c * sxz, pos.z, tint.r, tint.g, tint.b, phase])

func _broadleaf_tint(rng: RandomNumberGenerator) -> Color:
	var r := rng.randf()
	if r < 0.05:
		return Color.from_hsv(rng.randf_range(0.0, 0.08), 0.65, rng.randf_range(0.38, 0.55))     # red / brown specks (A157 look 2)
	if r < 0.19:
		return Color.from_hsv(rng.randf_range(0.14, 0.18), 0.6, rng.randf_range(0.42, 0.55))    # yellow green
	return Color.from_hsv(rng.randf_range(0.2, 0.3), rng.randf_range(0.5, 0.75), rng.randf_range(0.38, 0.56))

func _gen_tree_chunk(cx: int, cz: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = cx * 7919 + cz * 104729 + 13
	var x0 := -512.0 + cx * TREE_CHUNK
	var z0 := -512.0 + cz * TREE_CHUNK
	# buffers: conifer a, b, c, broadleaf 0, 1
	var bufs: Array = []
	for _i in 5:
		bufs.append(PackedFloat32Array())
	var ymin := 1e9
	var ymax := -1e9
	var count := 0
	var spacing := 5.2
	var n := int(ceil(TREE_CHUNK / spacing))
	for j in n:
		for i in n:
			var x := x0 + (i + rng.randf()) * spacing
			var z := z0 + (j + rng.randf()) * spacing
			if x > 505.0 or x < -505.0 or z > 505.0 or z < -505.0:
				continue
			var mw := data.meadow_w(x, z)
			var rr := rng.randf()
			var rs := rng.randf()
			var ry := rng.randf()
			if mw > 0.6:
				# meadow proper: only a few young firs
				if rr < 0.006:
					var ys := data.h(x, z)
					var hgt_s := 1.4 + rs * 2.2
					var vs := 0 if rs < 0.5 else 2
					var mhs: float = _tree_meshes["conifer"]["h"][vs]
					_put(bufs[vs], Vector3(x, ys - 0.05, z), ry * TAU, hgt_s / mhs * 0.55, hgt_s / mhs, Color(1, 1, 1), rng.randf())
					ymin = minf(ymin, ys)
					ymax = maxf(ymax, ys + 5.0)
					count += 1
				continue
			if mw >= 0.45:
				continue
			var b := data.ctrl_base(x, z)
			var ov := data.ctrl_overlay(x, z)
			if b == 5 or (ov == 4 and data.ctrl_blend(x, z) > 0.25) or (ov == 2 and data.ctrl_blend(x, z) > 0.45):
				continue
			var sl := data.slope_deg(x, z)
			var y := data.h(x, z)
			if sl > 36.0 or y > 104.0:
				continue
			var dn := _n_dens.get_noise_2d(x, z)
			var dens := clampf(0.8 + dn * 0.9, 0.0, 1.0)
			if mw > 0.1:
				dens *= (0.45 - mw) / 0.35 * 0.8
			if dn < -0.62:
				continue   # light gap
			if rr > dens:
				continue
			var moist := data.moist(x, z)
			var p_conifer := 0.52 + clampf((y - 40.0) / 120.0, 0.0, 0.35) + clampf((sl - 18.0) / 60.0, 0.0, 0.2) - moist * 0.3
			if rs < p_conifer:
				var hgt := rng.randf_range(8.0, 19.0) * (1.0 - clampf(sl / 80.0, 0.0, 0.3))
				var v := rng.randi() % 3
				var mh: float = _tree_meshes["conifer"]["h"][v]
				var wide := rng.randf_range(0.85, 1.2)
				var t := rng.randf_range(0.85, 1.08)
				_put(bufs[v], Vector3(x, y - 0.1, z), ry * TAU, hgt / mh * wide, hgt / mh, Color(t, t * 1.02, t * 0.95), rng.randf())
			else:
				var hgt := rng.randf_range(9.0, 17.0)
				var wide := rng.randf_range(0.85, 1.25)
				_put(bufs[3 + (rng.randi() & 1)], Vector3(x, y - 0.1, z), ry * TAU, hgt * wide, hgt, _broadleaf_tint(rng), rng.randf())
			ymin = minf(ymin, y)
			ymax = maxf(ymax, y + 22.0)
			count += 1
	for t in _lone_firs:
		if t.x >= x0 and t.x < x0 + TREE_CHUNK and t.y >= z0 and t.y < z0 + TREE_CHUNK:
			var y := data.h(t.x, t.y)
			var v := rng.randi() % 2
			var v2 := 0 if v == 0 else 2
			var mh: float = _tree_meshes["conifer"]["h"][v2]
			_put(bufs[v2], Vector3(t.x, y - 0.1, t.y), rng.randf() * TAU, t.z / mh, t.z / mh, Color(1, 1, 1), rng.randf())
			ymin = minf(ymin, y)
			ymax = maxf(ymax, y + 20.0)
			count += 1
	return {"kind": "tree", "cx": cx, "cz": cz, "bufs": bufs, "ymin": ymin, "ymax": ymax, "count": count}

func _mmi(mesh: Mesh, buf: PackedFloat32Array, aabb: AABB, shadows: bool, vis_begin: float, vis_end: float, gi: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = aabb
	# SDFGI voxelises STATIC geometry: only the tree LODs 0 and 1 feed it (no grass, flowers, undergrowth, far cones), everything else stays out of the GI volume
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if gi else GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_begin = vis_begin
		mi.visibility_range_end = vis_end
	return mi

func _apply_tree_chunk(r: Dictionary) -> void:
	if r["count"] == 0:
		return
	var x0: float = -512.0 + float(r["cx"]) * TREE_CHUNK
	var z0: float = -512.0 + float(r["cz"]) * TREE_CHUNK
	var aabb := AABB(Vector3(x0 - 10.0, r["ymin"] - 4.0, z0 - 10.0), Vector3(TREE_CHUNK + 20.0, r["ymax"] - r["ymin"] + 10.0, TREE_CHUNK + 20.0))
	var holder := Node3D.new()
	holder.name = "Trees_%d_%d" % [r["cx"], r["cz"]]
	add_child(holder)
	for k in 5:
		var buf: PackedFloat32Array = r["bufs"][k]
		if buf.is_empty():
			continue
		var sp := "conifer" if k < 3 else "broadleaf"
		var v := k if k < 3 else k - 3
		var ts: Dictionary = _tree_meshes[sp]
		holder.add_child(_mmi(ts["hi"][v], buf, aabb, true, 0.0, 240.0, true))
		holder.add_child(_mmi(ts["mid"][v], buf, aabb, true, 50.0, 520.0, true))
		holder.add_child(_mmi(ts["far"], buf, aabb, false, 250.0, 0.0))
		stats["trees"] += buf.size() / 16

# ------------------------------------------------------------------ streamed layers (grass, flowers, undergrowth)

func _make_layers() -> void:
	# round 2: three species. Tussock blades at half the round-1 width (0.05 -> 0.026 m), fine grass as alpha-blade cards, seed-head grass
	var tuft_hi := FRMeshes.grass_tuft(11, 0.62, 0.026, 0.11, 1)
	var tuft_mid := FRMeshes.grass_tuft(7, 0.78, 0.05, 0.2, 2)
	var tuft_edge := FRMeshes.grass_tuft(7, 0.4, 0.03, 0.14, 3)
	var cards := FRMeshes.grass_cards(0.34, 0.5, 5)
	var seedg := FRMeshes.seed_grass(6, 0.8, 9)
	tuft_hi.surface_set_material(0, _plant_mat("g_hi", Color(0.08, 0.14, 0.03), Color(0.40, 0.46, 0.12), 0.62, 40.0, 57.0))
	tuft_mid.surface_set_material(0, _plant_mat("g_mid", Color(0.08, 0.14, 0.03), Color(0.40, 0.46, 0.12), 0.78, 128.0, 152.0, 42.0, 60.0))
	tuft_edge.surface_set_material(0, _plant_mat("g_edge", Color(0.06, 0.11, 0.03), Color(0.3, 0.38, 0.1), 0.4, 40.0, 57.0))
	var card_mat := _plant_mat("g_cards", Color(0.09, 0.16, 0.035), Color(0.42, 0.5, 0.13), 0.5, 40.0, 57.0)
	card_mat.set_shader_parameter("card_mode", true)
	card_mat.set_shader_parameter("card_blades", 9.0)
	cards.surface_set_material(0, card_mat)
	seedg.surface_set_material(0, _plant_mat("g_seed", Color(0.1, 0.16, 0.04), Color(0.46, 0.5, 0.15), 0.8, 40.0, 57.0))
	_layers.append({"name": "grass_near", "chunk": 24.0, "radius": 62.0, "mode": "grass", "meshes": [cards, tuft_hi, seedg], "species": 3, "dm": 13.0, "df": 0.0, "sc": 1.0, "stat": "grass_near", "shadows": false, "max_alt": 45.0})
	_layers.append({"name": "grass_mid", "chunk": 48.0, "radius": 158.0, "mode": "grass", "meshes": [tuft_mid], "dm": 2.6, "df": 0.0, "sc": 1.0, "stat": "grass_mid", "shadows": false, "max_alt": 120.0})
	# the forest floor and meadow border get short grass too, so the PBR ground is never bare near the camera
	_layers.append({"name": "grass_floor", "chunk": 24.0, "radius": 40.0, "mode": "grass", "meshes": [tuft_edge], "dm": 0.0, "df": 3.0, "sc": 0.8, "stat": "grass_near", "shadows": false, "max_alt": 30.0})
	var fw := FRMeshes.fireweed(7)
	fw.surface_set_material(0, _plant_mat("fireweed", Color.WHITE, Color.WHITE, 0.95, 62.0, 80.0, 0.0, 0.0, true, 0.1))
	var dz := FRMeshes.daisy(9)
	dz.surface_set_material(0, _plant_mat("daisy", Color.WHITE, Color.WHITE, 0.4, 52.0, 70.0, 0.0, 0.0, true, 0.08))
	_layers.append({"name": "flowers", "chunk": 32.0, "radius": 78.0, "mode": "flowers", "meshes": [fw, dz, dz], "stat": "flowers", "shadows": false, "max_alt": 60.0})
	var shrubs: Array = []
	var sh_scale: Array = []
	for k in ["a", "b", "c", "d"]:
		var m: ArrayMesh = load("res://assets/models/shrub_03_shrub_03_%s_hi.res" % k).duplicate()
		m.surface_set_material(0, _tex_mat("shrub3", "shrub_03", "shrub_03", Vector2.ZERO, Vector2(70.0, 100.0), 1.0, 0.02, 0.02))
		shrubs.append(m)
	var sh4: ArrayMesh = load("res://assets/models/shrub_04_shrub_04_hi.res").duplicate()
	sh4.surface_set_material(0, _tex_mat("shrub4", "shrub_04", "shrub_04", Vector2.ZERO, Vector2(70.0, 100.0), 1.0, 0.02, 0.02))
	var ferns: Array = []
	for k in ["a", "b", "c", "d"]:
		var m: ArrayMesh = load("res://assets/models/fern_02_fern_02_%s_hi.res" % k).duplicate()
		m.surface_set_material(0, _tex_mat("fern", "fern_02", "fern_02", Vector2.ZERO, Vector2(70.0, 100.0), 1.0, 0.02, 0.05))
		ferns.append(m)
	# meshes: 4 shrubs, shrub_04, 4 ferns
	_layers.append({"name": "undergrowth", "chunk": 40.0, "radius": 105.0, "mode": "under", "meshes": shrubs + [sh4] + ferns, "stat": "undergrowth", "shadows": false, "max_alt": 90.0})
	# --- ground clutter (round 2): small things 0-25 m, big props to 90 m ---
	var pebbles: Array = []
	for k in 3:
		var pm := FRMeshes.pebble(40 + k)
		pm.surface_set_material(0, _flat_prop_mat("pebble", Color(0.36, 0.34, 0.31), 0.8, 18.0, 26.0))
		pebbles.append(pm)
	var cone := FRMeshes.pinecone()
	cone.surface_set_material(0, _flat_prop_mat("cone", Color(0.2, 0.12, 0.07), 0.9, 18.0, 26.0))
	var fung := FRMeshes.fungus()
	fung.surface_set_material(0, _flat_prop_mat("fungus", Color(0.55, 0.3, 0.17), 0.6, 18.0, 26.0))
	var sticks: Array = []
	for k in 2:
		var st := FRMeshes.stick(60 + k)
		st.surface_set_material(0, _flat_prop_mat("stick", Color(0.24, 0.16, 0.1), 0.9, 16.0, 24.0))
		sticks.append(st)
	var branches: Array = []
	for k in ["a", "b", "c"]:
		var bm: ArrayMesh = load("res://assets/models/dry_branches_medium_01_dry_branches_medium_01_%s_hi.res" % k).duplicate()
		bm.surface_set_material(0, _prop_mat("branch", "dry_branches_medium_01", "dry_branches_medium_01", true, 0.0, 0.9))
		branches.append(bm)
	# meshes: 0-2 pebbles, 3 cone, 4 fungus, 5-6 sticks, 7-9 branches
	_layers.append({"name": "clutter", "chunk": 24.0, "radius": 30.0, "mode": "clutter", "meshes": pebbles + [cone, fung] + sticks + branches, "stat": "clutter", "shadows": false, "max_alt": 12.0})
	var rocks: Array = []
	for k in ["01", "02", "03", "04", "05", "06"]:
		var rm: ArrayMesh = load("res://assets/models/rock_moss_set_01_rock_moss_set_01_rock%s_hi.res" % k).duplicate()
		rm.surface_set_material(0, _prop_mat("rock", "rock_moss_set_01", "rock_moss_set_01", false, 0.35, 0.85))
		rocks.append(rm)
	var log_m: ArrayMesh = load("res://assets/models/dead_tree_trunk_02_dead_tree_trunk_02_hi.res").duplicate()
	log_m.surface_set_material(0, _prop_mat("log", "dead_tree_trunk_02", "dead_tree_trunk_02", true, 0.55, 0.9))
	var stump_m: ArrayMesh = load("res://assets/models/tree_stump_01_tree_stump_01_hi.res").duplicate()
	stump_m.surface_set_material(0, _prop_mat("stump", "tree_stump_01", "tree_stump_01", true, 0.5, 0.9))
	# meshes: 0-5 rocks, 6 log, 7 stump
	_layers.append({"name": "props", "chunk": 48.0, "radius": 100.0, "mode": "props", "meshes": rocks + [log_m, stump_m], "stat": "props", "shadows": true, "max_alt": 60.0})
	var lite := OS.get_environment("FR_LITE") != ""
	for L in _layers:
		if lite and L.has("dm"):
			L["dm"] = float(L["dm"]) * 0.3
			L["df"] = float(L["df"]) * 0.3
		L["loaded"] = {}
		L["pending"] = {}
		L["counts"] = {}

func _gen_layer(li: int, cx: int, cz: int) -> Dictionary:
	var L: Dictionary = _layers[li]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx, cz, li)) + 17
	var size: float = L["chunk"]
	var x0 := cx * size
	var z0 := cz * size
	var nm: int = L["meshes"].size()
	var bufs: Array = []
	for _i in nm:
		bufs.append(PackedFloat32Array())
	var ymin := 1e9
	var ymax := -1e9
	var decals: Array = []     # Forward+ decals: [x, ground y, z, yaw, width, depth, kind] (0 = contact AO blob, 1 = leaf drift)
	if x0 > 505.0 or z0 > 505.0 or x0 + size < -505.0 or z0 + size < -505.0:
		return {"kind": "layer", "li": li, "cx": cx, "cz": cz, "bufs": bufs, "ymin": 0.0, "ymax": 1.0, "count": 0}
	match L["mode"]:
		"grass":
			var dm: float = L["dm"]
			var df: float = L["df"]
			var mx := maxf(dm, df)
			var n := int(size * size * mx)
			for k in n:
				var x := x0 + rng.randf() * size
				var z := z0 + rng.randf() * size
				var rk := rng.randf()
				var rs := rng.randf()
				var rp := rng.randf()
				var ry := rng.randf()
				if x > 509.0 or x < -509.0 or z > 509.0 or z < -509.0:
					continue
				var mw := data.meadow_w(x, z)
				var dens := df + (dm - df) * mw
				# clumps: ground shows between them (mean factor ~0.85 keeps the count within 20 % of round 1)
				var clump := smoothstep(-0.3, 0.4, _n_clump.get_noise_2d(x, z))
				dens *= 0.35 + 1.0 * clump
				if rk * mx > dens:
					continue
				var b := data.ctrl_base(x, z)
				var ov := data.ctrl_overlay(x, z)
				var bl := data.ctrl_blend(x, z)
				if b == 5 or b == 2 or (ov == 4 and bl > 0.5) or (ov == 2 and bl > 0.35):
					continue
				var y := data.h(x, z)
				var tn := _n_tint.get_noise_2d(x, z) * 0.5 + 0.5
				var tf := _n_fine.get_noise_2d(x, z) * 0.5 + 0.5      # second colour scale (about 1 m)
				var tint := Color(lerpf(0.9, 1.5, tn), lerpf(1.0, 1.35, tn), lerpf(0.5, 0.65, tn)) * Color(1.0 + rp * 0.18 - 0.09, 1.0 + rp * 0.1 - 0.05, 1.0)
				tint *= Color(lerpf(0.82, 1.18, tf), lerpf(0.9, 1.1, tf), lerpf(0.9, 1.1, 1.0 - tf))
				var sc: float = (0.75 + rs * 0.6) * float(L["sc"]) * (0.55 + 0.45 * mw)
				var vi := 0
				var sy := sc * (0.85 + rp * 0.3)
				if L.has("species"):
					# fine cards 45 %, tussock 40 %, seed heads 5-50 % (patches)
					var ps := 0.06 + 0.42 * smoothstep(0.45, 0.75, _n_seedpat.get_noise_2d(x, z) * 0.5 + 0.5)
					if fposmod(rk * 977.0 + rs * 313.0, 1.0) < ps:
						vi = 2
					elif fposmod(rp * 631.0 + ry * 17.0, 1.0) < 0.5:
						vi = 0
					else:
						vi = 1
				# 12 % dry blades, half of them broken short (the rest of the sward stays green)
				var rd := fposmod(rs * 5113.0 + rk * 211.0, 1.0)
				if rd < 0.12:
					tint = Color(1.6, 1.35, 1.25) * Color(lerpf(0.9, 1.1, tf), 1.0, 1.0)
					if rd < 0.06:
						sy *= 0.55
				_put(bufs[vi], Vector3(x, y - 0.02, z), ry * TAU, sc, sy, tint, rp)
				ymin = minf(ymin, y)
				ymax = maxf(ymax, y)
		"flowers":
			var n := int(size * size * 4.0)
			for k in n:
				var x := x0 + rng.randf() * size
				var z := z0 + rng.randf() * size
				var rk := rng.randf()
				var rs := rng.randf()
				var ry := rng.randf()
				if x > 509.0 or x < -509.0 or z > 509.0 or z < -509.0:
					continue
				var mw := data.meadow_w(x, z)
				if mw < 0.7:
					continue
				var b := data.ctrl_base(x, z)
				if b != 0:
					continue
				var pa := smoothstep(0.27, 0.55, _n_patch_a.get_noise_2d(x, z) * 0.5 + 0.5)
				var pb := smoothstep(0.3, 0.58, _n_patch_b.get_noise_2d(x, z) * 0.5 + 0.5)
				var pc := smoothstep(0.5, 0.7, _n_patch_c.get_noise_2d(x, z) * 0.5 + 0.5)
				var y := data.h(x, z)
				# fireweed (0.04 scattered, 3.6 / m2 in drifts), daisies (0.03 / 3.9), buttercups (0.02 / 1.2); chosen by one random draw each
				if rk < (0.04 + 3.6 * pa) / 4.0:
					var t := Color(0.85 + rs * 0.25, 0.55 + rs * 0.3, 0.95 + rs * 0.3)
					var sc := 0.8 + rs * 0.5
					_put(bufs[0], Vector3(x, y - 0.02, z), ry * TAU, sc, sc, t, rs)
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + 1.2)
				elif rs < (0.03 + 3.9 * pb) / 4.0 * 0.5:
					var sc := 0.8 + rk * 0.5
					_put(bufs[1], Vector3(x, y - 0.02, z), ry * TAU, sc, sc, Color(1, 1, 1), rk)
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + 0.5)
				elif ry < (0.02 + 1.2 * pc) / 4.0 * 0.5:
					var sc := 0.7 + rs * 0.4
					_put(bufs[2], Vector3(x, y - 0.02, z), rk * TAU, sc, sc, Color(1.0, 0.82, 0.08), rs)
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + 0.5)
		"clutter":
			var n := int(size * size * 4.5)
			for k in n:
				var x := x0 + rng.randf() * size
				var z := z0 + rng.randf() * size
				var r1 := rng.randf()
				var r2 := rng.randf()
				var ry := rng.randf()
				var r3 := rng.randf()
				if x > 505.0 or x < -505.0 or z > 505.0 or z < -505.0:
					continue
				if data.is_water(x, z):
					continue
				var mw := data.meadow_w(x, z)
				var forest := 1.0 - smoothstep(0.1, 0.5, mw)
				var b := data.ctrl_base(x, z)
				var ov := data.ctrl_overlay(x, z)
				var sd := data.stream_dist(x, z)
				var y := data.h(x, z)
				var moist := data.moist(x, z)
				var shore := 1.0 - smoothstep(2.0, 12.0, sd)
				var rocky := 1.0 if (b == 5 or b == 2 or (ov == 2 and data.ctrl_blend(x, z) > 0.2)) else 0.0
				var tint := Color(1, 1, 1)
				var vi := -1
				var sc := 1.0
				# pebbles 0.5-1.2 per m2, up to 3.5 near water and rock (3-9 cm)
				var d_peb := 0.45 + 0.8 * forest + 3.0 * maxf(shore, rocky)
				var d_cone := 0.5 * forest
				var d_fung := 0.18 * forest * smoothstep(0.35, 0.6, moist)
				var d_stick := 1.4 * forest + 0.12
				var d_branch := 0.1 * forest
				var tot := d_peb + d_cone + d_fung + d_stick + d_branch
				var roll := r1 * 6.0     # 6 per m2 candidate budget
				if roll > tot:
					continue
				if roll < d_peb:
					vi = int(r2 * 2.999)
					sc = 0.035 + 0.075 * r3 * r3
					var g := 0.8 + 0.4 * r2
					tint = Color(g, g * 0.97, g * 0.92)
				elif roll < d_peb + d_cone:
					vi = 3
					sc = 0.05 + 0.04 * r3
					tint = Color(0.8 + 0.4 * r2, 0.8 + 0.3 * r2, 0.8)
				elif roll < d_peb + d_cone + d_fung:
					vi = 4
					sc = 0.04 + 0.07 * r3
					# cap colours: brown, ochre, red, pale
					var cc := r2
					tint = Color(0.9, 0.62, 0.35) if cc < 0.4 else (Color(1.3, 1.0, 0.45) if cc < 0.7 else (Color(1.9, 0.35, 0.3) if cc < 0.85 else Color(2.3, 2.1, 1.8)))
				elif roll < d_peb + d_cone + d_fung + d_stick:
					vi = 5 + int(r2 * 1.999)
					sc = 0.18 + 0.4 * r3
					tint = Color(0.8 + 0.5 * r2, 0.8 + 0.4 * r2, 0.8 + 0.3 * r2)
				else:
					vi = 7 + int(r2 * 2.999)
					sc = 0.4 + 0.5 * r3
				var sy := sc
				if vi >= 5 and vi <= 6:
					sy = sc
				_put(bufs[vi], Vector3(x, y - 0.005, z), ry * TAU, sc, sy, tint, y)
				ymin = minf(ymin, y)
				ymax = maxf(ymax, y + 0.4)
		"props":
			var area := size * size
			var n := int(area / 60.0)
			# stream boulders that fall in this chunk (radius from the foam mask, so foam and meshes agree)
			for r in data.stream_rocks:
				if r.x >= x0 and r.x < x0 + size and r.y >= z0 and r.y < z0 + size:
					var vi := int(fposmod(r.w * 7.0, 1.0) * 5.999)
					var rm: Mesh = L["meshes"][vi]
					var ab := rm.get_aabb()
					var radius := maxf(ab.size.x, ab.size.z) * 0.5
					var sc := r.z / radius * 1.15
					var y := data.h(r.x, r.y)
					var sink := 0.3
					var yo := y + (-ab.position.y - sink * ab.size.y) * sc
					_put(bufs[vi], Vector3(r.x, yo, r.y), r.w, sc, sc, Color(0.9, 0.92, 0.9), y)
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + ab.size.y * sc)
			for k in n:
				var x := x0 + rng.randf() * size
				var z := z0 + rng.randf() * size
				var r1 := rng.randf()
				var r2 := rng.randf()
				var r3 := rng.randf()
				var ry := rng.randf()
				if x > 500.0 or x < -500.0 or z > 500.0 or z < -500.0:
					continue
				if data.is_water(x, z) or data.stream_dist(x, z) < 3.5:
					continue
				var mw := data.meadow_w(x, z)
				var forest := 1.0 - smoothstep(0.1, 0.5, mw)
				var sl := data.slope_deg(x, z)
				var y := data.h(x, z)
				# per 60 m2 candidate: rocks about one per 150 m2 (more on slopes), logs one per 250 m2 and stumps one per 300 m2 in the forest
				var p_rock := (60.0 / 150.0) * (0.6 + 0.7 * smoothstep(8.0, 30.0, sl) + 0.5 * forest)
				var p_log := (60.0 / 250.0) * forest * (1.0 - smoothstep(18.0, 30.0, sl))
				var p_stump := (60.0 / 300.0) * forest * (1.0 - smoothstep(18.0, 30.0, sl))
				if r1 < p_rock:
					var vi := int(r2 * 5.999)
					var rm: Mesh = L["meshes"][vi]
					var ab := rm.get_aabb()
					var sc := (0.22 + 0.5 * r3 * r3) * (1.0 + 0.4 * smoothstep(15.0, 35.0, sl))
					var sink := 0.2 + 0.2 * rng.randf()       # sunk 20-40 %
					var yo := y + (-ab.position.y - sink * ab.size.y) * sc
					_put(bufs[vi], Vector3(x, yo, z), ry * TAU, sc, sc * (0.8 + 0.4 * r2), Color(0.85 + 0.3 * r3, 0.9 + 0.2 * r3, 0.85 + 0.25 * r3), y)
					decals.append([x, y, z, ry * TAU, maxf(ab.size.x, ab.size.z) * sc * 1.5, 1.2, 0])
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + ab.size.y * sc)
				elif r1 < p_rock + p_log:
					var lm: Mesh = L["meshes"][6]
					var ab := lm.get_aabb()
					var sc := 0.5 + 0.5 * r3
					var yaw := ry * TAU
					# lowest ground under the two ends (the log is 4 m long): rests on the high end, the low end hangs a little
					var ex := cos(yaw) * ab.size.x * 0.5 * sc
					var ez := -sin(yaw) * ab.size.x * 0.5 * sc
					var yg := minf(y, minf(data.h(x + ex, z + ez), data.h(x - ex, z - ez)))
					var yo := yg + (-ab.position.y - 0.18 * ab.size.y) * sc
					_put(bufs[6], Vector3(x, yo, z), yaw, sc, sc, Color(0.85 + 0.25 * r2, 0.85 + 0.2 * r2, 0.85 + 0.2 * r2), yg)
					decals.append([x, y, z, yaw, ab.size.x * sc * 1.15, 1.6, 0])
					decals.append([x + sin(yaw) * 0.5 * sc, y, z + cos(yaw) * 0.5 * sc, yaw, ab.size.x * sc * 0.8, 1.6, 1])
					ymin = minf(ymin, yg)
					ymax = maxf(ymax, yg + ab.size.y * sc + 1.0)
				elif r1 < p_rock + p_log + p_stump:
					var sm: Mesh = L["meshes"][7]
					var ab := sm.get_aabb()
					var sc := 0.45 + 0.5 * r3
					var yo := y + (-ab.position.y - 0.08 * ab.size.y) * sc
					_put(bufs[7], Vector3(x, yo, z), ry * TAU, sc, sc * (0.7 + 0.6 * r2), Color(0.85 + 0.25 * r2, 0.85 + 0.2 * r2, 0.85 + 0.2 * r2), y)
					decals.append([x, y, z, ry * TAU, ab.size.x * sc * 1.4, 1.2, 0])
					ymin = minf(ymin, y)
					ymax = maxf(ymax, y + ab.size.y * sc)
		"under":
			var n := int(size * size * 0.35)
			for k in n:
				var x := x0 + rng.randf() * size
				var z := z0 + rng.randf() * size
				var rk := rng.randf()
				var rs := rng.randf()
				var ry := rng.randf()
				var rv := rng.randf()
				if x > 505.0 or x < -505.0 or z > 505.0 or z < -505.0:
					continue
				var mw := data.meadow_w(x, z)
				var b := data.ctrl_base(x, z)
				var ov := data.ctrl_overlay(x, z)
				if b == 5 or b == 2 or (ov == 2 and data.ctrl_blend(x, z) > 0.3):
					continue
				var patch := smoothstep(-0.2, 0.5, _n_dens.get_noise_2d(x * 2.3, z * 2.3))
				var dens := (0.05 + 0.3 * patch) * (1.0 - smoothstep(0.1, 0.5, mw))      # forest only, thinning at the meadow edge
				dens += 0.02 * smoothstep(0.3, 0.9, mw) * (1.0 - smoothstep(0.9, 1.0, mw)) * patch   # shrubs at the border of the clearing
				if rk > dens / 0.35:
					continue
				if data.slope_deg(x, z) > 38.0:
					continue
				var y := data.h(x, z)
				var ym := data.moist(x, z)
				var variant: int
				var sc: float
				if rv < 0.38 + 0.2 * (1.0 - ym):
					variant = 5 + int(rs * 3.999)   # ferns
					sc = 1.6 + rk * 1.6
				elif rv < 0.8:
					variant = int(rs * 3.999)       # shrub_03
					sc = 2.4 + rk * 1.6
				else:
					variant = 4                     # shrub_04
					sc = 2.2 + rk * 1.6
				var t := Color(0.8 + rs * 0.35, 0.85 + rs * 0.25, 0.75 + rk * 0.2)
				_put(bufs[variant], Vector3(x, y - 0.02, z), ry * TAU, sc, sc, t, rs)
				ymin = minf(ymin, y)
				ymax = maxf(ymax, y + 2.0)
	var count := 0
	for bf in bufs:
		count += bf.size() / 16
	return {"kind": "layer", "li": li, "cx": cx, "cz": cz, "bufs": bufs, "ymin": ymin, "ymax": ymax, "count": count, "decals": decals}

var _decal_count := 0
var _decal_tex := {}

## Forward+ decals (ignored by Compatibility): a soft dark contact patch under logs, rocks and stumps (fake ambient occlusion), and a drift of dead leaves against logs.
func _make_decal(d: Array) -> Decal:
	var dc := Decal.new()
	dc.position = Vector3(d[0], d[1] + 0.2, d[2])
	dc.rotation.y = d[3]
	var w: float = d[4]
	var kind: int = d[6]
	dc.size = Vector3(w, d[5], w * (0.45 if kind == 1 else 1.0))
	dc.texture_albedo = _get_decal_tex(kind)
	dc.modulate = Color(1, 1, 1, 0.6 if kind == 0 else 0.85)
	dc.upper_fade = 0.4
	dc.lower_fade = 0.4
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 32.0
	dc.distance_fade_length = 12.0
	dc.cull_mask = 1
	return dc

func _get_decal_tex(kind: int) -> Texture2D:
	if _decal_tex.has(kind):
		return _decal_tex[kind]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	nz.fractal_octaves = 3
	nz.seed = 5 + kind
	var nz2 := FastNoiseLite.new()
	nz2.frequency = 0.5
	nz2.seed = 15
	for j in 128:
		for i in 128:
			var u := (i + 0.5) / 128.0 * 2.0 - 1.0
			var v := (j + 0.5) / 128.0 * 2.0 - 1.0
			var rr := sqrt(u * u + v * v)
			var edge := 1.0 - smoothstep(0.35, 1.0, rr + nz.get_noise_2d(i, j) * 0.25)
			if kind == 0:
				img.set_pixel(i, j, Color(0.02, 0.015, 0.01, edge * edge))
			else:
				var leaf := nz2.get_noise_2d(i, j) * 0.5 + 0.5
				var col := Color(0.35, 0.2, 0.08).lerp(Color(0.5, 0.36, 0.1), leaf).lerp(Color(0.22, 0.13, 0.06), nz.get_noise_2d(i + 30, j) * 0.5 + 0.5)
				var a := edge * smoothstep(0.25, 0.55, leaf)
				img.set_pixel(i, j, Color(col.r, col.g, col.b, a))
	var tex := ImageTexture.create_from_image(img)
	_decal_tex[kind] = tex
	return tex

func _apply_layer_chunk(r: Dictionary) -> void:
	var L: Dictionary = _layers[r["li"]]
	var key := Vector2i(r["cx"], r["cz"])
	L["pending"].erase(key)
	if r["count"] == 0:
		L["loaded"][key] = []
		L["counts"][key] = 0
		return
	var size: float = L["chunk"]
	var aabb := AABB(Vector3(r["cx"] * size - 2.0, r["ymin"] - 1.0, r["cz"] * size - 2.0), Vector3(size + 4.0, r["ymax"] - r["ymin"] + 3.0, size + 4.0))
	var nodes: Array = []
	for k in r["bufs"].size():
		var buf: PackedFloat32Array = r["bufs"][k]
		if buf.is_empty():
			continue
		var mi := _mmi(L["meshes"][k], buf, aabb, L["shadows"], 0.0, 0.0)
		add_child(mi)
		nodes.append(mi)
	if OS.get_environment("FR_TIER") != "light":
		for dd in r.get("decals", []):
			if _decal_count >= 420:
				break
			var dc := _make_decal(dd)
			add_child(dc)
			nodes.append(dc)
			_decal_count += 1
	L["loaded"][key] = nodes
	L["counts"][key] = r["count"]
	stats[L["stat"]] += r["count"]

func _job(kind: String, li: int, cx: int, cz: int) -> void:
	var r: Dictionary = _gen_tree_chunk(cx, cz) if kind == "tree" else _gen_layer(li, cx, cz)
	_mutex.lock()
	_results.append(r)
	_mutex.unlock()

var _missing := 0    # wanted chunks not loaded yet (the still-shot tool waits for 0)

func _update_streams() -> void:
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	var queued := 0
	_missing = 0
	for li in _layers.size():
		var L: Dictionary = _layers[li]
		var size: float = L["chunk"]
		var radius: float = L["radius"]
		var c0 := Vector2i(int(floor((p.x - radius) / size)), int(floor((p.y - radius) / size)))
		var c1 := Vector2i(int(floor((p.x + radius) / size)), int(floor((p.y + radius) / size)))
		var want := {}
		var alt := cam.global_position.y - data.h(p.x, p.y)
		var max_alt: float = L.get("max_alt", 1e9)
		for cz in range(c0.y, c1.y + 1):
			if alt > max_alt:
				break
			for cx in range(c0.x, c1.x + 1):
				var centre := Vector2((cx + 0.5) * size, (cz + 0.5) * size)
				if centre.distance_to(p) <= radius + size * 0.35:
					var key := Vector2i(cx, cz)
					want[key] = centre.distance_to(p)
		# queue nearest first
		var order := want.keys()
		order.sort_custom(func(a, b): return want[a] < want[b])
		for key in order:
			if L["loaded"].has(key):
				continue
			_missing += 1
			if L["pending"].has(key):
				continue
			if queued >= 6 or _tree_inflight + L["pending"].size() > 40:
				break
			L["pending"][key] = true
			WorkerThreadPool.add_task(_job.bind("layer", li, key.x, key.y))
			queued += 1
		# free what the camera left behind
		for key in L["loaded"].keys():
			var centre := Vector2((key.x + 0.5) * size, (key.y + 0.5) * size)
			if centre.distance_to(p) > radius + size * 1.4 or alt > max_alt:
				for nd in L["loaded"][key]:
					if is_instance_valid(nd):
						nd.queue_free()
				L["loaded"].erase(key)
				stats[L["stat"]] -= int(L["counts"].get(key, 0))   # stats = instances currently loaded
				L["counts"].erase(key)

func _process(dt: float) -> void:
	if data == null or cam == null:
		return
	# trees: a few chunk jobs in flight at a time, nearest first (the list is sorted far -> near, pop from the back)
	while _tree_inflight < 4 and not _tree_todo.is_empty():
		var c: Vector2i = _tree_todo.pop_back()
		_tree_inflight += 1
		WorkerThreadPool.add_task(_job.bind("tree", 0, c.x, c.y))
	_mutex.lock()
	var batch := _results.duplicate()
	_results.clear()
	_mutex.unlock()
	var budget := 0
	var rest: Array = []
	for r in batch:
		if budget >= 6:
			rest.append(r)
			continue
		budget += 1
		if r["kind"] == "tree":
			_tree_inflight -= 1
			_apply_tree_chunk(r)
		else:
			_apply_layer_chunk(r)
	if not rest.is_empty():
		_mutex.lock()
		_results.append_array(rest)
		_mutex.unlock()
	_stream_timer -= dt
	if _stream_timer <= 0.0:
		_stream_timer = 0.25
		_update_streams()

## True when the first tree wave and the streamed layers around the camera exist (used by the still-shot script).
func is_settled() -> bool:
	if not _tree_todo.is_empty() or _tree_inflight > 0 or _missing > 0:
		return false
	for L in _layers:
		if not L["pending"].is_empty():
			return false
	_mutex.lock()
	var n := _results.size()
	_mutex.unlock()
	return n == 0
