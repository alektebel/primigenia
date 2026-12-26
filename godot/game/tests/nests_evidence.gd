extends "res://game/tests/alpha_art_evidence.gd"
# nests: before | after stills of every nest in the REAL valley (same boot as alpha_candidate_evidence.gd). Software GL only.
#   ... --script <this> -- <out dir> pond only=home,herd,mound,egg [hours=11,18.6,23] [tier=high]
# Runs on the base tree too: whatever is new is reached by name and skipped when it is not there.
var hours := [11.0]

func _pond() -> void:
	var only := "home,herd,mound"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
		if a == "1080":              # the size the owner plays at (the harness shoots at 960x540)
			root.size = Vector2i(1920, 1080)
		if a.begins_with("hours="):
			hours = Array(a.trim_prefix("hours=").split(",")).map(func(s): return float(s))
	game.stage.debug_now({"op": 6, "a": 3})
	for step in only.split(","):
		var t0 := Time.get_ticks_msec()
		await call("_n_" + step)
		print("STEP ", step, " ", Time.get_ticks_msec() - t0, " ms")

func _hour(h: float) -> void:
	island.day_night.force_hour = h
	island.day_night.force_light = 1.0 if h > 7.0 and h < 17.5 else (0.35 if h < 20.0 and h > 5.0 else 0.0)
	island.day_night.k = island.day_night.force_light      # the game eases towards it for a second; a still taken before that shows a dusk with midday's ambient

func _tag(h: float) -> String:
	return "" if is_equal_approx(h, 11.0) else ("_dusk" if h < 20.0 else "_night")

func _g(p: Vector2) -> Vector3:
	return Vector3(p.x, game.data.visual_ground(p.x, p.y), p.y)

func _put(id: int, p: Vector2) -> void:
	game.stage.debug_now({"op": 1, "id": id, "x": p.x, "z": p.y})

func _face(p: Vector2) -> void:
	var me: Vector3 = island.hosts[0].global_position
	island.chase.view_yaw = atan2(me.x - p.x, me.z - p.y)

## Camera round `p`: az from `from` (degrees), el degrees, dist and look height in metres.
func _orbit(p: Vector2, from: Vector2, az: float, el: float, dist: float, up: float, name: String) -> void:
	var c := _g(p)
	var a := atan2(from.x - p.x, from.y - p.y) + deg_to_rad(az)
	var e := deg_to_rad(el)
	await _with_camera(func(): _look2(c + Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e)) * dist + Vector3.UP * up, c + Vector3.UP * up), name)

func _cost(name: String) -> void:
	print("COST ", name, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func _tris(n: Node) -> void:
	for m in [n] + n.find_children("*", "MeshInstance3D", true, false):
		if m is MeshInstance3D and m.mesh != null:
			print("TRIS ", n.name, "/", m.name, " ", m.mesh.get_faces().size() / 3, " surfaces ", m.mesh.get_surface_count(), " visible ", m.visible)

func _n_home() -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	_tris(island.props.get_node("Nest"))
	var from: Vector2 = island.first_loop_sites.raider.pos
	for h in hours:
		_hour(h)
		_put(0, nest)
		game.stage.step_ticks(2)
		_face(from)
		await settle(25)
		await shot("home_game_in" + _tag(h))
		_put(0, nest + (nest - from).normalized() * 6.0)
		game.stage.step_ticks(2)
		_face(from)
		await settle(25)
		await shot("home_game" + _tag(h))
		_cost("home")
		_hud(false)
		await _orbit(nest, from, 200.0, 32.0, 4.2, 0.2, "home_close" + _tag(h))
		await _orbit(nest, from, 160.0, 11.0, 4.6, 0.6, "home_cine" + _tag(h))
		await _orbit(nest, from, 20.0, 40.0, 3.0, 0.1, "home_top" + _tag(h))
		_hud(true)

func _n_herd() -> void:
	var p: Vector2 = island.first_loop_sites.grazer.pos
	var nest: Vector2 = game.stage.world.get_setup().nest
	_tris(island.first_loop_markers.markers.grazer)
	for h in hours:
		_hour(h)
		_put(0, p + (nest - p).normalized() * 8.0)
		game.stage.step_ticks(2)
		_face(p)
		await settle(25)
		await shot("herd_game" + _tag(h))
		_cost("herd")
		_hud(false)
		await _orbit(p, nest, 25.0, 28.0, 7.0, 0.4, "herd_close" + _tag(h))
		await _orbit(p, nest, 38.0, 15.0, 3.7, 0.5, "herd_cine" + _tag(h))
		_hud(true)

func _mound_hp(k: float, held := 0) -> void:
	for n in game.stage.cur.nests:
		if str(n.kind) == "raider":
			n.hp = float(n.hp_max) * k
			n.state = "alive" if k > 0.0 else "broken"
			n.eggs_held = held
	if k > 0.0:                       # a mound the still before broke stands again (never in play)
		island.first_loop_markers.broken.erase("raider")
		if "stage" in island.first_loop_markers:
			island.first_loop_markers.stage.erase("raider")
			island.first_loop_markers.markers.raider.mesh = island.first_loop_markers.geometry("raider")
	island.first_loop_markers.apply_state(game.stage.cur.nests)

func _n_mound() -> void:
	var p: Vector2 = island.first_loop_sites.raider.pos
	var nest: Vector2 = game.stage.world.get_setup().nest
	_tris(island.first_loop_markers.markers.raider)
	for h in hours:
		_hour(h)
		_put(0, p + (nest - p).normalized() * 8.0)
		game.stage.step_ticks(2)
		_face(p)
		await settle(25)
		game.stage.paused = true
		_mound_hp(1.0, 1)
		await shot("mound_game" + _tag(h))
		_cost("mound")
		_hud(false)
		await _orbit(p, nest, 25.0, 30.0, 6.5, 0.7, "mound_close" + _tag(h))
		await _orbit(p, nest, 38.0, 7.0, 8.0, 1.1, "mound_cine" + _tag(h))
		if h == hours[0]:
			await _orbit(p, nest, 180.0, 20.0, 6.5, 0.7, "mound_back")
			for k in [0.7, 0.45, 0.2, 0.0]:
				_mound_hp(k, 1 if k > 0.0 else 0)
				await settle(60)
				_mound_hp(k, 1 if k > 0.0 else 0)
				await _orbit(p, nest, 25.0, 22.0, 6.5, 0.7, "mound_hp_%02d" % int(k * 100))
			await _orbit(p, nest, 30.0, 14.0, 8.0, 0.6, "mound_cine_broken")
		_hud(true)
		game.stage.paused = false
		game.stage.step_ticks(1)

# The designs that were compared (docs/briefs/nests.md): each nest in its three forms, at the same camera.
func _n_options() -> void:
	var Art = load("res://game/island/nest_art.gd")
	var fm = island.first_loop_markers
	var setup: Dictionary = game.stage.world.get_setup()
	_hour(11.0)
	_hud(false)
	game.stage.paused = true
	for kind in ["grazer", "raider"]:
		var node: MeshInstance3D = fm.markers[kind]
		var p := Vector2(node.position.x, node.position.z)
		_put(0, p + (setup.nest - p).normalized() * 9.0)
		game.stage.step_ticks(2)
		await settle(25)
		var keep: Mesh = node.mesh
		for style in (["cama", "corona", "huecos"] if kind == "grazer" else ["muralla", "torres", "maleza"]):
			var art = Art.new()
			art.setup(game.data, p, 1.0, 17)
			node.mesh = art.herd(fm.gates[kind], style) if kind == "grazer" else art.mound(fm.gates[kind], 0, style)
			await _orbit(p, setup.nest, 25.0, 28.0, 7.5, 0.6, "option_%s_%s" % [kind, style])
		node.mesh = keep
	var nest: Vector2 = setup.nest
	_put(0, nest + Vector2(6, 3))
	game.stage.step_ticks(2)
	await settle(25)
	var home: MeshInstance3D = island.props.get_node("Nest")
	for style in ["cunas", "puesta", "hoyo"]:
		var art = Art.new()
		art.setup(game.data, nest, 1.0, 1)
		home.mesh = art.home(island.props.nest_scale, style)
		var spots: Array = Art.egg_spots(game.data, nest, island.props.nest_scale, style)
		for i in 3:
			island.props.clutch.eggs[i].transform = spots[i]
		await _orbit(nest, nest + Vector2(0, -10), 20.0, 30.0, 4.4, 0.15, "option_home_" + style)
	island.props.set_nest_scale(1.0, game.data, nest, 1)
	await _orbit(nest, nest + Vector2(0, -10), 20.0, 30.0, 8.5, 0.15, "home_adult_size")
	island.refit_nest()
	_hud(true)
	game.stage.paused = false

func _n_others() -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	for kind in ["zanco", "garfio"]:
		var fm = island.first_loop_markers
		if fm.markers.has(kind):
			_tris(fm.markers[kind])
		var p := Vector2.ZERO
		for w in game.stage.world.get_setup().wild:
			if int(w.species) == (1 if kind == "zanco" else 3):
				p = Vector2(w.home_x, w.home_z)
				break
		for h in hours:
			_hour(h)
			_put(0, p + (nest - p).normalized() * 8.0)
			game.stage.step_ticks(2)
			_face(p)
			await settle(25)
			await shot(kind + "_game" + _tag(h))
			_cost(kind)
			_hud(false)
			await _orbit(p, nest, 25.0, 30.0, 7.0, 0.3, kind + "_close" + _tag(h))
			await _orbit(p, nest, 40.0, 12.0, 5.5, 0.5, kind + "_cine" + _tag(h))
			_hud(true)

# The egg in the nest (two left), in a scout's mouth and on the grass. The carried one is placed here with the game's own egg: drawing it in play is the cinematics branch's.
func _n_egg() -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	var from: Vector2 = island.first_loop_sites.raider.pos
	for h in hours:
		_hour(h)
		var at := nest + (from - nest).normalized() * 16.0
		_put(0, at - (from - nest).normalized() * 7.0)
		game.stage.step_ticks(2)
		_face(at)
		await settle(25)
		game.stage.paused = true
		for n in game.stage.cur.nests:
			if str(n.kind) == "raider":
				n.food_x = at.x; n.food_z = at.y; n.food_left = 1
		if game.stage.cur.has("parts"):
			game.stage.cur.parts.eggs = 2
		await settle(4)
		await shot("egg_dropped_game" + _tag(h))
		_hud(false)
		await _orbit(at, nest, 20.0, 30.0, 3.4, 0.2, "egg_dropped_close" + _tag(h))
		await _orbit(nest, from, 200.0, 32.0, 4.2, 0.2, "egg_two_left" + _tag(h))
		for n in game.stage.cur.nests:
			if str(n.kind) == "raider":
				n.food_left = 0
		if ResourceLoader.exists("res://game/island/egg.gd"):
			var scout := -1
			for i in game.stage.world.get_setup().wild.size():
				if int(game.stage.world.get_setup().wild[i].species) == 2 and scout < 0:
					scout = i + 1
			var home: Vector3 = island.hosts[scout].global_position
			_put(scout, at)
			game.stage.paused = false
			game.stage.step_ticks(2)
			await settle(20)
			var host: Node3D = island.hosts[scout]
			var egg: Node3D = load("res://game/island/egg.gd").make()
			island.add_child(egg)
			egg.global_position = host.global_position + (host.mouth_world() - host.global_position) * host.scale.y - Vector3.UP * 0.046
			await _with_camera(func(): _look_at_host(host, 0.8, 2.6, .5), "egg_carried" + _tag(h))
			egg.free()
			_put(scout, Vector2(home.x, home.z))
		_hud(true)
		game.stage.paused = false
		game.stage.step_ticks(1)

# tier=low: the light tier (the harness sets "high" before the menu; this still is taken just after it).
func shot(name: String) -> void:
	if name == "01_menu":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("tier="):
				game.settings.quality = a.trim_prefix("tier=")
	await super(name)

# The clutch in play: the hatch, the scout taking an egg and carrying it off, the open hollow, the player walking over the eggs.
func _n_clutch() -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	var from: Vector2 = island.first_loop_sites.raider.pos
	_hour(11.0)
	game.stage.debug_now({"op": 6, "a": 1})      # the scout has to walk
	var was := int(game.stage.cur.parts.eggs)
	for i in 400:
		game.stage.step_ticks(1)
		if int(game.stage.cur.parts.eggs) < was:
			break
		if i % 5 == 0:
			await process_frame
	print("THEFT tick ", game.stage.cur.tick, " eggs ", game.stage.cur.parts.eggs)
	await settle(8)
	await shot("clutch_theft_game")
	_hud(false)
	await _orbit(nest, from, 200.0, 32.0, 4.2, 0.2, "clutch_gap_close")
	_hud(true)
	for i in 6:
		game.stage.step_ticks(1)
		await settle(3)
	await shot("clutch_carried_game")
	var c: Vector3 = island.props.clutch.global_position + island.props.clutch.rest[0].origin
	_put(0, Vector2(c.x, c.z))
	game.stage.step_ticks(1)
	await settle(20)
	_hud(false)
	await _orbit(nest, from, 200.0, 32.0, 4.2, 0.2, "clutch_player_on_eggs")
	_put(0, nest)
	_hud(true)

# The hatch in the nest (the one that plays after evolving): the shell and the new body beside the clutch.
func _n_hatch() -> void:
	var nest: Vector2 = game.stage.world.get_setup().nest
	_hour(11.0)
	_put(0, nest)
	game.stage.step_ticks(2)
	await settle(25)
	_hud(false)
	island.stage_ui.play_hatch(true)
	var h = island.stage_ui.hatch
	for tt in [1.2, 3.0, 5.2]:
		while is_instance_valid(h) and not h.done and h.t < tt:
			await process_frame
		if not is_instance_valid(h):
			break
		var worst := 9.0
		if h._anim != null:
			for p in h._anim._pieces:
				for e in island.props.clutch.eggs:
					if p.node.visible:
						worst = minf(worst, Vector2(p.node.global_position.x - e.global_position.x, p.node.global_position.z - e.global_position.z).length())
		print("HATCH t=%.1f version %s nearest shell to an egg %.2f m, body %.2f m" % [h.t, h.version, worst, island.props.clutch.eggs.map(func(e): return e.global_position.distance_to(island.hosts[0].global_position)).min()])
		await _orbit(nest, nest + Vector2(0, 10), 25.0, 30.0, 3.6, 0.2, "hatch_%02d" % int(tt * 10))
	_hud(true)
