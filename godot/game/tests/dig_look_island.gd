extends SceneTree
## One real-island capture of the player digging on about 25 degrees of slope (software GL):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot --script res://game/tests/dig_look_island.gd -- <out dir> [version letter]
var game
var island
var out := ""

func frames(k: int) -> void:
	for i in k:
		await process_frame

func ticks(k: int) -> void:
	var t0 := int(game.stage.cur.tick) if game.stage != null else 0
	var g := 0
	while int(game.stage.cur.tick) - t0 < k and g < k * 40 + 400:
		await process_frame
		g += 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "/tmp/dig-island"
	if a.size() > 1:
		var v: int = {"A": 0, "B": 1, "C": 2}[a[1]]
		load("res://actions/dig_anim.gd").version = load("res://actions/dig_anim.gd").VERSIONS[v]
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _slope_deg(x: float, z: float) -> float:
	var e := 1.5
	var gx: float = (game.visual_ground(x + e, z) - game.visual_ground(x - e, z)) / (2.0 * e)
	var gz: float = (game.visual_ground(x, z + e) - game.visual_ground(x, z - e)) / (2.0 * e)
	return rad_to_deg(atan(Vector2(gx, gz).length()))

## A side view of the player from its left, 3 m out and a little above, looking at the middle of the body.
func _side(cam: Camera3D, st) -> void:
	var sm: Dictionary = st.sample(0)
	var yaw: float = sm.yaw
	var left := Vector3(cos(yaw), 0.0, -sin(yaw))
	var tgt: Vector3 = sm.pos + Vector3(0, 0.6, 0)
	cam.global_position = tgt + left * 3.0 + Vector3(0, 0.5, 0)
	cam.look_at(tgt)
	cam.make_current()

func _run() -> void:
	game = root.get_node("Game")
	root.size = Vector2i(1280, 720)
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
	# the nearest spot to the nest where the ground is 24..26 degrees over a 12 m patch, above the sea
	var best := Vector2.ZERO
	var bd := 1e9
	var cx := float(me.x)
	var cz := float(me.z)
	for ix in range(-300, 301, 3):
		for iz in range(-300, 301, 3):
			var x := cx + ix
			var z := cz + iz
			if game.visual_ground(x, z) < 4.0:
				continue
			var ok := true
			for o in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2.ZERO]:
				var d := _slope_deg(x + o.x, z + o.y)
				if d < 19.0 or d > 31.0:
					ok = false
					break
			if ok and Vector2(ix, iz).length() < bd:
				bd = Vector2(ix, iz).length()
				best = Vector2(x, z)
	print("slope spot ", best, " ", _slope_deg(best.x, best.y), " deg, ", bd, " m from the start")
	st.debug_now({"op": 1, "id": 0, "x": best.x, "z": best.y})
	# face across the slope (along the contour), so the side shows
	var gx: float = game.visual_ground(best.x + 1.0, best.y) - game.visual_ground(best.x - 1.0, best.y)
	var gz: float = game.visual_ground(best.x, best.y + 1.0) - game.visual_ground(best.x, best.y - 1.0)
	var along := Vector2(-gz, gx).normalized()
	st.queue_order({"verb": 3, "hx": int(along.x * 32767), "hz": int(along.y * 32767)})
	st.queue_order({"verb": 1})
	await ticks(10)
	await frames(60)
	if island.get("chase") != null:
		island.chase.set_zoom(0.0, true)
	await frames(30)
	DirAccess.make_dir_recursive_absolute(out)
	var n := 0
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_X
		e.physical_keycode = KEY_X
		e.pressed = p
		root.push_input(e)
	var t0 := int(st.cur.tick)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.1
	island.add_child(cam)
	for want in [4, 9, 15]:
		while int(st.cur.tick) - t0 < want:
			_side(cam, st)
			await process_frame
		for i in 2:
			_side(cam, st)
			await process_frame
		_side(cam, st)
		await process_frame
		n += 1
		root.get_texture().get_image().save_jpg("%s/island_%d.jpg" % [out, n], 0.88)
	print("dig state ", st.cur.dig.digging, " frames ", n)
	quit(0)
