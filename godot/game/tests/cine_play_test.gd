extends "res://game/tests/goals_test.gd"
# The films in play as a player gets them: a new game from the start screen, nobody calls play(). They come by themselves and in order; no tick passes and nothing is saved while one
# plays; Esc ends a film and opens no pause screen; the thief stands where the opening left it; closing the window in the middle of the giant's film loses nothing.
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_play_test.gd -- seed=1 [mode=play|esc|none]
const Scenario := preload("res://devtools/scenario.gd")
const Shots := preload("res://game/stage/cine/cine_shots.gd")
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
		"cinematics": mode != "none", "cinematics_in_tests": true}, true)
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
	if mode == "none":                       # no film at all (switched off): the world starts the same
		await until_ms(func(): return not island.hosts[0].has_meta(&"hatch_hold"), 120000)
		_faces_thief()
		check(cine.log.is_empty() and cine.playing == "", "no film played")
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
		last = {"thief": cine.scene.cast.thief.host.global_position, "yaw": cine.scene.cast.thief.host.rotation.y, "size": cine.scene.cast.thief.host.scale.y, "me": island.hosts[0].global_position, "me_yaw": island.hosts[0].global_rotation.y,
			"egg": cine.scene.cast.thief.egg.global_position, "id": cine.scene._thief, "shot": cine._shot}
	if cine.scene != null and cine.phase in ["play", "leave"] and cine._shot >= 0:
		film.cast = {}
		for who in Shots.LIST[cine.playing].shots[cine._shot].get("walk", {}):
			var h: Node3D = cine.scene.cast[who].host
			film.cast[who] = [h.global_position, h.global_rotation.y, h]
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
	var cast: Dictionary = film.get("cast", {})
	film = {}
	if id != "opening" and not skipped:      # the opening has its own (_hand_over): it alone eases into play, the others end with the eyelid shut
		_after_lid(id, cast)

## The other films end behind a shut eyelid, so their last picture may stand elsewhere. What must hold is the first picture of play: every body is where the world has it when the eyelid
## starts to open, and does not move in the pictures after it (the world is held still for them).
func _after_lid(id: String, cast: Dictionary) -> void:
	var speed: float = game.stage.timescale
	game.stage.timescale = 0.0
	while cine.playing != "" or cine.bars.open <= 0.001:
		await process_frame
		if cine.playing != "":               # another film follows at once behind the same eyelid
			game.stage.timescale = speed
			print("lid %s: %s follows behind the same eyelid" % [id, cine.playing])
			return
	var drawn := {}
	for i in island.hosts:
		drawn[i] = [island.hosts[i].global_position, island.hosts[i].global_rotation.y]
	var far := 0.0
	var off := 0.0
	var ents: Array = game.stage.cur.entities
	for i in drawn:
		if i < ents.size() and island.hosts[i].visible:
			var e: Dictionary = ents[i]
			far = maxf(far, Vector2(drawn[i][0].x - float(e.x), drawn[i][0].z - float(e.z)).length() - (0.0 if game.stage.prev.is_empty() else Vector2(float(e.x) - float(game.stage.prev.entities[i].x), float(e.z) - float(game.stage.prev.entities[i].z)).length()))
	await frames(10)
	var late := 0.0
	for i in drawn:
		if island.hosts.has(i) and island.hosts[i].visible:
			late = maxf(late, island.hosts[i].global_position.distance_to(drawn[i][0]))
			off = maxf(off, absf(angle_difference(island.hosts[i].global_rotation.y, drawn[i][1])))
	for who in cast:
		if is_instance_valid(cast[who][2]) and cast[who][2] == island.hosts[0] or who == "player":
			print("lid %s: %s in the film's last picture and in play %.2f m and %.0f degrees apart, behind the shut eyelid" % [id, who, island.hosts[0].global_position.distance_to(cast[who][0]), rad_to_deg(absf(angle_difference(island.hosts[0].global_rotation.y, cast[who][1])))])
		else:
			print("lid %s: %s was in the film's last picture as the film's own body" % [id, who])
	print("lid %s: first picture of play: bodies at most %.3f m from where the world has them; in the 10 pictures after it they move %.3f m and turn %.1f degrees with the world still" % [id, maxf(far, 0.0), late, rad_to_deg(off)])
	check(far < HAND_M and late < HAND_M and off < TURN, "%s: every body is in its place when the eyelid opens" % id)
	game.stage.timescale = speed

## One moment: the thief, its egg and the player are in play where the film's last picture had them. After Esc the film was cut short: only what play shows is asked.
func _hand_over() -> void:
	_faces_thief()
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
		var turned: float = absf(angle_difference(atan2(float(me().fx), float(me().fz)), last.me_yaw))      # against the world: the body on screen is still the film's in this frame
		check(island.hosts[0].global_position.distance_to(last.me) < HAND_M and turned < TURN, "the player too, turned the same way (%.3f rad apart)" % turned)
		check(island._carried.global_position.distance_to(last.egg) < HAND_M + 0.3 * tick(), "and the egg")

const EggTask := preload("res://game/stage/egg_task.gd")

## A263.2: the world opens with the player looking at the thief, film or no film. After a few ticks the thief has walked: 10 degrees then (0.4 s at 2.6 m/s, 14 m away, is 4).
func _faces_thief() -> void:
	var e: Dictionary = ent(int(EggTask.carrier(state(), Guide.nest(state(), "raider"))))
	var off := absf(rad_to_deg(Vector2(float(me().fx), float(me().fz)).angle_to(Vector2(float(e.x) - float(me().x), float(e.z) - float(me().z)))))
	check(off < (1.0 if tick() == 0 else 10.0), "mode %s: the player looks at the thief at tick %d (%.2f degrees off)" % [mode, tick(), off])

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
