extends SceneTree
# Fight matrix evidence (LL-2, software GL): the result card, the A/B prompt, and a sheet of 8 scenarios with their STAND-IN marks.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/matrix_evidence.gd -- <out dir>
# Writes card.jpg, ab.jpg and matrix_sheet.jpg. Labels go to a throw-away file, never to docs/evidence.

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
var Scene = null
const TW := 640
const TH := 360

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _grab(sc, scale := true) -> Image:
	sc._process(0.0)
	sc._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if scale:
		img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return img

func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		out = a
	if out == "":
		out = ProjectSettings.globalize_path("res://").path_join("../docs/evidence/fight-matrix").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	MatrixData.labels_path_override = "user://matrix-evidence-labels.json"
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.matrix_open()
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	await process_frame
	sc.session.stage.paused = true
	# 8 scenarios: the first stand-ins and fights, then a social one
	var picks: Array = []
	var want_social := 2
	for i in sc.m_list.size():
		var s: Dictionary = sc.m_list[i]
		if str(s.kind) == "social":
			if want_social > 0:
				picks.append(i)
				want_social -= 1
		elif picks.size() < 6 and (picks.size() < 3 or MatrixData.is_standin(s)):
			picks.append(i)
	var shots: Array = []
	for i in picks:
		sc.matrix_load(i)
		sc.session.stage.paused = true
		for k in 6:
			sc.session.stage.step_ticks(1)
			for f in 3:
				sc._process(0.1 / 3.0)
		shots.append(await _grab(sc))
		print("  still: ", sc.matrix_scenario().id)
	var cols := 2
	var rows := (shots.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(out.path_join("matrix_sheet.jpg"), 0.85)
	# the result card on a fight that has run a while
	sc.matrix_load(picks[0])
	sc.session.stage.paused = true
	for k in 30:
		sc.session.stage.step_ticks(1)
		sc._process(0.1)
	sc.handle_key(KEY_ENTER)
	sc.m_questions_dir = ProjectSettings.globalize_path("user://matrix-evidence-q")
	sc.handle_key(KEY_3)
	(await _grab(sc, false)).save_jpg(out.path_join("card.jpg"), 0.88)
	# the A/B prompt
	sc.m_card_open = false
	sc.m_ab_text = {"A": "the foe is down", "B": "you died"}
	sc.m_card_kind = "ab"
	sc.m_card_open = true
	(await _grab(sc, false)).save_jpg(out.path_join("ab.jpg"), 0.88)
	print("wrote ", out)
	quit()
