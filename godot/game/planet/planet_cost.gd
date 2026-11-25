extends SceneTree
## Frame cost of the planet on software GL (llvmpipe, shared CPU: only relative numbers mean anything). Not a GPU measurement.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 600 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_cost.gd
var _planet

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.frozen_clock = 20.0
	_planet.libration = false
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_planet.render_size = sz
		var row := "%dx%d ms/frame:" % [sz.x, sz.y]
		for e in 6:
			_planet.epoch = float(e)
			for i in 3:
				await process_frame
			var t0 := Time.get_ticks_usec()
			for i in 8:
				await RenderingServer.frame_post_draw
			row += "  e%d %.0f" % [e, float(Time.get_ticks_usec() - t0) / 8000.0]
		print(row)
	quit(0)
