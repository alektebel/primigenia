extends SceneTree
# M0 test runner: godot --headless --path godot --script res://game/tests/run_m0_tests.gd
# Each test script exposes `func run(t)`, where t offers check()/eq()/exec().

const TESTS := [
	"res://game/tests/test_canon_builds.gd",
	"res://game/tests/test_first_loop_valley.gd",
	"res://game/tests/test_first_loop.gd",
	"res://game/tests/test_pack_everywhere.gd",
	"res://game/tests/test_terrain.gd",
	"res://game/tests/test_world.gd",
	"res://game/tests/test_field.gd",
	"res://game/tests/test_project.gd",
	"res://game/tests/test_ground.gd",
	"res://game/tests/test_look.gd",
	"res://game/tests/test_lod.gd",
	"res://game/tests/test_water.gd",
	"res://game/tests/test_grass.gd",
	"res://game/tests/test_flora.gd",
	"res://game/tests/test_paint_tree.gd",
	"res://game/tests/test_paint_forest.gd",
	"res://game/tests/test_night_light.gd",
	"res://game/tests/test_radial_fauna.gd",
	"res://game/tests/test_fliers.gd",
	"res://game/tests/test_profile.gd",
	"res://game/tests/test_session.gd",
	"res://game/tests/test_input.gd",
	"res://game/tests/test_runfall.gd",
	"res://game/tests/test_interp.gd",
	"res://game/tests/test_camera.gd",
	"res://game/tests/test_actors.gd",
	"res://game/tests/test_cache.gd",
	"res://game/tests/test_island_climate.gd",
	"res://game/tests/test_ground_marks.gd",
	"res://game/tests/test_visual.gd",
	"res://game/tests/test_photo.gd",
	"res://game/tests/test_secrets.gd",
	"res://game/tests/test_hatchling.gd",
	"res://game/tests/test_flight.gd",
	"res://game/tests/test_plant_gaze.gd",
	"res://game/tests/test_first_quest.gd",
	"res://game/tests/test_alpha_quest.gd","res://game/tests/test_goal_guide.gd",
	"res://game/tests/test_giant_seen.gd",
	"res://game/tests/test_clutch.gd",
	"res://game/tests/test_alpha_notes.gd",
	"res://game/tests/test_verb_target.gd",
	"res://game/tests/test_dig_look.gd",
	"res://game/tests/test_render_tier.gd",
	"res://game/tests/test_valley_look.gd",
	"res://game/tests/test_look_map.gd",
	"res://game/tests/pointer_fight_test.gd",
]

var checks := 0
var failures := 0
var current := ""
var shared := {}  # data handed from one test to the next

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s] %s" % [current, what])
	return ok

func eq(a, b, what: String) -> bool:
	var ok: bool = (a == b)
	return check(ok, "%s (got %s, expected %s)" % [what, str(a).left(80), str(b).left(80)])

func build_path(name: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../build/" + name).simplify_path()

func exec(path: String, args: Array) -> Dictionary:
	var out: Array = []
	var rc := OS.execute(path, PackedStringArray(args), out, true)
	return {"rc": rc, "out": "" if out.is_empty() else str(out[0])}

func _initialize() -> void:
	for cls in ["CporeTerrain", "CporeWorld"]:
		if not ClassDB.class_exists(cls):
			printerr("FATAL: GDExtension class %s is missing. Run `make godot` first (it seeds .godot/extension_list.cfg)." % cls)
			quit(2)
			return
	var only := ""   # `-- only=test_cache` runs the tests whose file name contains the text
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
		script.new().run(self)
		print("  %s done in %d ms" % [current, Time.get_ticks_msec() - started])
	print("M0 tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
