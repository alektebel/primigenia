extends SceneTree
## ISL-B step 6 (docs/briefs/isl-b.md): stills of the draft island for the owner. Software GL, JPG.
##  - relief-map.jpg: hill-shaded map of the island with the chunk grid (64 cells = one terrain chunk) and the four bench viewpoints;
##  - flypath-sheet.jpg: 8 frames along a fly path from V1 out of the pass to V4.
## Run: LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 960x540 --script res://devtools/tools/island_stills.gd -- cache_dir=<dir> out=<dir>
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const FlyCamera := preload("res://devtools/fly_camera.gd")
const Bench := preload("res://devtools/tools/island_bench.gd")

## Eight stops: [x, z, eye above ground (or altitude if alt), looks at x, z]. Order: out of the nest, through the pass, over the gorge, the arch, up and away.
const PATH := [
	{"x": 0.0, "z": 0.0, "above": 2.0, "look": [250.0, 0.0]},
	{"x": 250.0, "z": 0.0, "above": 2.0, "look": [1581.0, 232.0]},
	{"x": 900.0, "z": 120.0, "above": 45.0, "look": [1581.0, 232.0]},
	{"x": 1500.0, "z": 400.0, "above": 90.0, "look": [-1953.0, 744.0]},
	{"x": 600.0, "z": 900.0, "alt": 350.0, "look": [-1953.0, 744.0]},
	{"x": -600.0, "z": 1700.0, "alt": 700.0, "look": [-1953.0, 744.0]},
	{"x": -1900.0, "z": 2500.0, "alt": 1000.0, "look": [0.0, 0.0]},
	{"x": -3000.0, "z": 3000.0, "alt": 1200.0, "look": [0.0, 0.0]},
]

var cache_dir := "user://terrain"
var out_dir := "res://../docs/evidence/island/isl-b"
var island_id := "draft"
var do_map := true
var do_path := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cache_dir="):
			cache_dir = a.trim_prefix("cache_dir=")
		elif a.begins_with("out="):
			out_dir = a.trim_prefix("out=")
		elif a.begins_with("only="):
			do_map = a.trim_prefix("only=") == "map"
			do_path = a.trim_prefix("only=") == "path"
	var absolute := ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(absolute)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.flyover = true
	game.settings.seed = 1
	game.settings.island = island_id
	game.settings.first_loop = false
	game.settings.wild = false
	game.settings.herds = false
	game.settings.secrets = false
	var res := Cache.get_or_build(Cache.game_params(1, island_id), cache_dir)
	var entry: Dictionary = res.entry
	if entry.get("error", -1) != 0:
		printerr("stills: no terrain")
		quit(1)
		return
	if do_map:
		await _map(entry, absolute.path_join("relief-map.jpg"))
	if not do_path:
		quit()
		return
	game.set_island(entry)
	var island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	while island._building:
		await process_frame
	var fly: Camera3D = FlyCamera.install(island, game)
	fly.scripted = true
	var frames: Array = []
	for i in PATH.size():
		var s: Dictionary = PATH[i]
		var ground: float = game.visual_ground(s.x, s.z)
		fly.global_position = Vector3(s.x, ground + float(s.above) if s.has("above") else float(s.alt), s.z)
		fly.look_at_point(Vector3(s.look[0], game.visual_ground(s.look[0], s.look[1]) + 1.5, s.look[1]))
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:       # let the terrain LODs, flora and grass catch up with the cut
			await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg(absolute.path_join("flypath-%d.jpg" % (i + 1)), 0.88)
		frames.append(img)
	var w: int = frames[0].get_width()
	var h: int = frames[0].get_height()
	var sheet := Image.create(w * 4, h * 2, false, Image.FORMAT_RGB8)
	for i in frames.size():
		var f: Image = frames[i]
		f.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(f, Rect2i(0, 0, w, h), Vector2i((i % 4) * w, (i / 4) * h))
	sheet.save_jpg(absolute.path_join("flypath-sheet.jpg"), 0.85)
	print("STILLS done: ", absolute)
	quit()

## Hill-shaded relief with the chunk grid and the four viewpoints, drawn in a SubViewport so labels use the engine font.
func _map(entry: Dictionary, path: String) -> void:
	var n: int = entry.n
	var size_m: float = entry.size_m
	var height: PackedFloat32Array = entry.height
	var cell := size_m / float(n)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var hmax := 1.0
	for v in height:
		hmax = maxf(hmax, v)
	for j in n:
		for i in n:
			var h: float = height[j * n + i]
			var hx: float = height[j * n + mini(i + 1, n - 1)] - height[j * n + maxi(i - 1, 0)]
			var hz: float = height[mini(j + 1, n - 1) * n + i] - height[maxi(j - 1, 0) * n + i]
			var shade := clampf(0.62 + (-hx * 0.7 - hz * 0.7) / (2.0 * cell) * 0.9, 0.25, 1.0)    # light from the north-west
			var c: Color
			if h <= 0.5:
				c = Color(0.16, 0.30, 0.50) * (0.8 + 0.2 * shade)
			else:
				var t := clampf(h / maxf(hmax * 0.6, 1.0), 0.0, 1.0)
				c = Color(0.36, 0.52, 0.28).lerp(Color(0.62, 0.55, 0.40), minf(t * 2.0, 1.0)).lerp(Color(0.95, 0.95, 0.95), clampf(t * 2.0 - 1.0, 0.0, 1.0)) * shade
			img.set_pixel(i, j, Color(c.r, c.g, c.b))
	var side := 1280
	img.resize(side, side, Image.INTERPOLATE_BILINEAR)
	var vp := SubViewport.new()
	vp.size = Vector2i(side, side)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.size = Vector2(side, side)
	vp.add_child(tr)
	var to_px := func(x: float, z: float) -> Vector2: return Vector2((x + size_m * 0.5) / size_m, (z + size_m * 0.5) / size_m) * float(side)
	var cps: int = entry.chunks_per_side
	var grid := Control.new()
	grid.size = Vector2(side, side)
	vp.add_child(grid)
	grid.draw.connect(func() -> void:
		for k in cps + 1:
			var q := float(k) / float(cps) * side
			var strong := k % 8 == 0
			grid.draw_line(Vector2(q, 0), Vector2(q, side), Color(1, 1, 1, 0.28 if strong else 0.10), 1.0)
			grid.draw_line(Vector2(0, q), Vector2(side, q), Color(1, 1, 1, 0.28 if strong else 0.10), 1.0)
		for s in Bench.SPOTS:
			var p: Vector2 = to_px.call(s.x, s.z)
			var look: Vector2 = to_px.call(s.look[0], s.look[1])
			grid.draw_line(p, look, Color(1, 0.85, 0.1, 0.8), 1.5)
			grid.draw_circle(p, 7.0, Color(1, 0.2, 0.2))
			grid.draw_arc(p, 7.0, 0, TAU, 20, Color.WHITE, 1.5)
			grid.draw_string(ThemeDB.fallback_font, p + Vector2(10, -8), "%s %s" % [s.id, s.name], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 0.6))
		grid.draw_string(ThemeDB.fallback_font, Vector2(12, side - 14), "%d x %d chunks of 64 cells (%.0f m); bright lines every 8 chunks; island %.0f m, n %d" % [cps, cps, 64.0 * cell, size_m, n], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE))
	grid.queue_redraw()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := vp.get_texture().get_image()
	shot.save_jpg(path, 0.9)
	vp.queue_free()
	print("STILLS map: ", path)
