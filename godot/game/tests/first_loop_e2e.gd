extends "res://game/tests/first_quest_e2e.gd"
# FL1 skeleton: real click-walk / B / skill presses / bite; no debug operations.
# Later briefs add raid, nest HP, beats, evolution and both orders to this harness.
var loop_fight := -1
var loop_friend := -1
var loop_nest := -1
var loop_bites := 0
var replay_start := PackedByteArray()
var replay_from := 0
var spawn_only := false

func _run() -> void:
	wall_limit_s = 1400.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": seed_n, "first_loop": true, "island": "greybox", "grass": 0,
		"wild": true, "herds": true, "secrets": false, "quality": "low", "onboarding": 0x1ff}, true)
	for arg in OS.get_cmdline_user_args():
		if arg == "spawn-only":
			spawn_only = true
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd")), "first-loop island boots"):
		return _finish()
	island = current_scene
	game.stage.paused = true
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	await frames(3)
	check(game.stage.cur.loadout.known == 1, "bite is the only known attack at boot")
	check(island._genome.parts.filter(func(p): return p.type == "pata").size() == 2, "boot body has two mirrored leg pairs")
	var jaws := false
	for part in game.stage.cur.parts.discovered:
		if part.id == "fauces":
			jaws = bool(part.owned) and int(part.level) == 1
	check(jaws, "new-game jaws are owned at level one")
	check(ui.minimap.nest_sites.size() == 2, "both nest minimap icons are present")
	# Existing Sweet Straw lore (flora.json): its low heart is sweet. FL1 only
	# verifies food flora near home; FL4 introduces the actual reed pickup node.
	var food_distance := INF
	for prop in island.props.records:
		if prop.id == "paja_dulce":
			food_distance = minf(food_distance, Vector2(prop.p.x, prop.p.z).distance_to(island._nest))
	print("first_loop food seed=%d visual_sweet_straw_m=%.2f" % [seed_n, food_distance])
	check(food_distance <= 30.0, "food flora within 30m of home")
	check(game.stage.log_debug.is_empty(), "boot uses no debug operations")
	if not check(island.first_loop_sites.size() == 2, "both nests placed"):
		return _finish()
	var rect := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for kind in ["grazer", "raider"]:
		var p: Vector2 = island.first_loop_sites[kind].pos
		var marker := Vector3(p.x, game.data.ground(p.x, p.y) + 2.5, p.y)
		var screen: Vector2 = island.camera.unproject_position(marker)
		print("first_loop projection seed=%d kind=%s screen=%s camera=%s" % [seed_n, kind, screen, island.camera.position])
		check(not island.camera.is_position_behind(marker) and rect.has_point(screen), "%s marker inside spawn view (sight=0)" % kind)
	check(island.valley_props != null, "greybox valley props exist")
	if island.valley_props != null:
		var guard: Node3D = island.valley_props.guard
		var tip := guard.position + Vector3.UP * 5.0
		var screen: Vector2 = island.camera.unproject_position(tip)
		check(not island.camera.is_position_behind(tip) and rect.has_point(screen), "Pass guard silhouette inside spawn view (giant_sight=0)")
		print("first_loop giant projection seed=%d screen=%s" % [seed_n, screen])
	await _capture_spawn()
	if spawn_only:
		return _finish()
	replay_start = game.stage.world.snapshot()
	replay_from = game.stage.log_inputs.size()
	game.stage.timescale = TIMESCALE
	game.stage.paused = false
	await _loop_befriend()
	var destination: Vector2 = island.first_loop_sites.raider.pos
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": true, "sprint": true}
	await walk_to(destination, 2.0, 5000, func(): return int(state().active) >= 0)
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}     # a player lets go of Shift: held, it keeps spending the fight's stamina
	if int(state().active) >= 0:
		loop_fight = tick()
		sui.select_id(int(state().active) + 1)
		ui.set_mode(&"attack")
		ui._press(0)
		await ticks(20)
	check(loop_fight >= 0, "walking into raider territory starts a fight")
	await _loop_break_nest()
	game.stage.paused = true
	check(game.stage.log_debug.is_empty(), "play uses no debug operations")
	var replay := CporeWorld.new()
	check(replay.set_field(game.terrain) == 0 and replay.restore(replay_start) == 0, "replay restores initial snapshot and terrain")
	for input in game.stage.log_inputs.slice(replay_from):
		if input.has("run"):
			replay.set_run(int(input.run) != 0)
		if int(input.get("jump", 0)) != 0:
			replay.jump()
		replay.step(input)
	check(replay.hash() == game.stage.cur.hash, "replay produces the same final hash")
	print("first_loop seed=%d island=greybox sight=0 giant_sight=0 fight=%d friend=%d nest=%d bites=%d hash=%s" % [seed_n, loop_fight, loop_friend, loop_nest, loop_bites, game.stage.cur.hash])
	_finish()

## FL2: fight what comes, walk to the raider mound and bite it until it breaks (the bite order is the real verb: the click on the mound).
## The result is printed, not checked, until FL7 adds the siblings (A187; TODO FL7: restore the gate). Its band is checked in FL5.
func _loop_break_nest() -> void:
	var started := tick()
	var mound_id := 3202
	var dna0 := int(state().social.dna_balance)
	var nest: Dictionary = {}
	var deaths := 0
	var was_dead := false
	while tick() - started <= 6000 and not game.stage.paused:     # paused here = the lineage ended (no eggs left): the run is over
		var is_dead := bool(me().get("dead", false))
		if is_dead and not was_dead:
			deaths += 1
		was_dead = is_dead
		if int(state().active) >= 0:
			await _fight_catching_breath()
			continue
		nest = _mound()
		if nest.is_empty() or str(nest.state) == "broken":
			break
		if Vector2(me().x - float(nest.x), me().z - float(nest.z)).length() > 6.0:
			# the planner (GO) takes the player into the hollow; the bite order itself walks in a straight line (as an attack on a creature does)
			await walk_to(Vector2(float(nest.x), float(nest.z)), 4.0, 3000, func(): return int(state().active) >= 0)
			continue
		if game.stage._order_queue.is_empty():     # the C bite order ends with each bite: send it again (a rejected one on cooldown changes nothing)
			game.stage.queue_order({"verb": 5, "target": mound_id, "move": 0})
			loop_bites += 1
			if loop_bites % 50 == 1:
				print("first_loop nest try=%d tick=%d last_error=%s stamina=%.1f dist=%.1f hp=%s active=%d" % [loop_bites, tick(), str(state().get("last_error", "")), float(me().stamina), Vector2(me().x - float(nest.x), me().z - float(nest.z)).length(), str(nest.hp), int(state().active)])
		await frames(4)
	nest = _mound()
	# TODO(FL7): until the two siblings arrive (FL7) a lone bot cannot beat the five raiders (owner decision A187, 2026-11-27), so the nest
	# step only PRINTS its result. FL7 must turn the checks back into a gate: the mound breaks, pua is found, DNA +25, survivors gone.
	var broken := not nest.is_empty() and str(nest.state) == "broken"
	if broken:
		loop_nest = tick()
	var found := false
	for part in state().parts.discovered:
		if part.id == "pua":
			found = true
	var dna_gain := int(state().social.dna_balance) - dna0
	var gone := -1
	if broken and not game.stage.paused:
		await ticks(450)
		gone = 0
		for id in nest.get("members", []):
			if bool(ent(int(id)).get("hidden", false)) or bool(ent(int(id)).get("dead", false)):
				gone += 1
	if game.stage.paused:
		deaths = maxi(deaths, 1)     # the run stops paused when the lineage ends, before a dead flag may be seen
	print("first_loop nest seed=%d broken=%s break_tick=%d bites_ordered=%d nest_hp=%s deaths=%d ticks=%d pua=%s dna_gain=%d lineage_ended=%s gone=%d/%d (printed only, FL7 restores the gate)" % [seed_n, "yes" if broken else "no", loop_nest, loop_bites, str(nest.get("hp", "?")), deaths, tick() - started, str(found), dna_gain, str(game.stage.paused), gone, nest.get("members", []).size()])

const V_ATTACK_ORDER := 5

## Like first_quest_e2e's `_fight_out`, but a player out of breath stops pressing (any press spends or restarts the regen delay: two exhausted
## fighters that keep pressing stand 17 m apart for 5000 ticks) and lets the stamina come back before the next bite.
func _fight_catching_breath() -> void:
	var f0 := tick()
	while int(state().active) >= 0 and tick() - f0 < 900:
		var id := int(state().active) + 1
		if sui.selected_id != id:
			sui.select_id(id)
		ui.set_mode(&"attack")
		if float(me().stamina) > 12.0:
			ui._press(0)
		if float(me().hp) < 25.0:
			sui._send({"verb": 6}, "flee")
		await frames(6)

func _mound() -> Dictionary:
	for n in state().get("nests", []):
		if int(n.id) == 3202:
			return n
	return {}

func _grazer_nest() -> Dictionary:
	for n in state().get("nests", []):
		if str(n.kind) == "grazer":
			return n
	return {}

func _loop_befriend() -> void:
	var n := _grazer_nest()
	if not check(not n.is_empty(), "grazer nest exists"):
		return
	var leader := int(n.leader)
	var beats := [-1, -1, -1]
	# Walk only: a sprint within 15m deliberately scatters the herd.
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false}
	await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 6.0, 3000)
	var started := tick()
	while tick() - started < 1200 and int(_grazer_nest().beat) < 1:
		await frames(3)
	if not check(int(_grazer_nest().beat) == 1, "beat1 quiet approach"):
		return
	beats[0] = tick()
	n = _grazer_nest()
	await walk_to(Vector2(float(n.food_x), float(n.food_z)), 1.5, 1800)
	game.stage.queue_order({"verb": 15, "target": int(n.food_id)})
	await ticks(2)
	if not check(bool(_grazer_nest().carried_reed), "reed picked through eat"):
		return
	await walk_to(Vector2(float(ent(leader).x), float(ent(leader).z)), 2.0, 1800)
	sui.select_id(leader)
	await ticks(1)
	check(ui.petals.gift_item == 0 and ui.petals.gift_count == 1, "carried reed appears as one plant gift")
	_key(KEY_G)
	started = tick()
	while tick() - started < 150 and int(_grazer_nest().beat) == 1:
		await frames(1)
	if not check(int(_grazer_nest().beat) == 2, "beat2 reed shared"):
		return
	beats[1] = tick()
	_key(KEY_B)
	sui.lock_target(leader)
	started = tick()
	while tick() - started < 100 and int(_grazer_nest().call_n) == 0:
		await frames(1)
	n = _grazer_nest()
	if not check(int(n.call_n) == 3, "leader calls three notes"):
		return
	for note in n.call.slice(0, 3):
		ui._press(int(note))
		await ticks(3)
	for member in n.members:
		if bool(ent(int(member)).bonded):
			loop_friend = tick()
	beats[2] = loop_friend
	check(loop_friend >= 0, "beat3 bonds a non-leader grazer")
	check(not bool(ent(leader).bonded), "leader never bonds")
	print("first_loop beats seed=%d beat1=%d beat2=%d beat3=%d friend=%d" % [seed_n, beats[0], beats[1], beats[2], loop_friend])
	check(loop_friend >= 1800 and loop_friend <= 3600, "first friend pacing 1800–3600 ticks")
	print("first_loop second_recruit=deferred_FL7 (recruit/disband verbs absent on this branch)")
	island.player_input.clear_destination()
	sui.cancel_verb()

func _capture_spawn() -> void:
	if evidence_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(evidence_dir)
	await frames(30)
	root.get_texture().get_image().save_jpg("%s/fl6a-spawn-seed%d.jpg" % [evidence_dir, seed_n], 0.93)
	# A plan-view capture uses the same built scene, without moving the world.
	var old: Transform3D = island.camera.transform
	var centre: Vector2 = island._nest
	island.chase_enabled = false
	island.camera.position = Vector3(centre.x, game.data.ground(centre.x, centre.y) + 220, centre.y + 0.01)
	island.camera.look_at(Vector3(centre.x, 0, centre.y), Vector3.FORWARD)
	var overlay := Control.new()
	root.add_child(overlay)
	overlay.draw.connect(func():
		var c: Vector2 = island.camera.unproject_position(Vector3(centre.x, game.data.ground(centre.x, centre.y), centre.y))
		for radius in [60.0, 90.0]:
			var points := PackedVector2Array()
			for k in 129:
				var a := k * TAU / 128.0
				var p: Vector2 = centre + Vector2(cos(a), sin(a)) * radius
				points.append(island.camera.unproject_position(Vector3(p.x, game.data.ground(p.x, p.y), p.y)))
			overlay.draw_polyline(points, Color(1, 0.8, 0.2), 2.0)
		for kind in island.first_loop_sites:
			var p: Vector2 = island.first_loop_sites[kind].pos
			var s: Vector2 = island.camera.unproject_position(Vector3(p.x, game.data.ground(p.x, p.y), p.y))
			overlay.draw_circle(s, 5, Color.GREEN if kind == "grazer" else Color.RED)
			overlay.draw_line(c, s, Color.WHITE, 1.0))
	overlay.queue_redraw()
	await frames(3)
	root.get_texture().get_image().save_jpg("%s/fl6a-overview-seed%d.jpg" % [evidence_dir, seed_n], 0.93)
	overlay.queue_free()
	island.camera.transform = old
	island.chase_enabled = true

func _finish() -> void:
	check(log.errors.is_empty(), "no script/runtime errors (%s)" % str(log.errors.slice(0, 3)))
	OS.remove_logger(log)
	print("first loop e2e: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
