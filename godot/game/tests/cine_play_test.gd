extends "res://game/tests/goals_test.gd"
# The films in play as a player gets them: a new game from the start screen, nobody calls play(). They come by themselves and in order; no tick passes and nothing is saved while one
# plays; Esc ends a film and opens no pause screen; the thief stands where the opening left it; closing the window in the middle of the giant's film loses nothing.
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_play_test.gd -- seed=1 [mode=play|esc]
const Scenario := preload("res://devtools/scenario.gd")
const SaveSlot := preload("res://game/stage/save_slot.gd")
const FILMS := ["opening", "first_friend", "evolve", "giant", "beyond"]
const HAND_M := 0.15                  # m the thief may be from where the film left it (0.046 measured on the branch) and the player: STARTING VALUE
const TURN := 0.05                    # rad, the same
var mode := "play"
var cine
var order: Array = []
var last := {}                        # the last picture of the opening
var film := {}                        # the film that plays: id, tick, hash, saves
var esc := false
var quit_done := false

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
	wall_limit_s = 3000.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	Scenario.save_dir = OS.get_user_data_dir().path_join("cine-play-%s-%d" % [mode, seed_n])
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	for f in DirAccess.get_files_at(Scenario.save_dir):
		DirAccess.remove_absolute(Scenario.save_dir.path_join(f))
	game.persist_settings = false
	game.settings.merge({"seed": seed_n, "first_loop": true, "wild": true, "herds": true, "quality": "low", "language": "es", "onboarding": 0, "grass": 0, "skip_opening": true,
		"cinematics": true, "cinematics_in_tests": true}, true)
	bare = true
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	await frames(5)
	game.island_ready.connect(_on_island, CONNECT_ONE_SHOT)
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd") and cine != null, 240000), "a new game starts"):
		return _finish()
	check(await until(func(): return cine.playing == "opening", 60), "the opening comes by itself")
	check(is_instance_valid(game.veil) or cine.curtain == null or cine._shot >= -1, "behind the loading screen")
	check(await until(func(): return not cine.busy(), 1500), "and ends")
	check(tick() <= (0 if mode == "play" else 6), "the first tick comes after it (tick %d)" % tick())      # after a skip the world goes on behind the eyelid: LID_OPEN + DARK
	_hand_over()
	game.stage.timescale = 8.0
	_keys_up()
	await _play()
	check(ui.end_card.open, "the end card comes after the films (tick %d)" % tick())
	var played: Array = order.map(func(r): return r.id)
	var wanted := FILMS.filter(func(id): return id in played)
	check(played.filter(func(id): return id != "egg") == FILMS, "every film once and in order: %s" % [played])
	check(wanted.size() == FILMS.size(), "none is missing")
	check(quit_done == (mode == "play"), "the window was closed in the middle of the giant's film")
	check(cine.accents.all(func(r): return cine.log.all(func(l): return l.id != r.id)), "the mound and the bite are a nudge, not a film: %s" % [cine.accents])
	for r in order:
		print("film %s tick %d, %.1f s, skipped %s" % [r.id, r.tick, r.seconds, r.skipped])
	if mode == "play":
		await _resume_giant()
	_finish()

func _on_island() -> void:
	island = current_scene
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	cine = island.cine
	cine.started.connect(_started)
	cine.finished.connect(_ended)
	process_frame.connect(_look)

func _started(id: String) -> void:
	film = {"id": id, "tick": int(game.stage.world.state().tick), "hash": str(game.stage.world.state().hash), "saves": island.autosave.saves}
	esc = false

func _look() -> void:
	if film.is_empty() or cine.playing == "":
		return
	if cine.playing == "opening" and cine.scene != null and cine.scene.cast.has("thief"):
		last = {"thief": cine.scene.cast.thief.host.global_position, "yaw": cine.scene.cast.thief.host.rotation.y, "size": cine.scene.cast.thief.host.scale.y, "me": island.hosts[0].global_position,
			"egg": cine.scene.cast.thief.egg.global_position, "id": cine.scene._thief, "shot": cine._shot}
	if cine.playing == "giant" and cine._shot >= 1 and not quit_done:
		quit_done = true
		_close_window()
	if mode == "esc" and not esc and cine.t > 0.8:
		esc = true
		_key(KEY_ESCAPE)

func _ended(id: String, skipped: bool) -> void:
	order.append({"id": id, "tick": film.tick, "seconds": cine.t, "skipped": skipped})
	var st: Dictionary = game.stage.world.state()
	check(int(st.tick) == int(film.tick) and str(st.hash) == str(film.hash), "%s: no tick passed" % id)
	check(island.autosave.saves == int(film.saves) + (1 if id == "giant" and quit_done else 0), "%s: nothing was saved while it played (but on closing the window)" % id)
	check(skipped == (mode == "esc"), "%s: %s" % [id, "Esc ended it" if mode == "esc" else "it was seen to its end"])
	check(not ui.paused and not ui.pause_screen.open, "%s: no pause screen" % id)
	check(island.chase_enabled and island.is_processing() and ui.visible and island.camera.fov == cine._real.fov, "%s: the player has the camera, the lens and the screen again" % id)
	film = {}

## One moment: the thief, its egg and the player are in play where the film's last picture had them. After Esc the film was cut short: only what play shows is asked.
func _hand_over() -> void:
	var id := int(EggTask.carrier(state(), Guide.nest(state(), "raider")))
	check(id > 0 and island.hosts.has(id), "the egg is stolen already: raider %d has it" % id)
	if id <= 0:
		return
	var h = island.hosts[id]
	check(h.visible and island._carried != null and island._carried.visible, "the thief and the egg in its tusks are in the picture (thief %s, egg %s)" % [h.visible, island._carried != null and island._carried.visible])
	print("hand over: thief %.3f m and %.3f rad apart, size %.3f and %.3f, player %.3f m, egg %.3f m (tick %d)" % [h.global_position.distance_to(last.thief), absf(angle_difference(h.rotation.y, last.yaw)), h.scale.y, last.size,
		island.hosts[0].global_position.distance_to(last.me), island._carried.global_position.distance_to(last.egg), tick()])
	if mode == "play":
		check(int(last.id) == id, "it is the same thief")
		check(h.global_position.distance_to(last.thief) < HAND_M + 0.3 * tick() and absf(angle_difference(h.rotation.y, last.yaw)) < TURN + 0.1 * tick() and absf(h.scale.y - last.size) < 0.01, "in the same place, turned the same way, as big")
		check(island.hosts[0].global_position.distance_to(last.me) < HAND_M, "the player too")
		check(island._carried.global_position.distance_to(last.egg) < HAND_M + 0.3 * tick(), "and the egg")

const EggTask := preload("res://game/stage/egg_task.gd")

## What closing the window writes in the middle of a film: the world as it is, not the picture.
func _close_window() -> void:
	check(game.save_before_quit() == "", "closing the window in the giant's film saves")
	var kept: Dictionary = Scenario.read(SaveSlot.path())
	check(str(kept.dict.hash) == str(film.hash) and int(kept.dict.tick) == int(film.tick), "the file holds the world of tick %d" % int(film.tick))
	check(kept.dict.cine.has("giant") and kept.dict.cine.has("opening"), "and the films that were seen: %s" % [kept.dict.cine])
	DirAccess.copy_absolute(SaveSlot.path(), Scenario.save_dir.path_join("film.keep"))

## Continue with that file: no film again, the end card.
func _resume_giant() -> void:
	var file := SaveSlot.path()
	ui.end_card.keep()
	DirAccess.copy_absolute(Scenario.save_dir.path_join("film.keep"), file)
	var n: int = order.size()
	check(island.load_scenario(Scenario.read(file)) == "", "the file of the closed window loads")
	game.stage.paused = false
	game.stage.timescale = 1.0
	check(await until(func(): return ui.end_card.open, 2400), "Continue goes to the end card")
	check(order.size() == n, "and shows no film twice")

func _quit_if_frozen() -> void:
	if not cine.busy():
		super._quit_if_frozen()

func _watch_guidance(_s: Dictionary) -> void:
	pass
