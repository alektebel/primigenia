extends "res://game/tests/goals_test.gd"
# Save, kill, resume (docs/briefs/save-resume.md). Driven by tools/save_resume/run.py, which gives every process the same dir=, kills the first one with SIGKILL when it prints
# READY and starts the next one.
#   phase=save case=<name>     the bot of goals_test plays from the start screen until the moment of the case; the game saves itself; facts and the hash 100 ticks later go to
#                              facts.json; then the process stands still and waits to be killed
#   phase=resume case=<name>   the start screen, Enter on what has the focus (Continue), the same facts, the same hash 100 ticks later, then the bot plays on to the end card
#   phase=leg leg=<i>          the round trip: starts or continues, plays, and prints READY at a random moment of task i (nothing is saved for the occasion); leg=6 plays to the end
#   phase=resume case=held     saved in a fight; Continue as a player gets it (game/stage/hold.gd): nothing moves before the first press, and which presses do more than start the world
#   phase=cost                 what a save costs
const SaveSlot := preload("res://game/stage/save_slot.gd")
const Hold := preload("res://game/stage/hold.gd")
const EggTask := preload("res://game/stage/egg_task.gd")
const AFTER := 100
const PLAYED_ON := ["chase", "dead", "creator"]      # these go on to the end card; the other cases stop after the comparison (the round trip plays on from everywhere)
const TASK_T := [160, 550, 350, 1100, 260, 250]      # soak 4 medians, ticks, by the number of tasks done
var dir := ""
var phase := "save"
var case_ := ""
var leg := 0
var draw := 0.0
var armed := false
var held := false
var _friend_t := -1
var _started_at := 0

func _args() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"dir": dir = v
			"phase": phase = v
			"case": case_ = v
			"leg": leg = int(v)
			"draw": draw = float(v)
			"order": loop_order = v

func _run() -> void:
	_args()
	wall_limit_s = 3000.0
	TIMESCALE = 8.0                      # one pace from start to end, resumed or not
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	var Scn = load("res://devtools/scenario.gd")
	Scn.save_dir = dir + "/saves"
	game.persist_settings = false
	game.settings.merge({"seed": seed_n, "first_loop": true, "wild": true, "herds": true, "quality": "low", "language": "es", "onboarding": 0, "grass": 0, "skip_opening": true}, true)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	await frames(5)
	var going_on := SaveSlot.exists()
	Hold.in_tests = phase == "resume" and case_ == "held"
	var menu = current_scene
	game.island_ready.connect(_on_island, CONNECT_ONE_SHOT)
	if going_on:
		check(menu.continue_button != null and menu.continue_button.has_focus(), "Continue has the focus")
		if menu.continue_button == null:
			return _finish()
		_key(KEY_ENTER)
	else:
		check(menu.continue_button == null and menu.play_button.has_focus(), "no save: no Continue, Start has the focus")
		menu.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd"), 240000), "the game starts"):
		return _finish()
	if phase == "resume" and case_ == "held":
		await _held()
		return _finish()
	check(island.hold == null, "nobody is at the keyboard: the world does not wait")
	if phase == "resume":
		await _compare()
	_started_at = tick()
	game.stage.timescale = 8.0
	_keys_up()
	if phase == "cost":
		await _cost()
		return
	if phase == "leg":
		print("LEG %d begins tick=%d done=%s" % [leg, tick(), str(fq.quest.done_at.keys())])
	fq.giant_seen.connect(func() -> void: print("GIANT tick %d timescale %s dna %d" % [tick(), game.stage.timescale, int(state().social.dna_total)]))
	fq.first_friend.connect(func(_f: int, _l: int, _h: int) -> void: _friend_t = tick())
	process_frame.connect(_look)
	armed = phase != "resume"
	if phase == "resume" and not case_ in PLAYED_ON:
		return _finish()
	await _play()
	await frames(5)
	if phase == "save" and case_ == "endcard":
		return
	if phase == "save" and case_ == "free":
		ui.end_card.keep()
		await ticks(20)
		_hold()
		return
	if armed and phase != "leg":
		check(false, "the moment of case %s never came" % case_)
	print("AT THE END tick %d timescale %s dna %d" % [tick(), game.stage.timescale, int(state().social.dna_total)])
	print("END " + JSON.stringify({"seed": seed_n, "order": loop_order, "end": tick(), "card": ui.end_card.open, "done": fq.quest.done_at, "eggs": int(state().parts.eggs),
		"pack": state().pack.map(func(m): return int(m.id)), "dna": int(state().social.dna_total), "lost": lineage_over(state().parts), "played_s": snappedf(fq.played_s, 0.1), "minutes": fq._minutes()}))
	check(ui.end_card.open and fq.quest.finished(), "the end card opens, six tasks done")
	_finish()

## In the frame the island is ready, before anything has ticked.
func _on_island() -> void:
	island = current_scene
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	if phase == "resume" and case_ != "held":
		game.stage.paused = true

func _idle() -> Dictionary:
	return {"verb": 1, "run": 0}

func _facts() -> Dictionary:
	var s := state()
	var q: Dictionary = fq.to_dict()
	q.erase("played_s")
	var c: Dictionary = island.camera_state()
	return JSON.parse_string(JSON.stringify({"tick": tick(), "hash": str(game.stage.world.state().hash), "quest": q, "known": ui.facts.to_dict(), "body": JSON.stringify(_body()).md5_text(), "line": _md5(island._line_genome), "family": _md5(island._family_genome),
		"yaw": snappedf(float(c.yaw), 0.01), "zoom": snappedf(float(c.z_target), 0.001), "minutes_s": roundf(snappedf(fq.played_s, 0.1)), "eggs": int(s.parts.eggs), "dna": int(s.social.dna_balance),
		"pack": s.pack.map(func(m): return int(m.id)), "clock": s.get("day", {}), "phase": EggTask.phase(s), "active": int(s.active), "respawn": int(s.respawn_ticks), "plants": island.gaze.to_list()}))

func _md5(d: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(d))).md5_text()

func _body() -> Dictionary:
	var ed = _editor()
	return JSON.parse_string(JSON.stringify(ed.applied_genome if ed != null and not ed.applied_genome.is_empty() else island._genome))

# --- the moment ------------------------------------------------------------------------------------------------------------------

var _dna := -1
func _look() -> void:
	if game.stage != null and current_scene == island and int(state().social.dna_total) != _dna:
		_dna = int(state().social.dna_total)
		print("DNA %d at tick %d, timescale %s" % [_dna, tick(), game.stage.timescale])
	if not armed or held or game.stage == null or current_scene != island:
		return
	if phase == "leg":
		_look_leg()
		return
	var s := state()
	var herd := Guide.nest(s, "grazer")
	var alive: bool = not bool(me().get("dead", false)) and int(s.respawn_ticks) == 0
	var hit := false
	match case_:
		"chase": hit = tick() >= 25 and EggTask.phase(s) == "scout" and int(s.active) < 0
		"egg_ground": hit = EggTask.phase(s) == "dropped"
		"reed": hit = bool(herd.get("carried_reed", false))
		"fight", "held": hit = int(s.active) >= 0 and (float(me().hp) < float(me().hp_max) or float(ent(int(s.active) + 1).hp) < float(ent(int(s.active) + 1).hp_max))
		"song": hit = int(herd.get("call_n", 0)) > 0 and int(herd.get("call_i", 0)) >= 1
		"sent_home": hit = _friend_t >= 0 and tick() >= _friend_t + 3
		"pack_full": hit = fq.quest.done_at.has("recruit") and s.pack.size() == 3 and not game.stage.has_orders()
		"giant": hit = fq.quest.finished() and not ui.end_card.open and not game.stage.has_orders()
		"endcard": hit = ui.end_card.open
		"night":
			if tick() >= 200 and alive and int(s.active) < 0 and float(s.day.light) > 0:
				game.stage.debug_now({"op": 5, "a": 11500})      # 23:00 (500 ticks an hour)
				game.stage.step_ticks(2)
			hit = float(state().day.light) <= 0
		"dead", "lost":
			if int(s.active) >= 0 and alive and float(me().hp) > 1.0 and (case_ == "dead" or fq.quest.done_at.has("nest")):
				game.stage.debug_now({"op": 4, "id": 0, "x": 0.5, "z": -1.0})
				if case_ == "dead":
					game.stage.input_provider = _idle      # the bot would run for its life
			hit = (int(s.respawn_ticks) > 10) if case_ == "dead" else (sui._lineage_end != null)
		"gave_up":                               # A277: the player runs from a fight at the mound; the moment is when a raider still in that fight has turned back 40 m from it
			var lair := Guide.nest(s, "raider")
			if alive and int(s.active) >= 0 and int(s.active) + 1 in lair.get("members", []).map(func(m): return int(m)) and _off(0, lair) < 25.0:
				hit = _lead_away()
		"menu", "quit":
			if tick() >= 60 and alive:
				ui.set_paused(true)
				hit = true
		"hatch":
			if fq.quest.done_at.has("nest") and int(s.get("ancestry", {}).get("count", 0)) > 1 or fq.quest.done_at.has("evolve"):
				if sui.hatch == null:
					sui.play_hatch(true)
				hit = sui.hatch != null and sui.hatch.t > 0.5
	if hit:
		_hold()

## Metres between a creature and a nest.
func _off(id: int, n: Dictionary) -> float:
	var e: Dictionary = me() if id == 0 else ent(id)
	return Vector2(float(e.x) - float(n.x), float(e.z) - float(n.z)).length()

## The raiders that gave up in the fight that is still on. Only CP_GAVE_UP walks home inside a fight, so the flag is enough to tell it from any other walk home.
func _gave_up() -> Array:
	var s := state()
	if int(s.active) < 0:
		return []
	var ids: Array = Guide.nest(s, "raider").get("members", []).map(func(m): return int(m))
	return ids.filter(func(id): return bool(ent(id).returning) and not bool(ent(id).dead) and s.combat.fighters.any(func(f): return int(f.world_id) == id and bool(f.alive)))

func _lead_away() -> bool:
	var st = game.stage
	var was: Callable = st.input_provider
	var lair := Guide.nest(state(), "raider")
	var home := Guide.nest(state(), "home")
	var at := Vector2(float(lair.x), float(lair.z))
	var to := at + (Vector2(float(home.x), float(home.z)) - at).normalized() * 60.0
	st._order_queue.clear()
	# at the raiders' pace, or it is out of the fight before they come to the line: it runs while the foe is near, stands still while it is behind, and is kept alive
	st.input_provider = func() -> Dictionary:
		var foe := int(state().active) + 1
		var near: bool = foe < 1 or Vector2(float(ent(foe).x) - float(me().x), float(ent(foe).z) - float(me().z)).length() < 5.0
		return {"verb": 2, "x": to.x, "z": to.y, "run": 1} if near else {"verb": 1, "run": 0}
	for k in 600:
		if k % 5 == 0:
			game.stage.debug_now({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
		st.step_ticks(1)
		if not _gave_up().is_empty():
			print("gave up: tick %d, raiders %s, %s m from the mound, the player %.1f m" % [tick(), _gave_up(), _gave_up().map(func(id): return snappedf(_off(id, lair), 0.1)), _off(0, lair)])
			return true
		if int(state().active) < 0 or int(state().respawn_ticks) > 0:
			break
	print("not given up: tick %d, the player %.1f m from the mound, active %d" % [tick(), _off(0, lair), int(state().active)])
	st.input_provider = was
	return false

func _look_leg() -> void:
	var n: int = fq.quest.done_at.size()
	if leg > 5:
		return
	var from := 0
	for id in fq.quest.done_at:
		from = maxi(from, int(fq.quest.done_at[id]))
	if n > leg or (n == leg and tick() - from >= int(draw * TASK_T[leg])):
		held = true
		print("SAVES %d in %d ticks, last at tick %d" % [island.autosave.saves, tick() - _started_at, island.autosave._tick])
		_ready_to_die({"tick": tick(), "saved": island.autosave._tick, "done": fq.quest.done_at.keys(), "active": int(state().active)})

## The creator: a part added to the draft, another one in the hand.
func _grow_body() -> void:
	if case_ == "lost" and phase == "save":      # the last egg can only be lost once the mound is down (stage_parts.c, R5): a fresh raider beside the player after every fall
		var raider: int = int(ent(int(Guide.nest(state(), "raider").members[0])).species)
		game.stage.input_provider = _idle
		for k in 40:
			if int(state().active) < 0 and int(state().respawn_ticks) == 0:
				for a in 8:
					if game.stage.debug_now({"op": 2, "a": raider, "x": float(me().x) + 3.0 * cos(a * TAU / 8), "z": float(me().z) + 3.0 * sin(a * TAU / 8)}) == 0:
						break
			print("lost: tick %d eggs %d active %d" % [tick(), int(state().parts.eggs), int(state().active)])
			await ticks(60)
		check(false, "the lineage never ended")
		return
	if not case_ in ["creator", "repaint", "reshape"] or phase != "save":
		await super._grow_body()
		return
	_key(KEY_E)
	await frames(10)
	var ed = _editor()
	if not check(ed != null, "the creator opens"):
		return
	var saves: int = island.autosave.saves
	if case_ == "reshape":                       # A261: longer legs and another back, applied: the body, the first body its handles measure from and the siblings' body come back
		ed.model.set_leg_length(0.08)
		ed.model.bend_end(0, ed.model.doc.nodes[0].y, ed.model.doc.nodes[0].z - 0.06)
		check(JSON.stringify(ed.model.shape()) != "{}" and float(ed.model.shape().lift) > 0.07, "the legs are longer")
		check(ed._nest_apply() == 0 and not ed.applied_genome.is_empty(), "the new shape is applied, the creator stays open")
	elif case_ == "repaint":
		var was := JSON.stringify(ed._nest_doc())
		for p in ed.model.doc.parts:
			if p.has("ang"):
				p.ang = float(p.ang) + 0.05
				break
		check(JSON.stringify(ed._nest_doc()) != was and ed._nest_apply() == 0 and not ed.applied_genome.is_empty(), "a free change is applied, the creator stays open")
	else:
		ed.model.add_part("pua")
		ed._pending_type = "cuerno"
		check(ed.has_changes(), "the draft has a part more than the body")
	island.autosave._clock = 100.0
	await frames(60)
	check(island.autosave.saves == saves, "nothing is saved while the creator is open")
	_hold(true)

## Save as the game does, note what must come back, and wait for the kill.
func _hold(quit_window := false) -> void:
	held = true
	quit_window = quit_window or case_ in ["menu", "lost", "endcard"]
	var st = game.stage
	var a = island.autosave
	if case_ == "quit":
		ui.pause_screen.activate("quit")          # Esc, Quit: the program would be gone at the end of this frame
	elif quit_window:
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)       # the close button and Alt+F4
	else:
		st.drain_orders()
		a.save(false, true)
	var f := _facts()
	st.input_provider = _idle
	st.step_ticks(AFTER)
	f["hash_after"] = str(st.cur.hash)
	f["done_after"] = fq.quest.done_at.keys()
	_ready_to_die(f)

func _ready_to_die(f: Dictionary) -> void:
	var out := FileAccess.open(dir + "/facts.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(f))
	out.close()
	print("READY %s failures=%d errors=%d %s" % [case_ if phase == "save" else "leg", failures, log.errors.size(), JSON.stringify(f) if phase == "leg" else ""])
	print(log.errors.slice(0, 3))
	while true:
		OS.delay_msec(200)

# --- resume ---------------------------------------------------------------------------------------------------------------------

func _compare() -> void:
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/facts.json"))
	var got := _facts()
	var st = game.stage
	check(st.timescale == 1.0 and ui.visible and not ui.paused and sui.hatch == null and _editor() == null and sui._lineage_end == null, "nothing stands in the way of playing")
	check(hosts_fit(), "every creature of the world has its body")
	if case_ == "lost":
		check(not lineage_over(state().parts) and int(state().respawn_ticks) == 0 and int(state().active) < 0 and int(got.eggs) > 0, "after the last egg: the safe point (tick %d, %d eggs)" % [tick(), int(got.eggs)])
		return
	for k in got:
		if k in ["yaw", "zoom"]:
			check(absf(float(got[k]) - float(want[k])) < 0.02, "%s: %s, was %s" % [k, got[k], want[k]])
		elif JSON.stringify(got[k]) != JSON.stringify(want[k]):
			check(false, "%s: %s, was %s" % [k, JSON.stringify(got[k]), JSON.stringify(want[k])])
	if case_ == "dead":
		check(sui._dying, "the fall is still on screen")
	else:
		check(not sui._dying, "no old fall is told again")
	var provider: Callable = st.input_provider
	st.input_provider = _idle
	var quitters := _gave_up()
	var lair := Guide.nest(state(), "raider")
	var far: Array = quitters.map(func(id): return _off(id, lair))
	st.step_ticks(AFTER)
	if case_ == "gave_up":
		check(not quitters.is_empty(), "a raider that gave up is still walking home after the save")
		for i in quitters.size():
			print("raider %d: %.1f m from the mound, %d ticks later %.1f m, returning %s" % [quitters[i], far[i], AFTER, _off(quitters[i], lair), ent(quitters[i]).returning])
			check(_off(quitters[i], lair) < float(far[i]) - 5.0, "and goes on walking home")
	check(str(st.cur.hash) == str(want.hash_after), "%d ticks later the world is the one of the run nobody interrupted (tick %d)" % [AFTER, tick()])
	var done: Array = fq.quest.done_at.keys()
	done.sort()                              # a save lists them by name
	want.done_after.sort()
	check(done == want.done_after, "and so are its tasks (%s, were %s)" % [done, want.done_after])
	st.input_provider = provider
	st.paused = false
	if case_ in ["giant", "endcard"]:
		check(await until(func(): return ui.end_card.open, 1200), "the end card comes")
	elif case_ == "free":
		await frames(400)
		check(fq.free_play and not ui.end_card.open and not ui.quest_card.visible, "free play goes on, no card again")

## What stands on the screen, to the millimetre.
func _picture() -> String:
	var out := [str(island.camera.global_transform)]
	for i in island.hosts:
		out.append(str(island.hosts[i].global_transform))
		for sk in island.hosts[i].find_children("*", "Skeleton3D", true, false):
			for b in sk.get_bone_count():
				out.append(str(sk.get_bone_pose(b)))
	return "\n".join(out).md5_text()

func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	root.push_input(e)

func _press_key(code: Key, pressed := true, alt := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	e.alt_pressed = alt
	root.push_input(e)

func _hold_again() -> void:
	var h := Hold.new()
	h.setup(island, null)
	island.add_child(h)
	island.hold = h
	check(await until(func(): return h.still, 600), "it holds again")

func _held() -> void:
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/facts.json"))
	var st = game.stage
	st.input_provider = _idle
	check(island.hold != null and st.held, "a continued game holds")
	_mouse(MOUSE_BUTTON_LEFT, true, Vector2(640, 360))        # behind the loading screen
	_mouse(MOUSE_BUTTON_LEFT, false, Vector2(640, 360))
	check(await until(func(): return island.hold.still, 2000), "the picture comes to rest (%.2f s after the loading screen)" % island.hold._rest_s)
	check(not is_instance_valid(game.veil), "the loading screen is gone")
	var file := FileAccess.get_file_as_string(SaveSlot.path())
	var pic := _picture()
	var played: float = fq.played_s
	await frames(600)                                          # ten seconds of frames
	check(tick() == int(want.tick) and str(st.world.state().hash) == str(want.hash), "continued in a fight: no tick passes before the first press (tick %d)" % tick())
	check(_picture() == pic, "nothing on the screen moves")
	check(fq.played_s == played, "the wait is not time played")
	check(int(state().active) >= 0, "it is a fight")
	for k in 3:
		_mouse(MOUSE_BUTTON_WHEEL_UP, true, Vector2(640, 360))
	_press_key(KEY_ALT)
	_press_key(KEY_F4, true, true)
	await frames(20)
	check(st.held and paused and tick() == int(want.tick), "the wheel, Alt and Alt+F4 are no first press")
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	SaveSlot.finish()
	check(island.autosave.saves == 0 and FileAccess.get_file_as_string(SaveSlot.path()) == file, "nothing is written while it holds, closing the window included")
	# the first press is a click on the foe: it starts the world and nothing else
	var foe := int(state().active) + 1
	var at: Vector2 = island.camera.unproject_position(island.hosts[foe].global_position + Vector3.UP * 0.4)
	check(int(sui.pf.pick_foe.call(at)) == foe, "the click is on the foe (on a running world its press alone charges the bite)")
	_mouse(MOUSE_BUTTON_LEFT, true, at)
	check(not st.held and not paused and not sui.pf.left_pending() and not island.gesture.down, "a click starts the world and is no bite")
	await frames(2)
	_mouse(MOUSE_BUTTON_LEFT, false, at)
	check(await until(func(): return tick() >= int(want.tick) + AFTER, 3000) and tick() == int(want.tick) + AFTER, "the world runs")
	check(str(st.cur.hash) == str(want.hash_after), "%d ticks later it is the world of the run nobody interrupted: the click left no trace in it" % AFTER)
	# other first presses
	await _hold_again()
	var t := tick()
	_press_key(KEY_E)
	_press_key(KEY_E, false)
	check(not paused and _editor() == null and not st.has_orders(), "E starts the world and does nothing else")
	await _hold_again()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	root.push_input(pad)
	check(not paused and not st.held, "a pad button starts the world")
	await _hold_again()
	_press_key(KEY_W)
	check(not paused and not root.is_input_handled(), "W starts the world and walks")
	_press_key(KEY_W, false)
	await _hold_again()
	t = tick()
	_press_key(KEY_ESCAPE)
	await frames(30)
	check(not paused and ui.paused and tick() == t, "Esc opens the menu, no tick in between (paused %s, menu %s, ticks %d, dying %s, locked %d, active %d)" % [paused, ui.paused, tick() - t, sui._dying, sui.locked_id, int(state().active)])
	check(ui.pause_screen.open and ui.pause_screen.visible, "it is the pause screen")
	await frames(300)
	check(tick() == t, "the world stands still while it is open")
	_press_key(KEY_ESCAPE)
	_press_key(KEY_ESCAPE, false)
	check(await until(func(): return tick() > t + 5, 600) and not ui.paused, "Esc again: the world runs")

func hosts_fit() -> bool:
	var n: int = state().entities.size()
	for i in n:
		if not island.hosts.has(i) or not is_instance_valid(island.hosts[i]):
			return false
	return island.hosts.size() == n

func _cost() -> void:
	await ticks(300)
	var us: Array = []
	for i in 40:
		await frames(3)
		island.autosave.save(false)
		us.append(island.autosave.last_us)
	SaveSlot.finish()
	us.sort()
	var kb := FileAccess.get_file_as_bytes(SaveSlot.path()).size() / 1024.0
	print("COST main thread, ms: median %.1f, worst of 40 %.1f; file %.0f kB" % [us[20] / 1000.0, us[-1] / 1000.0, kb])
	check(us[20] < 16000, "a save is shorter than a frame")
	_finish()

func _watch_guidance(_s: Dictionary) -> void:
	pass                                 # goals_test's own checks of the card
