extends SceneTree
# A125 (docs/briefs/river-test.md): ground views of rivers that do not end, at the cells tests/test_rivers.c flags on the shipped island (seed 1).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 900 godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
#     --script res://game/tests/river_end_shots.gd -- <out dir>
# Camera stands 15-35 m upstream and 7-10 m above the ground, looking down at the end of the river, looking at the end of the river. Writes <out>/<name>.jpg.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")
# name, camera x, z, target x, z, metres above ground (camera, target); world metres, x east, z south
const SHOTS := [
	["uphill_delta_shallow", 842.6, 492.0, 842.6, 455.0, 7.0, 0.0],
	["uphill_delta_deep", 549.6, 590.0, 549.6, 625.0, 8.0, 0.0],
	["pit_east_shallow_end", 880.0, 168.0, 906.0, 168.0, 10.0, 0.0],
	["gap_east", 893.0, 175.0, 918.0, 175.0, 10.0, 0.0],
]
var game
var island: Node3D

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		else:
			hide_ui(c)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/river-end"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	Clouds.frozen_time = 40.0
	game.settings.grass = 120000
	game.settings.quality = "medium"
	game.settings.wild = false
	var params := TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	if entry.is_empty() or entry.get("error", 0) != 0:
		push_error("terrain build failed")
		quit(3)
		return
	game.set_island(entry)
	island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	await settle(40)
	hide_ui(root)
	var dn: Node = island.day_night
	dn.force_light = 1.0
	dn.force_hour = 12.5
	dn.k = 1.0
	dn.update_now()
	island.chase_enabled = false
	for s in SHOTS:
		var cam: Camera3D = island.camera
		var pos := Vector3(s[1], 0, s[2])
		var look := Vector3(s[3], 0, s[4])
		pos.y = game.visual_ground(pos.x, pos.z) + float(s[5])
		look.y = game.visual_ground(look.x, look.z) + float(s[6])
		cam.fov = 62.0
		cam.near = 0.03
		cam.far = 20000.0
		cam.position = pos
		cam.look_at(look)
		island.terrain_chunks.update_lods(cam.global_position, true)
		await settle(24)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(out_dir.path_join(String(s[0]) + ".jpg"), 0.88)
		print("wrote ", s[0], " cam ", pos, " look ", look)
	quit(0)
