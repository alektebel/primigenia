extends SceneTree
## FOS-1. Frame the existing finds on seed 1 at 5 m, 30 degrees above ground.
## The first argument after -- is the JPG directory, the second is low/medium/high.
const Markers := preload("res://game/stage/part_nodes.gd")
const Models := preload("res://game/stage/fossil_models.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[1] in ["low", "medium", "high"]:
		printerr("Pass a JPG directory, a quality tier and optionally dusk and turn:DEGREES after --")
		quit(2)
		return
	var out := args[0]
	var game := root.get_node("Game")
	game.persist_settings = false
	game.settings.merge({"first_loop": false, "island": "star", "seed": 1, "quality": args[1],
		"onboarding": 0x1ff}, true)
	change_scene_to_file("res://game/main.tscn")
	while current_scene == null or not "play_button" in current_scene:
		await process_frame
	current_scene.play_button.pressed.emit()
	while current_scene == null or not "_building" in current_scene or current_scene._building:
		await process_frame
	var island = current_scene
	var finds: Markers
	for child in island.get_children():
		if child is Markers:
			finds = child
	assert(finds != null)
	island.set_process(false)
	game.stage.paused = true
	var dusk := "dusk" in args
	var turn := 0.0
	for a in args:
		if a.begins_with("turn:"):
			turn = float(a.substr(5))
	island.day_night.force_hour = 18.3 if dusk else 12.5
	island.day_night.force_light = 0.5 if dusk else 1.0
	island.day_night.k = 0.5 if dusk else 1.0
	island.day_night.update_now()
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var seen := {}
	var camera: Camera3D = island.camera
	var graphical := DisplayServer.get_name() != "headless"
	for find in game.stage.cur.parts.nodes:
		var record: Dictionary = finds.markers[int(find.id)]
		var marker: Node3D = record.mesh
		var fossil: MeshInstance3D = marker.get_child(0)
		assert(fossil.mesh == Models.mesh_for(find))
		var form := fossil.mesh.resource_name
		if seen.has(form):
			continue
		seen[form] = true
		var target := marker.global_position + Vector3.UP * 0.18
		# The seeded bearing, turned by the optional turn:DEGREES argument when terrain LOD blocks that side.
		var bearing := Vector3(0.38, 0, 0.925).normalized().rotated(Vector3.UP, marker.rotation.y + deg_to_rad(turn))
		var best_pos := target + 5.0 * (bearing * cos(PI / 6) + Vector3.UP * sin(PI / 6))
		camera.global_position = best_pos
		camera.look_at(target)
		record.label.visible = false
		island.terrain_chunks.update_lods(camera.global_position, true)
		island.grass.set_center(marker.global_position)
		print("FOS-1 %s %s id=%d ground=%s yaw=%f" % [args[1], form, find.id, marker.global_position, marker.rotation.y])
		if graphical:
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(out)
			var err := root.get_texture().get_image().save_jpg(out.path_join(form + ".jpg"), 0.94)
			assert(err == OK)
	if seen.size() != 5:
		push_error("Expected five fossil forms on the island, found %d" % seen.size())
		quit(1)
	else:
		quit()
