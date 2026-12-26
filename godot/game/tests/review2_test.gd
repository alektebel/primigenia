extends "res://game/tests/goals_test.gd"
# Hostile review 2 (docs/briefs/alpha-candidate-4-result.md, pass 2): the reviewer's own steps at the reed and the mound, with the mouse's own handlers.
# Debug teleports only bring the bodies together; every click goes through the island's click path.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/review2_test.gd -- seed=1
const Pointer := preload("res://game/player/pointer.gd")
const LSession := preload("res://game/stage/lineage_session.gd")
var in_mound := 0                    # frames with the camera inside the mound
var fight_frames := 0

func _tp(id: int, x: float, z: float) -> void:
	game.stage.world.debug({"op": 1, "id": id, "x": x, "z": z})

func _settle() -> void:
	game.stage.paused = false
	await ticks(1)
	game.stage.paused = true
	await frames(90)

func _nest(kind: String) -> Dictionary:
	return Guide.nest(state(), kind)

func _above(p: Vector2, up: float) -> Vector2:
	return game.camera.unproject_position(Vector3(p.x, game.visual_ground(p.x, p.y) + up, p.y))

func _left(at: Vector2) -> void:         # what island.gd does with a left click
	if sui.pf.left_press(at):
		sui.pf.left_release()
	else:
		island._click(at, false)

func _play() -> void:
	game.stage.timescale = 1.0
	var mound := _nest("raider")
	var m := Vector2(mound.x, mound.z)
	var raiders: Array = mound.members
	await until(func(): return int(_nest("raider").raiders) != 0, 600)
	await ticks(3)
	for i in range(1, state().entities.size()):      # the thief is stopped: it lets the egg go (A263.2: play opens with the egg in its tusks), and the player picks it up
		if sui._on_raid(i):
			game.stage.world.debug({"op": 3, "id": i})
	var t0 := tick()
	while not fq.quest.done_at.has("egg_back") and tick() < t0 + 400:
		await _do(fq.front())
		await ticks(1)
	check(fq.quest.done_at.has("egg_back"), "stopping the thief and picking the egg up closes the egg task (tick %d)" % tick())
	_keys_up()
	island.player_input.clear_destination()
	await ticks(2)
	# H: both open tasks are on the card
	var also: Array = ui.quest_card.model.get("also", [])
	var titles := [String(ui.quest_card.model.get("step_title", ""))] + also
	check("Haz un amigo" in titles and "Destruye el nido saqueador" in titles, "both open tasks are named on the card (%s)" % str(titles))
	# B: the reed answers on its top
	var herd := _nest("grazer")
	var reed := Vector2(herd.food_x, herd.food_z)
	_tp(0, reed.x + 2.5, reed.y + 2.5)
	await _settle()
	for up: float in [0.1, 0.8, 1.35]:
		island.player_input.clear_destination()
		_left(_above(reed, up))
		var to = island.player_input.destination
		check(to != null and (to as Vector2).distance_to(reed) < 0.2, "a click on the reed %.1f m up goes to the reed (%s, reed %s)" % [up, to, reed])
	island.player_input.clear_destination()
	# E: the diamond belongs to the leader: under its own height above its head when the player stands with it
	var lead := int(herd.leader)
	_tp(0, float(ent(lead).x) + 4.0, float(ent(lead).z))
	await _settle()
	for it in ui.goal_mark.items:
		if "herd" in String(it.key):
			var over: float = it.world.y - game.visual_ground(it.world.x, it.world.z) - island.hosts[lead].height()
			check(over < 0.8, "the leader's mark hangs %.2f m over its head" % over)
	# B: a raider at home is bitten, wherever it stands and whatever its mood
	for id in raiders:
		if bool(ent(int(id)).dead):
			continue
		_tp(0, float(ent(int(id)).x) + 2.5, float(ent(int(id)).z) + 2.5)
		await _settle()
		if int(state().active) >= 0:
			break
		var a: Dictionary = sui._anchor(int(id))
		var at: Vector2 = game.camera.unproject_position(a.pos + Vector3.UP * float(a.height) * 0.5)
		state().entities[int(id)].hostile = false        # as it is after a defeat or while it cools down: the reviewer clicked such raiders 13 times and got the ring
		var got: int = sui.pointer_pick_foe(at)
		check(got > 0 and got in raiders.map(func(r): return int(r)), "a click on raider %d (hostile %s) bites, it does not open the ring (%d)" % [id, ent(int(id)).get("hostile"), got])
	# C: the fight at the mound: the camera stays out of it
	var foe := -1
	for id in raiders:
		if not bool(ent(int(id)).dead):
			foe = int(id)
			break
	_tp(foe, m.x + 2.6, m.y)
	_tp(0, m.x - 2.6, m.y + 0.5)
	await _settle()
	game.stage.paused = false
	_pbite(foe)
	var top: float = game.visual_ground(m.x, m.y) + 1.7
	var hid := 0
	for f in 900:
		await frames(1)
		if f % 30 == 0 and int(state().active) >= 0:
			_pbite(int(state().active) + 1)
		var c: Vector3 = game.camera.global_position
		if int(state().active) >= 0 and not bool(me().dead):
			fight_frames += 1
			hid += int(Pointer.hit_solid(c, (island.hosts[0].global_position + Vector3.UP * 0.6 - c).normalized(), Vector3(m.x, top - 1.7, m.y), 1.3, 1.3) < c.distance_to(island.hosts[0].global_position) - 0.5)
			in_mound += int(c.y < top - 1.7 * clampf((Vector2(c.x, c.z).distance_to(m) - 1.4) / 1.05, 0.0, 1.0) and Vector2(c.x, c.z).distance_to(m) < 2.45)      # the wall: 1.7 m to 1.4 m from the middle, down to the ground at 2.45
	check(fight_frames > 60 and in_mound == 0, "the camera is never inside the mound in its fight (%d of %d frames)" % [in_mound, fight_frames])
	print("review2: the mound stands between the camera and the player in %d of %d frames" % [hid, fight_frames])
	# D: the end card waits for the fight to be over
	foe = -1
	for id in raiders:
		if not bool(ent(int(id)).dead):
			foe = int(id)
	if int(state().active) < 0:
		await until(func(): return not bool(me().dead) and int(state().respawn_ticks) <= 0, 1200)
		_tp(0, float(ent(foe).x) + 1.5, float(ent(foe).z))
		await ticks(1)
		_pbite(foe)
		await until(func(): return int(state().active) >= 0, 600)
	for s in fq.quest.steps():
		fq.quest.done_at[String(s.id)] = 1
	fq.quest.step = fq.quest.steps().size()
	var fighting := int(state().active) >= 0
	fq._end_soon(0.0)
	await frames(30)
	check(fighting and not (ui.end_card.open and int(state().active) >= 0), "the end card does not open in a fight (fighting %s, open %s)" % [fighting, ui.end_card.open])
	for id in raiders:
		game.stage.world.debug({"op": 3, "id": int(id)})
	check(await until(func(): return ui.end_card.open, 2400), "and opens when it is over")
	ui.end_card.keep()
	fq.quest.done_at.clear()
	# B + C: the mound answers on its whole shape, with one of your own standing inside it, and its bar falls
	for e in state().entities:
		if bool(e.get("family", false)):
			_tp(int(e.id), m.x, m.y)
			break
	_tp(0, m.x + 5.0, m.y + 1.0)
	await _settle()
	game.stage.paused = false
	await until(func(): return int(state().active) < 0, 1200)
	for id in raiders:                   # a debug kill in a fight does not take the ones waiting in it
		if not bool(ent(int(id)).dead):
			game.stage.world.debug({"op": 3, "id": int(id)})
	for id in raiders:                   # where they fell depends on the fight; a body in front of the mound takes the click (to eat it), and this is about the mound
		_tp(int(id), m.x + 30.0, m.y + 30.0)
	await ticks(60)                      # the bite of the fight cools down
	var hp0 := float(_nest("raider").hp)
	for up: float in [0.3, 1.1]:
		var before := hp0
		game.stage.paused = false
		_left(_above(m, up))
		await until(func(): return float(_nest("raider").hp) < before, 600)
		var hp := float(_nest("raider").hp)
		if hp >= before:
			print("  mound click: error %s active %s dead %s at %s mound %s picked %s dest %s" % [state().get("last_error", state().get("error")), state().active, me().dead, _here(), m, state().get("order", ""), island.player_input.destination])
		check(hp < before, "a click on the mound %.1f m up bites it (%.0f -> %.0f)" % [up, before, hp])
		check(absf(island.first_loop_markers.bars.raider.scale.x / island.first_loop_markers._bar_k - hp / float(mound.hp_max)) < 0.02, "and its bar shows it")
		hp0 = hp
		await ticks(50)
	check(bool(island.first_loop_markers.bars.raider.material_override.billboard_keep_scale), "the engine keeps the bar's length")

func _report() -> void:
	# G: the advice after a defeat can be followed: the first growth needs the mound broken
	for k in ["pointer_defeat", "pointer_defeat_hit"]:
		var row: Array = Strings.TABLE[k]
		check(not "grow" in String(row[0]) and not "crece" in String(row[1]), "%s does not say to grow (%s)" % [k, row[1]])
	# D: a name of our files is nobody's name
	var ls = LSession.new()
	check(ls.has_method("shown_name") and ls.call("shown_name", "Starter E: First loop gen 1") == "" and ls.call("shown_name", "Pico gen 2") == "Pico", "a cousin has the player's name for it, or none")
	print("review2 seed=%d camera in mound %d/%d" % [seed_n, in_mound, fight_frames])
