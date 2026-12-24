extends SceneTree
# Valley terrain: stills of the REAL game (new game, first loop, greybox) from fixed spots, with the game's own chase camera on the player, plus free
# cameras. Prints draw calls, primitives and the frame time per spot, so two versions of the valley can be compared. Software GL only:
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --path godot \
#     --script res://game/tests/valley_terrain_shots.gd -- out=/abs/dir [seed=1] [only=nest_n,air] [quality=high] [grass=1] [hud]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
# name: [x, z, look at x, z] for the chase camera
const SPOTS := {
	"nest_n": [0, 6, 0, -100], "nest_w": [5, 3, -65, -37], "nest_e": [-5, 3, 65, -37], "nest_s": [0, -6, 0, 90],
	"ridge": [-38, -26, -75, -46], "herd": [-52, -22, -72, -44], "stream": [-46, -7, -150, -28], "pond": [-10, 26, 4, 44],
	"mound": [48, -26, 68, -40], "overlook": [2, -130, 4, -174], "stage": [-6, -138, 2, -190], "rim": [-112, 20, -170, 30], "rim_s": [20, 110, 30, 180],
}
# name: [eye x, height above the ground, z, target x, height, z, fov]
const FREE := {
	"air": [10, 150, 215, 0, 0, -40, 62], "air_n": [-30, 70, 60, 5, 0, -150, 60], "fall": [-126, 3.5, -22, -160, 14, -31, 62],
	"map": [0, 520, 1, 0, 0, 0, 44],
}
var game
var island
var out := "/tmp/valley"
var only := PackedStringArray()
var seed_n := 1

func _initialize() -> void:
	_go.call_deferred()

func settle(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var t0 := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.88)
	var cam: Camera3D = island.camera
	var clear: float = cam.global_position.y - game.data.visual_ground(cam.global_position.x, cam.global_position.z)
	print("SHOT %s draws=%d prims=%d objects=%d ms=%.0f cam_above_ground=%.2f" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), ms, clear])

func _go() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.quality = "high"
	game.settings.grass = 252000
	var hud := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
		elif a.begins_with("seed="): seed_n = int(a.trim_prefix("seed="))
		elif a.begins_with("only="): only = a.trim_prefix("only=").split(",")
		elif a.begins_with("quality="): game.settings.quality = a.trim_prefix("quality=")
		elif a.begins_with("grass="): game.settings.grass = int(a.trim_prefix("grass="))
		elif a == "hud": hud = true
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(960, 540)
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = seed_n
	var params := TerrainCache.game_params(seed_n, "greybox")
	game.set_island(TerrainCache.get_or_build(params).entry)
	game.goto_island()
	RenderingServer.render_loop_enabled = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	island = current_scene
	if island == null or island.get("hosts") == null:
		print("no island after 400 s")
		quit(1)
		return
	for i in 400:
		await process_frame
		if island.hosts.has(0) and not island.hosts[0].has_meta(&"hatch_hold"):
			break
	await settle(60)
	game.stage.paused = true
	game.stage.debug_now({"op": 6, "a": 3})
	if not hud:
		for n in root.find_children("*", "CanvasLayer", true, false):
			n.visible = false
	for name in SPOTS:
		if not only.is_empty() and not name in only:
			continue
		var s: Array = SPOTS[name]
		var rc: int = game.stage.debug_now({"op": 1, "id": 0, "x": float(s[0]), "z": float(s[1])})
		if rc != 0:
			print("SPOT %s refused (%d)" % [name, rc])
		var d := Vector2(float(s[2]) - float(s[0]), float(s[3]) - float(s[1])).normalized()
		island.chase.view_yaw = atan2(-d.x, -d.y)
		game.stage.step_ticks(2)
		for i in 3:
			island.chase.yaw = atan2(-d.x, -d.y)
			island.chase.view_yaw = island.chase.yaw
			await settle(20)
		await _shot(name)
	for name in FREE:
		if not only.is_empty() and not name in only:
			continue
		var f: Array = FREE[name]
		var eye := Vector3(f[0], game.data.visual_ground(f[0], f[2]) + float(f[1]), f[2])
		var at := Vector3(f[3], game.data.visual_ground(f[3], f[5]) + float(f[4]), f[5])
		var fov: float = f[6]
		var cb := func() -> void:
			RenderingServer.camera_set_transform(island.camera.get_camera_rid(), Transform3D(Basis.looking_at(at - eye), eye))
			RenderingServer.camera_set_perspective(island.camera.get_camera_rid(), fov, 0.1, 2500.0)
		RenderingServer.frame_pre_draw.connect(cb)
		await _shot(name)
		RenderingServer.frame_pre_draw.disconnect(cb)
	quit(0)
