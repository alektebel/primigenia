extends SceneTree
## ISL-B (docs/briefs/isl-b.md): the draft island loaded as a world nothing lives in, measured. Two jobs:
##  1. generation, cache and memory numbers (cold build and warm load, VmHWM / VmRSS, counts);
##  2. frame time at four fixed viewpoints (SPOTS), the way AL-5 does it (alpha_bench.gd): 2 s warm-up, 10 s fixed lateral sweep.
## Owner's RTX run: `make island-bench` (Forward+, Vulkan, 1920x1080). Agent smoke under llvmpipe: `make island-bench-sw` (relative ratios only).
## Arguments after "--": island=draft|greybox  seconds=  warmup=  out=  tier=  cache_dir=  cold=1  stills=1  spots=V1,V3
## Never run this on a GPU as an agent. It never touches the saved settings (persist_settings false) nor, with cache_dir=, the user's cache.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Landmarks := preload("res://game/island/greybox_landmarks.gd")
const FlyCamera := preload("res://devtools/fly_camera.gd")

## The four fixed viewpoints of the draft (world metres: x east, z south; `above` is the eye height over the ground there, `alt` an absolute
## altitude). `sweep` is the half-width of the lateral sweep in metres. Later island steps (ISL-C, ISL-D) reuse this table.
const SPOTS := [
	{"id": "V1", "name": "nest", "x": 0.0, "z": 0.0, "above": 2.0, "look": [250.0, 0.0], "sweep": 3.0, "stresses": "near detail, valley walls"},
	{"id": "V2", "name": "pass out", "x": 250.0, "z": 0.0, "above": 2.0, "look": [1581.0, 232.0], "sweep": 3.0, "stresses": "mid field along the gorge"},
	{"id": "V3", "name": "volcano", "x": -1953.0, "z": 744.0, "above": 30.0, "look": [2000.0, 0.0], "sweep": 15.0, "stresses": "the whole island in view, worst far field"},
	{"id": "V4", "name": "aerial", "x": -3000.0, "z": 3000.0, "alt": 1200.0, "look": [0.0, 0.0], "look_y": 0.0, "sweep": 150.0, "stresses": "every chunk at once, fly-over"},
]

var seconds := 10.0
var warmup := 2.0
var out := "res://../docs/evidence/island/isl-b"
var tier := "high"
var island_id := "draft"
var cache_dir := "user://terrain"
var cold := false
var stills := false
var only: PackedStringArray = []
var fly: Camera3D
var anchor := Vector3.ZERO
var aim := Vector3.ZERO
var lateral := Vector3.RIGHT
var amp := 3.0
var clock := 0
var ready_to_fly := false

func _initialize() -> void:
	_run.call_deferred()

func _process(_delta: float) -> bool:
	if ready_to_fly and fly != null:
		var elapsed := (Time.get_ticks_usec() - clock) / 1000000.0
		var phase := clampf((elapsed - warmup) / seconds, 0.0, 1.0)
		fly.global_position = anchor + lateral * amp * (1.0 - 2.0 * phase)
		fly.look_at_point(aim)
	return false

static func mem() -> Dictionary:
	var r := {"vm_hwm_mb": 0.0, "vm_rss_mb": 0.0}
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)      # procfs reports length 0: read it line by line
	if f == null:
		return r
	while not f.eof_reached():
		var line := f.get_line()
		for pair in [["VmHWM:", "vm_hwm_mb"], ["VmRSS:", "vm_rss_mb"]]:
			if line.begins_with(pair[0]):
				r[pair[1]] = float(line.substr(pair[0].length()).strip_edges().split(" ")[0]) / 1024.0
	return r

static func field_bytes(entry: Dictionary) -> Dictionary:
	var sim := 0
	for k in ["height", "flow", "sediment", "water_level", "material", "river", "surface", "relief", "chunk_bounds", "climate", "biome", "veg", "trail", "trunks"]:
		var v = entry.get(k)
		if v is PackedByteArray or v is PackedFloat32Array:
			sim += v.size() * (4 if v is PackedFloat32Array else 1)
	var vis := 0
	for k in ["vheight", "vmaps"]:
		var v = entry.get(k)
		if v is PackedByteArray:
			vis += v.size()
	return {"sim_field_bytes": sim, "visual_grid_bytes": vis}

## The spots of this island: the table above for the draft; analogues taken from the marks for the greybox valley (same four ideas, so the owner can read a ratio).
func spots_for(data) -> Array:
	var rows: Array = []
	if island_id == "draft":
		rows = SPOTS.duplicate(true)
	else:
		var m: Dictionary = Landmarks.read().get("marks", {})
		var guard: Vector2 = m["Pass guard"]
		var out_m: Vector2 = m["Pass out"]
		var needle: Vector2 = m["Far grey needle"]
		var dir := (out_m - guard).normalized()
		rows = [
			{"id": "V1", "name": "nest", "x": 0.0, "z": 0.0, "above": 2.0, "look": [guard.x, guard.y], "sweep": 3.0, "stresses": "near detail, valley walls"},
			{"id": "V2", "name": "pass out", "x": out_m.x, "z": out_m.y, "above": 2.0, "look": [needle.x, needle.y], "sweep": 3.0, "stresses": "mid field along the gorge"},
			{"id": "V3", "name": "ledge", "x": m["Ledge lip"].x, "z": m["Ledge lip"].y, "above": 30.0, "look": [out_m.x + dir.x * 200.0, out_m.y + dir.y * 200.0], "sweep": 15.0, "stresses": "the valley in view"},
			{"id": "V4", "name": "aerial", "x": -150.0, "z": 150.0, "alt": 400.0, "look": [0.0, 0.0], "look_y": 0.0, "sweep": 50.0, "stresses": "every chunk at once"},
		]
	if not only.is_empty():
		rows = rows.filter(func(r): return r.id in only)
	for r in rows:
		var ground: float = data.visual_ground(r.x, r.z)
		r["pos"] = Vector3(r.x, (ground + float(r.above)) if r.has("above") else float(r.alt), r.z)
		var ly: float = float(r.look_y) if r.has("look_y") else data.visual_ground(r.look[0], r.look[1]) + 1.5
		r["aim"] = Vector3(r.look[0], ly, r.look[1])
	return rows

func _run() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="):
			seconds = maxf(0.1, a.trim_prefix("seconds=").to_float())
		elif a.begins_with("warmup="):
			warmup = maxf(0.0, a.trim_prefix("warmup=").to_float())
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("tier="):
			tier = a.trim_prefix("tier=").validate_filename()
		elif a.begins_with("island="):
			island_id = "greybox" if a.trim_prefix("island=") == "greybox" else "draft"
		elif a.begins_with("cache_dir="):
			cache_dir = a.trim_prefix("cache_dir=")
		elif a.begins_with("cold="):
			cold = a.trim_prefix("cold=") == "1"
		elif a.begins_with("stills="):
			stills = a.trim_prefix("stills=") == "1"
		elif a.begins_with("spots="):
			only = a.trim_prefix("spots=").split(",")
	if DisplayServer.get_name() == "headless":
		print("ISLAND BENCH HEADLESS: control-flow smoke only; frame times exclude rendering and rendering counters are zero.")
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Engine.time_scale = 1.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.flyover = true
	game.settings.seed = 1
	game.settings.island = island_id
	game.settings.first_loop = false
	game.settings.wild = false
	game.settings.herds = false
	game.settings.secrets = false
	var load_report := {"island": island_id, "cache_dir": cache_dir}
	var rss0 := mem()
	load_report["rss_start"] = rss0
	# --- cold build, step by step (the same calls as TerrainCache.build, timed one by one) ---
	var params := Cache.game_params(1, island_id)
	var p := Cache.resolve(params)
	var cache_file := Cache.cache_path(params, cache_dir)
	var entry := {}
	var t0 := Time.get_ticks_msec()
	if not cold:
		entry = Cache.load_entry(params, cache_dir)
	if entry.is_empty():
		DirAccess.make_dir_recursive_absolute(cache_dir)
		var opts := p.duplicate()
		opts["island_blob"] = params["island_blob"]
		var tg := Time.get_ticks_msec()
		entry = CporeTerrain.new().generate(opts)
		load_report["cold_generate_ms"] = Time.get_ticks_msec() - tg     # C: terrain, climate maps, flora trunks (one call)
		if entry.get("error", -1) != 0:
			printerr("island bench: generation failed: ", entry.get("error"))
			quit(1)
			return
		load_report["rss_after_generate"] = mem()
		var tp0 := Time.get_ticks_msec()
		var maps: Dictionary = CporeTerrain.surface_maps(entry)
		load_report["cold_surface_maps_ms"] = Time.get_ticks_msec() - tp0
		var tv0 := Time.get_ticks_msec()
		CporeTerrain.visual_maps(entry, {"factor": Data.visual_factor(int(entry.n))})
		load_report["cold_visual_maps_ms"] = Time.get_ticks_msec() - tv0
		maps.clear()
		var tpr := Time.get_ticks_msec()
		Data.prepare(entry)       # prepare() = surface_maps + visual_maps again: its own total, the two above split it
		load_report["cold_prepare_total_ms"] = Time.get_ticks_msec() - tpr
		load_report["rss_after_prepare"] = mem()
		var ts := Time.get_ticks_msec()
		Cache.save_entry(p, entry, cache_dir)
		load_report["cold_save_ms"] = Time.get_ticks_msec() - ts
		load_report["cold_total_ms"] = Time.get_ticks_msec() - t0
		load_report["rss_after_cold"] = mem()
	else:
		load_report["warm_load_ms_first"] = Time.get_ticks_msec() - t0
	load_report["cache_file"] = ProjectSettings.globalize_path(cache_file)
	load_report["cache_file_mb"] = (FileAccess.open(cache_file, FileAccess.READ).get_length() / 1048576.0) if FileAccess.file_exists(cache_file) else -1.0
	# --- warm: load the file we have (a hit) ---
	var rss_before_warm := mem()
	var tw := Time.get_ticks_msec()
	var warm := Cache.load_entry(params, cache_dir)
	load_report["warm_load_ms"] = Time.get_ticks_msec() - tw
	load_report["warm_hit"] = not warm.is_empty()
	load_report["rss_after_warm_load"] = mem()
	load_report["rss_before_warm_load"] = rss_before_warm
	if not warm.is_empty():
		entry = warm
	var counts := field_bytes(entry)
	counts["n"] = int(entry.n)
	counts["size_m"] = float(entry.size_m)
	counts["visual_n"] = int(entry.vn)
	counts["chunks_per_side"] = int(entry.chunks_per_side)
	counts["chunks"] = int(entry.chunks_per_side) * int(entry.chunks_per_side)
	counts["trunk_records"] = entry.get("trunks", PackedFloat32Array()).size() / 5
	counts["grass_instances"] = int(game.settings.grass)
	counts["terrain_hash"] = entry.hash
	load_report["counts"] = counts
	# --- the island, as the game builds it ---
	var ti := Time.get_ticks_msec()
	game.set_island(entry)
	load_report["set_island_ms"] = Time.get_ticks_msec() - ti          # TerrainData.setup: the textures
	var island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	while island._building:
		await process_frame
	await process_frame
	load_report["island_build_ms"] = island.build_ms.duplicate()
	load_report["island_build_cpu_ms"] = island.build_cpu_ms.duplicate()
	load_report["enter_to_first_frame_ms"] = Time.get_ticks_msec() - ti
	load_report["rss_after_island"] = mem()
	load_report["scene_nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	print("ISLAND LOAD ", JSON.stringify(load_report))
	if game.startup_error != "":
		printerr("island bench: island startup failed: ", game.startup_error)
		quit(1)
		return
	fly = FlyCamera.install(island, game)
	if fly == null:
		printerr("island bench: no fly camera (release build?)")
		quit(1)
		return
	fly.scripted = true
	var host := OS.get_environment("HOSTNAME").validate_filename()
	if host == "" and FileAccess.file_exists("/etc/hostname"):
		host = FileAccess.get_file_as_string("/etc/hostname").strip_edges().validate_filename()
	if host == "":
		host = "unknown-host"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var absolute := ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(absolute)
	var rows: Array = []
	for spot in spots_for(game.data):
		var row := await _measure(spot, island, absolute)
		rows.append(row)
	ready_to_fly = false
	var report := {"host": host, "date": stamp, "seed": 1, "island": island_id, "tier": tier, "terrain_hash": entry.hash,
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "display": DisplayServer.get_name(), "resolution": [root.size.x, root.size.y],
		"godot": Engine.get_version_info().string, "seconds_per_spot": seconds, "warmup_seconds": warmup,
		"smoke_only": seconds < 10.0 or DisplayServer.get_name() == "headless" or tier == "sw",
		"rendered": DisplayServer.get_name() != "headless",
		"load": load_report, "settings": game.settings, "arguments": OS.get_cmdline_args(), "spots": rows,
		"method": "Wall-clock frame intervals; avg=count/elapsed; nearest-rank p95/p99; arithmetic mean RenderingServer counters; uncapped, vsync disabled. 2 s warm-up per spot excluded, then a fixed lateral sweep of +-sweep metres. Nothing lives in the world (no creatures); grass and flora stay. Sim continues at 1x."}
	var md := "# ISL-B island benchmark (%s)\n\n%s / %s / %s / %s / %s\n\nResolution: %s. Seconds/spot: %s; warmup: %s. Smoke only: %s.\n\n%s\n\n| Spot | Frames | Avg fps | Mean ms | p95 ms | p99 ms | Draw calls | Objects | Primitives | GPU ms | GPU p95 ms | Render CPU ms | Process CPU ms | Tex MB | Video MB |\n|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n" % [island_id, host, stamp, report.renderer, report.driver, report.adapter, report.resolution, seconds, warmup, report.smoke_only, report.method]
	for row in rows:
		md += "| %s %s | %d | %.2f | %.2f | %.2f | %.2f | %.0f | %.0f | %.0f | %.2f | %.2f | %.2f | %.2f | %.0f | %.0f |\n" % [row.spot, row.name, row.samples, row.avg_fps, row.mean_ms, row.p95_ms, row.p99_ms, row.draw_calls_avg, row.objects_avg, row.primitives_avg, row.gpu_ms_avg, row.gpu_ms_p95, row.cpu_ms_avg, row.process_ms_avg, row.texture_mb, row.video_mb]
	var base := absolute.path_join("bench-%s-%s-%s" % [island_id, tier, host])
	for ext in ["json", "md"]:
		var file := FileAccess.open(base + "." + ext, FileAccess.WRITE)
		if file == null:
			printerr("island bench: cannot write ", base, ".", ext)
			quit(1)
			return
		file.store_string(JSON.stringify(report, "\t") if ext == "json" else md)
		file.close()
	print("ISLAND BENCH reports: ", base, ".json/.md")
	quit()

func _measure(spot: Dictionary, island, dir: String) -> Dictionary:
	anchor = spot.pos
	aim = spot.aim
	var flat := Vector3(aim.x - anchor.x, 0.0, aim.z - anchor.z)
	if flat.length() < 0.01:
		flat = Vector3(0, 0, -1)
	lateral = Vector3(-flat.z, 0.0, flat.x).normalized()
	amp = float(spot.sweep)
	clock = Time.get_ticks_usec()
	ready_to_fly = true
	while (Time.get_ticks_usec() - clock) / 1000000.0 < warmup:
		await process_frame
	if stills:
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		if img != null:
			img.save_jpg(dir.path_join("%s-%s-%s.jpg" % [island_id, spot.id, spot.name.replace(" ", "-")]), 0.88)
	var samples: Array = []
	var draws := 0.0
	var objects := 0.0
	var primitives := 0.0
	var gpu_sum := 0.0
	var cpu_sum := 0.0
	var proc_sum := 0.0
	var gpu_samples: Array = []
	var start := Time.get_ticks_usec()
	var previous := start
	var vp := root.get_viewport_rid()
	while (Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		gpu_sum += gpu_ms
		gpu_samples.append(gpu_ms)
		cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var elapsed := (previous - start) / 1000000.0
	samples.sort()
	gpu_samples.sort()
	var n := samples.size()
	var sum := 0.0
	for s in samples:
		sum += s
	var row := {"spot": spot.id, "name": spot.name, "stresses": spot.stresses, "position": [anchor.x, anchor.y, anchor.z], "looks_at": [aim.x, aim.y, aim.z],
		"samples": n, "seconds": elapsed, "avg_fps": n / elapsed, "mean_ms": sum / n,
		"p95_ms": samples[clampi(ceili(n * 0.95) - 1, 0, n - 1)], "p99_ms": samples[clampi(ceili(n * 0.99) - 1, 0, n - 1)],
		"draw_calls_avg": draws / n, "objects_avg": objects / n, "primitives_avg": primitives / n,
		"gpu_ms_avg": gpu_sum / n, "gpu_ms_p95": gpu_samples[clampi(ceili(n * 0.95) - 1, 0, n - 1)], "cpu_ms_avg": cpu_sum / n, "process_ms_avg": proc_sum / n,
		"texture_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		"video_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		"buffer_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0}
	print("ISLAND BENCH %s %s avg=%.2f fps mean=%.2fms p95=%.2fms p99=%.2fms draws=%.0f objects=%.0f primitives=%.0f gpu=%.2fms rcpu=%.2fms pcpu=%.2fms vmem=%.0fMB n=%d" % [row.spot, row.name, row.avg_fps, row.mean_ms, row.p95_ms, row.p99_ms, row.draw_calls_avg, row.objects_avg, row.primitives_avg, row.gpu_ms_avg, row.cpu_ms_avg, row.process_ms_avg, row.video_mb, n])
	return row
