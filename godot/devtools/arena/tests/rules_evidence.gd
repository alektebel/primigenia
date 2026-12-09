extends SceneTree
# Rule-card evidence (DR-2a, software GL): three stills (a live card with a probe, a differs card, a not_built card) and the mark round trip on the real arena
# code (Y refused on differs / not_built, Y and X write the marks file and print RULE_CHECK). The marks go to <out>/rule_checks.json, labels to a throw-away file.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/rules_evidence.gd -- <out dir>

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const RuleCards := preload("res://devtools/arena/rule_cards.gd")
var Scene = null

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _grab(sc, path: String) -> void:
	sc._process(0.0)
	sc._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.9)

func _ticks(sc, n: int) -> void:
	for k in n:
		sc.session.stage.step_ticks(1)
		for f in 3:
			sc._process(0.1 / 3.0)

func _go(sc, rule: String) -> void:
	for i in sc.r_deck.size():
		if str(sc.r_deck[i].rule) == rule:
			sc.rules_go(i)
			return
	push_error("no card " + rule)

func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	MatrixData.labels_path_override = "user://rules-evidence-labels.json"
	RuleCards.marks_path_override = out.path_join("rule_checks.json")
	if FileAccess.file_exists(RuleCards.marks_path_override):
		DirAccess.remove_absolute(RuleCards.marks_path_override)
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.matrix_open("rules")
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	await process_frame
	# a live card with a probe: A211.14, one lob thrown at the dummy 14 m away
	_go(sc, "A211.14")
	sc.session.stage.paused = true
	var moves := CporeWorld.moves()
	var spit := -1
	for i in moves.size():
		if str(moves[i].name) == "spit":
			spit = i
	sc.session.press_move(spit)
	_ticks(sc, 14)
	print("PROBE spit_gap_m: ", sc.rules.probe_line(sc.r_deck[sc.r_i]))
	await _grab(sc, out.path_join("a211_14_live_probe.jpg"))
	_go(sc, "A211.10")
	_ticks(sc, 3)
	await _grab(sc, out.path_join("a211_10_differs.jpg"))
	_go(sc, "A211.2")
	_ticks(sc, 3)
	await _grab(sc, out.path_join("a211_02_not_built.jpg"))
	# the marks, through the key handler
	var f := func() -> Dictionary:
		var v = JSON.parse_string(FileAccess.get_file_as_string(RuleCards.marks_path_override)) if FileAccess.file_exists(RuleCards.marks_path_override) else {}
		return v if typeof(v) == TYPE_DICTIONARY else {}
	sc.handle_key(KEY_Y)                                     # A211.2 is not_built
	print("Y on A211.2 (not_built) written: ", f.call().has("A211.2"), "   say: ", sc.hint)
	_go(sc, "A211.10")
	sc.handle_key(KEY_Y)
	print("Y on A211.10 (differs) written: ", f.call().has("A211.10"))
	sc.handle_key(KEY_X)
	_go(sc, "A211.14")
	sc.handle_key(KEY_Y)
	_go(sc, "A211.13")
	sc.handle_key(KEY_Y)
	_go(sc, "A211.6")
	sc.handle_key(KEY_Y)
	sc.handle_key(KEY_X)
	print("MARKS ", f.call())
	quit()
