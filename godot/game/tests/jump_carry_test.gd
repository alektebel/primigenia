extends SceneTree
# A151 (owner): a jump while running goes on in the running direction, a standing jump stays in place.
# Runs on the real game island (Star massif): from several spots around the nest, with four key combinations (forward, forward+left, right,
# back), run (Shift) for 2.5 s, press Space, and compare the horizontal travel through the air with speed-at-press x air time.
#   nice -n 10 timeout 600 godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/jump_carry_test.gd

var checks := 0
var failures := 0
var game

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)
	return ok

func until(cond: Callable, budget := 1800) -> bool:
	var n := 0
	while not cond.call() and n < budget:
		await process_frame
		n += 1
	return cond.call()

func until_ms(cond: Callable, budget_ms := 90000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < budget_ms:
		await process_frame
	return cond.call()

func sim_ticks(ticks: int) -> void:
	var t0: int = game.stage.cur.tick
	var n := 0
	while game.stage.cur.tick - t0 < ticks and n < 6000:
		await process_frame
		n += 1

func _scene_is(script_name: String) -> bool:
	if script_name == "island.gd" and current_scene != null and "_building" in current_scene and current_scene._building:
		return false
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(script_name)

func _initialize() -> void:
	_run.call_deferred()

func _keys(f: bool, b: bool, l: bool, r: bool, run: bool, jump: bool) -> Dictionary:
	return {"forward": f, "back": b, "left": l, "right": r, "sprint": false, "run": run, "jump": jump}

func _run() -> void:
	game = root.get_node("Game")
	game.studio_dir = "user://jump-carry-test"
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.legacy_path = "user://cell_legacy_jump_carry_none.json"
	game.settings.wild = false
	change_scene_to_file("res://game/main.tscn")
	check(await until(func(): return _scene_is("main_menu.gd"), 3000), "main boots to the menu")
	current_scene.play_button.pressed.emit()
	check(await until_ms(func(): return _scene_is("island.gd")), "Play opens the stage")
	var island = current_scene
	if OS.get_environment("JC_NO_INF") == "":
		check(game.stage.debug_now({"op": 6, "id": 0, "a": 4}) == 0, "infinite stamina on (the run bar must last the whole sweep)")
	await sim_ticks(10)
	var combos := [["forward", _keys(true, false, false, false, true, false)], ["forward+left", _keys(true, false, true, false, true, false)],
		["right", _keys(false, false, false, true, true, false)], ["back", _keys(false, true, false, false, true, false)]]
	var offsets := [Vector2(0, 0), Vector2(14, 6), Vector2(-12, 10), Vector2(8, -15), Vector2(-18, -9), Vector2(25, 20)]
	var trials := 0
	var worst := 99.0
	var standing_worst := 0.0
	var origin := Vector2(float(game.stage.cur.entities[0].x), float(game.stage.cur.entities[0].z))
	for off in offsets:
		var p: Vector2 = origin + off
		if game.stage.debug_now({"op": 1, "id": 0, "x": p.x, "z": p.y}) != 0:
			continue
		await sim_ticks(3)
		# a standing jump stays in place
		var s0 := Vector2(float(game.stage.cur.entities[0].x), float(game.stage.cur.entities[0].z))
		print("  standing press: speed ", game.stage.cur.entities[0].speed, " order ", game.stage.cur.order.verb, " running ", game.stage.cur.player.running)
		island.player_input.keys_override = _keys(false, false, false, false, false, true)
		await until(func() -> bool: return bool(game.stage.cur.player.get("jumping", false)), 60)
		island.player_input.keys_override = _keys(false, false, false, false, false, false)
		await until(func() -> bool: return not bool(game.stage.cur.player.get("falling", false)), 120)
		var s1 := Vector2(float(game.stage.cur.entities[0].x), float(game.stage.cur.entities[0].z))
		standing_worst = maxf(standing_worst, s0.distance_to(s1))
		print("  standing jump at ", p, ": moved ", snappedf(s0.distance_to(s1), 0.01), " m, grade ", snappedf(float(game.stage.cur.entities[0].grade), 0.01))
		for c in combos:
			var keys: Dictionary = (c[1] as Dictionary).duplicate()
			island.player_input.keys_override = keys
			await sim_ticks(25)
			if not bool(game.stage.cur.player.running):
				continue                       # blocked by a cliff, water or a tree: nothing to compare
			var e: Dictionary = game.stage.cur.entities[0]
			var v0 := float(e.speed)
			var a0 := Vector2(float(e.x), float(e.z))
			var dir0 := Vector2(float(e.fx), float(e.fz))
			keys["jump"] = true
			island.player_input.keys_override = keys
			await until(func() -> bool: return bool(game.stage.cur.player.get("jumping", false)), 60)
			keys["jump"] = false
			island.player_input.keys_override = keys
			var t0: int = game.stage.cur.tick
			await until(func() -> bool: return not bool(game.stage.cur.player.get("falling", false)), 120)
			var air_ticks: int = game.stage.cur.tick - t0
			e = game.stage.cur.entities[0]
			var d := Vector2(float(e.x), float(e.z)) - a0
			var want := v0 * 0.1 * float(air_ticks + 1)        # the jump tick itself moves too
			if v0 < 1.0 or air_ticks < 2:
				continue
			var along := d.dot(dir0.normalized()) / want
			trials += 1
			worst = minf(worst, along)
			print("  trial ", c[0], " at ", p, ": speed ", snappedf(v0, 0.01), " air ", air_ticks, " ticks, travel ", snappedf(d.length(), 0.01), " m, along the run ", snappedf(along, 0.01), " x speed*time")
			island.player_input.keys_override = _keys(false, false, false, false, false, false)
			await sim_ticks(12)
	# click-to-move (a GO order with a planned path) at a run: the same
	island.player_input.keys_override = _keys(false, false, false, false, true, false)
	for off in [Vector2(0, 0), Vector2(14, 6), Vector2(-12, 10)]:
		var p2: Vector2 = origin + off
		if game.stage.debug_now({"op": 1, "id": 0, "x": p2.x, "z": p2.y}) != 0:
			continue
		await sim_ticks(3)
		var e2: Dictionary = game.stage.cur.entities[0]
		island.player_input.set_destination(Vector2(float(e2.x) + 22.0, float(e2.z) + 6.0))
		await sim_ticks(25)
		e2 = game.stage.cur.entities[0]
		if int(game.stage.cur.order.verb) != 2 and int(game.stage.cur.order.verb) != 1 or float(e2.speed) < 1.0 or not bool(game.stage.cur.player.running):
			print("  GO trial skipped: order ", game.stage.cur.order.verb, " speed ", e2.speed, " running ", game.stage.cur.player.running)
			continue
		var v1 := float(e2.speed)
		var b0 := Vector2(float(e2.x), float(e2.z))
		var dir1 := Vector2(float(e2.fx), float(e2.fz)).normalized()
		island.player_input.keys_override = _keys(false, false, false, false, true, true)
		await until(func() -> bool: return bool(game.stage.cur.player.get("jumping", false)), 60)
		island.player_input.keys_override = _keys(false, false, false, false, true, false)
		var t1: int = game.stage.cur.tick
		await until(func() -> bool: return not bool(game.stage.cur.player.get("falling", false)), 120)
		var n1: int = game.stage.cur.tick - t1
		e2 = game.stage.cur.entities[0]
		var d1 := Vector2(float(e2.x), float(e2.z)) - b0
		var along1 := d1.dot(dir1) / (v1 * 0.1 * float(n1 + 1))
		print("  GO trial at ", p2, ": speed ", snappedf(v1, 0.01), " air ", n1, " ticks, along the run ", snappedf(along1, 0.01))
		if n1 >= 2:
			trials += 1
			worst = minf(worst, along1)
		island.player_input.clear_destination()
		await sim_ticks(12)
	island.player_input.keys_override = null
	check(trials >= 8, "enough running jumps measured (%d)" % trials)
	check(worst >= 0.9, "a jump while running keeps >= 0.9 of the run's velocity along the run (worst %.2f over %d jumps)" % [worst, trials])
	check(standing_worst < 0.3, "a standing jump stays in place (worst %.2f m)" % standing_worst)
	print("jump carry test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
