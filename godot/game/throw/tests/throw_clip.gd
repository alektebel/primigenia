extends SceneTree
## Clip frames of the throw test (evidence for docs/briefs/throw-test.md). Software GL:
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 19 timeout 900 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/throw/tests/throw_clip.gd -- --genome=res://game/data/starters/d_knuckle.json --out=/abs/dir
## Close side frames of the arm (pickup, hold, wind-up, whip, release, follow-through, recovery) then wide frames of the flight and the dust.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const DT := 1.0 / 60.0
var game
var island
var tt
var out := "/tmp/throw_frames"
var shots := 0
var cam_mode := "close"
var follow := Vector3.ZERO

func _initialize() -> void:
	_run.call_deferred()

func tick(dt := DT) -> void:
	await process_frame
	tt._process(dt)
	_cam()

func _cam() -> void:
	var host = island.hosts[0]
	island.chase_enabled = false
	var cam: Camera3D = island.camera
	var hand: Vector3 = tt.hand_world()
	if cam_mode == "close":
		var side: Vector3 = host.basis.x.normalized()
		if side.dot(tt._arm_node.global_position - host.position) < 0.0:
			side = -side                        # the camera looks at the arm from outside
		var fwd: Vector3 = host.basis.z.normalized()
		cam.global_position = tt._arm_node.global_position + side * 1.0 + fwd * 0.15 + Vector3.UP * 0.1
		cam.look_at(tt._arm_node.global_position + fwd * 0.2 - Vector3.UP * 0.1, Vector3.UP)
	else:
		var fwd2: Vector3 = host.basis.z.normalized()
		var side2: Vector3 = host.basis.x.normalized()
		var sp: Vector3 = follow
		cam.global_position = sp - fwd2 * 4.5 + side2 * 2.5 + Vector3.UP * 1.2
		cam.look_at(sp, Vector3.UP)

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%02d_%s.jpg" % [out, shots, name], 0.85)
	shots += 1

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
	var dev = root.get_node("Dev")
	dev.tuning.set_choice("throw test", "on")
	tt = island.get_node("ThrowTest")
	tt.set_process(false)
	for i in 10:
		await process_frame
	var host = island.hosts[0]
	var fwd := Vector3(host.basis.z.x, 0, host.basis.z.z).normalized()
	var aim: Vector3 = host.position + fwd * 40.0
	aim.y = game.ground(aim.x, aim.z)
	tt.aim_override = aim
	await tick()
	await shot("rest")
	tt.press()
	var marks := [0.25, 0.5, 0.8]
	var mi := 0
	while tt.phase == tt.Ph.PICKUP:
		await tick()
		if mi < marks.size() and tt.t >= marks[mi]:
			await shot("pickup_%d" % int(marks[mi] * 100))
			mi += 1
	for i in 40:
		await tick()
	await shot("hold_charge_%d" % int(tt.charge * 100))
	tt.release()
	var tm := [0.1, 0.2, 0.28, 0.34, 0.42]
	mi = 0
	while tt.phase == tt.Ph.THROW:
		await tick()
		if mi < tm.size() and tt.t >= tm[mi]:
			await shot("throw_%d" % int(tm[mi] * 100))
			mi += 1
	while tt.phase == tt.Ph.RECOVER:
		await tick()
		if tt.t > 0.4 and mi < 99:
			await shot("recover_40")
			mi = 99
	cam_mode = "wide"
	for i in 1:
		await tick(0.1)
	var st: Dictionary = tt.stones[tt.stones.size() - 1]
	follow = st.node.global_position
	await shot("flight_start")
	var n := 0
	while st.state == "flight" and n < 900:
		follow = st.node.global_position
		await tick(0.1)
		n += 1
		if n % 5 == 0:
			await shot("flight_%d" % n)
	follow = st.node.global_position
	await tick(0.1)
	await shot("impact_dust")
	for i in 6:
		await tick(0.1)
	await shot("rested")
	print("frames ", shots, " in ", out, "; stone rested at ", st.node.global_position, " hit ", st.hit)
	quit(0)
