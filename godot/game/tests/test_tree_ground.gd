extends RefCounted
# look-1128 (owner note 1c70b6, "these trees look good, the others were floating"): the base of every placed tree sits on the terrain that is
# DRAWN, at every LOD. The terrain is a geomipmapped mesh (terrain_chunks.gd), so the test samples the height under each instance at the viewer
# distances of every terrain LOD (TreeGround.drawn_ground, the CPU mirror of the mesh and its geomorph) and asserts that the instance's base,
# moved by the vertex-stage shift (tree_ground.gdshaderinc, mirrored by TreeGround.shift), is within FLOAT_MAX above it. Without the shift some
# trees float metres in the air (counted below as the baseline). Star massif flora (island_props.gd) and the greybox ring (paint_forest.gd).
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Placement := preload("res://game/island/flora_placement.gd")
const Props := preload("res://game/island/island_props.gd")
const FLOAT_MAX := 0.4   # metres a trunk base may stand above the drawn terrain (a trunk is 0.3-0.8 m thick; the base flare hides it)
const DISTANCES := [60.0, 100.0, 130.0, 200.0, 300.0, 450.0, 600.0, 800.0, 1000.0]   # across every LOD and geomorph band a tree is visible in

# {worst: highest base above the drawn terrain with the shift, raw: the same without, floating: instances over FLOAT_MAX without it}
func _measure(data, bases: Array) -> Dictionary:
	var worst := -1e9
	var raw := -1e9
	var floating := 0
	for b: Vector3 in bases:
		var any := false
		for d in DISTANCES:
			var drawn := TreeGround.drawn_ground(data, b.x, b.z, d)
			worst = maxf(worst, b.y + TreeGround.shift(data, b.x, b.z, d) - drawn)
			raw = maxf(raw, b.y - drawn)
			if b.y - drawn > FLOAT_MAX:
				any = true
		if any:
			floating += 1
	return {"worst": worst, "raw": raw, "floating": floating}

func run(t) -> void:
	# --- the Star massif's flora (trees and shrubs, close and far batches)
	var entry: Dictionary = Cache.get_or_build(Cache.game_params(1)).entry
	if t.eq(entry.get("error", -1), 0, "the Star massif builds"):
		var d := Data.new()
		d.setup(entry, false)
		var rows := Placement.recipes()
		var recipe := {}
		for r in rows:
			recipe[r.id] = r
		var bases: Array = []
		for rec in Placement.generate(d, {"nest": Vector2(0, 0), "wild": []}, 1, 0.34, rows):
			if recipe.get(rec.id, {}).get("form", "") in ["tree", "shrub"]:
				bases.append(rec.p)
		var m := _measure(d, bases)
		t.check(bases.size() > 1000, "Star massif: %d trees and shrubs sampled at %d distances" % [bases.size(), DISTANCES.size()])
		t.check(m.floating > 100, "the test sees the bug: %d Star trees float over %.1f m without the shift (worst %.2f m)" % [m.floating, FLOAT_MAX, m.raw])
		t.check(m.worst <= FLOAT_MAX, "Star massif: every tree base is within %.1f m of the drawn terrain at every LOD (worst %.2f m)" % [FLOAT_MAX, m.worst])
		print("TREE_GROUND star n=%d floating_before=%d worst_before=%.2f worst_after=%.2f" % [bases.size(), m.floating, m.raw, m.worst])
		# the tree and shrub materials declare the terrain uniforms (bound with the island's textures at build, TreeGround.bind)
		var props := Props.new()
		props.terrain = d
		for r in rows:
			props.recipe[r.id] = r
		for id in ["caramillo", "nieblon", "perlilla"]:
			var mat := props.geometry(id, 0, false).surface_get_material(0) as ShaderMaterial
			var names := mat.shader.get_shader_uniform_list().map(func(u): return u.name)
			t.check("tg_n" in names and "tg_vheight" in names, "%s follows the terrain LOD (tg_ uniforms)" % id)
		props.free()
	# --- the greybox valley forest ring
	for seed_n in [1, 7]:
		var e2: Dictionary = Cache.get_or_build(Cache.game_params(seed_n, "greybox")).entry
		if not t.eq(e2.get("error", -1), 0, "valley builds seed %d" % seed_n):
			continue
		var data := Data.new()
		data.setup(e2, false)
		var bases: Array = []
		for chunk in PaintForest.plan(data, seed_n, Vector2.ZERO).values():
			for key in chunk:
				if key == "ymin" or key == "ymax":
					continue
				var buf: PackedFloat32Array = chunk[key]
				for i in range(0, buf.size(), 16):
					bases.append(Vector3(buf[i + 3], buf[i + 7], buf[i + 11]))   # the instance origin, with its own trunk sink
		var m := _measure(data, bases)
		t.check(bases.size() > 1500, "valley seed %d: %d trees sampled" % [seed_n, bases.size()])
		t.check(m.worst <= FLOAT_MAX, "valley seed %d: every tree base is within %.1f m of the drawn terrain at every LOD (worst %.2f m, %d floated before)" % [seed_n, FLOAT_MAX, m.worst, m.floating])
		print("TREE_GROUND valley seed=%d n=%d floating_before=%d worst_before=%.2f worst_after=%.2f" % [seed_n, bases.size(), m.floating, m.raw, m.worst])
	# --- the shaders carry the shift
	for path in ["res://game/shaders/paint_foliage.gdshader", "res://game/shaders/flora.gdshader"]:
		var src := FileAccess.get_file_as_string(path)
		t.check(src.contains("tree_ground.gdshaderinc") and src.contains("tg_offset(MODEL_MATRIX"), "%s lowers its trees onto the drawn terrain" % path.get_file())
