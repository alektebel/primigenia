extends SceneTree
# Evidence for the F10 menu row of the loop lab (software GL): the World group with "loop lab" selected.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/menu_evidence.gd -- <out dir>
const TerrainCache := preload("res://game/island/terrain_cache.gd")

func settle(frames: int) -> void:
	for i in frames:
		await process_frame

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.get_node("Dev").options_hud.handle_key(e)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/arena-menu"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	var dev = root.get_node("Dev")
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 600:
		await process_frame
		if game.stage != null and dev.sites != null:
			break
	await settle(30)
	key(KEY_F10)
	key(KEY_6)
	var hud = dev.options_hud
	for i in 12:
		if hud.current_key() == "loop lab":
			break
		key(KEY_DOWN)
	print("selected: ", hud.current_key())
	await settle(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join("menu.jpg"), 0.9)
	print("wrote menu.jpg")
	quit(0)
