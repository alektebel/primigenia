extends "res://game/tests/first_loop_e2e.gd"
# FL7 pack panel stills: hatch, mid-fight with a hurt sibling, empty slot after send-home.
# godot --script res://game/tests/fl7_slots_evidence.gd -- seed=1 evidence=<dir>

func _snap(name: String) -> void:
	await frames(20)
	DirAccess.make_dir_recursive_absolute(evidence_dir)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [evidence_dir, name], 0.9)
	print("shot ", name, " tick=", tick())

func _run() -> void:
	wall_limit_s = 600.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": seed_n, "first_loop": true, "island": "greybox", "grass": 0,
		"wild": true, "herds": true, "secrets": false, "quality": "low", "onboarding": 0x1ff}, true)
	change_scene_to_file("res://game/main.tscn")
	if not await until(func(): return _scene_is("main_menu.gd"), 3000):
		return _finish()
	current_scene.play_button.pressed.emit()
	if not await until_ms(func(): return _scene_is("island.gd")):
		return _finish()
	island = current_scene
	game.stage.paused = true
	sui = island.stage_ui
	ui = sui.ui
	await frames(30)
	await _snap("fl7-1-hatch")
	var pack: Array = state().get("pack", [])
	var hp_frac := [0.45, 0.15]
	for k in 2:
		var e := ent(int(pack[k].id))
		game.stage.debug_now({"op": 4, "id": int(pack[k].id), "x": float(e.hp_max) * hp_frac[k], "z": -1.0})
	game.stage.paused = false
	await ticks(3)
	game.stage.paused = true
	await _snap("fl7-2-hurt")
	game.stage.paused = false
	var row: Dictionary = sui.pack_slots.rows[2]
	row.button.disabled = false
	game.stage.paused = false
	row.button.pressed.emit()
	await ticks(3)
	await _snap("fl7-3-empty-slot")
	print("pack=", state().get("pack", []).size())
	_finish()
