extends SceneTree
## painted-2 seam check: one high camera over the meadow, the same frame with the grass on and off. The rows are mapped to their distance from the
## grass centre (the player) by marching the camera ray over the visual heightfield; the mean colour of a band with the grass is compared with the
## mean colour of the same band without it (the grass must not change what the ground looks like where it fades), and with the bare ground
## just beyond the fade. Delta E is CIE76 on the mean sRGB colours.
##   CPORE_GRASS_TIER=high CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 960x540 \
##     --script res://devtools/tools/painted_seam.gd -- [out=/abs/dir] [x=0] [z=0] [height=14]
const Cache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")

func _initialize() -> void:
	_run.call_deferred()

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer or c is Label3D:
			c.visible = false
		else:
			hide_ui(c)

static func lab(c: Color) -> Vector3:
	var lin := Vector3(_l(c.r), _l(c.g), _l(c.b))
	var x := (0.4124 * lin.x + 0.3576 * lin.y + 0.1805 * lin.z) / 0.95047
	var y := 0.2126 * lin.x + 0.7152 * lin.y + 0.0722 * lin.z
	var z := (0.0193 * lin.x + 0.1192 * lin.y + 0.9505 * lin.z) / 1.08883
	var fx := _f(x)
	var fy := _f(y)
	var fz := _f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))

static func _l(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

static func _f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0

static func delta_e(a: Color, b: Color) -> float:
	return lab(a).distance_to(lab(b))

func _run() -> void:
	await process_frame
	var out := ""
	var cx := 0.0
	var cz := 0.0
	var height := 14.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("x="):
			cx = a.trim_prefix("x=").to_float()
		elif a.begins_with("z="):
			cz = a.trim_prefix("z=").to_float()
		elif a.begins_with("height="):
			height = a.trim_prefix("height=").to_float()
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = 1
	game.settings["valley/look"] = "dressed"
	var params := Cache.game_params(1, "greybox")
	var entry := Cache.load_entry(params)
	if entry.is_empty():
		entry = Cache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	while island._building:
		await process_frame
	var dev = root.get_node("Dev")
	dev.fast_playtest.set_active(false)
	var fly := Camera3D.new()
	island.add_child(fly)
	fly.far = island.camera.far
	fly.fov = 62.0
	fly.current = true
	island.chase_enabled = false
	island.camera = fly
	island.debug_camera = fly
	game.camera = fly
	Clouds.frozen_time = 40.0
	island.day_night.force_light = 1.0
	island.day_night.force_hour = 12.5
	hide_ui(root)
	var np: Vector3 = dev.sites.find("alpha-hatch").pos
	var px := np.x + cx
	var pz := np.z + cz
	dev.console.registry.execute("tp %.3f %.3f" % [px, pz])
	var cam_pos := Vector3(px, game.visual_ground(px, pz) + height, pz + 8.0)
	fly.position = cam_pos
	fly.look_at(Vector3(px, game.visual_ground(px, pz - 90.0), pz - 90.0))
	var shots: Array = []
	for on in [true, false]:
		island.grass.visible = on
		Engine.time_scale = 1.0
		for i in 14:
			await process_frame
		Engine.time_scale = 0.0
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		shots.append(im)
		if out != "":
			DirAccess.make_dir_recursive_absolute(out)
			im.save_png(out.path_join("seam-%s.png" % ("grass" if on else "ground")))
	# Distance of each row (centre column) from the grass centre.
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var rows_d := PackedFloat32Array()
	rows_d.resize(h)
	for y in h:
		var ray := fly.project_ray_normal(Vector2(w * 0.5, y + 0.5))
		var d := -1.0
		var t := 1.0
		while t < 400.0:
			var p := cam_pos + ray * t
			if p.y < game.visual_ground(p.x, p.z):
				d = Vector2(p.x - px, p.z - pz).length()
				break
			t += 0.5
		rows_d[y] = d
	var bands := {"near_in 18-24 m": [18.0, 24.0], "near_fade 27-31 m": [27.0, 31.0], "mid 40-50 m": [40.0, 50.0], "far_in 62-72 m": [62.0, 72.0],
		"far_fade 78-88 m": [78.0, 88.0], "beyond 94-104 m": [94.0, 104.0]}
	var means := {}
	for name in bands:
		var r: Array = bands[name]
		var mg := Color(0, 0, 0)
		var mn := Color(0, 0, 0)
		var n := 0
		for y in h:
			if rows_d[y] >= r[0] and rows_d[y] <= r[1]:
				for x in range(int(w * 0.3), int(w * 0.7)):
					var a: Color = shots[0].get_pixel(x, y)
					var b: Color = shots[1].get_pixel(x, y)
					mg += a
					mn += b
					n += 1
		if n == 0:
			print("SEAM %s: no rows" % name)
			continue
		mg = Color(mg.r / n, mg.g / n, mg.b / n)
		mn = Color(mn.r / n, mn.g / n, mn.b / n)
		means[name] = [mg, mn]
		print("SEAM %s rows=%d grass=#%s ground-only=#%s  dE(grass, ground in the same band)=%.2f" % [name, n / int(w * 0.4), mg.to_html(false), mn.to_html(false), delta_e(mg, mn)])
	if means.has("far_fade 78-88 m") and means.has("beyond 94-104 m"):
		var inside: Color = means["far_fade 78-88 m"][0]
		var beyond: Color = means["beyond 94-104 m"][1]
		print("SEAM dE(grass band just inside the far fade, bare ground just beyond) = %.2f" % delta_e(inside, beyond))
	if means.has("near_fade 27-31 m") and means.has("near_in 18-24 m"):
		print("SEAM dE(grass 27-31 m, grass 18-24 m) = %.2f" % delta_e(means["near_fade 27-31 m"][0], means["near_in 18-24 m"][0]))
	Engine.time_scale = 1.0
	quit()
