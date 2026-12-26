extends "res://game/tests/goals_test.gd"
# A263.1 (docs/briefs/opening-rules.md): the thief is drawn at 0.726 while its hit circle stays 0.42 m. What that does, measured in the real game on a virtual screen:
#   head against egg (metres), the egg against each tusk, clicks on the drawn body that do not pick it, and where the player's mouth is when a bite lands.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/thief_look_test.gd -- seed=1 stills=<dir> [k=0.455]
const NestEgg := preload("res://game/island/egg.gd")
var k_draw := 0.0
var clicks := 0
var missed := 0

func _play() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("k="):
			k_draw = float(a.substr(2))
	game.stage.timescale = 1.0
	await ticks(2)
	var id: int = island.EggTask.carrier(state(), _mound())
	if not check(id > 0, "play opens with the egg on a scout"):
		return
	var host = island.hosts[id]
	if k_draw > 0.0:
		host.set_meta("base_scale", k_draw)
		island._grip_host = null
	await ticks(3)
	var k: float = host.scale.y
	var head := 0.0
	for n in island._species_body(2).nodes:
		if float(n.z) > 0.5:
			head = maxf(head, 2.0 * float(n.r) * k)
	var egg_w := NestEgg.HEIGHT * NestEgg.WIDTH * 2.0
	check(head >= egg_w or k_draw > 0.0, "the egg is not wider than the head that carries it: head %.2f m, egg %.2f x %.2f m" % [head, egg_w, NestEgg.HEIGHT])
	var gaps: Array = island._grip.measure(island._carried.global_transform, k, NestEgg.HEIGHT)
	check(island._grip.ok and gaps.all(func(g): return absf(float(g)) < 0.03), "both tusks touch the shell (gaps %s m)" % str(gaps))
	await _look("01_first_control", id)
	await ticks(30)
	await _look("02_three_seconds_later", id)
	# beside it, before it and behind it, at the distance of a bite and of a chase
	for v in [["03_behind_4m", 0.0, 4.0], ["04_side_4m", 90.0, 4.0], ["05_front_5m", 180.0, 5.0], ["06_behind_9m", 0.0, 9.0], ["07_quarter_6m", 45.0, 6.0]]:
		var e: Dictionary = ent(id)
		var f := Vector2(float(e.fx), float(e.fz)) if e.has("fx") else Vector2(sin(host.rotation.y), cos(host.rotation.y))
		var at := Vector2(float(e.x), float(e.z)) - f.normalized().rotated(deg_to_rad(v[1])) * float(v[2])
		game.stage.world.debug({"op": 1, "id": 0, "x": at.x, "z": at.y})
		await ticks(2)
		var to := Vector2(float(ent(id).x), float(ent(id).z)) - _here()
		island.chase.view_yaw = atan2(-to.x, -to.y)
		island.chase.yaw = island.chase.view_yaw
		island.chase.cut()
		await ticks(2)
		await _look(v[0], id)
	print("thief_look k=%.3f clicks on the drawn body %d, that pick nothing %d (%.1f %%)" % [k, clicks, missed, 100.0 * missed / maxi(clicks, 1)])
	check(clicks > 0 and missed <= clicks * 0.02 or k_draw > 0.0, "a click on the drawn body picks it (%d of %d miss)" % [missed, clicks])
	if k_draw <= 0.0:
		await _guards()
	await _bites(id)

## The mound's guard and its leader (A265, docs/briefs/combat-pass.md 7): drawn 0.80 and 0.90 over circles of 0.48 and 0.67 m; the same clicks on the drawn body.
func _guards() -> void:
	for role: Array in [["guard", 48, 0.80], ["leader", 67, 0.90]]:
		var id := -1
		for i in range(1, state().entities.size()):
			if int(roundf(float(ent(i).get("radius_cm", 0)))) == int(role[1]) and int(ent(i).species) == 2:
				id = i
		if not check(id > 0, "a %s stands at the mound" % role[0]):
			continue
		check(absf(island.hosts[id].scale.y - float(role[2])) < 0.01, "the %s is drawn at %.2f (%.3f)" % [role[0], role[2], island.hosts[id].scale.y])
		clicks = 0
		missed = 0
		game.stage.world.debug({"op": 6, "a": 2})         # it stands still for the picture
		game.stage.world.debug({"op": 1, "id": id, "x": 20.0, "z": 0.0})
		await ticks(2)
		for v in [["behind", 0.0, 4.0], ["side", 90.0, 4.0], ["front", 180.0, 5.0], ["quarter", 45.0, 6.0]]:
			var e: Dictionary = ent(id)
			var at := Vector2(float(e.x), float(e.z)) - Vector2(float(e.fx), float(e.fz)).normalized().rotated(deg_to_rad(v[1])) * float(v[2])
			game.stage.world.debug({"op": 1, "id": 0, "x": at.x, "z": at.y})
			await ticks(2)
			var to := Vector2(float(ent(id).x), float(ent(id).z)) - _here()
			island.chase.view_yaw = atan2(-to.x, -to.y)
			island.chase.yaw = island.chase.view_yaw
			island.chase.cut()
			await ticks(2)
			await _look("%s_%s" % [role[0], v[0]], id)
		print("thief_look %s clicks on the drawn body %d, that pick nothing %d" % [role[0], clicks, missed])
		game.stage.world.debug({"op": 1, "id": id, "x": -20.0, "z": 0.0})      # out of the next one's picture
		check(clicks > 0 and missed <= clicks * 0.02, "a click on the drawn %s picks it (%d of %d miss)" % [role[0], missed, clicks])
	game.stage.world.debug({"op": 6, "a": 0})

func _grab() -> Image:
	RenderingServer.render_loop_enabled = true
	await frames(2)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _look(name: String, id: int) -> void:
	var host = island.hosts[id]
	game.stage.paused = true
	await frames(20)
	var ui_was: bool = ui.visible
	var shot: Image = await _grab()
	DirAccess.make_dir_recursive_absolute(stills)
	shot.save_jpg("%s/%s.jpg" % [stills, name], 0.9)
	# what is thief on the screen: the pixels that change when it is taken away
	ui.visible = false
	var sun_was: bool = island.sun.shadow_enabled
	island.sun.shadow_enabled = false      # its shadow is not the body
	Engine.time_scale = 0.0
	var with: Image = await _grab()
	var proc: bool = island.is_processing()
	island.set_process(false)
	host.visible = false
	var without: Image = await _grab()
	if name.begins_with("04"):
		with.save_jpg("%s/zz_with.jpg" % stills, 0.9)
		without.save_jpg("%s/zz_without.jpg" % stills, 0.9)
	host.visible = true
	island.set_process(proc)
	Engine.time_scale = 1.0
	ui.visible = ui_was
	island.sun.shadow_enabled = sun_was
	var mid: Vector2 = game.camera.unproject_position(host.global_position + Vector3.UP * 0.4)
	var half := int(clampf(1100.0 / maxf(dist_to(id), 1.0), 30.0, 330.0))      # round the body only: grass moves too
	var step := 2 if half < 120 else 5
	var n := 0
	var bad := 0
	var out := Rect2()
	for y in range(maxi(0, int(mid.y) - half), mini(720, int(mid.y) + half), step):
		for x in range(maxi(0, int(mid.x) - half), mini(1280, int(mid.x) + half), step):
			var a := with.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.10:
				continue
			var p := Vector2(x, y)
			out = Rect2(p, Vector2.ZERO) if n == 0 else out.expand(p)
			n += 1
			if sui.pointer_pick_foe(p) != id:
				bad += 1
				with.set_pixel(x, y, Color.RED)
	if bad > 0:
		with.save_png("%s/miss_%s.png" % [stills, name])
	clicks += n
	missed += bad
	print("  look %s: %.1f m away, drawn %d x %d px, %d clicks tried, %d pick nothing" % [name, dist_to(id), out.size.x, out.size.y, n, bad])
	RenderingServer.render_loop_enabled = false
	game.stage.paused = false

## Bites until it is down; at each one that hurts it, how far the player's mouth is from the drawn body (under 0: inside it).
func _bites(id: int) -> void:
	var list := []
	var sizes := []
	var k0: float = island.hosts[id].get_meta("base_scale")
	var hits := [0]                          # the player's own (its brothers bite too)
	game.combat_events.connect(func(evs: Array) -> void:
		for ev in evs:
			if int(ev.a) == 0 and float(ev.amount) > 0.5 and int(ev.b) >= 1:
				hits[0] += 1)
	var t0 := tick()
	while tick() - t0 < 600 and not bool(ent(id).get("dead", false)) and float(me().hp) > 0.0:
		_pbite(id)
		await frames(1)
		if hits[0] > 0:
			var h = island.hosts[id]
			var me_h = island.hosts[0]
			var mouth: Vector3 = me_h.global_position + (me_h.mouth_world() - me_h.global_position) * me_h.scale.y
			var least := INF
			for n in island._species_body(2).nodes:
				var c: Vector3 = h.global_position + Basis(Vector3.UP, h.rotation.y) * Vector3(0, float(n.y), float(n.z)) * h.scale.y
				least = minf(least, Vector2(mouth.x - c.x, mouth.z - c.z).length() - float(n.r) * h.scale.y)
			print("  bite t=%d on %d k=%.3f, bodies %.2f m apart, mouth (%.2f, %.2f) me (%.2f, %.2f) it (%.2f, %.2f)" % [tick(), int(state().active) + 1, h.scale.y, dist_to(id), mouth.x, mouth.z, me_h.global_position.x, me_h.global_position.z, h.global_position.x, h.global_position.z])
			sizes.append(h.scale.y / k0)
			list.append(snappedf(least, 0.01))
			hits[0] = 0
	list.sort()
	check(sizes.all(func(v): return absf(float(v) - 1.0) < 0.12), "a hit does not change its size (%s of its own, the squash is a tenth)" % str(sizes))
	print("thief_look bites %d, mouth to the drawn body when it hurts (m): %s" % [list.size(), str(list)])
	check(list.size() >= 2 and float(list[list.size() / 2]) < 0.35, "bites land on the drawn body (median %.2f m from it)" % (float(list[list.size() / 2]) if not list.is_empty() else INF))

func _report() -> void:
	pass
