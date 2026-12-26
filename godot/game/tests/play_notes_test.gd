extends "res://game/tests/first_steps_test.gd"
# The owner's play notes of 2026-12-24 (docs/briefs/play-notes-1224.md), with real mouse and key events.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/play_notes_test.gd -- seed=1 play=mound|mouth|owner|suri [note=<a scenario.json>] [stills=<dir>]
# mound: every guard is dead, the player stands at the mound ("how can I destroy the nest?", "im essentially stuck here"): ONE click must be enough, and each bite must show.
# mouth: the creator cannot leave a body that cannot bite. owner: the scout keeps the egg, the creator is opened early, the mound comes first and with nobody beside:
# the whole prologue must still end. suri: a friend that stayed home is seen to be there, and comes when it is called.
const EggTask := preload("res://game/stage/egg_task.gd")
const MouthGuard := preload("res://game/stage/mouth_guard.gd")
var play := "mound"
var note := ""
var mound_clicks := 0
var mound_from := -1
var edited := false

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("play="):
			play = a.substr(5)
		elif a.begins_with("note="):
			note = a.substr(5)
	await super._run()

func _play() -> void:
	fs = island.first_steps
	match play:
		"mound": await _mound_play()
		"mouth": await _mouth_play()
		"suri": await _suri_play()
		"owner": await super._play()

func _report() -> void:
	if play == "owner":
		check(ui.end_card.open or fq.quest.finished(), "the owner's way of playing reaches the end (seed %d, tick %d, tasks %s, deaths %s)" % [seed_n, tick(), str(task_at), str(died_at)])
		check(mound_clicks > 0 and mound_clicks <= 16, "the mound fell with %d clicks" % mound_clicks)      # was 12: its guards now come out in every visit (A265.2) and each fight ends the bite order
		check(edited, "the creator was opened early")
	print("play_notes play=%s seed=%d end tick=%d mound_clicks=%d mound_ticks=%d tasks=%s" % [play, seed_n, tick(), mound_clicks, tick() - mound_from if mound_from >= 0 else -1, str(task_at)])

func _tp(id: int, x: float, z: float) -> void:
	game.stage.world.debug({"op": 1, "id": id, "x": x, "z": z})

## The screen point of the mound `up` metres above its foot.
func _mound_px(up: float) -> Vector2:
	var m := _mound()
	return game.camera.unproject_position(Vector3(float(m.x), game.visual_ground(float(m.x), float(m.z)) + up, float(m.z)))

func _face_mound() -> void:
	for i in 12:
		var m := _mound()
		var at := Vector3(float(m.x), game.visual_ground(float(m.x), float(m.z)) + 0.8, float(m.z))
		if not game.camera.is_position_behind(at) and Rect2(380, 120, 520, 440).has_point(game.camera.unproject_position(at)):
			return
		await _turn(150.0)
		await frames(20)

func _to_mound() -> void:
	if note != "":
		check(island.load_scenario(preload("res://devtools/scenario.gd").read(note)) == "", "the note's own world loads")
		game.stage.timescale = 1.0
		await frames(20)
		return
	await until(func(): return String(EggTask.phase(state())) == "mound", 9000)      # the scout got away with the egg
	game.stage.timescale = 1.0
	for id in _mound().members:
		game.stage.world.debug({"op": 3, "id": int(id)})
	await until(func(): return int(state().active) < 0, 600)
	_tp(0, float(_mound().x) + 4.5, float(_mound().z) + 1.0)
	await ticks(45)

func _mound_play() -> void:
	await _to_mound()
	game.stage.paused = false
	await _face_mound()
	await ticks(2)
	check(String(fq.front().get("key", "")) in ["mound_bite", "egg_mound"], "the card asks for the mound (%s)" % fq.front().get("key", ""))
	await frames(20)
	check(ui.goal_mark.items.any(func(it): return bool(it.get("click", false))), "nobody bites: a mouse with its left button lit hangs over the mound")
	if stills != "":
		await _still("mound_antes")
	var markers = island.first_loop_markers
	var bites := [0]
	var clip := [0]
	game.stage.ticked.connect(func(s: Dictionary) -> void:
		for ev in s.get("social_events", []):
			if int(ev.type) == 34 and int(ev.move) == 0:
				bites[0] += 1
				clip[0] += int(island.hosts[0].layer().inst.any(func(i): return i.id == "bite")))
	var hp0 := float(_mound().hp)
	var t0 := tick()
	await _click_at(_mound_px(0.8))          # ONE click, and nothing else
	check(await until(func(): return bites[0] >= 1, 900), "one click on the mound bites it (hp %.0f -> %.0f)" % [hp0, float(_mound().hp)])
	await frames(12)
	if stills != "":
		await _still("mound_bocado")
	check(clip[0] >= 1, "and the player is seen biting")
	check(not ui.goal_mark.items.any(func(it): return bool(it.get("click", false))), "the mouse over the mound is gone while it bites")
	var fill := float(_mound().hp) / float(_mound().hp_max)
	var bar: MeshInstance3D = markers.bars.raider
	var left: float = bar.scale.x * ((bar.mesh as QuadMesh).center_offset.x - markers.BAR_W * 0.5)
	check(absf(left + markers.BAR_W * 0.5) < 0.01 and absf(bar.scale.x - fill) < 0.01 and markers.tracks.raider.visible, "its bar keeps its left end over a dark strip (%.2f, fill %.2f)" % [left, fill])
	check(await until(func(): return bites[0] >= 3, 900), "it goes on biting with no other click (%d bites in %d ticks)" % [bites[0], tick() - t0])
	# a second click in the pause between two bites changes nothing
	await _click_at(_mound_px(0.8))
	check(sui.mound_biting() and String(ui.words.whisper_text) == "", "a click in the pause keeps it on, without words")
	# walking away stops it, and so does a right click
	_press(MOUSE_BUTTON_RIGHT, Vector2(640, 300), true)
	await frames(1)
	_press(MOUSE_BUTTON_RIGHT, Vector2(640, 300), false)
	var held: int = bites[0]
	await ticks(60)
	check(not sui.mound_biting() and bites[0] == held, "a right click stops it")
	# every part of what is drawn answers, from every side
	for up: float in [0.2, 1.1, 1.6, 2.1]:
		var before: int = bites[0]
		await _click_at(_mound_px(up))
		check(await until(func(): return bites[0] > before, 600), "a click %.1f m up the mound bites it (dest %s)" % [up, island.player_input.destination])
		sui.cancel_verb()
		await ticks(41)
	# from afar: one click walks there and bites
	var m := _mound()
	_tp(0, float(m.x) + 14.0, float(m.z) + 3.0)
	await ticks(3)
	await _face_mound()
	var n0: int = bites[0]
	await _click_at(_mound_px(0.9))
	check(await until(func(): return bites[0] > n0, 2000), "from 14 m one click walks to the mound and bites it")
	mound_from = tick()
	print("  the drawn mound is %.2f m high" % markers.markers.raider.mesh.get_aabb().end.y)
	check(await until(func(): return String(_mound().get("state", "")) == "broken", 6000), "and it breaks with no other click (%d bites)" % bites[0])
	check(await until(func(): return fq.quest.done_at.has("egg_back"), 600), "the egg is back")

func _mouth_play() -> void:
	await until(func(): return bool(state().parts.can_edit), 300)
	sui.open_nest_editor()
	await frames(10)
	var ed = sui.nest_editor
	if not check(ed != null, "the creator opens"):
		return
	var mouths := func() -> Array: return ed.model.doc.parts.filter(func(p): return String(p.type) in MouthGuard.BITERS)
	var where := func() -> String: return str(mouths.call().map(func(p): return "%s %.3f %.3f %.3f" % [p.type, float(p.t), float(p.ang), float(p.size)]))
	var was: String = where.call()
	check(mouths.call().size() == 1, "the starter has one mouth")
	var at: int = ed.model.doc.parts.find(mouths.call()[0])
	ed.model.select(at)
	ed.on_key_delete()
	await frames(2)
	check(where.call() == was, "Delete on the last mouth: it is still there")
	ed.model.begin()                            # what a drag off the body does (studio.gd "part")
	ed.model.place_part(at, 0.8, 0.2)
	ed.model.remove_part(at)
	ed.model.end()
	await frames(2)
	check(where.call() == was, "dragged off the body: it snaps back")
	ed.on_redo()
	await frames(2)
	check(mouths.call().size() == 1, "redo does not take it either")
	var other := "pico" if String(mouths.call()[0].type) != "pico" else "fauces"
	ed.model.budget_check = Callable()
	ed.model.add_part(other)
	ed.model.remove_part(at)
	await frames(2)
	check(mouths.call().size() == 1 and String(mouths.call()[0].type) == other, "one mouth for another is fine")
	at = ed.model.doc.parts.find(mouths.call()[0])
	ed.model.add_part("romo")
	ed.model.remove_part(at)
	await frames(2)
	check(mouths.call().size() == 1, "a snout that cannot bite does not replace it")
	var probe = preload("res://studio/stats_probe.gd").new()
	var wrong := []
	for p in ed.parts_db.parts.values() if ed.parts_db.parts is Dictionary else ed.parts_db.parts:
		if String(p.category) != "mouths":
			continue
		var body: Dictionary = ed.model.get_doc().duplicate(true)
		body.parts = body.parts.filter(func(q): return not String(q.type) in MouthGuard.BITERS and String(q.type) != "romo")
		body.parts.append({"type": String(p.id), "t": 1, "ang": 0, "size": 0.16, "level": 1, "tier": 0})
		var core_bites: bool = _core_bites(probe, body)
		print("  head %s bites: %s" % [p.id, core_bites])
		if core_bites != (String(p.id) in MouthGuard.BITERS):
			wrong.append(p.id)
	check(wrong.is_empty(), "the core agrees on which heads bite (%s)" % str(wrong))
	var eye := -1
	for i in ed.model.doc.parts.size():
		if String(ed.model.doc.parts[i].type) == "ojo":
			eye = i
	ed.model.remove_part(eye)
	check(not ed.model.doc.parts.any(func(p): return String(p.type) == "ojo"), "other parts come off as before")

func _core_bites(probe, body: Dictionary) -> bool:
	var m: Dictionary = probe.measure(body)
	return m.get("moves", []).any(func(mv): return String(mv.name) == "bite")

# --- the owner's way ------------------------------------------------------------------------------------------------------------

func _do(g: Dictionary) -> void:
	if play != "owner":
		await super._do(g)
		return
	if not task_at.has("egg_back") and not String(g.key) in ["mound_go", "mound_bite", "egg_mound", "egg_gone"]:
		_keys_up()                               # watches the scout take the egg away: no bite, whatever the strip says
		return
	if not edited and task_at.is_empty() and String(g.key) in ["egg_mound", "egg_gone", "mound_go"]:
		edited = true
		for row in state().get("pack", []):      # alone: the siblings stay home
			sui._send({"verb": 22, "target": int(row.id)}, "stay")
			await ticks(3)
		if bool(state().parts.can_edit):
			sui.open_nest_editor()
			await frames(20)
			sui.nest_editor.request_done()
			await until(func(): return sui.nest_editor == null and not game.stage.paused, 600)
		return
	if String(g.act) == "bite_mound":
		_keys_up()
		if not sui.mound_biting() and _every(20):
			mound_clicks += 1
			if mound_from < 0:
				mound_from = tick()
			await _face_mound()
			await _click_at(_mound_px(0.9))
		return
	if not task_at.has("egg_back") and String(g.act) == "go":
		_keys_up()
		await walk_to(Vector2(g.x, g.z), 6.0, 400, func(): return int(state().active) >= 0)
		return
	await super._do(g)

func _suri_play() -> void:
	game.stage.timescale = 1.0
	if note != "":                           # the owner's own world: Suri is home already
		check(island.load_scenario(preload("res://devtools/scenario.gd").read(note)) == "", "the note's own world loads")
		game.stage.timescale = 1.0
		game.stage.paused = false
	else:                                    # a sibling plays Suri: a companion is a companion
		await until(func(): return int(_mound().get("raid_kind", 0)) == 2, 9000)
	await ticks(5)
	var list: Array = state().pack.filter(func(m): return note == "" or str(m.mode) == "home")
	if not check(not list.is_empty(), "somebody is in the pack (%s)" % str(state().pack)):
		return
	var friend := int(list.back().id)
	var p := _here()
	if note == "":
		_tp(friend, p.x + 70.0, p.y)         # it lost the player (60 m), or the player fell: it goes home
	await ticks(5)
	var row: Dictionary = sui.pack_slots.rows.filter(func(r): return int(r.id) == friend)[0]
	var mode := func() -> String: return str(state().pack.filter(func(m): return int(m.id) == friend)[0].mode)
	check(mode.call() == "home" and bool(row.away) and row.way.visible and row.portrait.self_modulate.a < 0.6, "it stays home: its card is faint and an arrow points to it (%s)" % mode.call())
	if stills != "":
		await _still("suri_lejos")
	await _click_at(row.portrait.get_global_rect().get_center())
	var to = island.player_input.destination
	check(to != null and (to as Vector2).distance_to(Vector2(ent(friend).x, ent(friend).z)) < 3.0, "a click on its card walks to it (%s)" % str(to))
	check(await until(func(): return mode.call() == "follow", 9000) and not row.way.visible, "and it follows again (%.0f m away)" % dist_to(friend))
	# U: the same, with a sibling standing beside
	island.player_input.clear_destination()
	_tp(friend, _here().x + 70.0, _here().y)
	await ticks(5)
	var pack_n: int = state().pack.size()
	_key(KEY_U)
	await ticks(3)
	check(state().pack.size() == pack_n and island.player_input.destination != null, "U goes to get it and sends nobody away (%s)" % str(state().pack))
	# Attack left armed after a fight: a click near a friend is not an attack on it
	island.player_input.clear_destination()
	_tp(friend, _here().x + 4.0, _here().y)
	await ticks(3)
	_key(KEY_F)
	await frames(3)
	var a: Dictionary = sui._anchor(friend)
	check(sui.pick_for_verb(game.camera.unproject_position(a.pos + Vector3.UP * float(a.height) * 0.5)) != friend, "with Attack armed a click on a friend does not attack it")
