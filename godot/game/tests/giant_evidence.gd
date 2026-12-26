extends "res://game/tests/goals_test.gd"
# Stills of the last task (A257) in the real valley, software GL: the card and the mark at the nest, the giant from the overlook with the game camera, the giant beside the
# player, the end card. `body=<genome.json>` puts another body at the pass, to compare.
#   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --path godot --script res://game/tests/giant_evidence.gd -- seed=1 stills=<dir> [body=<json>]
const ActorHost := preload("res://game/actors/actor_host.gd")
var body_path := ""

func _run() -> void:
	wall_limit_s = 1500.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("stills="):
			stills = arg.substr(7)
		elif arg.begins_with("body="):
			body_path = arg.substr(5)
	game.settings.merge({"seed": seed_n, "first_loop": true, "wild": true, "herds": true, "language": "es", "onboarding": 0, "cinematics_in_tests": true, "first_steps": false}, true)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://game/main.tscn")
	await until(func(): return _scene_is("main_menu.gd"), 3000)
	game.autosave_allowed = false            # the opening does not start by itself here
	current_scene.play_button.pressed.emit()
	await until_ms(func(): return _scene_is("island.gd"), 240000)
	island = current_scene
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	await until_ms(func(): return not island.hosts[0].has_meta(&"hatch_hold"), 120000)
	game.stage.paused = false
	_keys_up()
	for i in 5:
		fq.skip()
	var post: Vector2 = fq.quest.Places.giant_post("greybox")
	var over: Vector2 = fq.quest.Places.overlook("greybox")
	await ticks(3)
	var pg: Node = fq.get_node("PassGiant")
	if body_path != "" and pg.body() != null:
		var g: Node3D = pg.body()
		g.host.queue_free()
		g.host = ActorHost.new()
		g.add_child(g.host)
		g.host.setup(JSON.parse_string(FileAccess.get_file_as_string(body_path)), -1, {"radius_cm": 300}, Callable(game, "visual_ground"), game.creature_cache)
	print("giant evidence: body %s height %.2f, player %.2f" % [pg.body() != null, pg.body().host.height() if pg.body() != null else 0.0, island.hosts[0].height()])
	await _face(over)
	await _still("tarea")
	await _put(over + Vector2(0.0, 14.0))
	await _face(post)
	await _still("mirador")
	await walk_to(over, 2.0, 100)
	print("giant evidence: at %s, %.1f m from it" % [_here(), _here().distance_to(post)])
	await _face(post)
	await _still("mirador_llegada")
	_size(pg.body())
	await until(func(): return ui.end_card.open, 1200)
	await _still("tarjeta_final")
	ui.end_card.keep()
	await _put(post + Vector2(-3.0, 24.0))
	await _face(post)
	await _still("cerca_24m")
	await _put(post + Vector2(-2.0, 10.0))
	await _face(post)
	await _still("cerca_10m")
	_finish()

func _put(p: Vector2) -> void:
	game.stage.world.debug({"op": 1, "id": 0, "x": p.x, "z": p.y})
	await ticks(8)

func _face(p: Vector2) -> void:
	island.chase.yaw = atan2(_here().x - p.x, _here().y - p.y)      # from what it looks at to the camera
	await frames(60)

## How tall the giant is on screen, in the pixels of a 1080-line window.
func _size(g: Node3D) -> void:
	var at: Vector3 = g.get_meta("at")
	at.y = game.visual_ground(at.x, at.z)
	var cam: Camera3D = island.camera
	var h: float = absf(cam.unproject_position(at).y - cam.unproject_position(at + Vector3.UP * float(g.host.height())).y)
	print("giant evidence: %.0f px tall at 1080, camera %.0f m away" % [h * 1080.0 / root.size.y, cam.global_position.distance_to(at)])
