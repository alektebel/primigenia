extends SceneTree
## One real-island capture of the player digging on about 25 degrees of slope (software GL):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot --script res://game/tests/dig_look_island.gd -- <out dir> [version letter]
var game
var island
var out := ""
var all_versions := true
var only_version := "A"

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
		all_versions = false
		only_version = a[1]
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _slope_deg(x: float, z: float) -> float:
	var e := 1.5
	var gx: float = (game.visual_ground(x + e, z) - game.visual_ground(x - e, z)) / (2.0 * e)
	var gz: float = (game.visual_ground(x, z + e) - game.visual_ground(x, z - e)) / (2.0 * e)
	return rad_to_deg(atan(Vector2(gx, gz).length()))

## A side view of the player from the flank that faces downhill (the uphill side is inside the hill), 3 m out, looking at the middle of the body.
func _side(cam: Camera3D, st) -> void:
	var sm: Dictionary = st.sample(0)
	var p: Vector3 = sm.pos
	var gx: float = game.visual_ground(p.x + 1.0, p.z) - game.visual_ground(p.x - 1.0, p.z)
	var gz: float = game.visual_ground(p.x, p.z + 1.0) - game.visual_ground(p.x, p.z - 1.0)
	var down := Vector3(-gx, 0.0, -gz).normalized()
	var tgt: Vector3 = p + Vector3(0, 0.55, 0)
	var left := Vector3(cos(float(sm.yaw)), 0.0, -sin(float(sm.yaw)))
	var side := left if left.dot(down) >= 0.0 else -left      # the creature's flank that faces downhill, so the camera is never in the hill
	cam.global_position = tgt + side * 3.2 + Vector3(0, 0.35, 0)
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
	DirAccess.make_dir_recursive_absolute(out)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.1
	island.add_child(cam)
	var Dig = load("res://actions/dig_anim.gd")
	var versions: Array = ["A", "B", "C"] if all_versions else [only_version]
	var gx: float = game.visual_ground(best.x + 1.0, best.y) - game.visual_ground(best.x - 1.0, best.y)
	var gz: float = game.visual_ground(best.x, best.y + 1.0) - game.visual_ground(best.x, best.y - 1.0)
	var along := Vector2(-gz, gx).normalized()
	for vi in versions.size():
		Dig.version = Dig.VERSIONS[{"A": 0, "B": 1, "C": 2}[versions[vi]]]
		var spot := best + along * 5.0 * vi                    # a fresh patch of the same slope for each version (one hole per spot)
		st.debug_now({"op": 1, "id": 0, "x": spot.x, "z": spot.y})
		st.queue_order({"verb": 3, "hx": int(along.x * 32767), "hz": int(along.y * 32767)})
		st.queue_order({"verb": 1})
		await ticks(10)
		await frames(40)
		print("version ", versions[vi], " at ", spot, " slope ", _slope_deg(spot.x, spot.y), " deg")
		for p in [true, false]:
			var e := InputEventKey.new()
			e.keycode = KEY_X
			e.physical_keycode = KEY_X
			e.pressed = p
			root.push_input(e)
		var t0 := int(st.cur.tick)
		await ticks(2)
		var total := maxi(int(st.cur.dig.ticks), 20)
		print("dig ticks ", total, " digging ", st.cur.dig.digging)
		var n := 0
		for frac in [0.1, 0.3, 0.5, 0.7, 0.9]:
			while int(st.cur.tick) - t0 < int(frac * total):
				_side(cam, st)
				await process_frame
			for i in 3:
				_side(cam, st)
				await process_frame
			_side(cam, st)
			await process_frame
			n += 1
			root.get_texture().get_image().save_jpg("%s/island_%s_%d.jpg" % [out, versions[vi], n], 0.88)
		await ticks(30)
	quit(0)
