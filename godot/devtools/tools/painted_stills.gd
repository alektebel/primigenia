extends SceneTree
## painted-2 evidence: fixed-camera stills of the greybox valley at midday (software GL only; layout and palette, never the RTX verdict).
##   CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 960x540 \
##     --script res://devtools/tools/painted_stills.gd -- out=/abs/dir [tag=name] [spots=eye08,eye3] [hour=12.5] [wind_t=3.0] [ui=1]
## Spots are camera positions relative to the nest; the player is parked 4 m ahead of the camera so the grass ring is centred on the view.
## Writes <out>/<tag>-<spot>.png.
const Cache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")

# name: [dx, dz, eye height, look dx, look dz, look height, fov]
const SPOTS := {
	"eye08": [10.0, 22.0, 0.8, 0.0, -60.0, 2.0, 62.0],
	"eye08b": [-18.0, 10.0, 0.8, 30.0, -50.0, 3.0, 62.0],
	"eye3": [0.0, 14.0, 3.0, 0.0, -50.0, 1.5, 60.0],
	"low": [6.0, 10.0, 0.5, 20.0, -40.0, 1.0, 62.0],
	"crest": [-40.0, 210.0, 28.0, 0.0, 0.0, 0.0, 62.0],
	"dolly": [0.0, 60.0, 0.8, 0.0, -60.0, 2.0, 62.0],
	"flowers": [30.0, 58.0, 1.3, 55.0, 58.0, 0.0, 62.0],   # drifts of the flower mask (paint_noise.gd): 40-65 m east of the nest
	"flowers2": [-48.0, 4.0, 1.3, -70.0, 8.0, 0.0, 62.0],
}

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
	var out := "/tmp/painted-stills"
	var tag := "still"
	var only: PackedStringArray = []
	var hour := 12.5
	var wind_t := 3.0
	var ui := false
	var grass_on := true
	var extra: Dictionary = {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("tag="):
			tag = a.trim_prefix("tag=")
		elif a.begins_with("hour="):
			hour = a.trim_prefix("hour=").to_float()
		elif a.begins_with("wind_t="):
			wind_t = a.trim_prefix("wind_t=").to_float()
		elif a.begins_with("grass="):
			grass_on = a.trim_prefix("grass=") != "0"
		elif a.begins_with("ui="):
			ui = a.trim_prefix("ui=") == "1"
		elif a.begins_with("spots="):
			only = a.trim_prefix("spots=").split(",")
		elif a.begins_with("cam="):
			# cam=name:dx:dz:eye:lx:lz:ly:fov
			var p := a.trim_prefix("cam=").split(":")
			extra[p[0]] = [p[1].to_float(), p[2].to_float(), p[3].to_float(), p[4].to_float(), p[5].to_float(), p[6].to_float(), p[7].to_float()]
	DirAccess.make_dir_recursive_absolute(out)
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
	fly.current = true
	island.chase_enabled = false
	island.camera = fly
	island.debug_camera = fly
	game.camera = fly
	Clouds.frozen_time = 40.0
	var dn = island.day_night
	dn.force_light = 1.0
	dn.force_hour = hour
	if not ui:
		hide_ui(root)
	island.grass.visible = grass_on
	var spots: Dictionary = SPOTS.duplicate()
	spots.merge(extra, true)
	var site = dev.sites.find("alpha-hatch")
	var np: Vector3 = site.pos
	print("NEST ", np)
	for name in spots:
		if only.size() > 0 and not (name in only):
			continue
		var s: Array = spots[name]
		var cx: float = np.x + s[0]
		var cz: float = np.z + s[1]
		var cam_pos := Vector3(cx, game.visual_ground(cx, cz) + s[2], cz)
		var look := Vector3(np.x + s[3], 0.0, np.z + s[4])
		look.y = game.visual_ground(look.x, look.z) + s[5]
		if name == "crest":
			look = np + Vector3(0, 2, 0)
		var fwd := (look - cam_pos).normalized()
		var park := Vector3(cx, 0.0, cz) + Vector3(fwd.x, 0.0, fwd.z).normalized() * 4.0
		dev.console.registry.execute("tp %.3f %.3f" % [park.x, park.z])
		Engine.time_scale = 1.0
		fly.fov = s[6]
		fly.position = cam_pos
		fly.look_at(look)
		for i in 14:
			await process_frame
		Engine.time_scale = 0.0
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(out.path_join("%s-%s.png" % [tag, name]))
		print("STILL ", name, " exposure ", island.world_env.environment.tonemap_exposure, " tonemap ", island.world_env.environment.tonemap_mode, " k ", dn.k, " inside ", dn.inside, " sun ", island.sun.light_color, " energy ", island.sun.light_energy)
	Engine.time_scale = 1.0
	quit()
