extends SceneTree
# camera-free evidence: close / default / landscape at three places and two resolutions on the real island, software GL only.
#   LIBGL_ALWAYS_SOFTWARE=1 nice -n 19 timeout 900 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/camera_free_evidence.gd -- <out dir>
# Writes camera_free_<W>x<H>.jpg: one row per place (nest, den, between), columns close | default | landscape.

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const CameraSettings := preload("res://game/player/camera_settings.gd")
const RES := [Vector2i(1280, 720), Vector2i(800, 600)]

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/camera-free"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = RES[0]
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.wild = true
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.settings.grass = 60000
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	root.add_child(island)
	await settle(40)
	var nest := Vector2(island.player_pos.x, island.player_pos.z)
	var places := {"nest": nest}
	if island._den != null:
		places["den"] = island._den
	var mid: Vector2 = nest.lerp(Vector2.ZERO, 0.5)
	places["between"] = mid
	var st = island.stage
	for res in RES:
		root.size = res
		await settle(5)
		var rows: Array = []
		for pname in places:
			var p: Vector2 = places[pname]
			st.debug_now({"op": 1, "id": 0, "x": p.x, "z": p.y})
			await settle(20)
			var row: Array = []
			for view in ["close", "default", "landscape"]:
				game.settings.merge(CameraSettings.defaults(), true)
				if view == "default":
					CameraSettings.reset(island.chase, game.settings)
				else:
					CameraSettings.use_preset(island.chase, game.settings, view)
				await settle(14)
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(res.x / 2, res.y / 2, Image.INTERPOLATE_BILINEAR)
				row.append(img)
				print("%s %s %dx%d boom %.2f m  t=%d s" % [pname, view, res.x, res.y, island.chase.distance, Time.get_ticks_msec() / 1000])
			rows.append(row)
		var w: int = res.x / 2
		var h: int = res.y / 2
		var sheet := Image.create(w * 3, h * rows.size(), false, Image.FORMAT_RGB8)
		for r in rows.size():
			for c in 3:
				sheet.blit_rect(rows[r][c], Rect2i(0, 0, w, h), Vector2i(c * w, r * h))
		sheet.save_jpg(out_dir.path_join("camera_free_%dx%d.jpg" % [res.x, res.y]), 0.88)
	quit(0)
