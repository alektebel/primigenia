extends SceneTree
# Playtest P2 (docs/briefs/ui-tags.md): the stamina ring beside the runner, wild creatures without name tags, the E prompt at a find.
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --path godot --script res://game/tests/ui_tags_evidence.gd -- <out dir>
const TerrainCache := preload("res://game/island/terrain_cache.gd")

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func shot(out: String, name: String, n: int = 6) -> void:
	await settle(n)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(name), 0.9)
	print("saved ", name)

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 900:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(30)
	var island = current_scene
	var st = game.stage
	var sui = island.stage_ui
	st.debug_now({"op": 6, "a": 2})
	var p: Dictionary = st.cur.entities[0]
	var f := Vector2(p.fx, p.fz).normalized()
	var perp := Vector2(-f.y, f.x)
	for i in 3:
		st.debug_now({"op": 2, "a": 2 + i, "x": p.x + f.x * (9.0 + i * 3.0) + perp.x * (i - 1) * 6.0, "z": p.z + f.y * (9.0 + i * 3.0) + perp.y * (i - 1) * 6.0})
	await settle(20)
	var sizes := [Vector2i(1280, 720), Vector2i(1920, 1080)]
	var hours := {"day": 12.0, "night": 23.0}
	for sz in sizes:
		root.size = sz
		for tod in hours:
			var dn: Node = island.day_night
			dn.force_hour = hours[tod]
			dn.k = 1.0
			dn.update_now()
			var tag := "%dx%d_%s" % [sz.x, sz.y, tod]
			await shot(out, "idle_%s.jpg" % tag, 25)
			var ring = sui.ui.stamina_ring
			print(tag, " idle ring alpha ", ring.alpha)
			island.player_input.keys_override = {"forward": true, "back": false, "left": false, "right": false, "sprint": false, "run": true}
			for i in 240:
				await process_frame
				if ring.frac < 0.8:
					break
			print(tag, " running frac ", ring.frac, " alpha ", ring.alpha, " at ", ring.place(Vector2(sz)))
			await shot(out, "run_%s.jpg" % tag, 1)
			island.player_input.keys_override = null
			var q: Dictionary = st.cur.entities[0]
			st.debug_now({"op": 1, "id": 0, "x": p.x, "z": p.z})
			await settle(20)
	# the E prompt at the spined fossil
	root.size = sizes[0]
	var nodes: Array = st.world.state().get("parts", {}).get("nodes", [])
	if not nodes.is_empty():
		var n: Dictionary = nodes[0]
		st.debug_now({"op": 1, "id": 0, "x": float(n.x) - 3.0, "z": float(n.z)})
		await settle(40)
		await shot(out, "prompt_fossil_1280x720.jpg", 20)
	quit()
