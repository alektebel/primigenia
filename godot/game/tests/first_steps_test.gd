extends "res://game/tests/goals_test.gd"
# first-steps (docs/briefs/first-steps.md): the guided start, played by a bot that does only what the strip says, with real mouse and key events; between two steps it does what
# the task card says (goals_test.gd).
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/first_steps_test.gd -- seed=1 mode=follow|click|idle|skip|save [stills=<dir>]
# click: the player's first click is the thief under its "!" mark, before any line is up; one click, then hands off until it is caught; the rest as follow.
# follow: the whole prologue, every step ends because its deed was done. idle: nobody touches anything: to walk is asked while the thief is still in sight, and not one
# order is sent. (dump=<file> writes the world at the nest before the editor; mode=editor from=<file> plays only the rest: for work on the editor steps.) skip: Y, the button, the settings row and the replay. save: save and load between two steps.
const THEFT_MAX := 400               # test_review_rules r1_opening: with nobody at the keys the egg is in the mound by then

var mode := "follow"
var fs
var shown := {}                      # step -> [first tick on screen, text]
var texts := {}                      # step/variant -> text
var two_voices := 0
var fight_voice := 0
var wordless := 0                    # ticks a step said nothing at all, or showed an unfilled {0}
var strip_ticks := 0
var acted := {}                      # step -> last tick the bot acted
var fell_back := {}                  # step -> the real event could not do it here
var shot := {}
var framed := {}                     # editor step -> its frame stood on a button that can be pressed
var strong_shots := false
var dump := ""
var from := ""
var dropped_by_click := false

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
		elif a.begins_with("dump="):
			dump = a.substr(5)
		elif a.begins_with("from="):
			from = a.substr(5)
		elif a == "strong":
			strong_shots = true
	root.get_node("Game").settings["first_steps_in_tests"] = true
	await super._run()

func _play() -> void:
	fs = island.first_steps
	check(fs.on, "a new game starts with the tutorial")
	check(not ui.onboarding.enabled, "and the old hint line is off meanwhile")
	game.stage.ticked.connect(_watch_strip)
	fs.step_ended.connect(func(id: String, how: String) -> void: print("  step %s %s t=%d" % [id, how, tick()]))
	match mode:
		"idle": await _idle()
		"skip": await _skip()
		"save": await _save()
		"editor":
			check(island.load_scenario(preload("res://devtools/scenario.gd").read(from)) == "", "the dumped world loads")
			game.stage.paused = false
			await super._play()
		"click":
			await _first_click()
			await super._play()
		_: await super._play()

func _watch_strip(state: Dictionary) -> void:
	if not fs.strip.want:
		return
	strip_ticks += 1
	if fs.current != "" and not shown.has(fs.current):
		shown[fs.current] = [int(state.tick), fs.strip.text]
	if int(state.active) >= 0 and fs.strip.shown():
		fight_voice += 1
	if fs.current != "" and fs._tick_mark == 0 and String(fs.strip.text) + String(fs.strip.icon) == "":
		wordless += 1
	if String(fs.strip.text).contains("{"):
		wordless += 1
	if not ui.quest_card.quiet:
		two_voices += 1
	if not ui.words.hush or String(ui.words.hint_text) != "":
		two_voices += 1

# --- follow --------------------------------------------------------------------------------------------------------------------

func _do(g: Dictionary) -> void:
	# with a step up or due, the game runs at 1x: the lines on screen live in real seconds, and so does what the strip waits for
	if fs.on and tick() < 40 and not fs._done.has("move") and not fs.strip.want:
		return                            # the thief is on the card at once, the first line comes a second later: this bot waits for it (one that bites first is not taught the bite: "known")
	game.stage.timescale = 1.0 if fs.on and (fs.current != "" or fs._tick_mark > 0) else 8.0
	if fs.on and fs.strip.want and fs._tick_mark == 0 and fs.current != "":
		if not fs.strip.shown():
			return                        # nobody follows a line that is not on screen yet
		if stills != "" and not shot.has(fs.current) and fs.strip.shown():
			shot[fs.current] = true
			if strong_shots:
				fs.insisting = true
			await _still("%s" % fs.current)
			fs.insisting = false
		await _obey(String(fs.current), g)
		key_tick = tick()
		return
	if fs.on and fs.current == "song" and not fs.strip.want and String(g.key) == "herd_answer":
		return                            # the strip comes with the next frame
	if fs.on and (fs._tick_mark > 0 or (fs.current != "" and not fs.strip.want and (ui.words.moment_text != "" or ui.quest_card.beating()))):
		if not String(g.key).begins_with("herd_"):
			_keys_up()
		return                            # the tick mark, or a step that waits for "task done" to be read
	if String(g.key) == "grow_edit" and dump != "":
		island.save_scenario(dump, "scenario", "")
		dump = ""
	if String(g.act) == "edit" and fs.on:
		if fs.strip.want or (ui.words.moment_text == "" and not ui.quest_card.beating()):
			return                        # its step comes now
		if tick() - key_tick > 100 and fs.stage_editor() == null:      # a long queue of moments: open it as the card says
			_key(KEY_E)
			await _edit_body()
		return
	var p := Vector2(g.x, g.z)
	if String(g.act) in ["walk", "pick_reed"] and _here().distance_to(p) >= 45.0:      # far away: with time for walk_to's way out of a pocket the click-walk cannot leave (seed 1, (-11.5, -21.0))
		_keys_up()
		await walk_to(p, 44.0, 700, func(): return fs.current != "" or int(state().active) >= 0)
		return
	await super._do(g)

var chase_lines := 0                 # click: ticks of the chase with a line, a ring or a frame of the tutorial still on screen

## Nothing has been said yet: one real click on the thief, and no other. It must be chased to the end, with nothing of the skipped lessons left on screen.
func _first_click() -> void:
	game.stage.timescale = 1.0
	await until(func(): return not root.get_children().any(func(n): return n is CanvasLayer and String(n.name).begins_with("EntryVeil")), 120)      # the loading screen takes the clicks until it is gone (0.25 s)
	var foe: int = island.EggTask.carrier(state(), _mound())
	var body: Vector3 = island.hosts[foe].global_position + Vector3.UP * float(island.hosts[foe].height()) * 0.5
	var at: Vector2 = game.camera.unproject_position(body)
	check(shown.is_empty() and not fs.strip.shown(), "no line of the tutorial is up yet (tick %d)" % tick())
	check(sui.pointer_pick_foe(at) == foe, "the click is on the thief")
	var from_m := _here().distance_to(Vector2(float(ent(foe).x), float(ent(foe).z)))
	await _click_at(at)
	await ticks(1)
	check(fs._bite_count() > 0, "the click gives the order to bite it (last order %s)" % str(sui.pf.log.slice(-1)))
	var t0 := tick()
	var last := -1
	while tick() < t0 + 300 and int(_mound().eggs_held) > 0:
		await process_frame
		if tick() == last:
			continue
		last = tick()
		if tick() > t0 + 3 and (fs.strip.want or fs.strip.visible or fs.current != "" or fs._tick_mark > 0 or ui.quest_card.quiet or ui.words.hush):
			chase_lines += 1
	check(int(_mound().eggs_held) == 0, "one click chases the thief to the end: %.1f m away at tick %d, the egg is out of its tusks at tick %d" % [from_m, t0, tick()])
	check(chase_lines == 0, "nothing of the skipped lessons is on screen during the chase (%d ticks; now: %s \"%s\")" % [chase_lines, fs.current, fs.strip.text])
	print("first_steps click seed=%d: clicked at tick %d from %.1f m, egg dropped at tick %d, tutorial on screen %d ticks" % [seed_n, t0, from_m, tick(), chase_lines])

func _again(id: String, n: int) -> bool:
	if tick() - int(acted.get(id, -999)) < n:
		return false
	acted[id] = tick()
	return true

func _still(name: String) -> void:
	fs.hold = true
	await super._still(name)
	fs.hold = false

func _mouse_to(p: Vector2, rel := Vector2.ZERO, mask := 0) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = rel
	m.button_mask = mask
	root.push_input(m)

func _press(button: MouseButton, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = p
	e.global_position = p
	e.pressed = down
	e.button_mask = (1 << (button - 1)) if down else 0
	root.push_input(e)

func _warp(p: Vector2) -> void:
	if DisplayServer.get_name() != "headless":
		Input.warp_mouse(p)

## Drag with the right button: turns the camera.
func _turn(px: float) -> void:
	var c := Vector2(640, 300)
	_press(MOUSE_BUTTON_RIGHT, c, true)
	for i in 8:
		_mouse_to(c + Vector2(px * (i + 1) / 8.0, 0), Vector2(px / 8.0, 0), MOUSE_BUTTON_MASK_RIGHT)
		await frames(1)
	_press(MOUSE_BUTTON_RIGHT, c + Vector2(px, 0), false)

func _click_at(p: Vector2) -> void:
	_warp(p)
	_mouse_to(p)
	await frames(1)
	_press(MOUSE_BUTTON_LEFT, p, true)
	await frames(1)
	_press(MOUSE_BUTTON_LEFT, p, false)
	await frames(1)

func _obey(id: String, g: Dictionary) -> void:
	match id:
		"move":
			_keys_up()
			var p = fs._ground_ahead()
			if p != null and _again(id, 15):
				await _click_at(p)
		"look":
			await _turn(96.0)
		"bite":
			_keys_up()
			var foe := int(g.id)
			if not _again(id, 10) or foe <= 0 or not island.hosts.has(foe):
				return
			var body: Vector3 = island.hosts[foe].global_position + Vector3.UP * float(island.hosts[foe].height()) * 0.5
			var at: Vector2 = game.camera.unproject_position(body)
			if game.camera.is_position_behind(body) or not Rect2(330, 60, 620, 500).has_point(at):      # not in view: turn towards it, as the arrow says
				var to: Vector3 = body - game.camera.global_position
				var f: Vector3 = -game.camera.global_basis.z
				await _turn(clampf(wrapf(atan2(f.x, f.z) - atan2(to.x, to.z), -PI, PI) / 0.006, -260.0, 260.0))
				acted.erase(id)
				return
			if sui.pointer_pick_foe(at) != foe:
				acted.erase(id)
				return
			await _click_at(at)
		"sneak":
			_keys_up(true)
			await walk_to(Vector2(g.x, g.z), 4.0, 5)
		"song":
			_keys_up(true)
			if _again(id, 4) and fs.strip.icon != "":
				_key((KEY_0 + int(fs.strip.icon)) as Key)
		"home":
			if _again(id, 15):
				await frames(2)
				if fs.strip.frames.is_empty():
					return
				await _click_at(fs.strip.frames[0].get_center())
		"edit":
			if _again(id, 20):
				_key(KEY_E)
				await _edit_body()
		_:                                # gift, join: the card's own way (click and G; walk up and U)
			await super._do(g)

## The editor: click the frame, drag the framed part, click the frame, click the frame.
func _edit_body() -> void:
	if not await until(func(): return fs.stage_editor() != null and is_instance_valid(fs.editor_strip) and fs.editor_strip.shown(), 120):
		check(false, "the editor opens with its strip (editor %s, current %s, on %s)" % [fs.stage_editor(), fs.current, fs.on])
		return
	var ed = fs.stage_editor()
	await frames(20)                      # the palette lays itself out
	var guard := 0
	while is_instance_valid(ed) and fs.stage_editor() == ed and guard < 40:
		guard += 1
		var id: String = fs.current
		if id == "" or fs._tick_mark > 0 or fs.editor_strip.frames.is_empty():
			await frames(5)
			continue
		if not shown.has(id):
			shown[id] = [tick(), fs.editor_strip.text]
		if stills != "" and not shot.has(id):
			shot[id] = true
			await _still(id)
		var at: Vector2 = fs.editor_strip.frames[0].get_center()
		if id == "spines" and ed.palette_open:
			var body := _body_spot(ed)
			_warp(at)
			_mouse_to(at)
			await frames(2)
			_press(MOUSE_BUTTON_LEFT, at, true)
			for k in 12:
				_warp(at.lerp(body, (k + 1) / 12.0))
				_mouse_to(at.lerp(body, (k + 1) / 12.0), (body - at) / 12.0, MOUSE_BUTTON_MASK_LEFT)
				await frames(1)
			_press(MOUSE_BUTTON_LEFT, body, false)
			await frames(10)
			if ed._pending_type == "pua":        # headless has no mouse position, so the drag counts as a click: then the strip says "now your body"
				dropped_by_click = true
				check(fs.editor_strip.text == Strings.t("fs_spines_body"), "after a click on the spikes the strip asks for the body")
				await _click_at(body)
				await frames(5)
			if not fs.is_done("spines") and guard > 12:
				fell_back[id] = true
				ed.model.add_part("pua")
		else:
			if id == "done" and ed.confirm_open() and stills != "" and not shot.has("confirm"):
				shot["confirm"] = true
				await _still("confirm")
			framed[id] = at_is_button(ed, at)
			await _click_at(at)
		await frames(12)
	check(fs.stage_editor() == null, "the editor steps end with a new body")
	# the editor opens on Armas by itself (review-feel F3), so the "weapons" frame may never be needed
	check(bool(framed.get("weapons", fs.is_done("weapons"))) and bool(framed.get("done", false)), "the frames without words stand on a button (%s)" % str(framed))

func at_is_button(ed, p: Vector2) -> bool:
	return ed.get_parent().find_children("*", "Button", true, false).any(func(b): return b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(p))

## A point of the screen where the body is, nearest to the middle of the stage.
func _body_spot(ed) -> Vector2:
	var best := Vector2(700, 380)
	var bd := INF
	for x in range(340, 1000, 12):
		for y in range(120, 640, 12):
			var p := Vector2(x, y)
			if p.distance_to(Vector2(660, 380)) < bd and not ed._over_hud(p) and not ed._hit_body(p - ed.stage.global_position).is_empty():
				bd = p.distance_to(Vector2(660, 380))
				best = p
	return best

# --- the other modes -----------------------------------------------------------------------------------------------------------

func _idle() -> void:
	var from: int = game.stage.log_inputs.size()
	check(await until(func(): return fs.current == "move" and fs.strip.shown(), 900) and int(_mound().get("raid_kind", 0)) == 2 and tick() < 60, "the first thing asked is to walk, with the thief running off (tick %d)" % tick())
	check(game.stage.log_inputs.slice(from).all(func(i): return int(i.get("verb", 0)) == 1), "the tutorial sent no order (all waits)")
	check(game.stage.log_debug.is_empty(), "and no debug operation")
	check(await until(func(): return int(_mound().get("raid_kind", 0)) == 3, 3000) and int(_mound().eggs_held) == 1 and tick() <= THEFT_MAX, "and the egg is in the mound at tick %d" % tick())
	await ticks(3)
	check(String(fq.front().get("step", "")) == "friend", "A265.3: the card goes on to the herd (%s)" % fq.front().get("key", ""))

func _skip() -> void:
	await until(func(): return fs.strip.shown(), 600)
	await _obey("move", {})
	check(await until(func(): return fs.current == "bite" and fs.strip.shown(), 900), "after the walk, the bite")
	_key(KEY_Y)
	check(not fs.on and not fs.strip.visible, "Y takes the tutorial away at once")
	check(String(ui.words.whisper_text) == Strings.t("fs_skipped"), "and a line says where to find it again")
	if stills != "":
		await _still("saltado")
	check(game.settings.first_steps == false, "the choice is kept in the settings")
	await _quiet(150, "after skipping")
	ui.show_answer(Strings.t("fs_skipped"))
	ui.open_full_menu()
	check(not ui.words.telling(), "the line does not lie over the settings it points to")
	ui.menu.activate("settings")
	var row: Dictionary = ui.menu.row_by_key("first_steps")
	check(not row.is_empty() and ui.menu.choice_index(row) == 0, "the settings show Tutorial: No")
	if stills != "":
		game.settings.first_steps = true
		ui.menu.row_focus = ui.menu.rows.find(row)
		await frames(20)                     # it fades
		await _still("ajustes")
		game.settings.first_steps = false
	ui.menu.set_choice("first_steps", 1)
	check(fs.on and not fs.is_done("bite") and fs.is_done("move"), "turning it on goes on where it was")
	ui.menu.set_choice("first_steps", 0)
	check(not fs.on, "and off is off")
	ui.menu.hints_reset_requested.emit()
	ui.set_paused(false)
	check(fs.on and not fs.is_done("move") and game.settings.first_steps == true, "Repeat starts it over")
	check(await until(func(): return fs.current == "move" and fs.strip.shown(), 900), "from the first step")
	await frames(3)
	var before: Variant = island.player_input.destination
	await _click_at(fs.strip.button.get_global_rect().get_center())
	check(not fs.on, "a click on the button skips")
	check(island.player_input.destination == before, "and does not walk there")
	await _quiet(100, "after the button")

func _quiet(n: int, when: String) -> void:
	var t0 := tick()
	var seen := false
	while tick() - t0 < n:
		await frames(1)
		seen = seen or fs.strip.visible or String(ui.words.hint_text) != ""
	check(not seen, "%s nothing teaches any more" % when)

func _save() -> void:
	for id in ["move"]:
		var n := 0
		while not fs.is_done(id) and n < 300:
			n += 1
			if fs.current == id and fs.strip.want:
				await _obey(id, {})
			await frames(1)
		check(fs.is_done(id), "%s is done" % id)
	await until(func(): return fs.current == "bite" and fs.strip.shown(), 900)
	var err: String = island.save_game()
	check(err == "", "saved in the middle (%s)" % err)
	await ticks(20)
	err = island.load_game()
	check(err == "", "loaded (%s)" % err)
	game.stage.paused = false
	check(fs.on and fs.is_done("move") and not fs.is_done("bite"), "the steps done stay done")
	check(await until(func(): return fs.current == "bite" and fs.strip.shown(), 900), "and it goes on with the same step")
	var n := 0
	while not fs.is_done("bite") and n < 600:
		n += 1
		if fs.current == "bite" and fs.strip.want:
			await _obey("bite", fq.front())
		await frames(1)
	check(fs.is_done("bite"), "which can be done")
	var kept := Array(String(game.settings.first_steps_done).split(",")).filter(func(id): return id != "look")      # look: only if the view was turned
	check(kept == ["move", "bite"], "progress is in the settings (%s)" % game.settings.first_steps_done)

func _report() -> void:
	check(two_voices == 0, "one voice: no hint or whisper beside the strip (%d ticks)" % two_voices)
	check(wordless == 0, "every step has a sentence or a picture, and no hole in it (%d ticks)" % wordless)
	check(fight_voice <= 4, "the strip is silent in a fight (%d ticks, the fade)" % fight_voice)
	if not mode in ["follow", "click"]:
		print("first_steps mode=%s seed=%d end=%d log=%s" % [mode, seed_n, tick(), str(fs.log)])
		return
	for id in fs.START + fs.LATER + fs.EDITOR:
		var row: Array = fs.log.filter(func(r): return r.id == id)
		if id == "look" and (row.is_empty() or row[0].how == "known"):      # known: the player turned the view unasked, so it is never taught
			continue                          # just in time: only when the place to go left the picture (R1)
		check(not row.is_empty() and row[0].how == ("known" if id == "weapons" or mode == "click" and id in ["move", "bite"] else "done"), "step %s: shown, and ended by doing it, or not needed because the editor opens on Armas (%s)" % [id, str(row)])
	var order: Array = fs.log.map(func(r): return String(r.id)).filter(func(id): return not id in ["move", "bite", "look"])
	check(order == Array(fs.LATER + fs.EDITOR).filter(func(id): return not id in ["bite", "look"]), "the later lessons come in their order (%s)" % str(order))
	if mode == "click":
		check(int(task_at.get("egg_back", -1)) > 0, "the egg is back in the nest (tick %s)" % str(task_at.get("egg_back", -1)))
	check(not fs.on and not fs.strip.want, "the tutorial is over at the end card")
	var last := int(fs.log.filter(func(r): return r.id == "move")[0].tick)
	check(last < 60, "the first step is walking at the scout, in the first seconds (tick %d)" % last)
	print("first_steps seed=%d start step ends at tick %d; strip on screen %d ticks; bot orders instead of the real click: %s" % [seed_n, last, strip_ticks, str(fell_back.keys())])
	for r in fs.log:
		print("first_steps step %s %s at t=%d after %d ticks: %s" % [r.id, r.how, r.tick, r.shown, shown.get(r.id, ["", ""])[1]])
	await super._report()
