extends SceneTree
# ALPHA-2 stills: end card, old-save line on the main menu, pause menu. Software GL under xvfb:
#   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/alpha_release_evidence.gd -- --out=<dir>
var out := "res://../docs/evidence/alpha"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	_run.call_deferred()

func shot(name: String) -> void:
	for i in 12:
		await process_frame
	await create_timer(0.5).timeout
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg(ProjectSettings.globalize_path(out).path_join(name + ".jpg"), 0.88)
	print("saved ", name)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var game = root.get_node("Game")
	game.settings.language = "en"
	# 1. pause menu over a dark ground
	var bg := ColorRect.new()
	bg.color = Color("16222a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	root.get_node("Dev").enabled = false      # as in a release build: the notes-folder button takes the questions slot
	var Menu = load("res://ui/menu.gd")
	var m = Menu.new()
	root.add_child(m)
	await process_frame
	m.open_menu()
	await shot("pause-menu")
	m.queue_free()
	# 2. end card
	var EndCard = load("res://ui/end_card.gd")
	var c = EndCard.new()
	root.add_child(c)
	await process_frame
	c.show_card()
	await shot("end-card")
	c.keep()
	game.settings.language = "es"
	c.show_card()
	await shot("end-card-es")
	c.queue_free()
	game.modal_open = false
	quit(0)
