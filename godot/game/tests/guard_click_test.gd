extends "res://game/tests/thief_look_test.gd"
# A guard is drawn at 0.80 and its tail ends in a club that swings: every click on what is drawn picks it, and a click on the ground beside it is a walk.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/guard_click_test.gd -- seed=1 stills=<dir>
const VIEWS := [["behind", 0.0, 4.0], ["behind_left", 25.0, 5.0], ["side_right", 90.0, 4.0], ["side_left", -90.0, 4.0]]
const MOMENTS := 6
const CLEAR := 0.5
const ZOOM := 14.0
var last_with: Image
const BESIDE := [[0.1, 0.2], [0.2, 0.3], [0.3, 0.4], [0.4, 0.5], [0.5, 2.0]]          # metres from the drawn outline, in the picture

func _play() -> void:
	game.stage.timescale = 1.0
	await ticks(2)
	var id := -1
	for i in range(1, state().entities.size()):
		if int(roundf(float(ent(i).get("radius_cm", 0)))) == 48 and int(ent(i).species) == 2:
			id = i
	if not check(id > 0, "a guard stands at the mound"):
		return
	game.stage.world.debug({"op": 6, "a": 2})
	game.stage.world.debug({"op": 1, "id": id, "x": 20.0, "z": 0.0})
	await ticks(2)
	var host = island.hosts[id]
	var club: Node3D = host.find_child("Club", true, false)
	if not check(club != null, "its tail ends in a club"):
		return
	var on := [0, 0]            # clicks on the club, that pick nothing
	var whole := [0, 0]
	var beside := {}
	var swing := Rect2()
	for v: Array in VIEWS:
		var e: Dictionary = ent(id)
		var at := Vector2(float(e.x), float(e.z)) - Vector2(float(e.fx), float(e.fz)).normalized().rotated(deg_to_rad(v[1])) * float(v[2])
		game.stage.world.debug({"op": 1, "id": 0, "x": at.x, "z": at.y})
		await ticks(2)
		var to := Vector2(float(ent(id).x), float(ent(id).z)) - _here()
		island.chase.view_yaw = atan2(-to.x, -to.y)
		island.chase.yaw = island.chase.view_yaw
		island.chase.cut()
		for k in MOMENTS:
			await ticks(5)
			game.stage.paused = true
			await frames(2)
			var local: Vector3 = host.to_local(club.global_position)
			swing = Rect2(Vector2(local.x, local.y), Vector2.ZERO) if on[0] == 0 else swing.expand(Vector2(local.x, local.y))
			var masks: Array = await _masks(host, club)
			var n := [0, 0]
			for p: Vector2 in masks[1]:
				n[0] += 1
				n[1] += int(sui.pointer_pick_foe(p) != id)
			for p: Vector2 in masks[0]:
				whole[0] += 1
				if sui.pointer_pick_foe(p) != id:
					whole[1] += 1
					last_with.fill_rect(Rect2i(int(p.x) - 1, int(p.y) - 1, 3, 3), Color.RED)
			last_with.save_jpg("%s/miss_%s_%d.jpg" % [stills, v[0], k], 0.9)
			on[0] += n[0]
			on[1] += n[1]
			_ground(host, id, masks[2], beside)
			_restore(host, masks)
			print("  %s, moment %d: the club %.2f m to the side and %.2f m up; %d clicks on it, %d miss" % [v[0], k, local.x, local.y, n[0], n[1]])
			game.stage.paused = false
	print("guard_click: the club: %d clicks, %d pick nothing (its swing: %.2f m sideways, %.2f m up and down); the whole guard: %d clicks, %d pick nothing" % [on[0], on[1], swing.size.x, swing.size.y, whole[0], whole[1]])
	var wrong := 0
	var clear := 0
	for b in BESIDE:
		var c: Array = beside.get(b, [0, 0])
		print("guard_click: %.1f to %.1f m beside what is drawn: %d clicks, %d go to the guard" % [b[0], b[1], c[0], c[1]])
		if b[0] >= CLEAR:
			clear += c[0]
			wrong += c[1]
	check(on[0] >= 300 and on[1] == 0, "every click on the club picks the guard (%d of %d miss)" % [on[1], on[0]])
	check(whole[0] >= 1000 and whole[1] <= whole[0] * 0.02, "a click on the drawn guard picks it (%d of %d miss)" % [whole[1], whole[0]])
	check(clear >= 1000 and wrong == 0, "a click on the ground %.1f m or more beside it is a walk (%d of %d are not)" % [CLEAR, wrong, clear])

## The pixels of the guard and of its club, and the picture's set of guard pixels: what changes when each is taken away.
func _masks(host, club: Node3D) -> Array:
	var ui_was: bool = ui.visible
	var sun_was: bool = island.sun.shadow_enabled
	ui.visible = false
	island.sun.shadow_enabled = false
	Engine.time_scale = 0.0
	island.set_process(false)          # _restore puts it back, after the clicks
	var fov: float = game.camera.fov
	game.camera.look_at(host.global_position + Vector3.UP * 0.4)
	game.camera.fov = ZOOM              # from where the game's camera is, only the picture is larger: the same rays, more of them
	var with: Image = await _grab()
	club.visible = false
	var no_club: Image = await _grab()
	host.visible = false
	var without: Image = await _grab()
	host.visible = true
	club.visible = true
	Engine.time_scale = 1.0
	ui.visible = ui_was
	island.sun.shadow_enabled = sun_was
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(stills)
	last_with = with
	var mid: Vector2 = game.camera.unproject_position(host.global_position + Vector3.UP * 0.4)
	var all := []
	var tail := []
	var set := {}
	for y in range(maxi(0, int(mid.y) - 400), mini(720, int(mid.y) + 400), 4):
		for x in range(maxi(0, int(mid.x) - 500), mini(1280, int(mid.x) + 500), 4):
			if _differs(with.get_pixel(x, y), without.get_pixel(x, y)):
				set[Vector2i(x, y)] = true
				if x % 8 == 0 and y % 8 == 0:
					all.append(Vector2(x, y))
				if _differs(with.get_pixel(x, y), no_club.get_pixel(x, y)):
					tail.append(Vector2(x, y))
	return [all, tail, set, fov]

func _restore(host, m: Array) -> void:
	game.camera.fov = m[3]
	island.set_process(true)

func _differs(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) >= 0.10

## Clicks on what is not the guard, by how far from its drawn outline they are in the picture (metres at the guard's distance).
func _ground(host, id: int, drawn: Dictionary, beside: Dictionary) -> void:
	var cam: Camera3D = game.camera
	var m_px: float = cam.global_position.distance_to(host.global_position) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / 720.0
	var edge := []
	for q: Vector2i in drawn:
		for n in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
			if not drawn.has(q + n):
				edge.append(Vector2(q))
				break
	for y in range(8, 720, 24):
		for x in range(8, 1280, 24):
			if drawn.has(Vector2i(x, y)):
				continue
			var p := Vector2(x, y)
			var least := INF
			for q: Vector2 in edge:
				least = minf(least, q.distance_squared_to(p))
			var d := sqrt(least) * m_px
			for b in BESIDE:
				if d >= b[0] and d < b[1]:
					var c: Array = beside.get_or_add(b, [0, 0])
					c[0] += 1
					c[1] += int(sui.pointer_pick_foe(p) == id)
