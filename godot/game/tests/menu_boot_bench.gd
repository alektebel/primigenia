extends SceneTree
## Boot and menu timing (brief start-screen 4). Prints: ms from process start to this script, then main.tscn -> menu scene ready -> first drawn frame.
##   nice -n 10 godot --headless --path godot --script res://game/tests/menu_boot_bench.gd
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 godot --rendering-driver opengl3 --path godot --script res://game/tests/menu_boot_bench.gd
## Flags after "--": classic (old card menu), noopening (skip the galaxy; the default plays it once per launch).
var t_script := 0
var t0 := 0

func _initialize() -> void:
	t_script = Time.get_ticks_msec()
	root.get_node("Game").persist_settings = false
	root.get_node("Game").settings["skip_opening"] = "noopening" in OS.get_cmdline_user_args()
	if "classic" in OS.get_cmdline_user_args():
		root.get_node("Game").settings["classic_menu"] = true
	_run.call_deferred()

func _run() -> void:
	t0 = Time.get_ticks_msec()
	change_scene_to_file("res://game/main.tscn")
	var n := 0
	while not (current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn")) and n < 3000:
		await process_frame
		n += 1
	var t_ready := Time.get_ticks_msec() - t0
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var t_draw := Time.get_ticks_msec() - t0
	var t_planet := -1
	var st = current_scene.get("start")
	if st != null and DisplayServer.get_name() != "headless":
		while st.planet == null and Time.get_ticks_msec() - t0 < 10000:
			await process_frame
		await RenderingServer.frame_post_draw
		t_planet = Time.get_ticks_msec() - t0
	await create_timer(0.5).timeout
	var vram := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	var fps_t := Time.get_ticks_msec()
	for i in 30:
		await process_frame
	var per := float(Time.get_ticks_msec() - fps_t) / 30.0
	print("BENCH engine_to_script=%d ms  main->menu_ready=%d ms  ->first_draw=%d ms  ->planet_drawn=%d ms  texture_mem=%.1f MB  frame=%.1f ms" % [t_script, t_ready, t_draw, t_planet, vram, per])
	quit(0)
