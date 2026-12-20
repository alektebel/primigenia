extends SceneTree
## Launch the valley with -- <part> <out> --genome=<specimen path>.
var out: String
var part: String

func _initialize() -> void:
	run.call_deferred()

func shot(label: String, animal: Creature, cam: Camera3D) -> void:
	print(label, " ", animal.genome.parts, " camera ", cam.global_position.distance_to(animal.global_position))
	var frame: Image
	if DisplayServer.get_name() == "headless":
		frame = preload("res://creature/tools/part_cpu.gd").new().render(animal, cam, 1280, 720)
	else:
		await RenderingServer.frame_post_draw
		frame = root.get_texture().get_image()
	frame.save_jpg(out.path_join(part+"-"+label+".jpg"), .95)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	part = args[0]
	out = args[1]
	var game := root.get_node("Game")
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	for arg in args:
		if arg.begins_with("--tier="):
			game.settings.quality = arg.trim_prefix("--tier=")
	game.settings.seed = 1
	game.settings.grass = 3000
	game.settings.onboarding = 0x1ff
	change_scene_to_file("res://game/main.tscn")
	while current_scene == null or current_scene.get("play_button") == null:
		await process_frame
	current_scene.play_button.pressed.emit()
	while current_scene == null or current_scene.get("stage_ui") == null or current_scene.get("hosts") == null or not current_scene.hosts.has(0):
		await process_frame
	for i in 45:
		await process_frame
	await shot("valley", current_scene.hosts[0].body, current_scene.camera)
	if "--wild" in args:
		# The prologue's wild groups at the game camera: walk the player (debug teleport) to the grazers' and the raiders' sites.
		for who in ["grazer", "raider"]:
			print("wild ", who, " sites ", current_scene.first_loop_sites.keys())
			var site: Vector2 = current_scene.first_loop_sites[who].pos
			game.stage.debug_now({"op":1, "id":0, "x":site.x + 7, "z":site.y + 7})
			game.stage.step_ticks(3)
			for i in 40:
				await process_frame
			await shot("wild-" + who, current_scene.hosts[0].body, current_scene.camera)
	var nest: Vector2 = game.stage.world.get_setup().nest
	game.stage.debug_now({"op":1, "id":0, "x":nest.x + 2, "z":nest.y + 2})
	game.stage.step_ticks(3)
	current_scene.stage_ui.open_nest_editor()
	for i in 40:
		await process_frame
	var captured := false
	for layer in current_scene.get_children():
		if layer is CanvasLayer and layer.layer == 30 and layer.get_child_count() and "view" in layer.get_child(0):
			var editor = layer.get_child(0)
			await shot("nest", editor.view.creature, editor.camera)
			captured = true
	quit(0 if captured else 1)
