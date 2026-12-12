extends SceneTree
# pointer-calm (A238) E-key repro: load a note's scenario (the fossil prompt of note b90a05), press E through the real input pipeline, report whether the inspect started.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/pointer_e_run.gd -- scenario=<path> [pointer=1|0] [move=<m>]
const Scenario := preload("res://devtools/scenario.gd")
var game
var isl

func say(s: String) -> void:
	print("EKEY " + s)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func press_e() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path := ""
	var pointer := true
	var ticks := 40
	var arena := false
	var attack := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("scenario="):
			path = a.substr(9)
		elif a == "arena=1":
			arena = true
		elif a == "attack=1":
			attack = true
		elif a.begins_with("pointer="):
			pointer = a.substr(8) == "1"
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.pointer_mode = pointer
	if arena:
		game.pointer_arena = true
		game.pointer_arena_foes = 3
		game.pointer_arena_raid = true
		game.pointer_arena_friends = 2
		game.settings.first_loop = true
		game.settings.island = "greybox"
	else:
		var parsed := Scenario.read(path)
		if not parsed.ok:
			say("FAIL scenario " + str(parsed.error))
			quit(1)
			return
		game.pending_scenario = parsed
		game.settings.seed = int(parsed.dict.get("island", {}).get("seed", 1))
	game.enter_island("pointer" if arena else "")
	var waited := 0
	while waited < 6000:
		await process_frame
		waited += 1
		isl = current_scene
		if isl != null and isl.get("stage_ui") != null and isl.get("stage") != null and not isl.stage.cur.is_empty() and isl.hosts.has(0) and isl.camera != null:
			break
	if isl == null or isl.get("stage_ui") == null:
		say("FAIL island never came up")
		quit(1)
		return
	await frames(30)
	if arena:
		var n0: Dictionary = isl.stage.cur.parts.nodes[0]
		isl.stage.debug_now({"op": 1, "id": 0, "x": float(n0.x) + 0.5, "z": float(n0.z)})
		await frames(40)
	if attack:
		isl.stage_ui.ui.set_mode(isl.stage_ui.Modes.ATTACK)
		await frames(5)
	var st: Dictionary = isl.stage.cur
	say("inspecting %d ticks %d" % [int(st.parts.inspecting), int(st.parts.inspect_ticks)])
	say("pointer=%s tick %d active %d mode %s pos (%.1f, %.1f) paused=%s" % [str(pointer), int(st.tick), int(st.active), str(isl.stage_ui.ui.mode), float(st.entities[0].x), float(st.entities[0].z), str(isl.stage.paused)])
	var best := -1
	var bd := 1e9
	for n in st.get("parts", {}).get("nodes", []):
		var d := Vector2(float(st.entities[0].x) - float(n.x), float(st.entities[0].z) - float(n.z)).length()
		say("part node %d kind %d clue '%s' inspected %s dist %.2f" % [int(n.id), int(n.kind), str(n.get("clue", "")), str(n.get("inspected", false)), d])
		if d < bd:
			bd = d
			best = int(n.id)
	for it in st.get("shards", {}).get("items", []):
		say("shard %d found %s dist %.2f" % [int(it.id), str(it.found), Vector2(float(st.entities[0].x) - float(it.x), float(st.entities[0].z) - float(it.z)).length()])
	await press_e()
	await frames(5)
	say("after E: inspecting %d (nearest node %d at %.2f m)" % [int(isl.stage.cur.parts.inspecting), best, bd])
	var t0 := int(isl.stage.cur.tick)
	var seen := false
	while int(isl.stage.cur.tick) - t0 < ticks:
		await process_frame
		if int(isl.stage.cur.parts.inspecting) != 0:
			seen = true
	var done := false
	for n in isl.stage.cur.parts.nodes:
		if int(n.id) == best:
			done = bool(n.get("inspected", false))
	say("RESULT inspect_started=%s inspected=%s" % [str(seen), str(done)])
	quit(0)
