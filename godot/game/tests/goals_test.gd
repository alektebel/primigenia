extends "res://game/tests/first_loop_e2e.gd"
# goals-obvious: a newcomer who only does what the screen says plays the prologue from a new game to the end card. The bot has no plan of its own: every move is the
# goal the task card shows (game/stage/goal_guide.gd), carried out with the handlers and keys a player uses. On the way it checks the guidance itself: the card is never
# empty, every goal has a mark that points at a place that exists and can be walked to, every finished task has its "done" beat and the end card opens.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/goals_test.gd -- seed=1 order=friend_first|nest_first [stills=<dir>] [bare] [meet]
# bare: only play and measure (no checks of the guidance; used for the "before" stills). meet: go and fight the scout on its way in instead of waiting for it.
const Guide := preload("res://game/stage/goal_guide.gd")
const Quest := preload("res://game/stage/quest.gd")
const BUDGET_TICKS := 20000          # about 3 times the slowest run seen (starting value)
const STALL_TICKS := 1500            # the same goal for this long with no fight = stuck (the longest honest wait is the first raid, 900 ticks)

var player_game := true             # false: not a player's new game, so the opening film does not start by itself (cine_test.gd starts it)
var quality := "low"                 # the picture's tier (cine_test.gd films at others)
var stills := ""
var bare := false
var meet := false
var seen_keys := {}                  # goal key -> first tick
var timeline: Array = []             # [tick, step, key]
var beats := {}                      # task id -> tick of the done beat
var task_at := {}
var last_key := ""
var key_tick := 0
var last_act := -100
var empty_cards := 0
var missing_marks := 0
var wrong_marks := 0
var shot_n := 0
var scout_dead_t := 0
var scouts := 0
var locked := 0                      # ticks the raid stays open with every scout of it dead (hostile review 2: 2000 of them, and the herd ignored the player)
var was_dead := false
var reminded := false
var warned := false
var lose := false                    # A265.3: the thief gets away with the egg
var roomy := false                   # a slot of the pack is free while the second friend is being called (siblings died before)
var first_friends: Array = []        # [tick, friend, leader, sent home] of each first_friend signal: one
var died_at: Array = []
var mute_cards := 0                 # ticks with neither the card's line nor the strip
var giant_seen := 0                 # times first_quest.gd says the giant is seen
var contradicted := 0               # ticks the card says "answer the call" while the answer strip says "wait for it to call"

func _run() -> void:
	wall_limit_s = 3000.0
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("order="):
			loop_order = arg.substr(6)
		elif arg.begins_with("stills="):
			stills = arg.substr(7)
		elif arg == "bare":
			bare = true
		elif arg == "lose":
			lose = true
		elif arg == "meet":
			meet = true
	game.settings.merge({"seed": seed_n, "first_loop": true, "wild": true, "herds": true, "quality": quality, "language": "es", "onboarding": 0}, true)
	if stills == "":
		game.settings.grass = 0
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	game.autosave_allowed = game.autosave_allowed and player_game      # here: the way to the menu puts it back
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd"), 240000), "a new game starts"):
		return _finish()
	island = current_scene
	sui = island.stage_ui
	ui = sui.ui
	fq = island.first_quest
	await until_ms(func(): return not island.hosts[0].has_meta(&"hatch_hold"), 120000)
	game.stage.timescale = 8.0
	game.stage.paused = false
	game.world_ticked.connect(_observe_loop)
	game.stage.ticked.connect(_watch_guidance)      # after first_quest.gd, which connected first: the guide of this tick, not of the one before
	fq.first_friend.connect(func(friend: int, leader: int, sent_home: int) -> void:
		first_friends.append([tick(), friend, leader, sent_home])
		var cards: Array = state().pack.map(func(m): return int(m.id))
		check(friend != leader and cards.has(friend) and not cards.has(sent_home) and (cards.size() == 3 if sent_home > 0 else cards.size() <= 3),      # nobody has to go when there was room (play_notes_test sends the siblings home itself)
			"A263.3: the first friend is in the pack at once (%s), sent home: %d" % [str(cards), sent_home]))
	fq.giant_seen.connect(func() -> void: giant_seen += 1)
	fq.task_done.connect(func(id: String) -> void:
		task_at[id] = tick()
		beats[id] = ui.quest_card.beating() and String(ui.quest_card.beat_title) == fq.quest.text_of(fq.quest.steps()[fq.quest.step_index(id)].title, "es"))
	_keys_up()
	await _play()
	if stills != "":
		await frames(30)
		await _still("fin")
	await _report()
	_finish()

func _keys_up(walk := false) -> void:
	island.player_input.keys_override = {"forward": false, "back": false, "left": false, "right": false, "run": false, "sprint": false, "walk": walk}

func _pick(list: Array) -> Dictionary:
	if lose:
		return fq.front()                 # this player does what the card says, and nothing else
	if list.is_empty():
		return {}
	for g in list:
		if (String(g.step) == "nest") == (loop_order == "nest_first") and (bare or String(g.key) != "friend_raid"):      # then the card has the mound in front
			return g
	return list[0] if bare or String(list[0].key) != "friend_raid" else list[-1]

func _play() -> void:
	if lose:                             # nobody runs after it: the egg goes into the mound
		check(await until(func(): return int(_mound().get("raid_kind", 0)) == 3, 6000) and int(_mound().eggs_held) == 1, "the egg is in the mound (tick %d)" % tick())
		await ticks(2)
	while tick() < BUDGET_TICKS and not ui.end_card.open and not lineage_over(state().parts):
		if game.stage.paused or bool(me().get("dead", false)) or int(state().respawn_ticks) > 0:
			await frames(1)
			if fq.quest.done_at.has("giant") or game.stage.paused:
				_quit_if_frozen()
			continue
		if int(state().active) >= 0:
			if stills != "" and not seen_keys.has("fight"):
				seen_keys["fight"] = tick()
				await _still("pelea")
			await _pointer_fight()
			key_tick = tick()
			continue
		var list := Guide.goals(state(), fq.quest)
		var g := _pick(list)
		if g.is_empty():                     # the last task is done: wait for the end card
			await frames(1)
			if tick() - key_tick > STALL_TICKS:
				break
			continue
		if String(g.key) == "pass_go" and last_key != "pass_go" and not bare:      # a game saved on the way to the giant goes on with the same task
			var way: Dictionary = JSON.parse_string(JSON.stringify(fq.to_dict()))
			fq.from_dict(way)
			check(not fq.quest.finished() and String(fq.front().get("key", "")) == "pass_go" and giant_seen == 0, "loaded before the giant: the task is still to see it")
		if String(g.key) != last_key:
			last_key = String(g.key)
			key_tick = tick()
			last_act = -100
			timeline.append([tick(), String(g.step), last_key])
			if String(g.step) == "recruit" and not last_key in ["friend_slot", "friend_join"]:
				roomy = state().pack.size() < Guide.PACK_MAX
			print("  goal t=%d %s/%s (%.0f, %.0f) %.0f m %s" % [tick(), g.step, g.key, g.x, g.z, Vector2(g.x, g.z).distance_to(_here()), str(g.args)])
			if not seen_keys.has(last_key):
				seen_keys[last_key] = tick()
				if not bare:
					_check_reach(g)
				if stills != "":
					await _still("%s_%s" % [g.step, g.key])
				if meet and not bare and not reminded and not bool(g.wait) and task_at.has("egg_back"):
					await _stand_still()
		if tick() - key_tick > STALL_TICKS:
			check(false, "stuck: the goal %s/%s has not moved for %d ticks (at %s, goal %s, error %s)" % [g.step, g.key, STALL_TICKS, _here(), Vector2(g.x, g.z), str(state().get("last_error", ""))])
			return
		await _do(g)
		await frames(1)

func _quit_if_frozen() -> void:
	pass

func _here() -> Vector2:
	return Vector2(float(me().x), float(me().z))

func _every(n: int) -> bool:
	if tick() - last_act < n:
		return false
	last_act = tick()
	return true

## Does what the goal line says, once, the way a player would.
func _do(g: Dictionary) -> void:
	var p := Vector2(g.x, g.z)
	var d := _here().distance_to(p)
	match String(g.act):
		"wait":
			_keys_up(String(g.key).begins_with("herd_"))      # Alt stays down beside the herd: letting it go while still moving scares it
			if String(g.key) == "egg_wait" and d > 8.0:
				await walk_to(p, 5.0, 300)
			elif String(g.key) != "egg_wait":
				island.player_input.clear_destination()
		"bite":
			_keys_up()
			if String(g.key) == "egg_coming" and not meet:
				return                          # let it come: the line only asks to stop it
			if _every(20):
				_pbite(int(g.id))
		"pick_egg", "pick_reed":
			_keys_up(String(g.act) == "pick_reed" and d < 45.0)
			if d >= 45.0:                       # the reed is on the way to the herd (review-rules R2): from the mound it is a walk, not a click
				await walk_to(p, 40.0, 700)      # with time for its way out of a pocket the click-walk cannot leave (seed 1; A54)
			elif _every(10):
				island._click_reed(Vector3(p.x, 0.0, p.y))
		"go":
			_keys_up()
			await walk_to(p, 2.0 if String(g.key) == "pass_go" else 6.0, 400, func(): return int(state().active) >= 0)
		"bite_mound":
			_keys_up()
			if _every(5):
				island._click_nest(Vector3(p.x, 0.0, p.y))
		"walk":
			_keys_up(warned if meet else d < 45.0)      # "hold Alt": the line says so; the meet run forgets it until the warning comes (the herd flees inside 15 m)
			await walk_to(p, 40.0 if d >= 45.0 else 4.0, 60 if not meet else 3)
		"give":
			_keys_up(true)
			if d > 4.0:
				await walk_to(p, 3.0, 60)
			elif _every(30):
				sui.select_id(int(g.id))       # a click on the leader
				await frames(1)
				_key(KEY_G)
		"answer":
			_keys_up(true)
			if bare and (sui.locked_id != int(g.id) or ui.mode != &"befriend"):      # the base game needs B on the leader first and does not say so
				_key(KEY_B)
				sui.lock_target(int(g.id))
				await ticks(1)
			if _every(4):
				_key((KEY_1 + int(String(g.args[0]).get_slice(Guide.ARROW, 0)) - 1) as Key)
		"send_home":
			if _every(20):
				for row in sui.pack_slots.rows:
					if int(row.id) > 0 and bool(ent(int(row.id)).get("family", false)) and not row.button.disabled:
						row.button.pressed.emit()
						return
		"recruit":
			_keys_up()
			if d > Guide.JOIN_M - 2.0:
				await walk_to(p, Guide.JOIN_M - 4.0, 200)
			elif _every(20):
				if bare:
					sui._send({"verb": 22, "target": int(g.id)}, "recruit")      # the base game's U takes the nearest of yours, the sibling just sent home included
				else:
					_key(KEY_U)
		"eat":
			if _every(40):
				sui._on_clicked(int(g.id), Vector3.ZERO)
		"edit":
			await _grow_body()

var spike := {}                # how the new part is set, when a film wants it seen from far
func _grow_body() -> void:
	if not _every(60):
		return
	_key(KEY_E)
	await frames(10)
	var editor = _editor()
	if editor == null:
		return
	if stills != "":
		await frames(40)
		await _still("editor")
	editor.model.add_part("pua", -1.0, NAN, spike)
	editor._nest_refresh()
	await frames(3)
	if stills != "":
		await frames(20)
		await _still("editor_con_puas")
	if bare:
		editor.nest_evolve_button.pressed.emit()
	else:                                     # the line says "finish with Done": the big button, which carries the price and asks nothing more
		check(String(editor.done_button.text).begins_with("Evolucionar ·"), "Done says it evolves and the price (%s)" % editor.done_button.text)
		editor.request_done(false)
	await frames(30)
	check(_editor() == null, "the new body is accepted")

func _check_reach(g: Dictionary) -> void:
	var ok := false
	for ring: float in [0.0, 3.0, 6.0]:          # the middle of the mound or of a creature is not ground to stand on: beside it is
		for k in 8:
			var q: Vector2 = Vector2(g.x, g.z) + Vector2.RIGHT.rotated(TAU * k / 8.0) * ring
			ok = ok or int(game.stage.world.command_input("go %.3f %.3f" % [q.x, q.y]).get("rc", -1)) == 0
	check(ok or _here().distance_to(Vector2(g.x, g.z)) < 8.0, "goal %s/%s can be walked to" % [g.step, g.key])

## Every tick: the card says something, the mark and the map point at the goal on the card.
func _watch_guidance(state: Dictionary) -> void:
	var dead := bool(state.entities[0].get("dead", false)) or int(state.respawn_ticks) > 0
	if dead and not was_dead:
		died_at.append(int(state.tick))
	was_dead = dead
	var mound := Guide.nest(state, "raider")
	if int(mound.get("raid_kind", 0)) in [1, 2] and int(mound.get("raiders", 0)) != 0 and int(state.tick) < 600:      # the thief of the opening
		scouts = int(mound.raiders)
	if scouts != 0 and scout_dead_t == 0:
		for i in range(1, state.entities.size()):
			if (scouts & (1 << (i - 1))) != 0 and bool(state.entities[i].get("dead", false)):
				scout_dead_t = int(state.tick)
	if scout_dead_t != 0 and int(mound.get("food_left", 0)) == 0 and Guide.raid_pending(state) and int(mound.get("eggs_held", 0)) == 0:
		locked += 1
	if bare or ui.end_card.open or game.stage.paused:
		return
	warned = warned or String(ui.words.whisper_text) == Strings.t("goal_walk_warning")
	var m: Dictionary = ui.quest_card.model
	if fq.quest.finished():
		if not bool(m.get("finished", false)):
			empty_cards += 1
		return
	if String(m.get("step_title", "")) == "" or String(m.get("hint", "")) == "" or String(m.hint).begins_with("goal_"):
		empty_cards += 1
	if ui.quest_card.quiet and not (island.first_steps.on and island.first_steps.strip.want):
		mute_cards += 1
	var g: Dictionary = fq.front()
	if g.is_empty():
		missing_marks += 1
		return
	if String(g.key) == "herd_answer" and String(ui.words.whisper_text) == Strings.t("soc_herd_wait", [str(sui.info_for(int(g.id)).name)]):
		contradicted += 1
	var at := Vector2(float(g.x), float(g.z))
	if ui.minimap.quest_ping.distance_to(at) > 0.5:
		wrong_marks += 1
	if Guide.mark_key(g) == "":
		return                                # "send a sibling home": the cards on the right wear the edge
	var found := false
	for it in ui.interact_mark.items if Guide.has_own_mark(g) else ui.goal_mark.items:
		found = found or Vector2(it.world.x, it.world.z).distance_to(at) < 0.5
	if not found and int(g.id) > 0 and int(g.id) == sui.selected_id:
		return                                # picked: the target marker is on it
	if not found and not Guide.has_own_mark(g):
		missing_marks += 1
		print("  no mark: t=%d %s/%s %s active=%d" % [state.tick, g.step, g.key, at, state.active])
	elif not found and int(state.tick) - int(seen_keys.get(String(g.key), state.tick)) > 2:
		missing_marks += 1
		print("  no ! mark: t=%d %s/%s %s seen=%s" % [state.tick, g.step, g.key, at, seen_keys])
	if int(g.id) > 0 and (int(g.id) >= state.entities.size() or bool(state.entities[int(g.id)].get("hidden", false))):
		wrong_marks += 1

func _still(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var was: bool = game.stage.paused
	game.stage.paused = true
	await frames(25)                      # fades and the camera settle
	RenderingServer.render_loop_enabled = true
	await frames(2)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(stills)
	shot_n += 1
	root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [stills, shot_n, name], 0.9)
	RenderingServer.render_loop_enabled = false
	game.stage.paused = was
	print("  still ", name)

## 60 s with nothing done: the card and the mark of the goal light up. (The meet run does it once, after the egg.)
func _stand_still() -> void:
	reminded = true
	island.player_input.clear_destination()
	var said := false
	var t0 := tick()
	while tick() - t0 < 700 and not said:
		await frames(1)
		said = ui.quest_card._flash > 0.5 and ui.goal_mark._nudge > 0.5 and _is_marked() and ui.quest_card.model.hint == fq.goal_text(fq.front()) and tick() - t0 > 550
	check(said, "standing still for a minute lights up the card with what to do and the mark (after %d ticks)" % (tick() - t0))
	key_tick = tick()

func _is_marked() -> bool:
	return ui.goal_mark.items.size() > 0

func _report() -> void:
	check(not lineage_over(state().parts), "the lineage lives")
	check(mute_cards == 0, "the card is silent only while the tutorial strip speaks (%d ticks)" % mute_cards)
	check(ui.end_card.open, "the end card opens")
	check(giant_seen == 1, "the giant is seen once (%d)" % giant_seen)
	print("goals giant seed=%d order=%s step=%d ticks, total=%d" % [seed_n, loop_order, int(task_at.get("giant", 0)) - int(task_at.get("evolve", 0)), int(task_at.get("giant", 0))])
	for id in ["egg_back", "friend", "recruit", "nest", "evolve", "giant"]:
		check(task_at.has(id), "task %s is done" % id)
		if not bare:
			check(bool(beats.get(id, false)), "task %s has its done beat at once: its title with a tick on the card" % id)
	if not bare:
		check(empty_cards == 0, "the card always says what to do (%d empty ticks)" % empty_cards)
		check(missing_marks == 0, "the goal always has a mark (%d ticks without)" % missing_marks)
		check(contradicted == 0, "no \"wait for the call\" line while the card says to answer it (%d ticks)" % contradicted)
		check(wrong_marks == 0, "the marks point at the goal (%d wrong)" % wrong_marks)
		check(String(ui.end_card.title.text) == "Fin de la alfa" and String(ui.end_card.done_list.text).count("✓") == 6, "the end card says it is the end and lists the six tasks")
		check(bool(ui.quest_card.model.get("finished", false)), "no new task stands behind the end card")
		check(not _is_marked(), "no mark is left behind the end card")
		check(locked <= 3, "the herd is free as soon as the scout is stopped (%d ticks locked)" % locked)
		check(first_friends.size() == 1, "the first friend is told once (%s)" % str(first_friends))
		var keys: Array = timeline.map(func(t): return "%s/%s" % [t[1], t[2]])
		check(not keys.has("friend/friend_slot") and not keys.has("friend/friend_join") and keys.has("recruit/friend_join") and (keys.has("recruit/friend_slot") or roomy), "U (and room, when the pack is full) is asked for the second friend, not for the first (room already: %s)" % roomy)
		if lose:
			var order: Array = timeline.map(func(t): return String(t[2])).filter(func(k): return k in ["egg_mound", "mound_go", "herd_answer"])
			check(not order.is_empty() and order[0] == "herd_answer" and int(task_at.friend) < int(task_at.egg_back), "A265.3: the thief got away: the herd first, the mound with a friend (%s)" % str(order))
		if meet:
			check(warned, "running towards the herd brings the warning to walk")
			check(int(task_at.get("egg_back", 99999)) - scout_dead_t < 30, "stopping the scout closes the egg task (scout dead at %d)" % scout_dead_t)
		# a game saved in the seconds before the end card shows it again when it is loaded
		var saved: Dictionary = JSON.parse_string(JSON.stringify(fq.to_dict()))
		ui.end_card.open = false
		ui.end_card.visible = false
		fq.from_dict(saved)
		check(await until(func(): return ui.end_card.open, 900), "loading a finished prologue shows the end card")
		check(giant_seen == 1, "and does not show the giant again")
		ui.end_card.keep()
		await frames(3)
		check(fq.free_play and fq.quest.chain.id == "first" and not ui.quest_card.enabled and fq.goals.is_empty() and not _is_marked() and ui.minimap.quest_ping == Vector2.INF, "after the card: free play, no new task, no mark, no ping")
		var free: Dictionary = JSON.parse_string(JSON.stringify(fq.to_dict()))
		fq.from_dict(free)
		await frames(400)
		check(fq.free_play and not ui.end_card.open and not ui.quest_card.visible, "a save from free play loads into free play: no card again")
	print("goals seed=%d order=%s meet=%s ticks=%s deaths=%s end=%d" % [seed_n, loop_order, meet, str(task_at), str(died_at), tick()])
	print("goals timeline seed=%d order=%s %s" % [seed_n, loop_order, str(timeline)])
