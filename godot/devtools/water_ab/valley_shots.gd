extends SceneTree
## Stills of the REAL valley pond (greybox island, seed 1) from fixed cameras, for the water A/B page. Software GL only:
##   CPORE_WATER=b LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
##     --path godot --script res://devtools/water_ab/valley_shots.gd -- <out dir> [prefix] [clip_frames]
## The variant comes from CPORE_WATER (read when the island builds its water). Writes <out>/<prefix>_<view>_<tod>.jpg; with clip_frames > 0
## also <out>/<prefix>_clip/0000.jpg ... from the shore view at noon (fixed 30 fps steps).

const TerrainCache := preload("res://game/island/terrain_cache.gd")

## Nest lake at (0, 40) m, level 44.81 m (probe build/water/probe/valley_water.gd); the shallow marsh around (-85, 70) m.
const VIEWS := [
	{"name": "orilla", "pos": [4.2, 0, 46.5], "agl": 1.3, "look": [-0.5, 44.4, 39.5]},
	{"name": "otro_lado", "pos": [-13.0, 0, 30.0], "agl": 2.4, "look": [1.5, 44.6, 42.0]},
	{"name": "arriba", "pos": [3.0, 61.0, 52.0], "look": [0.0, 44.8, 40.0]},
	{"name": "charca_baja", "pos": [-68.0, 0, 84.0], "agl": 2.2, "look": [-84.0, 44.0, 70.0]},
]
const TODS := {"mediodia": [12.5, 1.0], "dorada": [18.25, 0.72], "noche": [1.0, 0.0]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/valley_water"
	var prefix: String = args[1] if args.size() > 1 else OS.get_environment("CPORE_WATER")
	var clip := int(args[2]) if args.size() > 2 else 0
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.settings.wild = false
	var entry: Dictionary = TerrainCache.get_or_build(TerrainCache.game_params(1, "greybox")).entry
	game.set_island(entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 40:
		await process_frame
	island.chase_enabled = false
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	print("water variant: ", island.water.variant if island.water != null else "?")
	# CPORE_SHOT_TODS / CPORE_SHOT_VIEWS (comma lists of names) limit the run
	var only_tods := OS.get_environment("CPORE_SHOT_TODS")
	var only_views := OS.get_environment("CPORE_SHOT_VIEWS")
	for tod in TODS:
		if only_tods != "" and not tod in only_tods.split(","):
			continue
		island.day_night.force_hour = TODS[tod][0]
		island.day_night.force_light = TODS[tod][1]
		island.day_night.k = TODS[tod][1]
		for v in VIEWS:
			if only_views != "" and not v.name in only_views.split(","):
				continue
			await _shot(island, game, v)
			for i in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := out_dir.path_join("%s_%s_%s.jpg" % [prefix, v.name, tod])
			root.get_texture().get_image().save_jpg(path, 0.88)
			print("shot ", path)
	if clip > 0:
		island.day_night.force_hour = 12.5
		island.day_night.force_light = 1.0
		await _shot(island, game, VIEWS[0])
		var cdir := out_dir.path_join("%s_clip" % prefix)
		DirAccess.make_dir_recursive_absolute(cdir)
		for f in clip:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(cdir.path_join("%04d.jpg" % f), 0.85)
	quit()


func _shot(island, game, v: Dictionary) -> void:
	var pos := Vector3(v.pos[0], v.pos[1], v.pos[2])
	if v.has("agl"):
		pos.y = game.ground(pos.x, pos.z) + float(v.agl)
	var look := Vector3(v.look[0], v.look[1], v.look[2])
	island.camera.position = pos
	island.camera.look_at(look)
	island.camera.fov = 55.0
	island.camera.far = 9000.0
	island.terrain_chunks.update_lods(island.camera.global_position, true)
	for i in 6:
		await process_frame
