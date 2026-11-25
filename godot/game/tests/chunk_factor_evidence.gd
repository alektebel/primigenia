extends SceneTree
# Chunk-factor evidence: the cameras of playtest notes 6ab42a, b2d7f2, d4e6a7, 08044b on the real game island (Star massif).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
#     --script res://game/tests/chunk_factor_evidence.gd -- <out dir> <label before|after>
# Writes <out>/<label>_<note>.jpg and <out>/<label>.json (triangles, chunk counts).

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")
# pos, camera global_rotation x/y in degrees (the note's angle_deg), fov 48, hour of the note.
const SHOTS := {
	"6ab42a": {"pos": [-177.01, 55.13, -181.56], "rot": [19.1, 99.1], "hour": 16.64},
	"b2d7f2": {"pos": [78.36, 47.93, 111.44], "rot": [32.5, 59.5], "hour": 4.44},
	"d4e6a7": {"pos": [72.85, 48.25, 112.7], "rot": [14.0, 52.4], "hour": 4.33},
	"08044b": {"pos": [81.9, 48.23, 111.61], "rot": [10.3, 55.4], "hour": 4.53},
}

func _initialize() -> void:
	_run.call_deferred()

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		else:
			hide_ui(c)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var label: String = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	Clouds.frozen_time = 40.0
	game.settings.grass = 120000
	game.settings.quality = "medium"
	game.settings.wild = false
	var params := TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 40:
		await process_frame
	hide_ui(root)
	var info := {}
	for nm in SHOTS:
		var s: Dictionary = SHOTS[nm]
		Clouds.apply({"tod": 0.5, "cover": 0.55, "fog": 0.0})
		var dn: Node = island.day_night
		dn.force_light = 1.0
		dn.force_hour = s.hour
		dn.k = 1.0
		dn.update_now()
		island.chase_enabled = false
		var cam: Camera3D = island.camera
		cam.fov = 48.0
		cam.near = 0.05
		cam.far = 12000.0
		cam.global_position = Vector3(s.pos[0], s.pos[1], s.pos[2])
		cam.global_rotation = Vector3(deg_to_rad(s.rot[0]), deg_to_rad(s.rot[1]), 0.0)
		island.terrain_chunks.update_lods(cam.global_position, true)
		for i in 14:
			await process_frame
		await RenderingServer.frame_post_draw
		var tc = island.terrain_chunks
		info[nm] = {"triangles_all": tc.triangle_count(), "chunks": tc.chunks.size(),
			"ground_below_cam": snappedf(cam.global_position.y - game.visual_ground(cam.global_position.x, cam.global_position.z), 0.1)}
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(out_dir.path_join("%s_%s.jpg" % [label, nm]), 0.85)
		print("wrote ", label, " ", nm, " ", info[nm])
	var f := FileAccess.open(out_dir.path_join(label + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info, "  ", true))
	f.close()
	quit(0)
