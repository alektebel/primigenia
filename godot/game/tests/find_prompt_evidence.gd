extends SceneTree
# "E:" prompts over a find (part node) and a meteor shard, day and night, on the real island (software GL under xvfb):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1920x1080 --path godot \
#     --script res://game/tests/find_prompt_evidence.gd -- <out dir> <label> <width> <height>
# Writes <out>/<label>_<find|shard>_<day|night>_<w>.jpg: the frame, plus a 640x360 crop around the label at native size.
const TerrainCache := preload("res://game/island/terrain_cache.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var label: String = args[1]
	var size := Vector2i(int(args[2]), int(args[3]))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = size
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	var t_wait := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_wait < 180000:   # wall clock: a frame count runs out under --fixed-fps
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	for i in 30:
		await process_frame
	var island = current_scene
	var stage = game.stage
	stage.debug_now({"op": 6, "a": 2})
	var st: Dictionary = stage.world.state()
	var targets := {}
	for n in st.parts.nodes:
		if int(n.id) < 4000:
			targets["find"] = Vector2(float(n.x), float(n.z))
			break
	var items: Array = st.get("shards", {}).get("items", [])
	if items.size() > 0:
		targets["shard"] = Vector2(float(items[0].x), float(items[0].z))
	print("targets ", targets.keys(), " shards in world ", items.size())
	for nm in targets:
		var t: Vector2 = targets[nm]
		for tod in ["day", "night"]:
			if stage.debug_now({"op": 1, "id": 0, "x": t.x + 3.5, "z": t.y}) != 0:
				stage.debug_now({"op": 1, "id": 0, "x": t.x, "z": t.y + 3.5})
			stage.step_ticks(3)
			var dn: Node = island.day_night
			dn.force_light = 1.0 if tod == "day" else 0.0
			dn.force_hour = 14.0 if tod == "day" else 23.0
			dn.k = 1.0
			dn.update_now()
			island.chase_enabled = false
			var cam: Camera3D = island.camera
			var gy: float = game.ground(t.x, t.y)
			cam.global_position = Vector3(t.x + 5.0, gy + 2.6, t.y + 1.0)   # about where the chase camera sits behind the player
			cam.look_at(Vector3(t.x, gy + 0.9, t.y), Vector3.UP)
			for i in 40:
				cam.global_position = Vector3(t.x + 5.0, gy + 2.6, t.y + 1.0)
				cam.look_at(Vector3(t.x, gy + 0.9, t.y), Vector3.UP)
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var px := cam.unproject_position(Vector3(t.x, gy + (1.65 if nm == "shard" else 1.05), t.y))
			var key := "%s_%s_%s_%d" % [label, nm, tod, size.x]
			img.save_jpg(out.path_join(key + ".jpg"), 0.85)
			var x0 := clampi(int(px.x) - 320, 0, size.x - 640)
			var y0 := clampi(int(px.y) - 180, 0, size.y - 360)
			img.get_region(Rect2i(x0, y0, 640, 360)).save_jpg(out.path_join(key + "_crop.jpg"), 0.9)
			print("wrote ", key, " label px ", px)
	quit(0)
