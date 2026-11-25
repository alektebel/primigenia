extends SceneTree
# Frame sheet of the take-off by a jump and one wingbeat (A147): the winged test creature on the real island, Space on the ground, a frame
# every 2 game frames (1/15 s) for 1.6 s, with the model's phase under each frame. Software GL only:
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --path godot --script res://game/tests/takeoff_sheet.gd -- <out dir>

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")

const TW := 426
const TH := 240

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func shot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return img

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	if out == "":
		printerr("usage: -- <out dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.pending_scenario = Scenario.read("creature/flight_cliff")
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	root.add_child(island)
	await settle(20)
	island.stage_ui.ui.visible = false
	var f = island.flight
	f.keys_override = {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}
	await settle(10)
	# a plain, level spot beats the cliff for this sheet: stay where the scenario put the creature
	var frames: Array = []
	var labels: Array = []
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	island._unhandled_input(ev)
	var t := 0.0
	for i in 24:
		RenderingServer.render_loop_enabled = true
		frames.append(await shot())
		var m = f.model
		var legs: float = m.legs_tuck
		labels.append("t=%.2f %s y+%.2f v=%.1f legs=%.1f wing=%s" % [t, m.mode, m.pos.y - game.visual_ground(m.pos.x, m.pos.z) - float(m.spec.com_h), m.vel.length(), legs, m.wing_mode()])
		await process_frame
		t += 2.0 / 30.0
	var cols := 6
	var rows := int(ceil(frames.size() / float(cols)))
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for k in frames.size():
		sheet.blit_rect(frames[k], Rect2i(0, 0, TW, TH), Vector2i((k % cols) * TW, (k / cols) * TH))
	sheet.save_jpg(out.path_join("takeoff_sheet.jpg"), 0.88)
	var txt := FileAccess.open(out.path_join("takeoff_sheet.txt"), FileAccess.WRITE)
	txt.store_string("\n".join(PackedStringArray(labels)) + "\n")
	txt.close()
	print("wrote takeoff_sheet.jpg; lift-off at game time ", f.model.launch_lift_t)
	quit()
