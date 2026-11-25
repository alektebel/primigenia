extends SceneTree
## The player (starter B) walks and runs up, down and across a real Star massif slope (software GL):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 960x540 --path godot --script res://game/tests/slope_island.gd -- <out dir> <x|-> <z|-> [deg] [dirs up,down,across] [gaits walk,run] [ticks]
## With no x z it searches the nest's surroundings for ~[deg] degrees (default 32) of slope; with them it uses that spot (the playtest note 7b0a41 is at -196.84 304.99).
## Frames from a side camera and from the playtest's high camera go to <out dir>/<dir>_<gait>_<n>.jpg; the rig measures (slope_probe.gd) are printed and written to <out dir>/measure.txt.
const Probe := preload("res://devtools/zoo/slope_probe.gd")
var game
var island
var out := ""

func frames(k: int) -> void:
	for i in k:
		await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _grad(x: float, z: float, e := 1.5) -> Vector2:
	return Vector2((game.visual_ground(x + e, z) - game.visual_ground(x - e, z)) / (2.0 * e), (game.visual_ground(x, z + e) - game.visual_ground(x, z - e)) / (2.0 * e))

func _slope_deg(x: float, z: float) -> float:
	return rad_to_deg(atan(_grad(x, z).length()))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "/tmp/slope-island"
	var want_deg := float(a[3]) if a.size() > 3 else 32.0
	game = root.get_node("Game")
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
	await frames(5)
	var g0 := 0
	while game.stage == null and g0 < 6000:
		await process_frame
		g0 += 1
	var st = game.stage
	var me: Dictionary = st.cur.entities[0]
	var best := Vector2.ZERO
	if a.size() > 2 and a[1] != "-":
		best = Vector2(float(a[1]), float(a[2]))
	else:
		var bd := 1e9
		for ix in range(-300, 301, 3):
			for iz in range(-300, 301, 3):
				var x: float = float(me.x) + ix
				var z: float = float(me.z) + iz
				if game.visual_ground(x, z) < 4.0:
					continue
				var ok := true
				for o in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6), Vector2.ZERO]:
					var d := _slope_deg(x + o.x, z + o.y)
					if absf(d - want_deg) > 4.0:
						ok = false
						break
				if ok and Vector2(ix, iz).length() < bd:
					bd = Vector2(ix, iz).length()
					best = Vector2(x, z)
	var g := _grad(best.x, best.y)
	print("spot ", best, " slope ", _slope_deg(best.x, best.y), " deg, fall line ", g.normalized())
	DirAccess.make_dir_recursive_absolute(out)
	var up := g.normalized()
	var lines := PackedStringArray()
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.1
	island.add_child(cam)
	var drv = island.hosts[0].driver
	var ground: Callable = Callable(game, "visual_ground")
	var n_ticks := int(a[6]) if a.size() > 6 else 45
	for d in (a[4] if a.size() > 4 else "up,down,across").split(","):
		for gait in (a[5] if a.size() > 5 else "walk,run").split(","):
			var heading := up if d == "up" else (-up if d == "down" else Vector2(-up.y, up.x))
			var start: Vector2 = best - heading * 7.0
			st.debug_now({"op": 1, "id": 0, "x": start.x, "z": start.y})
			st.queue_order({"verb": 1})
			var t0 := int(st.cur.tick)
			while int(st.cur.tick) - t0 < 6:
				await process_frame
			st.queue_order({"verb": 3, "hx": int(heading.x * 32767), "hz": int(heading.y * 32767), "sprint": 1 if gait == "run" else 0})
			var acc: Dictionary = Probe.new_acc("startB", d, gait == "run", 0.0, drv)
			acc["min_speed"] = 0.05
			var n := 0
			var f := 0
			cam.make_current()
			t0 = int(st.cur.tick)
			while int(st.cur.tick) - t0 < n_ticks:
				await process_frame
				var s: Dictionary = st.sample(0)
				Probe.frame(acc, drv, ground, s, f / 30.0)
				var p: Vector3 = s.pos
				var left := Vector3(cos(float(s.yaw)), 0.0, -sin(float(s.yaw)))
				var downhill := Vector3(-_grad(p.x, p.z).x, 0.0, -_grad(p.x, p.z).y).normalized()
				var side := left            # up and down: the camera looks along the contour, the slope in profile
				if d == "across":
					side = left if left.dot(downhill) >= 0.0 else -left       # the downhill flank, the camera is never in the hill
				var tgt: Vector3 = p + Vector3(0, 0.5, 0)
				cam.global_position = tgt + side * 4.0 + Vector3(0, 0.3, 0)
				cam.look_at(tgt)
				if f % 12 == 6 and n < 6:
					n += 1
					root.get_texture().get_image().save_jpg("%s/%s_%s_%d.jpg" % [out, d, gait, n], 0.85)
				f += 1
			Probe.finish(acc)
			lines.append("%-6s %-4s | %3d %.1f | foot %5.1f knee %5.1f ankle %5.1f belly %5.1f tail %5.1f snout %5.1f | joint_above %6.1f cross %6.1f flips %3d | pitch_err max %5.1f min %6.1f | stretch %.2f %.2f | %s" % [d, gait,
				acc.frames, acc.speed, acc.foot_deep, acc.knee_deep, acc.ankle_deep, acc.belly_deep, acc.tail_deep, acc.snout_deep, acc.joint_above, acc.cross, acc.flips,
				acc.pitch_err_deg, acc.pitch_err_min_deg, acc.stretch, acc.stretch_min, acc.detail])
			print(lines[-1])
	var fo := FileAccess.open(out + "/measure.txt", FileAccess.WRITE)
	fo.store_string("spot %s slope %.1f deg\n%s\n" % [str(best), _slope_deg(best.x, best.y), "\n".join(lines)])
	quit(0)
