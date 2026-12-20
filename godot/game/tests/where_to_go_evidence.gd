extends SceneTree
# ED-2 item 8b evidence: for each task of the first quest, the card and the map as the player sees them (full frame, JPG), and what the map pings.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://game/tests/where_to_go_evidence.gd -- <out-dir>
var game
var island
var out := ""

func frames(k: int) -> void:
	for i in k:
		await process_frame

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	game = root.get_node("Game")
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.seed = 1
	game.settings.grass = 3000
	game.settings["first_loop"] = true
	game.settings["onboarding"] = 0x1ff
	change_scene_to_file("res://game/main.tscn")
	while not _scene_is("main_menu.gd"):
		await process_frame
	current_scene.play_button.pressed.emit()
	while not _scene_is("island.gd"):
		await process_frame
	island = current_scene
	await frames(120)
	var fq = island.first_quest
	var report := []
	for i in 6:
		await frames(40)
		var q = fq.quest
		var act: Array = []
		for s in q.active_steps():
			act.append("%s(marker=%s)" % [s.id, s.get("marker", "")])
		var ping: Vector2 = island.stage_ui.ui.minimap.quest_ping
		var line := "step %d active=%s quest_ping=%s" % [i, ", ".join(act), "none" if ping.x > 1e8 else str(ping)]
		print(line)
		report.append(line)
		root.get_texture().get_image().save_jpg(out.path_join("task%d.jpg" % i), 0.88)
		if q.finished() or q.skip() == "":
			break
	quit()
