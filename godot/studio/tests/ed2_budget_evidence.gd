extends SceneTree
## ED-2 evidence: dimmed palette entries with the cost in the warning colour and the refusal line.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://studio/tests/ed2_budget_evidence.gd -- <out_dir> <tag>
var ui
var out := "/tmp"
var tag := "after"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		tag = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(8)
	ui.model.new_from_seed("Merodeador")
	var g := 0
	while (ui.DNA_BUDGET - ui.dna_value()) >= 25 and g < 40:
		ui.drop_part_at_t("fauces", .5, 0.0)
		g += 1
	ui.model.select(-1)
	ui.select_category("mouths")
	ui.set_palette_open(true)
	await _frames(30)
	print("dna ", ui.dna_value(), " left ", (ui.DNA_BUDGET - ui.dna_value()))
	await _shot("palette-dimmed")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	ui._palette_input(e, "fauces")
	await _frames(12)
	print("line: ", ui.hint_label.text)
	await _shot("refusal-line")
	quit()

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := root.get_texture().get_image()
	img.save_jpg(out.path_join("budget-%s-%s.jpg" % [name, tag]), 0.9)
