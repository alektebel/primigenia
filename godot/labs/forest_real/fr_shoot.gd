extends SceneTree
## Still shots of the lab presets. usage: godot --path . --script res://fr_shoot.gd -- <out dir> [preset ids e.g. 1 2 3 4] [frames]
## Env FR_TIER / FR_VEG as in fl_play. Writes <out>/<preset>.jpg. Run with xvfb (see run.sh).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "out"
	var ids: Array = []
	var frames := 12
	for i in range(1, args.size()):
		if args[i].begins_with("f="):
			frames = int(args[i].substr(2))
		else:
			ids.append(int(args[i]))
	if ids.is_empty():
		ids = [1, 2, 3, 4]
	DirAccess.make_dir_recursive_absolute(out)
	var scn: Node = load("res://fl_play.tscn").instantiate()
	root.add_child(scn)
	_run(scn, out, ids, frames)

func _run(scn: Node, out: String, ids: Array, frames: int) -> void:
	for _i in 30:
		await process_frame
	for id in ids:
		scn.goto_preset(id)
		for _i in frames:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/preset%d.jpg" % [out, id], 0.9)
		print("shot ", id, " ", scn.PRESETS[id]["name"])
	quit()
