extends "res://game/tests/game_check_evidence.gd"
# Alpha candidate: stills of the REAL game (the valley, a new game) with every finished branch merged. Same harness and command line as
# game_check_evidence.gd; the extra step here is `pond` (its hook is used so the boot stays in one place). Software GL only.
#   ... --script res://game/tests/alpha_candidate_evidence.gd -- <out dir> start,pond [only=walk,species,raiders,fight,water] [--genome=res://game/data/merodeador.json]
const NAMES := ["rondo", "zanco", "espinodo", "garfio"]

func _pond() -> void:
	var only := "walk,species,raiders,fight,water"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
	var setup: Dictionary = game.stage.world.get_setup()
	for step in only.split(","):
		print("STEP ", step)
		match step:
			"walk": await _player_walk(setup)
			"species": await _species_at_home(setup)
			"raiders": await _raiders(setup)
			"raider_walk": await _raider_walk(setup)
			"fight": await _fight(setup)
			"water": await _water()

func _with_camera(cb: Callable, name: String) -> void:
	RenderingServer.frame_pre_draw.connect(cb)
	await shot(name)
	RenderingServer.frame_pre_draw.disconnect(cb)

func _look(from: Vector3, at: Vector3) -> void:
	from.y = maxf(from.y, game.data.ground(from.x, from.z) + .35)      # never under the hillside
	RenderingServer.camera_set_transform(island.camera.get_camera_rid(), Transform3D(Basis.looking_at(at - from), from))

# Three quarters in front of the head, close enough to judge the mouth.
func _look_at_head(h: Node3D, side := 0.75) -> void:
	var p: Vector3 = h.body.global_transform * (h.body.anchor(.95, 0.0).p as Vector3)
	var sc: float = h.body.global_transform.basis.get_scale().x
	var r: float = maxf(h.body.rest_aabb().size.length() * sc * .5, .4)
	var a: float = h.rotation.y + side
	_look(p + Vector3(sin(a), .22, cos(a)) * r * 1.15, p)

func _look_at_host(h: Node3D, side: float, dist_k: float, up_k: float) -> void:
	var ab: AABB = h.body.rest_aabb()
	var sc: float = h.body.global_transform.basis.get_scale().x
	var r: float = maxf(ab.size.length() * sc * .5, .4)
	var mid := h.global_position + Vector3(0, ab.get_center().y * sc, 0)
	_look(mid + Vector3(sin(h.rotation.y + side), 0, cos(h.rotation.y + side)) * r * dist_k + Vector3(0, r * up_k, 0), mid)

func _step(ticks: int) -> void:
	for i in ticks:
		game.stage.step_ticks(1)
		await settle(3)

func _views(h: Node3D, name: String) -> void:
	await _with_camera(func(): _look_at_host(h, 1.35, 2.5, .45), name + "_side")
	await _with_camera(func(): _look_at_host(h, 2.6, 2.4, .6), name + "_back")
	await _with_camera(func(): _look_at_head(h), name + "_head")

func _grass(on: bool) -> void:
	if island.grass != null:
		island.grass.visible = on

func _player_walk(setup: Dictionary) -> void:
	game.stage.debug_now({"op": 6, "a": 3})
	var h = island.hosts[0]
	var p := Vector2(h.global_position.x, h.global_position.z)
	var ahead := Vector2(-sin(island.chase.view_yaw), -cos(island.chase.view_yaw))
	island.player_input.set_destination(p + ahead * 16.0)
	await _step(3)
	print("player moved ", p.distance_to(Vector2(h.global_position.x, h.global_position.z)))
	await shot("40_walk_chase")
	_grass(false)
	for k in 3:
		await settle(2)
		await _with_camera(func(): _look_at_host(h, 1.45, 2.4, .35), "41_walk_side_%d" % k)
		print("walking: ", snappedf(p.distance_to(Vector2(h.global_position.x, h.global_position.z)), .01), " m from the start")
	await _views(h, "42_player")
	_grass(true)
	island.player_input.clear_destination()

func _species_at_home(setup: Dictionary) -> void:
	var seen := {}
	var first: int = int(game.stage.world.get_setup().wild.size())
	for i in first:
		var sp := int(setup.wild[i].species)
		if seen.has(sp) or sp > 3:
			continue
		seen[sp] = true
		var h = island.hosts[i + 1]
		game.stage.debug_now({"op": 6, "a": 1})
		var home := Vector2(h.global_position.x, h.global_position.z)
		game.stage.debug_now({"op": 1, "id": 0, "x": home.x - 9.0, "z": home.y})
		game.stage.step_ticks(3)
		await settle(20)
		await shot("50_%s_game_view" % NAMES[sp])
		_grass(false)
		for k in 2:
			await _step(6)
			await _with_camera(func(): _look_at_host(h, 1.35, 2.6, .6), "51_%s_moving_%d" % [NAMES[sp], k])
		game.stage.debug_now({"op": 6, "a": 3})
		_to_meadow(i + 1)
		await settle(20)
		await _views(h, "52_" + NAMES[sp])
		_grass(true)
		game.stage.debug_now({"op": 1, "id": i + 1, "x": home.x, "z": home.y})

# The mound's raiders: two scouts, two guards, the leader (all drawn with the Espinodo body).
func _raiders(setup: Dictionary) -> void:
	var ids: Array = []
	for i in setup.wild.size():      # species 2 with a home away from the nest: two scouts, two guards, the leader last
		if int(setup.wild[i].species) == 2 and Vector2(setup.wild[i].home_x, setup.wild[i].home_z).distance_to(setup.nest) > 20.0:
			ids.append(i + 1)
	print("raider ids ", ids)
	game.stage.debug_now({"op": 6, "a": 3})
	if ids.is_empty():
		return
	var h = island.hosts[ids[-1]]
	print("raider body ", h.body.genome.get("name"), " size ", h.height())
	game.stage.debug_now({"op": 1, "id": 0, "x": h.global_position.x - 8.0, "z": h.global_position.z})
	game.stage.step_ticks(3)
	await settle(20)
	await shot("60_raiders_game_view")
	_grass(false)
	for k in [0, 2, 4]:
		_to_meadow(ids[k])
		await settle(20)
		await _views(island.hosts[ids[k]], "61_raider_%s" % ["scout", "", "guard", "", "leader"][k])
		game.stage.debug_now({"op": 1, "id": ids[k], "x": setup.wild[ids[k] - 1].home_x, "z": setup.wild[ids[k] - 1].home_z})
	_grass(true)

## The thief, a guard and the leader walking about their mound: a picture of each at its side, and how near the ground its mouth comes over 400 ticks (m; under 0 it is in the ground).
func _raider_walk(setup: Dictionary) -> void:
	var ids: Array = []
	for i in setup.wild.size():
		if int(setup.wild[i].species) == 2 and Vector2(setup.wild[i].home_x, setup.wild[i].home_z).distance_to(setup.nest) > 20.0:
			ids.append(i + 1)
	_grass(false)
	game.stage.debug_now({"op": 6, "a": 1})      # the harness had their minds off; nobody dies
	for k in [0, 2, 4]:
		var id: int = ids[k]
		var low := INF
		var walked := 0
		var under := 0
		var was := {}
		var shown := false
		var home := Vector2(setup.wild[id - 1].home_x, setup.wild[id - 1].home_z)
		var out_d: Vector2 = (setup.nest - home).normalized()
		for n in 400:
			if k > 0 and n % 100 == 0:       # a guard stands at its post: from 15 m away it walks back to it; the player looks on from 30 m
				var from := home + out_d.rotated(0.8) * 15.0
				game.stage.debug_now({"op": 1, "id": id, "x": from.x, "z": from.y})
				game.stage.debug_now({"op": 1, "id": 0, "x": home.x + out_d.x * 30.0, "z": home.y + out_d.y * 30.0})
			game.stage.step_ticks(1)
			await settle(2)
			var h: Node3D = island.hosts[id]
			var e: Dictionary = game.stage.cur.entities[id]
			var v := Vector2(e.x, e.z).distance_to(Vector2(was.x, was.z)) * 10.0 if not was.is_empty() else 0.0      # m/s, from where it really was
			was = e
			if v < 0.2 or v > 20.0 or not h.visible:
				continue
			walked += 1
			var m: Vector3 = h.global_position + (h.mouth_world() - h.global_position) * h.scale.y
			var up: float = m.y - game.visual_ground(m.x, m.z)
			low = minf(low, up)
			if up < 0.0:
				under += 1
				if under % 5 == 1:
					print("    under: tick %d, mouth %.3f m, %.1f m/s, at (%.1f, %.1f), ground at its feet %.2f, at its mouth %.2f, falling %s" % [int(game.stage.cur.tick), up, v, h.global_position.x, h.global_position.z, game.visual_ground(h.global_position.x, h.global_position.z), game.visual_ground(m.x, m.z), e.falling])
			if walked == 25:
				shown = true
				await _with_camera(func(): _look_at_host(h, 1.35, 2.5, .3), "62_walk_%d" % k)
		print("raider walk: id %d scale %.3f, %d ticks walking, mouth at least %.3f m over the ground (under it in %d), picture %s" % [id, island.hosts[id].scale.y, walked, low, under, shown])
	_grass(true)

func _fight(setup: Dictionary) -> void:
	var foe := 8      # a guard of the mound (6 and 7 are the scouts, 10 the leader)
	var nest: Vector2 = setup.nest
	var at := nest + Vector2(-9, 3)
	game.stage.debug_now({"op": 6, "a": 1})
	game.stage.debug_now({"op": 1, "id": 0, "x": at.x, "z": at.y})
	game.stage.debug_now({"op": 1, "id": foe, "x": at.x + 5.0, "z": at.y})
	game.stage.step_ticks(3)
	await settle(10)
	game.stage.queue_order({"verb": 5, "target": foe, "move": 0})
	var k := 0
	while int(game.stage.world.state().active) < 0 and k < 100:
		await _step(2)
		k += 1
	print("fight active ", game.stage.world.state().active, " foe ", foe, " after ", k * 2)
	await _step(3)
	var a = island.hosts[0]
	var b = island.hosts[foe]
	for n in 8:
		await _step(3)
		if n % 2 == 0:
			await shot("70_fight_chase_%d" % n)
		else:
			_grass(false)
			await _with_camera(func():
				var mid: Vector3 = (a.global_position + b.global_position) * .5 + Vector3(0, .5, 0)
				var d: Vector3 = b.global_position - a.global_position
				_look(mid + Vector3(-d.z, 0, d.x).normalized() * 3.0 + Vector3(0, 1.0, 0), mid), "71_fight_side_%d" % n)
			_grass(true)

func _water() -> void:
	game.stage.debug_now({"op": 6, "a": 3})
	for v in [["80_pond_shore", 22.0], ["81_pond_in", 31.0]]:
		print(v[0], " rc ", game.stage.debug_now({"op": 1, "id": 0, "x": 0.0, "z": v[1]}))
		game.stage.step_ticks(3)
		await settle(30)
		await shot(v[0])
	await _with_camera(func(): _look(Vector3(7.0, 52.0, 28.0), Vector3(0.0, 44.0, 41.0)), "82_pond")
