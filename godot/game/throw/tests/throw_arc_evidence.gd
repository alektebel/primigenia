extends SceneTree
## Evidence frames of the aim arc (A152): the dotted arc and the landing marker at three charges. Software GL:
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 19 timeout 900 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/throw/tests/throw_arc_evidence.gd -- --genome=res://game/data/thrower.json --out=/abs/dir
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const DT := 1.0 / 60.0
var game
var island
var tt
var out := "/tmp/throw_arc"

func _initialize() -> void:
	_run.call_deferred()

func tick() -> void:
	await process_frame
	tt._process(DT)
	_cam()

## A high side camera that sees the whole arc: beside the throw line, behind the thrower, looking at the mid point.
func _cam() -> void:
	var host = island.hosts[0]
	island.chase_enabled = false
	var cam: Camera3D = island.camera
	var o: Vector3 = host.position
	var f: Vector2 = tt.heading_xz()
	var fwd := Vector3(f.x, 0, f.y)
	var side := fwd.cross(Vector3.UP).normalized()
	var mid := o + fwd * 22.0
	cam.global_position = mid + side * 38.0 + Vector3.UP * 14.0
	cam.look_at(mid + Vector3.UP * 4.0, Vector3.UP)
	cam.fov = 55.0

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.85)

func _run() -> void:
	root.size = Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 300
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 9000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	for i in 30:
		await process_frame
	island = current_scene
	game.stage.paused = true
	root.get_node("Dev").tuning.set_choice("throw test", "on")
	tt = island.get_node("ThrowTest")
	tt.set_process(false)
	for i in 10:
		await process_frame
	var host = island.hosts[0]
	var aim: Vector3 = host.position + Vector3(1, 0, 0) * 40.0
	aim.y = game.ground(aim.x, aim.z)
	tt.aim_override = aim
	tt.press()
	while tt.phase != tt.Ph.HOLD:
		await tick()
	for c in [0.0, 0.5, 1.0]:
		while tt.charge < c - 0.001:
			await tick()
		for i in 6:
			await tick()
		tt._arc_ms = 0
		await tick()
		print("charge %.2f: arc end %s, %d dots, hit %s" % [tt.charge, tt.arc.end, tt.arc.pts.size(), tt.arc.hit])
		await shot("arc_charge_%d" % int(round(tt.charge * 100)))
	# throw at the last charge and show the stone arriving where the marker was
	var endp: Vector3 = tt.arc.end
	tt.release()
	var g := 0
	while tt.phase != tt.Ph.IDLE and g < 300:
		await tick()
		g += 1
	var st: Dictionary = tt.stones[tt.stones.size() - 1]
	while st.state == "flight" and g < 1500:
		await tick()
		g += 1
	await tick()
	await shot("landed")
	print("marker end ", endp, " stone rest ", st.node.global_position)
	quit(0)
