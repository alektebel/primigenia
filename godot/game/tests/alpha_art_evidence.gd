extends "res://game/tests/alpha_candidate_evidence.gd"
# alpha-art: before | after stills. Same boot as alpha_candidate_evidence.gd (the REAL valley, a new game). Close-ups use an "exhibit": the same genome,
# materials and world light as the wild animal, stood in the open meadow by the nest with the jaw and pose set by hand. Software GL only.
#   ... --script <this> -- <out dir> pond only=starter,garfio,rondo,zanco,nest,water
const Rig := preload("res://actions/action_rig.gd")

func _pond() -> void:
	var only := "starter,garfio,rondo,zanco,nest,water"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
	game.stage.debug_now({"op": 6, "a": 3})
	island.day_night.force_hour = 11.0
	island.day_night.force_light = 1.0
	island.day_night.k = 1.0
	for step in only.split(","):
		var t0 := Time.get_ticks_msec()
		await call("_s_" + step)
		print("STEP ", step, " ", Time.get_ticks_msec() - t0, " ms")

func _hud(on: bool) -> void:
	for l in root.find_children("*", "CanvasLayer", true, false):
		l.visible = on

func _exhibit(file: String) -> Creature:
	var c := Creature.new()
	island.add_child(c)
	c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % file)))
	c.pose_legs_rest()
	var nest: Vector2 = game.stage.world.get_setup().nest
	var at := nest + Vector2(-16, 14)
	c.global_position = Vector3(at.x, game.data.visual_ground(at.x, at.y), at.y)
	c.rotation.y = .6
	return c

func _jaw(c: Creature, v: float) -> void:
	Rig.apply_parts(c, {"parts": {"jaw": v, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

func _shade(c: Creature) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(14, .3, 14)
	m.mesh = b
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	island.add_child(m)
	m.global_position = c.global_position + (RenderingServer.global_shader_parameter_get("sun_dir") if false else island.day_night.palette(11.0).sun_dir) * 9.0
	return m

func _cam(c: Creature, what: String, side: float, dist: float, up: float, name: String, fov := 0.0) -> void:
	var ab := c.rest_aabb()
	var r: float = maxf(ab.size.length() * .5, .4)
	var p: Vector3 = c.global_transform * ab.get_center()
	if what == "head":
		p = c.global_transform * (c.anchor(.97, 0.0).p as Vector3)
		r = maxf(c.rad[Creature.NC + Creature.NSP - 1] * 4.5, .2)
	var a: float = c.rotation.y + side
	await _with_camera(func(): _look2(p + Vector3(sin(a), up, cos(a)) * r * dist, p), name)

func _look2(from: Vector3, at: Vector3) -> void:
	from.y = maxf(from.y, game.data.ground(from.x, from.z) + .08)
	RenderingServer.camera_set_transform(island.camera.get_camera_rid(), Transform3D(Basis.looking_at(at - from), from))

func _s_starter() -> void:
	_hud(false); _grass(false)
	var c := _exhibit("starters/e_first")
	await settle(4)
	await _cam(c, "all", 1.2, 2.2, .4, "starter_sun_side")
	await _cam(c, "head", .9, 1.6, .25, "starter_sun_head")
	_jaw(c, 1.0)
	await _cam(c, "head", .9, 1.6, .1, "starter_sun_open")
	await _cam(c, "head", .25, 1.6, .15, "starter_sun_open_front")
	var s := _shade(c)
	await _cam(c, "head", .9, 1.6, .1, "starter_shade_open")
	_jaw(c, 0.0)
	await _cam(c, "all", 1.2, 2.2, .4, "starter_shade_side")
	s.free(); c.free()
	_grass(true); _hud(true)

func _s_garfio() -> void:
	_hud(false); _grass(false)
	var c := _exhibit("garfio")
	await settle(4)
	for v in [0.0, .5, 1.0]:
		_jaw(c, v)
		await _cam(c, "head", .9, 1.25, .1, "garfio_head_%02d" % int(v * 10))
	_jaw(c, 0.0)
	await _cam(c, "head", -.9, 1.25, .1, "garfio_head_L")
	await _cam(c, "head", .1, 1.25, .1, "garfio_head_front")
	c.free(); _grass(true); _hud(true)

func _s_rondo() -> void:
	_hud(false); _grass(false)
	var c := _exhibit("rondo")
	await settle(4)
	await _cam(c, "all", 1.0, 2.0, .3, "rondo_side")
	await _cam(c, "head", .8, 1.1, .15, "rondo_head")
	await _cam(c, "head", .1, 1.1, .2, "rondo_front")
	_jaw(c, 1.0)
	await _cam(c, "head", .8, 1.1, .1, "rondo_open")
	c.free(); _grass(true); _hud(true)

func _s_zanco() -> void:
	_hud(false); _grass(false)
	var c := _exhibit("zanco")
	await settle(4)
	await _cam(c, "all", 1.3, 1.7, .1, "zanco_side")
	await _cam(c, "head", 1.0, 2.6, .1, "zanco_head")
	await _cam(c, "head", .2, 2.6, .1, "zanco_front")
	_jaw(c, 1.0)
	await _cam(c, "head", 1.0, 2.6, .1, "zanco_open")
	c.free(); _hud(true)
	# the wild animal walking, as the game drives it
	var setup: Dictionary = game.stage.world.get_setup()
	for i in setup.wild.size():
		if int(setup.wild[i].species) != 1:
			continue
		var h = island.hosts[i + 1]
		game.stage.debug_now({"op": 6, "a": 1})
		game.stage.debug_now({"op": 1, "id": 0, "x": h.global_position.x - 9.0, "z": h.global_position.z})
		game.stage.step_ticks(3)
		await settle(20)
		await shot("zanco_game_view")
		_hud(false)
		for k in 3:
			game.stage.debug_now({"op": 1, "id": 0, "x": h.global_position.x - 5.0, "z": h.global_position.z})
			await _step(10)
			await _with_camera(func(): _look_at_host(h, 1.35, 2.4, .3), "zanco_moving_%d" % k)
		_hud(true)
		game.stage.debug_now({"op": 6, "a": 3})
		break
	_grass(true)

func _s_nest() -> void:
	var p: Vector2 = island.first_loop_sites.grazer.pos
	game.stage.debug_now({"op": 1, "id": 0, "x": p.x - 7.0, "z": p.y})
	game.stage.step_ticks(3)
	await settle(20)
	await shot("nest_game_view")
	_hud(false)
	var g: float = game.data.ground(p.x, p.y)
	await _with_camera(func(): _look2(Vector3(p.x - 5.0, g + 2.6, p.y + 4.0), Vector3(p.x, g + .5, p.y)), "nest_close")
	_hud(true)

func _s_water() -> void:
	game.stage.debug_now({"op": 1, "id": 0, "x": 0.0, "z": 22.0})
	game.stage.step_ticks(3)
	await settle(20)
	await shot("pond_game_view")
	_hud(false)
	var lv := 44.81
	for v in [["pond_03", Vector3(6.5, 1.5, 47.5), Vector3(1.5, 0, 41.5)], ["pond_08", Vector3(-9.0, 3.0, 29.0), Vector3(0, 0, 40)], ["pond_16", Vector3(9, 6.0, 25), Vector3(0, 0, 40)], ["pond_40", Vector3(-22, 14.0, 6), Vector3(0, 0, 40)],
			["marsh_16", Vector3(-68, 2.4, 84), Vector3(-84, 0, 70)], ["marsh_40", Vector3(-48, 9.0, 48), Vector3(-84, 0, 70)]]:
		var f: Vector3 = v[1]
		await _with_camera(func(): _look2(Vector3(f.x, maxf(lv, game.data.ground(f.x, f.z)) + f.y, f.z), Vector3(v[2].x, lv, v[2].z)), v[0])
	print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	_hud(true)
