extends SceneTree
# DT0 test runner: godot --headless --fixed-fps 60 --path godot --script res://devtools/tests/run_devtools_tests.gd
# Each test script exposes `func run(t)`; t offers check()/eq()/exec() (same shape as game/tests/run_m0_tests.gd).
# Tests that need the autoloads (Game, Dev) get them from the tree root: the runner is a SceneTree script, so
# autoloads are present as nodes under root.

const TESTS := [
	"res://devtools/tests/test_inputmap.gd",
	"res://devtools/tests/test_legend.gd",
	"res://devtools/tests/test_time.gd",
	"res://devtools/tests/test_dev_speed.gd",
	"res://devtools/tests/test_console.gd",
	"res://devtools/tests/test_scenario.gd",
	"res://devtools/tests/test_sites.gd",
	"res://devtools/tests/test_tuning.gd",
	"res://devtools/tests/test_options.gd",
	"res://devtools/tests/test_notes.gd",
	"res://devtools/tests/test_note_card.gd",
	"res://devtools/tests/test_questions.gd",
	"res://devtools/tests/test_feedback.gd",
	"res://devtools/tests/test_curated.gd",
	"res://devtools/tests/test_zoo.gd",
	"res://devtools/tests/test_dig_joints.gd",
	"res://devtools/tests/test_loco_score.gd",
	"res://devtools/tests/test_motion_eval.gd",
	"res://devtools/tests/test_label.gd",
	"res://devtools/tests/test_loop.gd",
	"res://devtools/tests/test_ring.gd",
	"res://devtools/tests/test_ring_scene.gd",
	"res://devtools/tests/test_multifight.gd",
	"res://devtools/tests/test_info_card.gd",
	"res://devtools/tests/test_song_world.gd",
	"res://lab/blobs/tests/test_blob_lab.gd",
	"res://lab/blobs/tests/test_blob_lab_modes.gd",
	"res://lab/blobs/tests/test_blob_bonds.gd",
	"res://lab/blobs/tests/test_blob_lab_merged.gd",
	"res://lab/blobs/tests/test_blob_lab_experiences.gd",
	"res://lab/blobs/tests/test_blob_lab_pointer.gd",
	"res://lab/blobs/tests/test_blob_lab_impact.gd",
	"res://lab/blobs/tests/test_blob_lab_scenarios.gd",
	"res://lab/blobs/tests/test_blob_lab_move_dash.gd",
	"res://lab/blobs/tests/test_blob_lab_befriend.gd",
	"res://lab/blobs/tests/test_blob_lab_titan_angry.gd",
	"res://devtools/arena/tests/test_arena.gd",
	"res://devtools/arena/tests/test_matrix.gd",
	"res://devtools/arena/tests/test_gallery.gd",
	"res://devtools/arena/tests/test_rules.gd",
	"res://devtools/arena/tests/test_beats.gd",
]

var checks := 0
var failures := 0
var current := ""
var shared := {}

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s] %s" % [current, what])
	return ok

func eq(a, b, what: String) -> bool:
	return check(a == b, "%s (got %s, expected %s)" % [what, str(a).left(120), str(b).left(120)])

func build_path(name: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../build/" + name).simplify_path()

func exec(path: String, args: Array) -> Dictionary:
	var out: Array = []
	var rc := OS.execute(path, PackedStringArray(args), out, true)
	return {"rc": rc, "out": "" if out.is_empty() else str(out[0])}

func _initialize() -> void:
	for cls in ["CporeTerrain", "CporeWorld"]:
		if not ClassDB.class_exists(cls):
			printerr("FATAL: GDExtension class %s is missing. Run `make godot` first." % cls)
			quit(2)
			return
	_run_all.call_deferred()

func _run_all() -> void:
	var only := ""      # `-- only=test_ring` runs the one test whose file name contains it
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for path in TESTS:
		if only != "" and not path.contains(only):
			continue
		current = path.get_file()
		var script = load(path)
		if script == null or not script.can_instantiate():
			check(false, "cannot load " + path)
			continue
		var started := Time.get_ticks_msec()
		await script.new().run(self)                # a test may await (test_dig_joints waits one frame for the rigs); a plain one returns at once
		print("  %s done in %d ms" % [current, Time.get_ticks_msec() - started])
	print("devtools tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
