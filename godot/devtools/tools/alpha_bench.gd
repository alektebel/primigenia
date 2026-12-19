extends SceneTree
## AL-5. Real wall-frame intervals, uncapped/vsync off; loading and per-spot warmup excluded.
## Smoke: make bench BENCH_SECONDS=0.5 BENCH_WARMUP=0.2 (never an RTX gate).
const Cache := preload("res://game/island/terrain_cache.gd")
var seconds := 10.0
var warmup := 2.0
var out := "res://../docs/evidence/alpha"
var fly: Camera3D
var anchor := Vector3.ZERO
var clock := 0.0
var ready_to_fly := false
var look := "dressed"   # BENCH_LOOK=grey measures the bare grey valley (the AL-5 base)
var shots := ""         # shots=DIR: one JPG per spot (off="" only) at the end of its measurement
var grass_count := -1   # grass=N: blades for this run (default: the game setting); ALPHA-6 density trial
var ablate := false     # BENCH_ABLATE=1: re-run every spot once per feature switched off (RenderTier.FEATURES)

func _initialize() -> void:
	_run.call_deferred()

func _process(_delta: float) -> bool:
	if ready_to_fly:
		# A fixed six-metre lateral sweep at every spot, independent of frame count.
		var elapsed := (Time.get_ticks_usec() - clock) / 1000000.0
		var phase := clampf((elapsed - warmup) / seconds, 0.0, 1.0)
		fly.position = anchor + Vector3(3.0 - 6.0 * phase, 2.2, 7.0)
		fly.look_at(anchor + Vector3(0, 1.2, -4))
	return false

func _run() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="):
			seconds = maxf(0.1, a.trim_prefix("seconds=").to_float())
		elif a.begins_with("warmup="):
			warmup = maxf(0.0, a.trim_prefix("warmup=").to_float())
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("look="):
			look = "grey" if a.trim_prefix("look=") == "grey" else "dressed"
		elif a.begins_with("ablate="):
			ablate = a.trim_prefix("ablate=") == "1"
		elif a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
		elif a.begins_with("grass="):
			grass_count = int(a.trim_prefix("grass="))
	if DisplayServer.get_name() == "headless":
		print("BENCH HEADLESS: control-flow smoke only; frame times exclude rendering and rendering counters are zero.")
	Engine.max_fps = 0
	# I1-1 step 0: GPU/CPU render time per frame (the numbers the frame budget of plans/i1-forward-plus.md is checked with).
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Engine.time_scale = 1.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = 1
	if grass_count >= 0:
		game.settings.grass = grass_count
	game.settings["valley/look"] = look
	var params := Cache.game_params(1, "greybox")
	var entry := Cache.load_entry(params)
	if entry.is_empty():
		entry = Cache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	while island._building:
		await process_frame
	if game.startup_error != "" or root.get_node("Dev").fast_playtest.positions.is_empty():
		printerr("bench: island startup failed: ", game.startup_error)
		quit(1)
		return
	var dev = root.get_node("Dev")
	dev.fast_playtest.set_active(false)
	fly = Camera3D.new()
	island.add_child(fly)
	fly.fov = 48.0
	fly.far = island.camera.far
	fly.current = true
	# The benchmark owns the view; use the existing free-camera switch.
	island.chase_enabled = false
	island.camera = fly
	island.debug_camera = fly
	game.camera = fly
	var nest: Vector2 = island.stage.world.get_setup().nest
	var points: Array = []
	for pair in [["nest", "alpha-hatch"], ["valley-grass", ""], ["pass", "alpha-pass"], ["ledge", "alpha-ledge-lip"], ["befriend-nest", "alpha-befriend"], ["raider-nest", "alpha-raider"]]:
		var pos: Vector3
		if pair[1] == "":
			var friend: Vector2 = dev.fast_playtest.positions.befriend
			var p := nest.move_toward(friend, 30.0)
			pos = Vector3(p.x, game.visual_ground(p.x, p.y), p.y)
		else:
			var site = dev.sites.find(pair[1])
			if site == null:
				printerr("bench: missing site ", pair[1])
				quit(1)
				return
			pos = site.pos
		pos.y = game.visual_ground(pos.x, pos.z)
		points.append({"name": pair[0], "position": pos})
	var rows: Array = []
	var keys: Array = [""]
	if ablate:
		keys.append_array(RenderTier.FEATURES)
	for key in keys:
		var was_on: bool = key == "" or RenderTier.get_feature(key, island)
		if not was_on:
			print("BENCH ablation skipped: ", key, " is already off in this run")
			continue
		if key != "":
			RenderTier.set_feature(key, false, island)
		for point in points:
			var row := await _measure(point, dev, key)
			if row.is_empty():
				quit(1)
				return
			rows.append(row)
		if key != "":
			RenderTier.set_feature(key, true, island)
	ready_to_fly = false
	var host := OS.get_environment("HOSTNAME").validate_filename()
	if host == "" and FileAccess.file_exists("/etc/hostname"):
		host = FileAccess.get_file_as_string("/etc/hostname").strip_edges().validate_filename()
	if host == "":
		host = "unknown-host"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var report := {"host": host, "date": stamp, "seed": 1, "island": "greybox", "terrain_hash": entry.hash,
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "display": DisplayServer.get_name(), "resolution": [root.size.x, root.size.y],
		"godot": Engine.get_version_info().string, "seconds_per_spot": seconds, "warmup_seconds": warmup, "smoke_only": seconds < 10.0 or DisplayServer.get_name() == "headless",
		"rendered": DisplayServer.get_name() != "headless",
		"settings": game.settings, "arguments": OS.get_cmdline_args(), "spots": rows,
		"method": "Wall-clock frame intervals; avg=count/elapsed; nearest-rank p95/p99; arithmetic mean RenderingServer counters; uncapped, vsync disabled. Per-spot settling excluded. Sim continues at 1x."}
	var md := "# AL-5 valley benchmark\n\n%s / %s / %s / %s\n\nResolution: %s. Seconds/spot: %s; warmup: %s. Smoke only: %s.\n\n%s\n\n| Spot | Frames | Avg fps | p95 ms | p99 ms | Draw calls | Objects | Primitives | GPU ms | GPU p95 ms | CPU ms | Tex MB |\n|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n" % [host, stamp, report.renderer, report.adapter, report.resolution, seconds, warmup, report.smoke_only, report.method]
	for row in rows:
		md += "| %s | %d | %.2f | %.2f | %.2f | %.0f | %.0f | %.0f | %.2f | %.2f | %.2f | %.0f |\n" % [row.spot + ("" if row.off == "" else " off=" + row.off), row.samples, row.avg_fps, row.p95_ms, row.p99_ms, row.draw_calls_avg, row.objects_avg, row.primitives_avg, row.gpu_ms_avg, row.gpu_ms_p95, row.cpu_ms_avg, row.texture_mb]
	if ablate:
		# Feature cost = mean GPU ms with everything on minus mean GPU ms with the feature off, over the spots (plans/i1-forward-plus.md section 3).
		md += "\n## Ablation: GPU ms per feature (all on minus feature off, mean over spots)\n\n| Feature | Cost ms | Budget ms |\n|---|---:|---:|\n"
		var on_sum := 0.0
		var on_n := 0
		for row in rows:
			if row.off == "":
				on_sum += row.gpu_ms_avg
				on_n += 1
		for key in RenderTier.FEATURES:
			var off_sum := 0.0
			var off_n := 0
			for row in rows:
				if row.off == key:
					off_sum += row.gpu_ms_avg
					off_n += 1
			if on_n > 0 and off_n > 0:
				md += "| %s | %.2f | %s |\n" % [key, on_sum / on_n - off_sum / off_n, str(RenderTier.FEATURE_BUDGET_MS.get(key, "-"))]
	md += "\nCode-reading suspects (hypotheses, not measured attribution):\n\n"
	for suspect in [
		"Grass: default 252,000 blades (756,000 triangles), single broad AABB; shader work even when blades are hidden. godot/game/game.gd:21; godot/game/island/grass.gd:69; godot/game/island/grass.gd:96.",
		"Sun shadows: medium/high reach 120/200m, two/four cascades plus blended splits. Grass does not cast shadows. godot/game/island/world_light.gd:6; godot/game/island/world_light.gd:23; godot/game/island/grass.gd:95.",
		"Creature updates: player and creatures within 40m update every frame; locomotion controller, rig deformation and action layer run there. godot/game/actors/actor_host.gd:24; godot/game/actors/actor_host.gd:40; godot/game/actors/actor_driver.gd:311; godot/locomotion/loco_rig_adapter.gd:172.",
		"Creature geometry builds on setup/load/evolve, not each frame: body uses a skinned mesh. Investigate loading spikes separately. godot/creature/creature.gd:106; godot/creature/creature.gd:369; godot/game/island/island.gd:606.",
		"Ground mark resampling clears and rebuilds an ArrayMesh on movement/extent changes. godot/game/island/ground_mark.gd:90; godot/game/island/ground_mark.gd:102.",
		"Optional physical sky refresh: up to twice/second, documented ~100ms CPU pass in software; check enabled setting. godot/game/island/atmosphere.gd:16.",
		"Per-frame island work updates actors, camera, pointer hover and plants; grass occluder uniforms also upload. godot/game/island/island.gd:1026; godot/game/island/grass.gd:113."
	]:
		md += "- " + suspect + "\n"
	var absolute := ProjectSettings.globalize_path(out)
	if DirAccess.make_dir_recursive_absolute(absolute) != OK:
		printerr("bench: cannot create ", absolute)
		quit(1)
		return
	var base := absolute.path_join("bench-%s-%s" % [host, stamp])
	for ext in ["json", "md"]:
		var file := FileAccess.open(base + "." + ext, FileAccess.WRITE)
		if file == null:
			printerr("bench: cannot write ", base, ".", ext)
			quit(1)
			return
		file.store_string(JSON.stringify(report, "\t") if ext == "json" else md)
		file.close()
	print("BENCH reports: ", base, ".json/.md")
	print("Owner RTX command: __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only make bench BENCH_TIER=high   (and BENCH_TIER=light for Compatibility)")
	quit()

## One spot: tp, settle, then `seconds` of samples. `off_key` is the ablated feature ("" = everything on).
func game_grass() -> int:
	return int(root.get_node("Game").settings.grass)

func _measure(point: Dictionary, dev, off_key: String) -> Dictionary:
	anchor = point.position
	# Keep avatar-relative grass, visibility and creature LOD near the camera.
	var tp: Dictionary = dev.console.registry.execute("tp %.3f %.3f" % [anchor.x, anchor.z])
	if not tp.ok:
		printerr(tp.error)
		return {}
	clock = Time.get_ticks_usec()
	ready_to_fly = true
	while (Time.get_ticks_usec() - clock) / 1000000.0 < warmup:
		await process_frame
	var samples: Array = []
	var draws := 0.0
	var objects := 0.0
	var primitives := 0.0
	var gpu_sum := 0.0
	var cpu_sum := 0.0
	var gpu_samples: Array = []
	var start := Time.get_ticks_usec()
	var previous := start
	while (Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var vp := root.get_viewport_rid()
		var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		gpu_sum += gpu_ms
		gpu_samples.append(gpu_ms)
		cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	if shots != "" and off_key == "":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(shots)
		root.get_texture().get_image().save_jpg(shots.path_join("%s-grass%d.jpg" % [point.name, int(game_grass())]), 0.9)
	var elapsed := (previous - start) / 1000000.0
	samples.sort()
	gpu_samples.sort()
	var n := samples.size()
	var row := {"spot": point.name, "position": [anchor.x, anchor.y, anchor.z], "samples": n, "seconds": elapsed,
		"avg_fps": n / elapsed, "p95_ms": samples[clampi(ceili(n * 0.95) - 1, 0, n - 1)], "p99_ms": samples[clampi(ceili(n * 0.99) - 1, 0, n - 1)],
		"draw_calls_avg": draws / n, "objects_avg": objects / n, "primitives_avg": primitives / n,
		"gpu_ms_avg": gpu_sum / n, "gpu_ms_p95": gpu_samples[clampi(ceili(n * 0.95) - 1, 0, n - 1)], "cpu_ms_avg": cpu_sum / n,
		"texture_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		"renderer": RenderingServer.get_current_rendering_method(), "look": look, "off": off_key}
	print("BENCH %s%s avg=%.2f fps p95=%.2fms p99=%.2fms draws=%.0f objects=%.0f primitives=%.0f gpu=%.2fms cpu=%.2fms tex=%.0fMB %s/%s n=%d" % [row.spot, "" if off_key == "" else " off=" + off_key, row.avg_fps, row.p95_ms, row.p99_ms, row.draw_calls_avg, row.objects_avg, row.primitives_avg, row.gpu_ms_avg, row.cpu_ms_avg, row.texture_mb, row.renderer, row.look, n])
	return row
