extends SceneTree
# ALPHA-3 part A, item 2 (note 155726): a bonded singer inside the song screen. U must recruit it (the song screen closes), and the
# bond ends the song screen by itself. QA-2: with no argument the test authors its own situation at the current snapshot version (a song duel with a bot
# until the creature bonds; a song bond waits outside the pack for U), so it needs no file of the owner's. With a scenario.json argument it replays that
# saved world instead (the owner's note 155726, used by make eval-notes; an old-format snapshot fails loudly there, it is never a pass).
# godot --headless --fixed-fps 60 --path godot --script res://game/tests/recruit_song_test.gd -- [<scenario.json>]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")

var checks := 0
var failures := 0
var game
var island
var sui
var stage
var authored_singer := -1   # the creature the authored duel bonded (a disbanded sibling is bonded and outside the pack too)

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
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 3000
	var replay := not args.is_empty()
	var params: Dictionary
	if replay:
		game.settings.first_loop = true
		game.settings.island = "greybox"
		game.settings["onboarding"] = 0x1ff
		params = TerrainCache.game_params(1, "greybox")
	else:
		game.settings.first_loop = false
		game.settings["onboarding"] = 0x1ff
		params = TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params, "user://terrain-secrets")
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new(), "user://terrain-secrets")
	game.set_island(entry)
	if replay:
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
	if not replay:
		await author_bond()
	var singer := authored_singer
	for i in range(1, stage.cur.entities.size() if authored_singer < 0 else 0):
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
	check(singer in pack_ids() and pack_ids().size() <= 3, "U inside the song screen recruits the bonded creature (pack %s)" % str(pack_ids()))
	check(not sui.duel.want, "the song screen closed")
	finish()

# QA-2: the situation of note 155726 made at the current version: a song duel (a bot answers the creature's phrase) until it bonds. A song bond waits outside the pack for U.
var _pressed := {}
func bot_step() -> void:
	var s: Dictionary = stage.cur.get("song", {})
	if s.is_empty() or str(s.get("phase", "idle")) not in ["countin", "answer"]:
		return
	var now: float = float(s.now_ms) + float(stage.alpha()) * 100.0
	var lanes: Array = s.lanes
	var at: Array = s.at_ms
	for k in lanes.size():
		var kk := "%d:%d" % [int(s.phrase), k]
		if _pressed.has(kk) or now < float(at[k]) + 10.0:
			continue
		_pressed[kk] = true
		sui.duel.press_lane(int(lanes[k]))

func author_bond() -> void:
	sui.ui.onboarding.enabled = false
	var id := -1
	for i in range(1, stage.cur.entities.size()):
		if int(stage.cur.entities[i].species) == 1 and not bool(stage.cur.entities[i].dead):
			id = i
			break
	if not check(id > 0, "authored: the world has a species 1 creature to sing with"):
		return
	# the hatch gives three siblings and the pack holds three: make room first (U on a pack member disbands it), as the owner had in the note
	var siblings := pack_ids()
	if siblings.size() >= 3:
		sui._send({"verb": 22, "target": int(siblings[siblings.size() - 1])}, "disband")
		await ticks(6)
	check(pack_ids().size() < 3, "authored: the pack has room (%s)" % str(pack_ids()))
	var fwd: Vector3 = -island.camera.global_transform.basis.z
	fwd.y = 0.0
	var p: Vector3 = island.player_pos + fwd.normalized() * 15.0
	stage.debug_now({"op": 1, "id": id, "x": p.x, "z": p.z})
	await ticks(6)
	sui.arm_verb(&"befriend")
	var t_end := Time.get_ticks_msec() + 420000
	while Time.get_ticks_msec() < t_end and not bool(stage.cur.entities[id].get("bonded", false)):
		await process_frame
		bot_step()
	authored_singer = id
	check(bool(stage.cur.entities[id].get("bonded", false)), "authored: the song bonded the creature (trust %d)" % int(stage.cur.entities[id].get("trust", 0)))
	await ticks(20)
	print("authored: duel.want ", sui.duel.want, " pack ", pack_ids())
