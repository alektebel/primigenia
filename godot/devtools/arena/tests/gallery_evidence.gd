extends SceneTree
# Attack gallery and grid evidence (CR-0, software GL): a sheet of gallery cards (a built move, a stand-in, a not-built one, run b) and of grid cells (a real cell, a stand-in cell,
# a flagged one). Labels go to a throw-away file, never to docs/evidence.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/gallery_evidence.gd -- <out dir>
# Writes gallery_sheet.jpg and grid_sheet.jpg.

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
var Scene = null
const TW := 640
const TH := 360

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _grab(sc) -> Image:
	sc._process(0.0)
	sc._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return img

func _still(sc, ticks: int) -> Image:
	sc.session.stage.paused = true
	for k in ticks:
		sc.session.stage.step_ticks(1)
		for f in 3:
			sc._process(0.1 / 3.0)
	return await _grab(sc)

func _sheet(shots: Array, path: String) -> void:
	var cols := 2
	var rows := (shots.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(path, 0.85)

func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		out = a
	if out == "":
		out = ProjectSettings.globalize_path("res://").path_join("../docs/evidence/combat-grid").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	MatrixData.labels_path_override = "user://gallery-evidence-labels.json"
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.matrix_open("gallery")
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	await process_frame
	var shots: Array = []
	var picks := [["ag_bite", 0, true], ["ag_spit", 1, true], ["ag_flamethrower", 0, true], ["ag_frost_breath", 0, false]]
	for p in picks:
		for i in sc.m_list.size():
			if str(sc.m_list[i].id) == p[0]:
				sc.m_variant = int(p[1])
				sc.m_watch = bool(p[2])
				sc.matrix_load(i)
				shots.append(await _still(sc, 45))
				print("  gallery: ", p[0])
	_sheet(shots, out.path_join("gallery_sheet.jpg"))
	sc.m_watch = false
	sc.m_variant = 0
	sc.matrix_switch_list("grid")
	shots = []
	var cells := [["flame", "babosa"], ["acid_spray", "espinodo"], ["spit_jet", "rondo"], ["pounce", "babosa"]]
	for c in cells:
		var at := MatrixData.grid_index(sc.m_list, c[0], c[1])
		sc.m_watch = true
		sc.matrix_load(at)
		shots.append(await _still(sc, 60))
		print("  grid: ", sc.m_list[at].id)
	_sheet(shots, out.path_join("grid_sheet.jpg"))
	quit(0)
