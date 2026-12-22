extends SceneTree
## Draw calls and primitives of the valley at two spots (the nest and the pond shore), for CPORE_WATER=a vs d. Counts, not time (software GL):
##   CPORE_WATER=d LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
##     --path godot --script res://devtools/water_ab/water_counts.gd
## Prints "COUNT <variant> <spot> draw_calls=N primitives=N objects=N" (mean of 5 frames, after 12 frames of settling).

const TerrainCache := preload("res://game/island/terrain_cache.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.settings.wild = false
	game.set_island(TerrainCache.get_or_build(TerrainCache.game_params(1, "greybox")).entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 40:
		await process_frame
	island.chase_enabled = false
	island.day_night.force_hour = 12.5
	island.day_night.force_light = 1.0
	island.day_night.k = 1.0
	var nest: Vector2 = island._nest
	var spots := {
		"nido": [Vector3(nest.x + 3.0, 0, nest.y + 7.0), Vector3(nest.x, 1.2, nest.y - 4.0)],
		"charca": [Vector3(4.2, 0, 46.5), Vector3(-0.5, 44.4, 39.5)],
		"marisma": [Vector3(-68.0, 0, 84.0), Vector3(-84.0, 44.0, 70.0)],
	}
	var variant: String = island.water.variant
	for name in spots:
		var pos: Vector3 = spots[name][0]
		pos.y = game.ground(pos.x, pos.z) + 2.2
		island.camera.position = pos
		island.camera.look_at(spots[name][1])
		island.camera.far = 9000.0
		island.terrain_chunks.update_lods(island.camera.global_position, true)
		for i in 12:
			await process_frame
		var dc := 0.0
		var pr := 0.0
		var ob := 0.0
		for i in 5:
			await process_frame
			await RenderingServer.frame_post_draw
			dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			pr += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			ob += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		print("COUNT %s %s draw_calls=%d primitives=%d objects=%d" % [variant, name, dc / 5.0, pr / 5.0, ob / 5.0])
	quit()
