extends "res://game/tests/first_quest_e2e.gd"
# FL1 skeleton: real click-walk / B / skill presses / bite; no debug operations.
# Later briefs add raid, nest HP, beats, evolution and both orders to this harness.
var loop_fight := -1
var loop_friend := -1
var replay_start := PackedByteArray()
var replay_from := 0
var spawn_only := false

func _run() -> void:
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
	if int(state().active) >= 0:
		loop_fight = tick()
		sui.select_id(int(state().active) + 1)
		ui.set_mode(&"attack")
		ui._press(0)
		await ticks(20)
	check(loop_fight >= 0, "walking into raider territory starts a fight")
	game.stage.paused = true
	check(game.stage.log_debug.is_empty(), "play uses no debug operations")
	var replay := CporeWorld.new()
	check(replay.set_field(game.terrain) == 0 and replay.restore(replay_start) == 0, "replay restores initial snapshot and terrain")
	for input in game.stage.log_inputs.slice(replay_from):
		if input.has("run"):
			replay.set_run(int(input.run) != 0)
			replay.set_walk(int(input.get("walk", 0)) != 0)     # the Alt walk, as StageWorld does after set_run (CP_STAGE_VERSION 5)
		if int(input.get("jump", 0)) != 0:
			replay.jump()
		replay.step(input)
	check(replay.hash() == game.stage.cur.hash, "replay produces the same final hash")
	print("first_loop seed=%d island=greybox sight=0 giant_sight=0 fight=%d friend=%d hash=%s" % [seed_n, loop_fight, loop_friend, game.stage.cur.hash])
	_finish()

func _loop_befriend() -> void:
	var started := tick()
	var target := nearest_alive(0, true)
	if not check(target > 0, "a grazer is available"):
		return
	_key(KEY_B)
	sui.lock_target(target)
	var step := 0
	var last_run_tick := -1
	while tick() - started <= 12000 and not bool(ent(target).bonded):
		if int(state().active) >= 0:
			await _fight_out(tick())
			continue
		if sui.locked_id != target:
			_key(KEY_B)
			sui.lock_target(target)
		var act: Dictionary = state().social.action
		if tick() != last_run_tick and dist_to(target) >= 8.0 and int(act.verb) == 0:
			last_run_tick = tick()
			game.stage.queue_order({"verb": 4, "target": target, "sprint": 1})
		if int(act.verb) == 0 and int(state().order.verb) not in [11, 12] and dist_to(target) < 8.0:
			if sui.selected_id != target or ui.mode != &"befriend":
				_key(KEY_B)
				sui.lock_target(target)
			if int(ent(target).beat_in) <= 1:
				ui._press(step % 4)
				step += 1
		await process_frame
	if bool(ent(target).bonded):
		loop_friend = tick()
	check(loop_friend >= 0 and tick() - started <= 12000, "grazer bonds within 12000 ticks using current skill rules")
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
