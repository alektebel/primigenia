extends SceneTree
## Captures of the water A/B scene for the owner's page (software GL only; the owner's real A/B is tools/water-ab.sh on the RTX):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 24 --resolution 1280x720 \
##     --path godot --script res://devtools/water_ab/capture.gd -- <out dir> stills|clips|split [variants] [frames] [views 0,1,2]
## stills: <out>/<v>_<view>_<tod>.jpg for every variant, the three fixed views, noon and golden hour.
## clips:  <out>/clip_<v>/0000.jpg ... shore close-up at noon, the wader walking (encode with ffmpeg at 24 fps).
## split:  <out>/split_b_c.jpg, the TAB split screen as the owner will see it.

const SIZE := Vector2i(1280, 720)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var mode: String = args[1] if args.size() > 1 else "stills"
	var variants: PackedStringArray = (args[2] if args.size() > 2 else "a,b,c,d").split(",")
	var frames := int(args[3]) if args.size() > 3 else 96
	var views: PackedStringArray = (args[4] if args.size() > 4 else "0,1,2").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = SIZE
	var ab = load("res://devtools/water_ab/water_ab.tscn").instantiate()
	ab.capture = true
	root.add_child(ab)
	ab.help = false
	ab.label.visible = false
	for i in 6:
		await process_frame
	match mode:
		"stills":
			for tod in [0, 1]:
				ab.set_tod(tod)
				for v in variants:
					for vs in views:
						var view := int(vs)
						ab.set_variants(v, v)
						ab.set_view(view)
						await _save(ab, out.path_join("%s_%s_%s.jpg" % [v, ab.VIEWS[view][0], ab.TODS[tod].id]))
		"clips":
			ab.set_tod(0)
			for v in variants:
				ab.set_variants(v, v)
				ab.set_view(0)
				var dir := out.path_join("clip_" + v)
				DirAccess.make_dir_recursive_absolute(dir)
				ab.wade_s = 0.0
				for f in frames:
					await process_frame
					if f == frames / 2:
						ab.splash()
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.86)
		"split":
			ab.label.visible = true
			ab.set_tod(1)
			ab.set_view(1)
			ab.set_variants("b", "c")
			ab.set_split(true, 0.5)
			await _save(ab, out.path_join("split_b_c.jpg"))
	quit()


func _save(ab, path: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.88)
	print("saved ", path)
