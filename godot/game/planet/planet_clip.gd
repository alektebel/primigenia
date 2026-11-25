extends SceneTree
## Frames for a clip of the turning planet (round 6): rotation at `speed` times the game's, the clouds drifting, epoch 1 for the first half, then a morph 1 to 5.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 1500 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_clip.gd -- FRAME_DIR [secs=12] [fps=24] [speed=12] [w=1280]
## then: ffmpeg -framerate 24 -i FRAME_DIR/f%04d.jpg -c:v libx264 -crf 26 -pix_fmt yuv420p out.mp4
const Geom = preload("res://game/planet/planet_geom.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/planet-clip"
	var secs := 12.0
	var fps := 24.0
	var speed := 12.0
	var w := 1280
	for a in args:
		if a.begins_with("secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("fps="):
			fps = float(a.get_slice("=", 1))
		elif a.begins_with("speed="):
			speed = float(a.get_slice("=", 1))
		elif a.begins_with("w="):
			w = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(planet)
	planet.render_size = Vector2i(w, w * 9 / 16)
	planet.spin = false
	var n := int(secs * fps)
	for i in n:
		var t := float(i) / fps
		planet.frozen_clock = 20.0 + t
		planet.phase_deg = t * speed * 360.0 / Geom.SPIN_PERIOD
		var k := clampf((t - secs * 0.5) / (secs * 0.5), 0.0, 1.0)
		planet.epoch = 1.0 + 4.0 * k * k * (3.0 - 2.0 * k)
		for j in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = planet.capture_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/f%04d.jpg" % [out, i], 0.8)
	quit(0)
