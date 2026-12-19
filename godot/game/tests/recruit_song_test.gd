extends SceneTree
# ALPHA-3 part A, item 2 (note 155726): a bonded singer inside the song screen. U must recruit it (the song screen closes), and the
# bond ends the song screen by itself. Needs the owner's note scenario (feedback/ is never committed, so it is an argument): without one it only prints a skip.
# godot --headless --fixed-fps 60 --path godot --script res://game/tests/recruit_song_test.gd -- [<scenario.json>]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")

var checks := 0
var failures := 0
var game
var island
var sui
var stage

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)
	return ok

func _initialize() -> void:
	_run.call_deferred()

func ticks(n: int) -> void:
	var t0: int = stage.cur.tick
	var guard := 0
	while stage.cur.tick - t0 < n and guard < 20000:
		await process_frame
		guard += 1

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	sui.ui._unhandled_input(e)

func pack_ids() -> Array:
	return stage.cur.get("pack", []).map(func(p): return int(p.id))

func finish() -> void:
	print("recruit song test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("recruit song test: skipped (pass the scenario.json of note 155726)")
		quit(0)
		return
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 3000
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings["onboarding"] = 0x1ff
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1, "greybox"), "user://terrain-secrets")
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1, "greybox"), CporeTerrain.new(), "user://terrain-secrets")
	game.set_island(entry)
	if args.size() > 0:
		game.pending_scenario = Scenario.read(args[0])
	game.goto_island()
	var t_wait := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_wait < 150000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null and not current_scene._building:
			break
	for i in 30:
		await process_frame
	island = current_scene
	sui = island.stage_ui
	stage = game.stage
	stage.timescale = 1.0
	var singer := -1
	for i in range(1, stage.cur.entities.size()):
		var e: Dictionary = stage.cur.entities[i]
		if bool(e.get("bonded", false)) and not (i in pack_ids()) and not bool(e.get("dead", false)):
			singer = i
	print("pack ", pack_ids(), " singer ", singer, " duel.want ", sui.duel.want)
	if not check(singer > 0, "the scenario has a bonded creature that is not in the pack"):
		return finish()
	# the song screen on that creature (what the owner had open)
	if not sui.duel.want:
		sui.duel.begin(singer)
	await ticks(3)
	check(sui.duel.want, "the song screen is open on the bonded creature")
	key(KEY_U)
	await ticks(12)
	check(singer in pack_ids(), "U inside the song screen recruits the bonded creature (pack %s)" % str(pack_ids()))
	check(not sui.duel.want, "the song screen closed")
	finish()
