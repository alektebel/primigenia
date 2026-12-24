extends SceneTree
# FL1 report only: Star massif is not a placement gate until FL5.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
var setup_script

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	setup_script = load("res://game/stage/stage_setup.gd")
	var island := "star"
	for arg in OS.get_cmdline_user_args():
		if arg == "island=greybox":
			island = "greybox"
	for seed_n in [1, 7, 42]:
		var params := Cache.game_params(seed_n, island)
		var result := Cache.get_or_build(params)
		var entry: Dictionary = result.entry
		if entry.get("error", -1) != 0:
			printerr("first_loop sites island=star seed=%d generation failed" % seed_n)
			quit(1)
			return
		var data := Data.new()
		data.setup(entry, false)
		var probe := CporeWorld.new()
		probe.set_field(entry)
		probe.reset({"terrain": 2})
		var nest: Vector2 = setup_script.find_nest(data)
		var grazer = setup_script.loop_site(data, nest, "Grazer hollow", [], probe)
		var raider = setup_script.loop_site(data, nest, "Raider hollow", [grazer], probe) if grazer != null else null
		print("first_loop sites island=%s seed=%d nest=%s grazer=%s raider=%s ms=%d (Star report only, FL5)" % [island, seed_n, nest, grazer, raider, result.ms])
		if seed_n == 1 or island == "greybox":
			_map(data, nest, grazer, raider, island, seed_n)
	quit()

func _map(data, nest: Vector2, grazer, raider, island: String, seed_n: int) -> void:
	var img := Image.create(640, 640, false, Image.FORMAT_RGB8)
	for y in 640:
		for x in 640:
			var p := nest + (Vector2(x, y) - Vector2(320, 320)) * (260.0 / 640.0)
			var h: float = data.ground(p.x, p.y)
			var shade := clampf((h - 30.0) / 90.0, 0.1, 0.85)
			var c := Color(shade, shade, shade) if not data.is_pond_at(p.x, p.y) else Color(0.18, 0.3, 0.42)
			var d := p.distance_to(nest)
			if absf(d - 60.0) < 0.5 or absf(d - 90.0) < 0.5:
				c = Color.YELLOW
			if d < 2.0:
				c = Color.WHITE
			if grazer != null and p.distance_to(grazer) < 2.0:
				c = Color.GREEN
			if raider != null and p.distance_to(raider) < 2.0:
				c = Color.RED
			img.set_pixel(x, y, c)
	var dir := ProjectSettings.globalize_path("res://../docs/evidence/first-loop")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_jpg(dir.path_join("fl1-%s-map-seed%d.jpg" % [island, seed_n]), 0.94)
