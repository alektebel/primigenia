extends SceneTree
# make godot-social-any-test: "social any creature at any time, and if not, a message says why" (docs/briefs/social-any.md, owner 2026-12-22).
# Every attempt goes in as a player makes it: the B key and a left click on the creature, as input events through the viewport. For every
# species of the valley and every state in the brief's table the attempt must END in one of two ways inside its tick budget:
#   started   the song runs with THAT creature, or (a species with no song) the player stands in range and key 1 performs the skill
#   told      a named message (a `soc_*` or `err_*` row of ui/strings.gd) is on the screen
# Neither is a failure: that is the silent no-op the owner met.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/social_any_test.gd -- island=star|greybox [report] [shots=<dir>]
# `report` prints the outcomes and never fails on them (used to write the "before" column on the old code).

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Strings := preload("res://ui/strings.gd")
const NAMES := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const AI_OFF := 2
const GOD := 1
const NIGHT := 11500                  # 23:00 (500 ticks an hour)
const NOON := 6000
# Starting values: a tick budget per attempt, the "no stall" bound this file checks. 60 m at the 2 m/s walk is 300 ticks.
const BUDGET_NEAR := 260
const BUDGET_FAR := 900

class ErrorLog extends Logger:
	var errors: Array = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array) -> void:
		if rationale.contains("triangulation failed"):
			return                          # the mode ring draws an empty arc now and then: 772 times in the same run on the base, before this work
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file.get_file(), line, code, rationale])

var log := ErrorLog.new()
var checks := 0
var failures := 0
var report := false
var shots_dir := ""
var isl := "star"
var game
var island
var sui
var ui
var stage
var home := Vector2.ZERO              # where the player stands at the start of every attempt
var rows: Array = []
var clicked := 0
var keep_alive := -1                  # the foe of the fight cases: healed all the time, or the pack ends the fight before the question is asked
var unseen := 0

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)
	return ok

func _initialize() -> void:
	OS.add_logger(log)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("island="):
			isl = a.substr(7)
		elif a.begins_with("shots="):
			shots_dir = a.substr(6)
		elif a == "report":
			report = true
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func ticks(n: int) -> void:
	var t0: int = stage.cur.tick
	var guard := 0
	while int(stage.cur.tick) - t0 < n and guard < 20000:
		await process_frame
		guard += 1

func ent(id: int) -> Dictionary:
	return stage.cur.entities[id]

func xz(id: int) -> Vector2:
	return Vector2(float(ent(id).x), float(ent(id).z))

func dist(id: int) -> float:
	return xz(id).distance_to(xz(0))

func press(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	var r := e.duplicate()
	r.pressed = false
	root.push_input(r)

func click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = true
	root.push_input(e)
	var r := e.duplicate()
	r.pressed = false
	root.push_input(r)

func screen_of(id: int) -> Vector2:
	var h: Node3D = island.hosts[id]
	return game.camera.unproject_position(h.global_position + Vector3(0, h.height() * 0.5, 0))

func on_screen(id: int) -> bool:
	if not island.hosts.has(id) or game.camera.is_position_behind(island.hosts[id].global_position):
		return false
	return Rect2(20, 20, 1240, 680).has_point(screen_of(id))

## A player could click it: on screen, not under a card of the HUD, drawn, and not behind a rise.
func clickable(id: int) -> bool:
	if not on_screen(id) or ui.verb_bar.slot_at(screen_of(id)) >= 0:      # behind a circle of the verb bar the click is the circle's
		return false
	var m := InputEventMouseMotion.new()
	m.position = screen_of(id)
	m.global_position = m.position
	root.push_input(m)
	return root.gui_get_hovered_control() == null and sui._drawn(id, sui._anchor(id), game.camera)

func put(id: int, p: Vector2) -> bool:
	return stage.debug_now({"op": 1, "id": id, "x": p.x, "z": p.y}) == 0

## Puts creature `id` about `d` m from the player, in front of the camera when the ground allows it.
func place_ahead(id: int, d: float) -> bool:
	var fwd := -game.camera.global_transform.basis.z as Vector3
	var f := Vector2(fwd.x, fwd.z).normalized()
	for turn in [0.0, 0.15, -0.15, 0.3, -0.3, 0.5, -0.5, 0.8, -0.8, 1.2, -1.2, 1.8, -1.8, 2.5, -2.5]:
		var p := xz(0) + f.rotated(turn) * d
		if (stage.world.can_walk(xz(0).x, xz(0).y, p.x, p.y, 0.8) or d > 25.0) and put(id, p):
			return true
	return false

func whisper() -> String:
	return str(ui.words.whisper_text)

## The key of the message on screen: "" none, "?" a text that is not a named row of this feature.
func message_key(text: String) -> String:
	if text == "":
		return ""
	for k in Strings.TABLE:
		if not (str(k).begins_with("soc_") or str(k).begins_with("err_") or str(k).begins_with("song_msg_")):
			continue
		var s: String = Strings.t(k)
		var cut := s.find("{0}")
		if s == text or (cut >= 0 and text.begins_with(s.substr(0, cut)) and text.ends_with(s.substr(cut + 3)) and text.length() >= s.length() - 3):
			return k
	return "?"

## A line that names a creature has to name the one that was asked for: "somebody else is with you" is no answer.
func about(key: String, text: String, id: int) -> bool:
	return not Strings.t(key).contains("{0}") or text.contains(str(sui.info_for(id).name))

func clean(flags := AI_OFF | GOD, clock := NOON) -> void:
	stage.debug_now({"op": 6, "a": flags})
	stage.debug_now({"op": 5, "a": clock})
	var guard := 0
	while int(stage.cur.active) >= 0 and guard < 40:      # an unwanted fight: its foe is put down
		sui._send({"verb": 6}, "flee")
		await ticks(20)
		guard += 1
	sui.duel.leave()
	sui.cancel_verb()
	ui.clear_selection()
	stage.debug_now({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
	put(0, home)
	while int(stage.cur.get("song", {}).get("fleeing", 0)) > 0 and guard < 80:      # one that was scared in the last attempt has to get over it
		await ticks(5)
		guard += 1
	await ticks(3)
	await frames(2)
	ui.words.whisper_text = ""

## The wild runs again (they were frozen only while things were put in place). The player cannot die of it.
func wake() -> void:
	stage.debug_now({"op": 6, "a": GOD})

func keep_shot(name: String) -> void:
	if shots_dir == "":
		return
	await frames(5)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(shots_dir)
	root.get_texture().get_image().save_jpg(shots_dir.path_join(name + ".jpg"), 0.9)
	print("wrote ", name)

func started(id: int) -> String:
	var s: Dictionary = stage.cur.get("song", {})
	if sui.duel.want and int(s.get("singer", 0)) == id and str(s.get("phase", "idle")) != "idle":
		return "song"
	var act: Dictionary = stage.cur.social.action
	if int(act.verb) == 11 and int(act.get("target", id)) == id:
		return "skill"
	return ""

## One attempt at `id` and how it ended. by: "click" (B, then a click on it), "tab", "ring" (a click, then Befriend on the ring).
func attempt(id: int, budget: int, by := "click") -> Dictionary:
	ui.words.whisper_text = ""
	var t0 := int(stage.cur.tick)
	var direct := false
	match by:
		"tab":
			sui.select_id(id)
			press(KEY_TAB)
			await frames(1)
			if ui.ring.visible:                 # a creature with no song: Tab opens the mode ring
				ui.ring.choose_mode(&"befriend")
		"ring":
			if clickable(id) and not bool(ent(id).get("hostile", false)):      # with no verb armed a click on an angry one is a bite (A232), so that one is picked with Tab
				click(screen_of(id))
				await frames(2)
			if int(ui.selected.get("id", -1)) != id:
				sui.select_id(id)
				direct = true
			ui.ring.choose_mode(&"befriend")
		_ when bool(ent(id).get("hidden", false)):
			direct = true                   # asleep in its burrow: there is nothing on screen to click, so the question goes to the stage itself
			sui.start_social(id)
		_:
			press(KEY_B)
			if clickable(id):
				if sui.locked_id != id and int(stage.cur.active) < 0 and int(stage.cur.respawn_ticks) <= 0:      # in a fight B itself is the answer
					ui.words.whisper_text = ""            # B took a nearer one: what counts is what the click on this one says
					click(screen_of(id))
					await frames(1)
					if sui.locked_id != id and whisper() == "":
						print("   the click at %s on #%d (%.0f m) got #%d; walking to %s" % [screen_of(id), id, dist(id), sui.locked_id, island.player_input.destination])
			else:
				direct = true                       # off screen or behind a rise from this camera: the player would turn it; the question is the same
				sui.start_social(id)
	var heard: Array = []
	var last := ""
	var pressed_at := -100
	while int(stage.cur.tick) - t0 < budget:
		if keep_alive > 0:
			stage.debug_now({"op": 4, "id": keep_alive, "x": -1.0, "z": -1.0})
		if whisper() != last:
			last = whisper()
			if last != "":
				heard.append(last)
		var st := started(id)
		if st != "" :
			return {"how": st, "told": heard, "t": int(stage.cur.tick) - t0, "direct": direct}
		var key := message_key(last)
		if key != "" and key != "?" and not key.begins_with("soc_hint") and about(key, last, id):
			return {"how": "told", "told": heard, "t": int(stage.cur.tick) - t0, "direct": direct}
		# a creature with no song: once the walk is over, key 1 is the interaction
		if not sui.duel.want and sui._pursuit == null and sui._pending_social == null and ui.mode == &"befriend" and int(ui.selected.get("id", -1)) == id \
				and int(stage.cur.order.verb) <= 1 and int(stage.cur.tick) - pressed_at > 40 and int(stage.cur.tick) - t0 > 6:
			pressed_at = int(stage.cur.tick)
			press(KEY_1)
		await process_frame
	return {"how": "", "told": heard, "t": int(stage.cur.tick) - t0, "direct": direct}

func judge(name: String, r: Dictionary) -> bool:
	var keys: Array = (r.told as Array).map(func(s): return message_key(s))
	var line := "%-34s %-7s %4d ticks  %s%s" % [name, r.how if r.how != "" else "NOTHING", r.t, " | ".join(r.told), "  (not on screen)" if r.direct else ""]
	print("ROW ", line)
	unseen += 1 if r.direct else 0
	clicked += 0 if r.direct else 1
	rows.append(line)
	if report:
		return r.how != ""
	return check(r.how != "", "%s: %s%s" % [name, r.how if r.how != "" else "neither started nor told (%d ticks)" % r.t, " " + str(keys) if not keys.is_empty() else ""])

func told(r: Dictionary, key: String, name: String) -> void:
	if not report:
		check((r.told as Array).any(func(s): return message_key(s) == key), "%s says %s (%s)" % [name, key, str(r.told)])

func first_of(species: int) -> int:
	for i in range(1, stage.cur.entities.size()):
		var e := ent(i)
		if int(e.species) == species and not bool(e.dead) and not bool(e.get("family", false)):
			return i
	return -1

func boot() -> bool:
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = isl == "greybox"
	game.settings.island = isl
	game.settings.grass = 3000
	game.settings["onboarding"] = 0x1ff
	game.settings["language"] = "es"
	var params = TerrainCache.game_params(1, isl) if isl == "greybox" else TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params, "user://terrain-secrets")
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new(), "user://terrain-secrets")
	game.set_island(entry)
	game.goto_island()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null and not current_scene._building:
			break
	await frames(30)
	island = current_scene
	if not check(island != null and island.get("stage_ui") != null, "the valley opens (%s)" % isl):
		return false
	sui = island.stage_ui
	ui = sui.ui
	stage = game.stage
	stage.timescale = 4.0
	stage.paused = false
	home = xz(0)
	return true

func finish() -> void:
	check(log.errors.is_empty(), "no script errors (%d: %s)" % [log.errors.size(), str(log.errors.slice(0, 3))])
	print("attempts: %d with the creature on screen, %d without" % [clicked, unseen])
	OS.remove_logger(log)
	print("social any test (%s): %d checks, %d failures" % [isl, checks, failures])
	quit(1 if failures else 0)

func _run() -> void:
	if not await boot():
		return finish()
	if isl == "greybox":
		await _prologue_cases()
	else:
		await _species_cases()
	await _reach_cases()
	finish()

# --- the eight species, state by state ----------------------------------------------------------------------------------------------

## Puts a creature far from everything; returns where.
func _park(id: int) -> Vector2:
	for i in 400:
		var p := home + Vector2(260.0 + i, 0).rotated(float(i) * 2.39996)
		if put(id, p):
			return p
	return xz(id)

func _species_cases() -> void:
	var garfio := first_of(3)
	await clean()
	_park(garfio)              # he hunts: a visit in the middle of another species' attempt is not what that attempt is about
	for sp in NAMES.size():
		var id := first_of(sp)
		if not check(id > 0, "%s lives in the valley" % NAMES[sp]):
			continue
		var nm: String = NAMES[sp]
		await clean()
		place_ahead(id, 12.0)
		await ticks(2)
		wake()
		judge(nm + " near", await attempt(id, BUDGET_NEAR))
		await clean()
		place_ahead(id, 12.0)
		await ticks(2)
		wake()
		judge(nm + " near, by the ring", await attempt(id, BUDGET_NEAR, "ring"))
		await clean()
		place_ahead(id, 60.0)
		await ticks(2)
		wake()
		judge(nm + " 60 m away", await attempt(id, BUDGET_FAR))
		await clean()
		place_ahead(id, 40.0)
		await ticks(2)
		wake()
		judge(nm + " 40 m away, Tab", await attempt(id, BUDGET_FAR, "tab"))
		await clean(AI_OFF | GOD, NIGHT)
		place_ahead(id, 12.0)
		await ticks(2)
		wake()
		judge(nm + " at night", await attempt(id, BUDGET_NEAR))
		# awake: it moves, flees or turns on the player by its own rules
		await clean(GOD)
		place_ahead(id, 22.0)
		await ticks(2)
		judge(nm + " awake and free", await attempt(id, BUDGET_FAR))
		# out of breath
		await clean()
		place_ahead(id, 7.0 if sp >= 5 else 12.0)
		stage.debug_now({"op": 4, "id": 0, "x": -1.0, "z": 0.0})
		wake()
		judge(nm + ", player out of breath", await attempt(id, BUDGET_NEAR))
		# in the middle of a jump
		await clean()
		place_ahead(id, 12.0)
		await ticks(2)
		wake()
		island.player_input.request_jump()
		await ticks(1)
		judge(nm + ", player in the air", await attempt(id, BUDGET_NEAR))
		# it cannot come to the player (frozen): the player has to do all the walking
		await clean()
		place_ahead(id, 12.0)
		await ticks(2)
		judge(nm + " that does not come", await attempt(id, BUDGET_NEAR))
		await clean()
		_park(id)                       # out of the way of the next one
	# in a fight: one with Garfio, and a try at each of the others
	await clean(GOD)
	var foe := first_of(3)
	place_ahead(foe, 6.0)
	var g := 0
	while int(stage.cur.active) < 0 and g < 60:
		sui.pointer_orders([{"verb": 5, "target": foe, "move": 0}], "test bite")
		await ticks(5)
		g += 1
	if check(int(stage.cur.active) >= 0, "a fight with Garfio is on"):
		keep_alive = foe
		for sp in NAMES.size():
			var id := first_of(sp)
			if sp != 3 and id > 0:
				put(id, xz(0) + Vector2(9, 0).rotated(sp))
				var r := await attempt(id, 60)
				judge(NAMES[sp] + ", in a fight", r)
				told(r, "soc_in_fight", NAMES[sp] + ", in a fight")
				check(report or int(stage.cur.active) >= 0, "and the fight goes on")
	keep_alive = -1
	# dead ones, last: they do not come back
	for sp in NAMES.size():
		var id := first_of(sp)
		if id <= 0:
			continue
		await clean()
		place_ahead(id, 10.0)
		stage.debug_now({"op": 3, "id": id})
		await ticks(3)
		await frames(3)
		var r := await attempt(id, 60)
		judge(NAMES[sp] + ", dead", r)
		told(r, "soc_dead", NAMES[sp] + ", dead")
		_park(id)
	# scenery that only looks alive
	var fauna = island.get_node_or_null("RadialFauna")
	if check(fauna != null and not fauna.animals.is_empty(), "the sea bells drift offshore"):
		await clean()
		var bell: Node3D = fauna.animals[0].creature
		ui.words.whisper_text = ""
		if sui.has_method("scenery_at"):
			bell.visible = true
			var key: String = sui.scenery_at(bell.global_position + Vector3(0, 7, 8), Vector3(0, -6, -8).normalized())
			check(key == "soc_sea_bell", "a ray through a sea bell finds it (%s)" % key)
			sui.say(key)
		judge("cuarteta (scenery)", {"how": "told" if whisper() != "" else "", "told": [whisper()], "t": 0, "direct": false})

# --- the prologue's own creatures: herd, raiders, siblings ---------------------------------------------------------------------------

func _nest(kind: String) -> Dictionary:
	for n in stage.cur.get("nests", []):
		if str(n.kind) == kind:
			return n
	return {}

func _prologue_cases() -> void:
	var herd := _nest("grazer")
	var raiders := _nest("raider")
	var who := {"herd leader": int(herd.leader), "herd member": int(herd.members[1]), "raider scout": int(raiders.members[0]),
		"raider guard": int(raiders.members[2]), "raider leader": int(raiders.leader), "sibling": 0, "zanco": first_of(1), "garfio": first_of(3)}
	for i in range(1, stage.cur.entities.size()):
		if bool(ent(i).get("family", false)):
			who.sibling = i
	for nm in who:
		var id: int = who[nm]
		var back := xz(id)
		for far in [10.0, 45.0]:
			await clean()
			place_ahead(id, far)
			await ticks(2)
			wake()
			var r := await attempt(id, BUDGET_NEAR if far < 20.0 else BUDGET_FAR)
			judge("%s %d m" % [nm, int(far)], r)
			if nm == "sibling":
				told(r, "soc_in_pack", nm)
		await clean()
		place_ahead(id, 10.0)
		await ticks(2)
		wake()
		judge(nm + ", by the ring", await attempt(id, BUDGET_NEAR, "ring"))
		await clean(GOD)
		place_ahead(id, 20.0)
		await ticks(2)
		judge(nm + ", awake and free", await attempt(id, BUDGET_FAR))
		await clean()
		put(id, back)
	# the herd at its own nest, from across the valley, on foot, with everybody awake
	await clean(GOD)
	judge("herd leader at its nest", await attempt(int(herd.leader), 1500))
	if not report:
		await ticks(600)
		check(dist(int(herd.leader)) < 8.0 and int(_nest("grazer").scatter_t) == 0, "the player walked up to the leader and the herd stayed (%.1f m)" % dist(int(herd.leader)))
		# words for states a test cannot bring about in a minute: the state is written on the tick's own copy, and the question asked at once
		var z: int = who.zanco
		await clean()
		stage.cur.entities[z]["bonded"] = true
		check(sui.social_blocker(z) == "soc_friend", "a friend: %s" % sui.social_blocker(z))
		sui.start_social(z)
		check(message_key(whisper()) == "soc_friend" and not sui.duel.want, "a friend is told so, and no song screen opens (%s)" % whisper())
		stage.cur.entities[z]["bonded"] = false
		stage.cur.entities[z]["hidden"] = true
		check(sui.social_blocker(z) == "soc_asleep", "asleep: %s" % sui.social_blocker(z))
		stage.cur.entities[z]["hidden"] = false
		stage.cur.entities[z]["family"] = true
		check(sui.social_blocker(z) == "soc_friend_pack", "family that is not with you: %s" % sui.social_blocker(z))
		stage.cur.entities[z]["family"] = false
		_every_reason()
	# the raiders at their mound: hostile inside their ground
	await clean(GOD)
	judge("raider leader at its mound", await attempt(int(raiders.leader), 1500))
	if not report:
		await _bite_cooling_is_quiet()
	# down: between the death and the new body
	await clean(0)
	var foe: int = first_of(3)
	place_ahead(foe, 5.0)
	stage.debug_now({"op": 4, "id": 0, "x": 1.0, "z": -1.0})
	stage.timescale = 1.0
	var g := 0
	while int(stage.cur.respawn_ticks) <= 0 and g < 3000:
		if g % 60 == 0:
			stage.debug_now({"op": 4, "id": 0, "x": 1.0, "z": -1.0})
			if int(stage.cur.active) < 0:
				sui.pointer_orders([{"verb": 5, "target": foe, "move": 0}], "test bite")
		await process_frame
		g += 1
	if check(int(stage.cur.respawn_ticks) > 0, "the player fell"):
		# the death scene has the keys now (any key skips it), so the question is put to the stage itself
		sui.start_social(int(who.zanco))
		check(report or message_key(whisper()) == "soc_down", "player down: %s" % whisper())
	stage.timescale = 4.0
	await ticks(60)

## Owner, 2026-12-22: a bite ordered during its cooldown says nothing. The mound's bite is the one that cools in play: its bar pulses instead.
func _bite_cooling_is_quiet() -> void:
	await clean()
	var m := _nest("raider")
	if not check(str(m.get("state", "")) == "alive", "the mound stands"):
		return
	for id in m.members:
		_park(int(id))          # or the first bite starts a fight with a defender
	var at := Vector2(float(m.x), float(m.z))
	put(0, at + Vector2(2.5, 0.0))
	stage.timescale = 1.0
	await ticks(5)
	var bar: MeshInstance3D = island.first_loop_markers.bars["raider"]
	var line := Strings.t("err_cooldown")
	ui.words.whisper_text = ""
	var rejected := 0
	var hp0 := float(m.hp)
	var said := false
	var pulsed := false
	for i in 600:
		if i % 12 == 0:
			island._click_nest(Vector3(at.x, game.ground(at.x, at.y), at.y))
		await process_frame
		for ev in stage.cur.get("route_events", []):
			rejected += 1 if str(ev.reason) == "on_cooldown" else 0
		said = said or whisper() == line
		pulsed = pulsed or bar.scale.y > 1.05
		if pulsed and i > 120:
			break
	await keep_shot("bite_cooling")
	# a click on the mound now goes on biting by itself (play notes 2026-12-24): the clicks during the cooldown are answered by the bar and no longer reach C
	check(float(_nest("raider").hp) < hp0, "the mound is being bitten (%.0f -> %.0f, %d refused by C)" % [hp0, float(_nest("raider").hp), rejected])
	check(not said, "and no line says to wait")
	check(pulsed, "the mound's bar pulses instead")
	check(not sui.bite_cooling("busy (cooldown)", sui._bite_tick) and not sui.bite_cooling("no_stamina", sui._bite_tick) and not sui.bite_cooling("on_cooldown", sui._bite_tick + 30), "only the bite's cooldown is quiet")
	stage.timescale = 4.0

## Every reason the C world can give has words of its own, in both languages.
func _every_reason() -> void:
	var bad: Array = []
	for code in [-2, -3, -4, -5, -6, -7, -8, -9, -10, -11, -12, -13, -14, -15, -16, -17, -18, -19, -20, -21, -22, -23, -24, -25, -26, -27, -28, -29, -30]:
		var why := str(CporeWorld.order_error(code))
		if why != "ok" and why != "invalid command or value" and not why.begins_with("dash") and Strings.order_reason(why) == "err_other":
			bad.append("%d %s" % [code, why])
	for b in ["cliff", "water", "edge", "creature", "unreachable", "obstacle"]:
		if Strings.order_reason(b) == "err_other":
			bad.append(b)
	for k in Strings.TABLE:
		if (str(k).begins_with("soc_") or str(k).begins_with("err_")) and (Strings.TABLE[k].size() != 2 or Strings.TABLE[k][0] == Strings.TABLE[k][1]):
			bad.append(k)
	check(bad.is_empty(), "every refusal of the C world has its own words (%s)" % str(bad))

# --- places: no straight way, and no way at all --------------------------------------------------------------------------------------

func _go_ok(p: Vector2) -> bool:
	return int(stage.world.command_input("go %.3f %.3f" % [p.x, p.y]).rc) == 0

func _spot(want_route: bool, id: int) -> Vector2:
	for i in 6000:
		var r := 24.0 + float(i % 60)
		var p := home + Vector2(r, 0).rotated(float(i) * 2.39996)
		if stage.world.can_walk(home.x, home.y, p.x, p.y, 0.8):
			continue
		if _go_ok(p) == want_route and put(id, p):
			return p
	return Vector2.INF

func _reach_cases() -> void:
	var singer := -1
	for sp in [1, 0, 2, 4, 5]:
		for i in range(1, stage.cur.entities.size()):
			if int(ent(i).species) == sp and not bool(ent(i).dead) and not bool(ent(i).get("family", false)) and singer < 0 and not (_nest("grazer").get("members", []) as Array).has(i) \
					and not (_nest("raider").get("members", []) as Array).has(i):
				singer = i
	if not check(singer > 0, "somebody is left to call"):
		return
	await clean()
	var p := _spot(true, singer)
	if check(p != Vector2.INF, "a spot with no straight way but a way round (%s)" % str(p)):
		await ticks(2)
		var r := await attempt(singer, 1500)
		judge("behind an obstacle", r)
		if not report:
			check(r.how == "song", "the walk goes round and the song starts (%s)" % r.how)
	await clean()
	p = _spot(false, singer)
	if check(p != Vector2.INF, "a spot nobody can walk to (%s)" % str(p)):
		await ticks(2)
		var d0 := dist(singer)
		var r := await attempt(singer, 1500)
		judge("out of reach", r)
		if not report:
			check(r.how == "song" or dist(singer) < d0 or r.t < 40, "the player went as near as it could (%.0f -> %.0f m)" % [d0, dist(singer)])
			await ticks(20)
			check(float(ent(0).speed) < 0.2 and int(stage.cur.order.verb) <= 1, "and stands still afterwards")
