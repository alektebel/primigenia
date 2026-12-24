extends "res://game/tests/first_quest_e2e.gd"
## A261.6: what the family wears and what the C core reads after a reshape in the creator, first applied without evolving, then with an evolution.
## Prints one line per step; it asserts nothing about what the owners of the editor still have to change (docs/briefs/creator-shape-result.md).
const SHAPE := {"tail": .5, "fat": 1.3}

func _run() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.merge({"seed": 1, "first_loop": true, "island": "greybox", "grass": 0, "wild": true, "herds": true, "secrets": false, "quality": "low", "onboarding": 0x1ff, "edit_anywhere": true}, true)
	change_scene_to_file("res://game/main.tscn")
	await until(func(): return _scene_is("main_menu.gd"), 3000)
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd")), "the valley opens"):
		return _finish()
	island = current_scene
	sui = island.stage_ui
	await frames(5)
	_say("start")
	var editor = await _open()
	if editor == null:
		return _finish()
	print("price of the shape: ", editor.nest_pending_cost(), " DNA; Done evolves: ", editor._done_evolves())
	check(editor._nest_apply() == 0, "the shape is accepted without evolving")
	_say("applied, editor still open")
	editor._on_exit()
	await frames(40)
	_say("applied, back in the valley")
	print("award: ", game.stage.world.quest_award(0, 100))
	editor = await _open()
	if editor == null:
		return _finish()
	editor.nest_evolve_button.pressed.emit()
	await frames(40)
	_say("evolved")
	_finish()

func _open():
	var nest: Vector2 = game.stage.world.get_setup().nest
	game.stage.debug_now({"op": 1, "id": 0, "x": nest.x + 1.0, "z": nest.y})
	game.stage.paused = false
	await frames(5)
	sui.open_nest_editor()
	await frames(10)
	var editor = _editor()
	if check(editor != null, "the creator opens at the nest"):
		var r: Dictionary = load("res://game/tests/creator_shape_lib.gd").shaped(editor.model.doc.duplicate(true), SHAPE)
		editor.model.begin()
		editor.model.doc = r.genome
		editor.model._touch()
		editor.model.end()
		editor._nest_refresh()
	return editor

func _say(what: String) -> void:
	var st: Dictionary = game.stage.world.state()
	var out := []
	for e in st.entities:
		if int(e.id) == 0 or bool(e.get("family", false)):
			var host = island.hosts.get(int(e.id)) if "hosts" in island and island.hosts is Dictionary else null
			out.append("%d%s C radius %s, look %s vertebrae" % [e.id, " family" if e.get("family", false) else " player", e.radius_cm,
				host.body.genome.nodes.size() if host != null and "genome" in host.body else "?"])
	print("[%s] generations %s | %s" % [what, st.get("ancestry", {}).get("count", "?"), " | ".join(out)])
