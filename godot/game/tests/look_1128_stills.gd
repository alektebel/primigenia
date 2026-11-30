extends SceneTree
# look-1128 evidence: the owner's three notes of 2026-11-28 (camera pos and angle_deg of note.json) on the real game island (Star massif, seed 1).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot \
#     --script res://game/tests/look_1128_stills.gd -- <out dir> <label> [quality=high|medium|low] [only=n1,n2,n3] [hide=lakes,rivers]
# Writes <out>/<label>_<note>.jpg. Software GL: the look matches the RTX only in layout, not in speed or filtering.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")
const SHOTS := {
	"n1": {"cam": Vector3(-33.65, 55.83, 120.01), "rot": [-9.8, 39.2], "hour": 7.0},
	"n2": {"cam": Vector3(-132.17, 51.93, -101.5), "rot": [-7.4, -18.8], "hour": 18.5},
	"n4": {"cam": Vector3(-28.59, 70.1, 105.43), "rot": [-31.4, -108.5], "hour": 0.95},   # note 61de48: dark square patterns on the valley floor
	"n3": {"cam": Vector3(-141.65, 31.7, 159.68), "rot": [-7.7, 104.5], "hour": 18.5},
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
	var only := SHOTS.keys()
	var hide_nodes := []
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 60000
	game.settings.quality = "high"
	game.settings.wild = false
	for a in args:
		if a.begins_with("only="):
			only = a.substr(5).split(",")
		if a.begins_with("hide="):
			hide_nodes = a.substr(5).split(",")
		if a.begins_with("quality="):
			game.settings.quality = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(int(OS.get_environment("STILL_W") if OS.get_environment("STILL_W") != "" else "1280"), int(OS.get_environment("STILL_H") if OS.get_environment("STILL_H") != "" else "720"))
	Clouds.frozen_time = 40.0
	var params := TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 60:
		await process_frame
	hide_ui(root)
	island.chase_enabled = false
	if "lod" in hide_nodes:
		island.terrain_chunks.set_lod_debug(true)
	if "lakes" in hide_nodes and island.water.lakes != null:
		island.water.lakes.visible = false
	if "rivers" in hide_nodes and island.rivers.mesh_instance != null:
		island.rivers.mesh_instance.visible = false
	for nm in only:
		var s: Dictionary = SHOTS[nm]
		Clouds.apply({"tod": 0.5, "cover": 0.55, "fog": 0.0})
		var dn: Node = island.day_night
		dn.force_light = 1.0
		dn.force_hour = float(OS.get_environment("STILL_HOUR")) if OS.get_environment("STILL_HOUR") != "" else s.hour
		dn.k = 1.0
		dn.update_now()
		var cam: Camera3D = island.camera
		cam.fov = 48.0
		cam.global_position = s.cam
		cam.global_rotation = Vector3(deg_to_rad(s.rot[0]), deg_to_rad(s.rot[1]), 0.0)
		island.terrain_chunks.update_lods(cam.global_position, true)
		for i in int(OS.get_environment("STILL_FRAMES") if OS.get_environment("STILL_FRAMES") != "" else "16"):
			island.set_process(false)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(out_dir.path_join("%s_%s.jpg" % [label, nm]), 0.85)
		if OS.get_environment("STILL_PROBE") != "":
			var xy := OS.get_environment("STILL_PROBE").split(",")
			var pix := Vector2(float(xy[0]), float(xy[1])) * Vector2(root.size) / Vector2(1280, 720)
			var o := cam.project_ray_origin(pix)
			var dir := cam.project_ray_normal(pix)
			var tt := 1.0
			while tt < 3000.0 and (o + dir * tt).y > game.data.visual_ground((o + dir * tt).x, (o + dir * tt).z):
				tt += 1.0
			var hit := o + dir * tt
			var near := []
			for r in island.props.records:
				var q: Vector3 = r.p
				if Vector2(q.x - hit.x, q.z - hit.z).length() < 40.0:
					near.append("%s h=%.1f v=%d at %.0f m" % [r.id, r.height, r.variant, q.distance_to(o)])
			print("PROBE hit ", hit, " dist ", tt, " records within 40 m: ", near.slice(0, 12))
		print("wrote ", label, "_", nm)
	quit(0)
