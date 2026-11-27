extends SceneTree
# faceoff-4 evidence: a fight on the real island (Star massif) with the lock-on camera, six frames of a contact sheet (software GL only).
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --path godot \
#     --script res://game/tests/faceoff4_island_evidence.gd -- <out dir>
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const TW := 640
const TH := 360
var game
var island: Node3D
var frames: Array = []

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func shot() -> void:
	await settle(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	frames.append(img)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/faceoff4-island"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	island = load("res://game/island/island.tscn").instantiate()
	root.add_child(island)
	var guard := 0
	while island.chase == null and guard < 3000:
		await process_frame
		guard += 1
	await settle(30)
	island.stage_ui.ui.visible = false
	var st = island.stage
	var garfio := -1
	for e in st.cur.entities:
		if int(e.id) > 0 and int(e.get("species", -1)) == 3 and not bool(e.get("dead", false)):
			garfio = int(e.id)
			break
	print("garfio entity ", garfio)
	var g: Dictionary = st.cur.entities[garfio]
	st.debug_now({"op": 1, "id": 0, "x": float(g.x) - 8.0, "z": float(g.z)})
	await settle(20)
	st.queue_order({"verb": 5, "target": garfio, "move": 0, "run": 1})
	var n := 0
	for k in 600:
		await process_frame
		if not is_instance_valid(island):
			print("island gone at ", k, " scene ", current_scene)
			break
		var active: bool = int(st.cur.get("active", -1)) >= 0
		if active and k % 3 == 0:
			st.debug_now({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
		if active and k % 6 == 0 and int(island.chase.lock_blend * 100) > 90 and n < 6 and k % 36 == 0:
			await shot()
			n += 1
		if n >= 6:
			break
	print("frames ", frames.size(), " lock blend ", island.chase.lock_blend)
	var sheet := Image.create(TW * 3, TH * 2, false, Image.FORMAT_RGB8)
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, TW, TH), Vector2i((i % 3) * TW, (i / 3) * TH))
	sheet.save_jpg(out.path_join("island_fight_sheet.jpg"), 0.85)
	quit(0)
