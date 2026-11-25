extends SceneTree
## Reload a feedback note's scenario into the real island and watch what the player does (software GL):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 960x540 --path godot --script res://game/tests/slope_restore.gd -- <note dir> <out dir> [ticks] [walk|run|stay] [up|across|down]
## Prints the C state of the player every 5 ticks (speed, grade, slide, order) and the rig measures of slope_probe.gd; frames from the note's camera and a side camera go to <out dir>.
const Probe := preload("res://devtools/zoo/slope_probe.gd")
const Scenario := preload("res://devtools/scenario.gd")
var game
var island

func _initialize() -> void:
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _grad(x: float, z: float, e := 1.5) -> Vector2:
	return Vector2((game.visual_ground(x + e, z) - game.visual_ground(x - e, z)) / (2.0 * e), (game.visual_ground(x, z + e) - game.visual_ground(x, z - e)) / (2.0 * e))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var note: String = a[0]
	var out: String = a[1]
	var n_ticks := int(a[2]) if a.size() > 2 else 60
	game = root.get_node("Game")
	if OS.get_environment("SLOPE_BASELINE") == "1":     # the knee as it was before the slope-leg brief
		load("res://creature/creature_leg_chain.gd").knee_guard = false
	if OS.get_environment("SLOPE_POSE") != "":      # F10 option climb: today | goat | lizard | bear
		load("res://locomotion/loco_controller.gd").slope_pose = StringName(OS.get_environment("SLOPE_POSE"))
	var note_cam := Vector3.ZERO
	var nj = JSON.parse_string(FileAccess.get_file_as_string(note + "/note.json"))
	if nj is Dictionary and nj.has("camera"):
		var cp: Array = nj.camera.pos
		note_cam = Vector3(cp[0], cp[1], cp[2])
	root.size = Vector2i(960, 540)
	game.persist_settings = false
	game.settings.seed = 1
	game.settings.grass = 3000
	game.settings.wild = false
	game.settings.herds = false
	game.settings["onboarding"] = 0x1ff
	change_scene_to_file("res://game/main.tscn")
	while not _scene_is("main_menu.gd"):
		await process_frame
	current_scene.play_button.pressed.emit()
	while not _scene_is("island.gd"):
		await process_frame
	island = current_scene
	for i in 5:
		await process_frame
	var g0 := 0
	while game.stage == null and g0 < 6000:
		await process_frame
		g0 += 1
	var st = game.stage
	var parsed: Dictionary = Scenario.read(note + "/scenario.json")
	print("read ", parsed.get("ok"), " ", parsed.get("error", ""))
	var lr: Dictionary = Scenario.load_into(parsed, st, {})
	print("load ", lr)
	for i in 10:
		await process_frame
	var gait: String = a[3] if a.size() > 3 else "stay"
	var way: String = a[4] if a.size() > 4 else "up"
	if gait != "stay":
		var pe: Vector3 = st.sample(0).pos
		var up2 := _grad(pe.x, pe.z).normalized()
		var hd: Vector2 = up2 if way == "up" else (-up2 if way == "down" else Vector2(-up2.y, up2.x))
		st.queue_order({"verb": 3, "hx": int(hd.x * 32767), "hz": int(hd.y * 32767), "sprint": 1 if gait == "run" else 0})
	DirAccess.make_dir_recursive_absolute(out)
	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.near = 0.1
	island.add_child(cam)
	var drv = island.hosts[0].driver
	var ground: Callable = Callable(game, "visual_ground")
	var acc: Dictionary = Probe.new_acc("startB", "note", false, 0.0, drv)
	acc["min_speed"] = 0.0
	var t0 := int(st.cur.tick)
	var n := 0
	var f := 0
	var lines := PackedStringArray()
	while int(st.cur.tick) - t0 < n_ticks:
		await process_frame
		var s: Dictionary = st.sample(0)
		Probe.frame(acc, drv, ground, s, f / 30.0)
		var p: Vector3 = s.pos
		var e: Dictionary = st.cur.entities[0]
		if f % 12 == 0:
			var gd := _grad(p.x, p.z)
			var l := "tick %d pos (%.1f %.1f) v %.2f grade %.2f visual slope %.0f deg slide %s order verb %d" % [int(st.cur.tick), p.x, p.z, float(e.speed), float(e.get("grade", 0.0)), rad_to_deg(atan(gd.length())), str(e.get("sliding", false)), int(st.cur.order.verb)]
			print(l)
			lines.append(l)
		var fwd := Vector3(sin(float(s.yaw)), 0.0, cos(float(s.yaw)))
		var left := Vector3(cos(float(s.yaw)), 0.0, -sin(float(s.yaw)))
		var tgt: Vector3 = p + Vector3(0, 0.5, 0)
		if f % 8 == 5 and n < 12:
			n += 1
			var high := n % 2 == 1
			if high:
				cam.global_position = note_cam if note_cam != Vector3.ZERO else tgt + Vector3(0, 13.0, 0) - fwd * 8.0
			else:
				cam.global_position = tgt + left * 4.0 + Vector3(0, 0.4, 0)
			cam.look_at(tgt)
			cam.make_current()
			await process_frame
			root.get_texture().get_image().save_jpg("%s/restore_%02d.jpg" % [out, n], 0.85)
		f += 1
	Probe.finish(acc)
	var r := "measure: frames %d v %.2f | foot %.1f knee %.1f ankle %.1f belly %.1f tail %.1f snout %.1f | joint_above %.1f cross %.1f flips %d | pitch_err max %.1f min %.1f | stretch %.2f %.2f %s" % [acc.frames, acc.speed, acc.foot_deep, acc.knee_deep, acc.ankle_deep, acc.belly_deep, acc.tail_deep, acc.snout_deep, acc.joint_above, acc.cross, acc.flips, acc.pitch_err_deg, acc.pitch_err_min_deg, acc.stretch, acc.stretch_min, acc.detail]
	print(r)
	lines.append(r)
	var fo := FileAccess.open(out + "/restore.txt", FileAccess.WRITE)
	fo.store_string("\n".join(lines) + "\n")
	quit(0)
