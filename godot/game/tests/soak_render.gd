extends SceneTree
# Soak render cost (measurement only, from valley_terrain_shots.gd): 6 fixed views, median frame time of 9 frames, then an ablation of the worst view.
#   ... --script res://game/tests/soak_render.gd -- out=/abs/dir quality=low|auto|high [seed=1] [ablate=<view>,..|all] [quick] [full] [views=a,b] [fight]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
var ablate := ""
var hud := false
var game
var island
var out := "/tmp/valley"
var only := PackedStringArray()
var seed_n := 1

func _initialize() -> void:
	_go.call_deferred()

func settle(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true

func _go() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.quality = "auto"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
		elif a.begins_with("seed="): seed_n = int(a.trim_prefix("seed="))
		elif a.begins_with("ablate="): ablate = a.trim_prefix("ablate=")
		elif a.begins_with("quality="): game.settings.quality = a.trim_prefix("quality=")
		elif a.begins_with("views="): only = a.trim_prefix("views=").split(",")
		elif a.begins_with("grass="): game.settings.grass = int(a.trim_prefix("grass="))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(960, 540)
	if "cpu" in OS.get_cmdline_user_args():      # a CPU pays minutes for MSAA and anisotropy that a GPU has nearly for free: they hide what the scene itself costs
		root.size = Vector2i(480, 270)
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
	if "quick" in OS.get_cmdline_user_args() and not "full" in OS.get_cmdline_user_args():      # counts only: a quarter of the pixels, the same mesh LODs
		root.size = Vector2i(480, 270)
		root.mesh_lod_threshold = 0.5
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = seed_n
	var params := TerrainCache.game_params(seed_n, "greybox")
	game.set_island(TerrainCache.get_or_build(params).entry)
	game.goto_island()
	RenderingServer.render_loop_enabled = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	island = current_scene
	if island == null or island.get("hosts") == null:
		print("no island after 400 s")
		quit(1)
		return
	for i in 400:
		await process_frame
		if island.hosts.has(0) and not island.hosts[0].has_meta(&"hatch_hold"):
			break
	await settle(60)
	game.stage.paused = true
	game.stage.debug_now({"op": 6, "a": 3})
	for n in root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	var views := {"nest": [Vector2(0, 6), Vector2(0, -100)], "ridge": [Vector2(-38, -26), Vector2(-75, -46)], "stream": [Vector2(-46, -7), Vector2(-150, -28)],
		"herd": [], "mound": [], "overlook": [Vector2(0, -99), Vector2(4, -174)]}
	if "giant" in OS.get_cmdline_user_args():      # the new overlook (40 m), looking at the giant
		views["overlook40"] = [Vector2(2, -134), Vector2(5, -174)]
	var sites: Dictionary = island.first_loop_sites
	for pair in [["herd", "grazer"], ["mound", "raider"]]:
		var site: Vector2 = sites[pair[1]].pos
		views[pair[0]] = [site - site.normalized() * 22.0, site]
	views["fight"] = [sites.raider.pos - sites.raider.pos.normalized() * 6.0, sites.raider.pos]      # at the mound with the whole pack
	print("INFO adapter=%s tier=%d quality=%s grass=%s" % [RenderingServer.get_video_adapter_name(), preload("res://game/island/terrain_chunks.gd").resolve_tier(game.settings.quality, RenderingServer.get_video_adapter_name()), game.settings.quality, str(game.settings.grass)])
	for name in views:
		if not only.is_empty() and not only.has(name):
			continue
		var at: Vector2 = views[name][0]
		var look: Vector2 = views[name][1]
		var rc: int = game.stage.debug_now({"op": 1, "id": 0, "x": at.x, "z": at.y})
		var d := (look - at).normalized()
		island.chase.view_yaw = atan2(-d.x, -d.y)
		if name == "fight":
			var k := 0
			for m in game.stage.cur.get("pack", []):
				k += 1
				game.stage.debug_now({"op": 1, "id": int(m.id), "x": at.x + 1.5 * k - 3.0, "z": at.y + 1.5})
		game.stage.step_ticks(2)
		for i in 3:
			island.chase.yaw = atan2(-d.x, -d.y)
			island.chase.view_yaw = island.chase.yaw
			await settle(20)
		var m := await _measure(1 if "quick" in OS.get_cmdline_user_args() else 3 if "cpu" in OS.get_cmdline_user_args() else 9)
		_shot(name)
		print("VIEW %s rc=%d at=(%.0f,%.0f) draws=%d prims=%d objects=%d ms=%.0f" % [name, rc, at.x, at.y, m.draws, m.prims, m.objects, m.ms])
		if name == (views.keys()[0] if only.is_empty() else only[0]):
			_memory()
		if name == ablate or ablate == "all" or name in ablate.split(","):
			await _ablate(name, m)
	quit(0)

func _memory() -> void:
	var mb := func(i): return RenderingServer.get_rendering_info(i) / 1048576.0
	var parts := 0
	var lights := 0
	for p in root.find_children("*", "GPUParticles3D", true, false) + root.find_children("*", "CPUParticles3D", true, false):
		if p.is_visible_in_tree() and p.emitting:
			parts += p.amount
	for l in root.find_children("*", "Light3D", true, false):
		if l.is_visible_in_tree() and l.shadow_enabled:
			lights += 1
	print("MEMORY textures=%.0f buffers=%.0f MB particles=%d shadow_lights=%d" % [mb.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), mb.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED), parts, lights])

func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.8)

func _measure(n_frames := 9) -> Dictionary:
	for i in 1 if "quick" in OS.get_cmdline_user_args() else 2:
		await RenderingServer.frame_post_draw
	var times: Array = []
	var t0 := Time.get_ticks_usec()
	for i in n_frames:
		await RenderingServer.frame_post_draw
		var t1 := Time.get_ticks_usec()
		times.append((t1 - t0) / 1000.0)
		t0 = t1
	times.sort()
	return {"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), "ms": times[n_frames / 2]}

## Hide one child of the island at a time (and the sun's shadows) and see what the view costs without it.
func _ablate(view: String, base: Dictionary) -> void:
	for n in island.get_children():
		if not (n is Node3D) or not n.visible or n is Camera3D:
			continue
		n.visible = false
		await settle(3)
		var m := await _measure(1 if "quick" in OS.get_cmdline_user_args() else 3)
		n.visible = true
		var label := "%s <%s>" % [n.name, n.get_script().resource_path.get_file() if n.get_script() != null else n.get_class()]
		print("ABLATE %s draws=%d prims=%d ms=%.0f %s" % [view, base.draws - m.draws, base.prims - m.prims, base.ms - m.ms, label])
	for l in island.find_children("*", "DirectionalLight3D", true, false):
		if l.shadow_enabled:
			l.shadow_enabled = false
			await settle(3)
			var m := await _measure(3)
			l.shadow_enabled = true
			print("ABLATE %s draws=%d prims=%d ms=%.0f shadows of %s" % [view, base.draws - m.draws, base.prims - m.prims, base.ms - m.ms, l.name])
