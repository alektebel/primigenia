extends SceneTree
## Hatch candidates on the real island with the starter: one row per version (current first), frames along the 3.6 s, JPG sheet.
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 \
##     --resolution 1280x720 --path godot --script res://game/tests/hatch_island_evidence.gd -- <out dir>
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const MARKS := [0.5, 1.0, 1.6, 2.1, 2.3, 2.5, 2.7, 2.95, 3.3, 3.7, 4.1, 4.5, 4.9, 5.3]       # the peck runs 5.4 s (round 3)
const TW := 240
const TH := 135

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func tile() -> Image:
	await settle(2)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return im

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 40000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 9000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(30)
	var island = current_scene
	var stage = game.stage
	var guard0 := 0
	while not island.hosts.has(0) and guard0 < 9000:
		await process_frame
		guard0 += 1
	await settle(30)
	stage.step_ticks(3)
	await settle(30)
	var sui = island.stage_ui
	var Seq = load("res://game/stage/hatch_sequence.gd")
	var versions := ["peck"]            # the island sheet is about the peck; wriggle / burst are 3.6 s and untouched
	var sheet := Image.create(TW * MARKS.size(), TH * versions.size(), false, Image.FORMAT_RGB8)
	var fails := 0
	var row := 0
	for v in versions:
		Seq.version = v
		var host = island.hosts[0]
		var p0: Vector3 = host.position
		var tick0: int = int(stage.cur.tick)
		sui.play_hatch(true)
		var seq = sui.hatch
		if seq == null:
			fails += 1
			printerr("FAIL: %s did not start" % v)
			continue
		# the sequence is stepped by hand at 30 fps (not by the render clock, which software GL makes slow and uneven), so every mark gets
		# its own frame: the gate below is "all marks", never fewer
		seq.set_process(false)                  # at once: not one render frame of real time may pass into the sequence clock
		var col := 0
		var cam = island.camera
		var pitch0 := rad_to_deg(asin(-(-cam.global_transform.basis.z).y))
		var pitch_max := pitch0
		var spd_max := 0.0
		var pf: Vector3 = -cam.global_transform.basis.z
		for m in MARKS:
			while seq.t < m - 0.0001 and not seq.done:
				var dts := minf(1.0 / 30.0, m - seq.t)
				seq._process(dts)
				if not seq.done:
					var f: Vector3 = -cam.global_transform.basis.z
					pitch_max = maxf(pitch_max, rad_to_deg(asin(-f.y)))
					spd_max = maxf(spd_max, rad_to_deg(pf.angle_to(f)) / dts)
					pf = f
			if seq.done:
				break
			if m == 4.9 and seq._anim != null:
				for pc in seq._anim._pieces:
					if (pc.node as Node3D).visible:
						print("  piece at 4.9: keep %s mode %s dist to camera %.2f m, at %s, scale %s" % [pc.keep, pc.mode, (pc.node as Node3D).global_position.distance_to(cam.global_position), (pc.node as Node3D).global_position, (pc.node as Node3D).global_transform.basis.get_scale()])
				print("  camera at %s, host at %s, host scale %s" % [cam.global_position, island.hosts[0].global_position, island.hosts[0].scale])
			sheet.blit_rect(await tile(), Rect2i(0, 0, TW, TH), Vector2i(col * TW, row * TH))
			col += 1
		while not seq.done:
			seq._process(1.0 / 30.0)
		await settle(3)
		var ok_end: bool = sui.hatch == null and not stage.paused and island.chase_enabled
		var ticks: int = int(stage.cur.tick) - tick0
		print("%s: camera look pitch starts at %.1f deg (the chase pose), peaks at %.1f; angular speed peaks at %.0f deg/s" % [v, pitch0, pitch_max, spd_max])
		if pitch_max > 35.0:
			fails += 1
			printerr("FAIL: camera pitch above 35 degrees")
		print("%s: frames %d, ended cleanly %s, sim ticks during hatch %d, host moved %.3f m" % [v, col, ok_end, ticks, island.hosts[0].position.distance_to(p0)])
		if not ok_end or col < MARKS.size() or ticks > 10:
			fails += 1
		row += 1
		await settle(20)
	sheet.save_jpg(out.path_join("hatch3_island_starterB.jpg"), 0.8)
	print("hatch island: %d failures" % fails)
	quit(1 if fails else 0)
