extends RefCounted
# I1-2 step 3: the look map (recipes, grey-box zones, Star bake from biome ids and canopy) and the keep-out helper.

const LookMap := preload("res://game/island/look_map.gd")
const Cache := preload("res://game/island/terrain_cache.gd")
const TerrainData := preload("res://game/island/terrain_data.gd")

func _data(island: String):
	var params := Cache.game_params(1, island)
	var entry := Cache.load_entry(params)
	if entry.is_empty():
		entry = Cache.build(params, CporeTerrain.new())
	var d := TerrainData.new()
	d.setup(entry, false)
	return d

func run(t) -> void:
	var rec: Dictionary = LookMap.recipes()
	t.check(rec.has("forest") and rec.has("meadow") and rec.has("bank"), "biome_looks.json has forest, meadow and bank recipes")
	for g in ["forest", "meadow", "bank"]:
		var v: Array = LookMap.layer_vectors(g)
		var sum: float = v[0].x + v[0].y + v[0].z + v[0].w + v[1].x + v[1].y + v[1].z + v[1].w
		t.check(v.size() == 2 and sum > 0.9 and sum < 1.1, "%s recipe layer weights sum to about 1 (%.2f)" % [g, sum])
	t.eq(LookMap.LAYER_NAMES.size(), 8, "8 layer names")
	t.check(LookMap.texture_side(1600.0) == 800 and LookMap.texture_side(8000.0) == 1024, "texture side: 2 m texels, capped at 1024")
	# grey box
	var d = _data("greybox")
	var t0 := Time.get_ticks_msec()
	var b: Dictionary = LookMap.bake(d)
	var ms := Time.get_ticks_msec() - t0
	print("look bake greybox: %d ms, %d squared, texel %.2f m" % [ms, b.n, b.texel])
	t.check(not b.is_empty() and b.n == 800 and b.bytes.size() == 800 * 800 * 4, "grey-box look bakes 800 x 800 RGBA8")
	var home: Vector4 = LookMap.weights_at(b, 0, 0)
	var shelf: Vector4 = LookMap.weights_at(b, 210, 0)
	var pond: Vector4 = LookMap.weights_at(b, 0, 40)
	var knoll: Vector4 = LookMap.weights_at(b, 0, -65)
	var far: Vector4 = LookMap.weights_at(b, 500, 300)
	t.check(home.y > 0.8 and home.x < 0.15, "home hollow is meadow %s" % home)
	t.check(shelf.x > 0.9 and shelf.y < 0.2, "the crest shelf is forest %s" % shelf)
	t.check(far.x > 0.9, "the outside land is forest %s" % far)
	t.check(pond.z > 0.4, "the pond has a bank %s" % pond)
	t.check(knoll.w > 0.5, "the knoll is a clearing %s" % knoll)
	var pass_floor: Vector4 = LookMap.weights_at(b, 0, -230)
	t.check(pass_floor.y > 0.5 and pass_floor.x < 0.6, "the pass channel floor carves meadow out of the forest %s" % pass_floor)
	t.check(LookMap.in_keep_out(b.keep_out, 0, 0) and LookMap.in_keep_out(b.keep_out, -65, -37.5) and LookMap.in_keep_out(b.keep_out, 5, -170), "keep-outs: nest, grazer hollow, pass guard")
	t.check(not LookMap.in_keep_out(b.keep_out, 100, 100), "keep-outs: open ground is free")
	t.check(LookMap.in_keep_out(b.keep_out, 0, -100), "keep-outs: the pass channel centre line")
	t.check(ms < 6000, "grey-box bake under 6 s (%d ms)" % ms)
	# Star massif
	var s = _data("star")
	t0 = Time.get_ticks_msec()
	var sb: Dictionary = LookMap.bake(s)
	ms = Time.get_ticks_msec() - t0
	print("look bake star: %d ms, %d squared, texel %.2f m" % [ms, sb.n, sb.texel])
	t.check(not sb.is_empty() and sb.n == 1024, "Star look bakes 1024 x 1024")
	var forest := 0
	var meadow := 0
	for k in sb.n * sb.n:
		if sb.bytes[k * 4] > 128:
			forest += 1
		if sb.bytes[k * 4 + 1] > 128:
			meadow += 1
	t.check(forest > 5000 and meadow > 5000, "Star has forest (%d) and meadow (%d) texels" % [forest, meadow])
	t.check(ms < 10000, "Star bake under 10 s (%d ms)" % ms)
	# a seed island without climate has no look
	var plain = TerrainData.new()
	plain.n = 8
	t.check(LookMap.bake(plain).is_empty(), "no climate maps and not the grey box: no look")
