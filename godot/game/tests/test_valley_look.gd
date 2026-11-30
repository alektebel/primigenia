extends RefCounted
# I1-1 step 6: the valley look switch (setting valley/look, --grey, console `look`).

const LookMapScript := preload("res://game/island/look_map.gd")
const Registry := preload("res://devtools/console/registry.gd")
const Commands := preload("res://devtools/console/commands_creature.gd")

func run(t) -> void:
	_test_blur_steps(t)
	_test_no_dry_grid(t)
	var game = Engine.get_main_loop().root.get_node_or_null("Game")
	if not t.check(game != null, "Game autoload"):
		return
	var saved_look = game.settings.get("valley/look", "dressed")
	var saved_arg: bool = game.grey_arg
	game.persist_settings = false
	game.grey_arg = false
	t.check(not game.settings.has("greybox/look"), "the old greybox/look key is gone from the defaults")
	t.check(game.set_valley_look("grey") and game.look_grey(), "look grey")
	t.check(game.set_valley_look("dressed") and not game.look_grey(), "look dressed")
	t.check(not game.set_valley_look("sepia"), "an unknown look is refused")
	t.eq(game.settings["valley/look"], "dressed", "a refused look changes nothing")
	game.grey_arg = true
	t.check(game.look_grey(), "--grey forces grey for the run")
	t.eq(game.settings["valley/look"], "dressed", "--grey does not touch the saved setting")
	game.grey_arg = false
	var r = Registry.new()
	Commands.register_all(r)
	t.check(r.execute("look grey").ok and game.look_grey(), "console: look grey")
	t.check(r.execute("look dressed").ok and not game.look_grey(), "console: look dressed")
	t.check(not r.execute("look").ok and not r.execute("look pink").ok, "console: bad usage fails with a sentence")
	game.settings["valley/look"] = saved_look
	game.grey_arg = saved_arg


# look-1128: the baked weight map has no hard rectangular steps. A hard square of weight 1 on 0 (what a biome or canopy cell bakes to) must come out of the
# blur with no neighbouring texels more than 40% apart, at the Star massif's 7.8 m texel (where the old blur did nothing) and at a 2 m texel.
func _test_blur_steps(t) -> void:
	for texel in [7.8, 2.0]:
		var n := 96
		var b := PackedByteArray()
		b.resize(n * n * 4)
		for j in n:
			for i in n:
				if i >= 30 and i < 60 and j >= 30 and j < 60:
					b[(j * n + i) * 4 + 1] = 255
		var out: PackedByteArray = LookMapScript._blur(b, n, texel, 15.0)
		var worst := 0
		for j in n - 1:
			for i in n - 1:
				var o := (j * n + i) * 4 + 1
				worst = maxi(worst, maxi(absi(int(out[o]) - int(out[o + 4])), absi(int(out[o]) - int(out[o + n * 4]))))
		t.check(worst <= 102, "look map blur at %.1f m texels: no hard rectangle edge (largest step %d of 255)" % [texel, worst])


# look-1128 (owner note 61de48): a grid of dark rounded rectangles over the valley floor. The terrain shader treated every cell whose routing level lay
# LIT_WATER_MIN_DEPTH over its ground as standing water and darkened it (wet band, bed). The routing level over dry floor reaches 0.5 m in scattered
# cells, so with 0.15 they showed as squares. The threshold must be the pond depth of TerrainData.is_pond, and along a 300 m line of the real island
# no cell may pass it unless it is a pond or a river cell.
func _test_no_dry_grid(t) -> void:
	var src := FileAccess.get_file_as_string("res://game/shaders/terrain_lit.gdshader")
	var re := RegEx.create_from_string("LIT_WATER_MIN_DEPTH = ([0-9.]+)")
	var m := re.search(src)
	if not t.check(m != null, "terrain_lit.gdshader declares LIT_WATER_MIN_DEPTH"):
		return
	var min_depth := float(m.get_string(1))
	t.check(min_depth >= 0.5, "LIT_WATER_MIN_DEPTH (%.2f) is at least the pond depth, so dry floor never darkens as wet" % min_depth)
	var TerrainCache = load("res://game/island/terrain_cache.gd")
	var entry: Dictionary = TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		return   # no cached island here: the threshold check above still holds
	var data = load("res://game/island/terrain_data.gd").new()   # a local copy: the Game autoload's island stays as the other tests left it
	data.setup(entry)
	var bad := 0
	for line_z in [105.0, 60.0, -40.0]:
		var x := -150.0
		while x < 150.0:
			var k: int = data.cell_index(x, line_z)
			if data.water_level[k] - data.height[k] > min_depth and not data.is_pond(k) and not data.is_river(k):
				bad += 1
			x += data.cell
	t.eq(bad, 0, "no dry cell on three 300 m lines passes the standing-water test")
