extends SceneTree
## AL-0 integration: real boot with --fast, D1 toggle, D2 sites, every D3 recipe.
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL alpha: ", message)

func _run() -> void:
	await process_frame
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	change_scene_to_file("res://game/main.tscn")
	while game.stage == null or current_scene == null or current_scene.get("_building") != false:
		await process_frame
		if game.startup_error != "":
			check(false, game.startup_error)
			quit(1)
			return
	await process_frame
	var dev = root.get_node("Dev")
	var fast = dev.fast_playtest
	check(fast.active and Engine.time_scale == 2.0 and game.stage.timescale == 1.0, "--fast boots into island at effective 2x")
	check(fast.label.visible, "timer visible in fast mode")
	if "--scenario" in OS.get_cmdline_user_args():
		check(fast.beat == "pass", "CLI alpha_pass selects pass after fresh boot")
	var initial_hash: String = game.stage.world.hash()
	var r: Dictionary = dev.console.registry.execute("fast")
	check(r.ok and not fast.active and Engine.time_scale == 1.0 and not fast.label.visible, "D1 fast toggles off and hides timer")
	r = dev.console.registry.execute("fast")
	check(r.ok and fast.active and Engine.time_scale == 2.0, "D1 fast toggles on")
	check(game.stage.world.hash() == initial_hash, "speed toggles do not mutate the simulation")
	check(not dev.console.registry.execute("fast nonsense").ok, "unknown beat rejected")
	var scenario = load("res://devtools/scenario.gd")
	for beat in ["hatch", "befriend", "raider", "pass"]:
		var name: String = "creature/alpha_" + beat
		check(name in scenario.list_names(), name + " listed in F6")
		var parsed: Dictionary = scenario.read(name)
		check(parsed.ok, name + " reads")
		var err: String = current_scene.load_scenario(parsed)
		check(err == "", name + " loads: " + err)
		var site = dev.sites.find("alpha-" + beat)
		var position: Vector3 = current_scene.player_sample().pos
		check(site != null and Vector2(site.pos.x, site.pos.z).distance_to(Vector2(position.x, position.z)) < 1.0, name + " teleports to D2 site")
		check(int(game.stage.cur.tick) == int(fast.baseline.dict.tick), name + " resets to hatch tick")
		check(dev.console.registry.execute("fast " + beat).ok, name + " D1 shortcut works")
		check(fast.beat == beat and Engine.time_scale == 2.0 and game.stage.timescale == 1.0, name + " timer and speed maintained")
		# Disturb the world; the next shortcut must restore hatch, not retain it.
		game.stage.step_ticks(3)
	check(fast.started <= fast.beat_started, "total timer survives shortcut loads")
	dev.console.registry.execute("fast off")
	game.stage = null
	game.camera = null
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("alpha-tools: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
