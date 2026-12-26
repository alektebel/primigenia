extends SceneTree
# QA-1: a creature json left in the studio folder (a month-old starter, say) must NOT replace the starter of a new prologue game.
#   old behaviour: Game.player_genome() took the newest studio json whatever its age -> the owner played "Lean runner" instead of e_first.
# Run (isolated user dir):  XDG_DATA_HOME=build/xdg XDG_CONFIG_HOME=build/xdgc godot --headless --audio-driver Dummy --path godot --script res://game/tests/stale_creature_test.gd
var checks := 0
var failures := 0

func check(c: bool, what: String) -> bool:
	checks += 1
	if not c:
		failures += 1
		print("  FAIL ", what)
	return c

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = root.get_node("Game")
	var dir := "user://stale-creature-test"
	DirAccess.make_dir_recursive_absolute(dir)
	var stale := FileAccess.get_file_as_string("res://game/data/starters/b_runner.json")      # the starter of 2026-11-23, its name differs from e_first
	var f := FileAccess.open(dir + "/starter-b-lean-runner.json", FileAccess.WRITE)
	f.store_string(stale)
	f.close()
	game.persist_settings = false
	game.studio_dir = dir
	game.pending_scenario = {}
	var starter: Dictionary = game._read_genome(game.STARTER_FILES[game.STARTER])
	var old: Dictionary = game._read_genome(dir + "/starter-b-lean-runner.json")
	check(not starter.is_empty() and not old.is_empty() and starter.name != old.name, "fixture: the stale json is a different body (%s vs %s)" % [starter.get("name"), old.get("name")])
	game.settings.first_loop = true
	game.explicit_creature = false
	check(game.player_genome().get("name") == starter.name, "prologue new game: the bundled starter, not the stale studio json (%s)" % game.player_genome().get("name"))
	game.explicit_creature = true
	check(game.player_genome().get("name") == old.name, "'Jugar con esta criatura': the studio creature plays")
	game.explicit_creature = false
	game.settings.first_loop = false
	check(game.player_genome().get("name") == old.name, "outside the prologue the studio folder still decides (unchanged)")
	game.settings.first_loop = true
	game.pending_scenario = {"dict": {"genome": old}}
	check(game.player_genome().get("name") == old.name, "a continued save keeps its own genome")
	game.pending_scenario = {}
	DirAccess.remove_absolute(dir + "/starter-b-lean-runner.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	print("stale creature test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
