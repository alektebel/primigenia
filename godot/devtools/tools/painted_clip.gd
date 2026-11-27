extends SceneTree
## painted-2 gust clip: a fixed camera across the wind (meadowWave travels along (0.8, 0.6)), recorded with the movie writer at a fixed frame rate so
## TIME advances evenly whatever the software renderer's speed.
##   CPORE_GRASS_TIER=high CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --fixed-fps 12 \
##     --resolution 640x360 --write-movie /abs/out.avi --script res://devtools/tools/painted_clip.gd -- [seconds=5]
## then: ffmpeg -y -i out.avi -c:v libx264 -crf 24 -pix_fmt yuv420p out.mp4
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

func _run() -> void:
	await process_frame
	var seconds := 5.0
	var fps := 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="):
			seconds = a.trim_prefix("seconds=").to_float()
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
	var cx := np.x - 6.0
	var cz := np.z + 22.0
	var park := Vector3(cx + 0.6 * 4.0, 0.0, cz - 0.8 * 4.0)
	dev.console.registry.execute("tp %.3f %.3f" % [park.x, park.z])
	fly.position = Vector3(cx, game.visual_ground(cx, cz) + 1.1, cz)
	var look := Vector3(cx + 0.6 * 60.0, 0.0, cz - 0.8 * 60.0)
	look.y = game.visual_ground(look.x, look.z) + 1.5
	fly.look_at(look)
	for i in int(seconds * fps) + 12:
		await process_frame
	quit()
