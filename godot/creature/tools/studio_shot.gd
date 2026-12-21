extends SceneTree
## The creator (studio UI, the same Control the nest editor opens) with the redone parts in the palette and on the body.
## xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/studio_shot.gd -- <outdir> [category ...]
const DB := preload("res://studio/parts_db.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	root.get_node("Game").persist_settings = false
	var ui = load("res://studio/ui/studio.tscn").instantiate()
	root.add_child(ui)
	for i in 20:
		await process_frame
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	var db := DB.new()
	for id in ["ojo", "cuerno", "pua", "cresta", "tail_spike", "tail_hammer", "placa"]:
		g.parts.append(db.defaults(id))
	ui.model.import_doc(g)
	print("categories ", ui.category_tabs.keys())
	var cats: Array = Array(a.slice(1)) if a.size() > 1 else ["mouths", "senses", "weapons", "legs"]
	for c in cats:
		ui.select_category(c)
		ui.set_palette_open(true)
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/studio-%s.jpg" % [out, c], .92)
	quit()
