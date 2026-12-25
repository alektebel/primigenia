extends SceneTree
## Evidence for the start screen on software GL. Args after "--": out=DIR size=WxH lang=en|es epoch=N (or "all") legacy save opening=t1,t2,.. reduce low
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 godot --rendering-driver opengl3 --path godot --script res://game/tests/start_screen_capture.gd -- out=/tmp/x size=1280x720 epoch=all
## The window is sized with the root's content scale like the game (canvas_items, expand), so 1920x1080 and 21:9 / 4:3 are the real layouts.
var out := "/tmp/start-screen"
var sz := Vector2i(1280, 720)
var lang := "en"
var epochs: Array = [1]
var opening: Array = []
var legacy := false
var save := false
var reduce := false
var low := false
var tag := ""
var focus := ""
var clip_fps := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("size="):
			var p := a.substr(5).split("x")
			sz = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("lang="): lang = a.substr(5)
		elif a.begins_with("tag="): tag = a.substr(4)
		elif a.begins_with("focus="): focus = a.substr(6)
		elif a.begins_with("epoch="):
			var v := a.substr(6)
			epochs = [0, 1, 2, 3, 4, 5] if v == "all" else [int(v)]
		elif a.begins_with("opening="):
			for t in a.substr(8).split(","):
				opening.append(float(t))
		elif a.begins_with("clip="): clip_fps = int(a.substr(5))
		elif a == "legacy": legacy = true
		elif a == "save": save = true
		elif a == "reduce": reduce = true
		elif a == "low": low = true
	_run.call_deferred()

func _shot(name: String) -> void:
	await create_timer(0.5).timeout
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(out)
	img.save_jpg("%s/%s.jpg" % [out, name], 0.88)

func _run() -> void:
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings["language"] = lang
	game.settings["reduced_motion"] = reduce
	if low: game.settings["quality"] = "low"
	game.settings["force_opening"] = not opening.is_empty() or clip_fps > 0
	game.settings["skip_opening"] = opening.is_empty() and clip_fps == 0
	var legacy_path := "user://cap_legacy.json"
	DirAccess.remove_absolute(legacy_path)
	game.legacy_path = legacy_path
	if legacy:
		var L = load("res://cell/cell_legacy.gd")
		L.save(L.derive({"atp_min": 170, "mem": 98, "tier": 3, "pieces": {"fl": 12, "spn": 4, "ldh": 3, "pk": 3}}, {"cells": 7, "defense": 1}), legacy_path)
	var Scenario = load("res://devtools/scenario.gd")
	var save_path := "%s/%s.json" % [Scenario.save_dir, Scenario.SAVE_SLOT]
	var made_save := save and not FileAccess.file_exists(save_path)
	if made_save:
		load("res://game/tests/save_fixture.gd").put()
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size = sz
	await process_frame
	var m = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m)
	var st = m.start
	if not opening.is_empty() or clip_fps > 0:
		st.freeze_opening = true
	# wait for the planet (threaded load) 
	var n := 0
	while st.planet == null and n < 900:
		await process_frame
		n += 1
	print("planet ready after %d frames; canvas %s" % [n, str(m.size)])
	if clip_fps > 0:
		# every frame of the opening at clip_fps, then the six epochs (stills, held) : frames_NNNN.jpg for ffmpeg
		DirAccess.make_dir_recursive_absolute(out)
		var n_f := 0
		var dt := 1.0 / float(clip_fps)
		for k in int(4.4 / dt) + 1:
			var t := float(k) * dt
			st.opening_t = t
			st.apply_opening(minf(t, 4.2))
			for i in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/frames_%04d.jpg" % [out, n_f], 0.85)
			n_f += 1
		st.opening_t = 99.0
		st.freeze_opening = false
		for e in [2, 3, 4, 5, 0, 1]:
			st.select(e)
			st.planet.frozen_clock = 20.0
			st.planet.spin = false
			if st.planet._tween != null: st.planet._tween.kill()
			st.planet.epoch = float(e)
			for h in clip_fps:
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/frames_%04d.jpg" % [out, n_f], 0.85)
				n_f += 1
		print("clip frames: ", n_f)
	elif not opening.is_empty():
		for t in opening:
			st.opening_t = t
			st.apply_opening(t)
			await _shot("%sopening-%04.2f-%dx%d" % [tag, t, sz.x, sz.y])
	else:
		st.planet.frozen_clock = 20.0
		st.planet.spin = false
		for e in epochs:
			st.epoch_index = -1
			st.select(e)
			st.planet.epoch = float(e)       # jump, no morph, for the stills
			if st.planet._tween != null: st.planet._tween.kill()
			if focus == "quit": st.quit_button.grab_focus()
			elif focus == "creator": st.creator_button.grab_focus()
			elif focus == "ask":              # Start pressed once over a save: the button asks
				st.play_button.grab_focus()
				m.play_creature()
			await _shot("%sepoch%d-%s-%dx%d-%s" % [tag, e, ["cell","creature","band","realm","industry","space"][e], sz.x, sz.y, lang])
	DirAccess.remove_absolute(legacy_path)
	if made_save: DirAccess.remove_absolute(save_path)
	quit(0)
