extends SceneTree
# Info card stills (software GL): LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 \
#   --resolution 1280x720 --path godot --script res://devtools/tests/info_card_evidence.gd -- <out dir> [lang=en|es]
# One JPG per valley species, unknown and known, plus a sheet of the six.

const Card := preload("res://ui/info_card.gd")
const Facts := preload("res://ui/known_facts.gd")
const SPECIES := [
	{"id": 1, "name": "Garfio", "diet": 1, "temperament": 2, "trust": 0, "weak_hint": "weak_soft_belly"},
	{"id": 2, "name": "Rondo", "diet": 0, "temperament": 0, "trust": 55, "weak_hint": ""},
	{"id": 3, "name": "Zancuda", "diet": 0, "temperament": 1, "trust": 20, "weak_hint": "weak_loud_calls"},
	{"id": 4, "name": "Coloso", "diet": 0, "temperament": 1, "trust": 0, "old_one": true, "weak_hint": "weak_bright_light"},
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var lang := "en"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("lang="):
			lang = a.substr(5)
	var game = root.get_node_or_null("Game")
	if game != null:
		game.settings["language"] = lang
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 and not OS.get_cmdline_user_args()[0].begins_with("lang=") else "/tmp/info-card"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("#5C7A4A")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var card := Card.new()
	root.add_child(card)
	var tiles: Array = []
	for known in [false, true]:
		for s in SPECIES:
			var facts := Facts.new()
			if known:
				facts.learn(int(s.id), Facts.ALL)
			card.set_info({"id": 5, "species_id": s.id, "species": s.name, "diet": s.diet, "temperament": s.temperament, "trust": s.trust,
				"old_one": s.get("old_one", false), "weak_hint": s.weak_hint, "carcass_meat": -1}, facts)
			card._process(1.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var tile := img.get_region(Rect2i(0, 0, 360, 220))
			tile.save_jpg("%s/card_%s_%s.jpg" % [out, str(s.name).to_lower(), "known" if known else "unknown"], 0.9)
			tiles.append(tile)
	var sheet := Image.create(360 * 4, 220 * 2, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, 360, 220), Vector2i((i % 4) * 360, (i / 4) * 220))
	sheet.save_jpg(out + "/card_sheet.jpg", 0.9)
	quit(0)
