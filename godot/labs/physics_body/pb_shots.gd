extends SceneTree
## Frame sheets of the physics-body lab (A163): per body x scene, 6 frames, today | physics side by side.
## LIBGL_ALWAYS_SOFTWARE=1 timeout 900 nice -n 10 xvfb-run -a -s "-screen 0 1280x400x24" godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x400 --path godot --script res://labs/physics_body/pb_shots.gd -- <outdir> [bodies] [scenes] [frames]

const Target := preload("res://labs/physics_body/pb_target.gd")
var lab

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/pb_shots"
	DirAccess.make_dir_recursive_absolute(out)
	lab = load("res://labs/physics_body/pb_lab.tscn").instantiate()
	lab.auto = false
	root.add_child(lab)
	await process_frame
	var ids: Array = Array(args[1].split(",")) if args.size() > 1 and args[1] != "all" else lab.ORDER
	var scenes: Array = Array(args[2].split(",")) if args.size() > 2 and args[2] != "all" else Array(Target.SCENES)
	var nfr: int = int(args[3]) if args.size() > 3 else 6
	for id in ids:
		for sc in scenes:
			lab.set_case(id, sc)
			var steps: int = lab.tgt.n
			var shots: Array = []
			var at := 0
			for f in nfr:
				var want: int = int(lerpf(0.12, 0.95, float(f) / float(nfr - 1)) * steps)
				if sc == "hit":
					want = int(lerpf(1.35, 3.0, float(f) / float(nfr - 1)) / Target.DT)
				elif sc == "lunge":
					want = int(lerpf(0.7, 2.0, float(f) / float(nfr - 1)) / Target.DT)
				elif sc == "turn":
					want = int(lerpf(1.6, 4.2, float(f) / float(nfr - 1)) / Target.DT)
				elif sc == "stop":
					want = int(lerpf(1.5, 3.4, float(f) / float(nfr - 1)) / Target.DT)
				lab.advance(maxi(want - at, 0))
				at = maxi(want, at)
				await RenderingServer.frame_post_draw
				await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				shots.append(img)
			var w: int = shots[0].get_width()
			var h: int = shots[0].get_height()
			var cols := 2
			var rows := (nfr + 1) / 2
			var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
			for k in shots.size():
				var im: Image = shots[k]
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((k % cols) * w, (k / cols) * h))
			sheet.resize(int(sheet.get_width() * 0.75), int(sheet.get_height() * 0.75), Image.INTERPOLATE_BILINEAR)
			sheet.save_jpg("%s/%s_%s.jpg" % [out, id, sc], 0.85)
			print("sheet ", id, " ", sc)
	quit(0)
