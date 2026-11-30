extends SceneTree
## Isolated FL5 component capture; game.gd's existing card replacement handles A202.
func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("263c38")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var bar := preload("res://ui/petals.gd").new()
	root.add_child(bar)
	bar.set_items([{"id": "sing", "name": "Sing", "enabled": true, "cooldown": 20}, {"id": "dance", "name": "Dance", "enabled": true}, {"id": "charm", "name": "Charm", "enabled": true}, {"id": "pose", "name": "Pose", "enabled": true}], &"befriend")
	bar.set_cooldowns([0.45, 0, 0, 0])
	bar.set_gift(0, 1)
	bar.call_event({"type": 36, "move": 4, "value": 36}, {"call_n": 3})
	bar.call_progress({"call_i": 1})
	var card := preload("res://ui/quest_card.gd").new()
	root.add_child(card)
	card.set_model({"title": "First loop", "index": 1, "total": 5, "marks": [true, false, false, false, false], "finished": false, "step_title": "Make a friend / Break the raider nest", "hint": "Share a sap reed and echo the call. Send a sibling home to free a pack slot.", "parts": []})
	for i in 45:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../docs/evidence/first-loop"))
	root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path("res://../docs/evidence/first-loop/fl5-bar.jpg"), 0.93)
	quit()
