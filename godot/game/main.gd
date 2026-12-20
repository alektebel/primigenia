extends Node
# Boot: the stage menu opens at once; the island terrain is loaded only when Criatura is chosen (main_menu.gd).
# `--play`, `--agent` or a scenario skip the menu: terrain cache hit goes straight to the island, a miss shows the loading screen.

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const LoadingScene := preload("res://game/loading/loading_screen.tscn")
const Scenario := preload("res://devtools/scenario.gd")
const CliArgs := preload("res://devtools/cli_args.gd")
const ShipCheck := preload("res://game/ship_check.gd")
const StageSetup := preload("res://game/stage/stage_setup.gd")

# `--scenario <name>` (or --scenario=<name>) after "--": a scenario under res://scenarios/, user://scenarios/, or a path.
func _scenario_arg() -> String:
	var args := CliArgs.user_args()
	for i in args.size():
		if args[i] == "--scenario" and i + 1 < args.size():
			return args[i + 1]
		if args[i].begins_with("--scenario="):
			return args[i].substr(11)
	return ""

func _skips_menu() -> bool:
	var args := CliArgs.user_args()
	if "--menu" in args:
		return false
	return "--play" in args or "--fast" in args or (Dev.fast_playtest != null and Dev.fast_playtest.pending_beat != "") or "--agent" in args or not Game.pending_scenario.is_empty()

func _next() -> void:
	Game.goto_island()

func _ready() -> void:
	# `--ship-check` after "--": the build determinism self-check (SHIP-1), prints one SHIP_CHECK line and quits.
	if "--ship-check" in CliArgs.user_args():
		get_tree().quit(ShipCheck.run())
		return
	# `--cell` after "--": straight into the cell stage, no terrain (tests and evidence).
	if "--cell" in CliArgs.user_args():
		Game.goto_cell.call_deferred()
		return
	# `--island=<greybox|star|draft>` and `--flyover` after "--" (ISL-B, dev builds only: a release export drops both, see cli_args.gd).
	# `--island=draft --flyover` loads the draft Primigenia island with nothing living on it and a free camera (WASD, mouse, Shift fast).
	# Neither flag ever writes the saved settings. Without `--flyover`, `--island=draft` is a normal new game on the draft (unsupported, dev only).
	for a in CliArgs.user_args():
		if a.begins_with("--island="):
			var choice := a.substr(9)
			if choice in ["greybox", "star", "draft"]:
				Game.persist_settings = false
				Game.settings.island = choice
	if "--flyover" in CliArgs.user_args():
		Game.persist_settings = false
		Game.flyover = true
		Game.pending_scenario = {}
		if str(Game.settings.get("island", "")) != "draft" and str(Game.settings.get("island", "")) != "greybox":
			Game.settings.island = "draft"
		Game.settings.first_loop = false
		Game.settings.wild = false
		Game.settings.herds = false
		Game.settings.secrets = false
		Game.island_ready.connect(_install_flyover, CONNECT_ONE_SHOT)
		Game.enter_island("flyover")
		return
	# `--pointer` after "--": pointer mode (A232) in the new game; `--arena=pointer`: the starter against one Espinodo, pointer mode on (the real island, no menu)
	if "--pointer" in CliArgs.user_args():
		Game.pointer_mode = true
	# `--duel` after "--": the old face-off duel for this launch (ALPHA-1), whatever Game.POINTER_DEFAULT says
	if "--duel" in CliArgs.user_args():
		Game.pointer_mode = false
	for a in CliArgs.user_args():
		if a == "--arena=pointer" or a.begins_with("--arena=pointer:"):
			Game.pointer_mode = true
			Game.pointer_arena = true
			var arena := StageSetup.parse_arena(a)
			Game.pointer_arena_foes = int(arena.foes)
			Game.pointer_arena_friends = int(arena.friends)
			Game.pointer_arena_raid = bool(arena.raid)
			Game.pending_scenario = {}        # the arena is always a fresh world: no loaded scenario or save decides its flag or its foes
			Game.settings.first_loop = true
			Game.settings.island = "greybox"
			Game.enter_island()
			return
	# `--arena=fight|song` after "--": the loop lab (devtools/arena), straight from the command line
	for a in CliArgs.user_args():
		if a.begins_with("--arena="):
			Game.goto_arena.call_deferred(a.substr(8))
			return
	# `--blob-lab[=<style>[:<kit>[:<mode>]]]` after "--": the blob lab (lab/blobs), a grey-box fight-style lab (GDScript only)
	for a in CliArgs.user_args():
		if a == "--blob-lab" or a.begins_with("--blob-lab="):
			get_tree().change_scene_to_file.call_deferred("res://lab/blobs/blob_lab.tscn")
			return
	# `--zoo-case=<body>:<course>` after "--": live replay of one movement-eval case (devtools/zoo/motion_replay.gd)
	for a in CliArgs.user_args():
		if a.begins_with("--zoo-case="):
			get_tree().change_scene_to_file.call_deferred("res://devtools/zoo/motion_replay.tscn")
			return
	# `--label[=fight|all|pairs]` after "--": the owner labels movement clips good or off (devtools/zoo/label_mode.gd, A224)
	for a in CliArgs.user_args():
		if a == "--label" or a.begins_with("--label="):
			get_tree().change_scene_to_file.call_deferred("res://devtools/zoo/label_mode.tscn")
			return
	var sc_name := _scenario_arg()
	if "--fast" in CliArgs.user_args() and sc_name == "":
		Game.settings.first_loop = true
		Game.settings.island = "greybox"
	if sc_name != "":
		var parsed := Scenario.read(sc_name)
		if not parsed.ok:
			Game.startup_error = parsed.error
			push_error(parsed.error)
			printerr("SCENARIO_ERROR " + parsed.error)
			get_tree().quit(1)
			return
		if parsed.has("alpha_beat"):
			if Dev.fast_playtest == null:
				push_error("alpha scenarios require dev tools")
				get_tree().quit(1)
				return
			Game.settings.first_loop = true
			Game.settings.island = "greybox"
			Dev.fast_playtest.pending_beat = parsed.alpha_beat
		else:
			Game.pending_scenario = parsed
		var isl: Dictionary = parsed.dict.get("island", {})
		if isl.has("seed"):
			Game.settings.seed = int(isl.seed)
	if not _skips_menu():
		Game.goto_menu.call_deferred()
		return
	Game.enter_island()       # the terrain cache or generation and the island build, under the one loading screen

## ISL-B: the island is built; put the free camera in it (the scene change may land a frame later than the signal).
func _install_flyover() -> void:
	for i in 10:
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("kit_nodes"):
			preload("res://devtools/fly_camera.gd").install(scene, Game)
			return
		await get_tree().process_frame
	push_warning("flyover: the island scene never became current")
