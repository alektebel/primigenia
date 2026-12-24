extends "res://game/tests/goals_test.gd"
# Watch a whole run: the goals bot plays it on a virtual screen, and every `every` ticks (20 = 2 s of game) the picture the player would see is kept. tools/watch_sheet.py makes the sheets.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/watch_run.gd -- seed=1 order=friend_first frames=<dir> [every=20] [meet] [lose]
var frames_dir := ""
var every := 20
var _next := 0
var _busy := false

func _play() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("frames="):
			frames_dir = a.substr(7)
		elif a.begins_with("every="):
			every = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(frames_dir)
	process_frame.connect(_maybe)
	game.stage.timescale = 1.0
	await super._play()

func _do(g: Dictionary) -> void:
	game.stage.timescale = 1.0 if tick() < 300 else 4.0      # the opening at its own pace
	await super._do(g)

func _maybe() -> void:
	if _busy or tick() < _next:
		return
	_busy = true
	_next = tick() - tick() % every + every
	var t := tick()
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	im.save_jpg("%s/t%05d.jpg" % [frames_dir, t], 0.85)
	_busy = false
