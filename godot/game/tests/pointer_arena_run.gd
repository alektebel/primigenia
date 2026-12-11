extends SceneTree
# A232 pointer arena, scripted (pointer-3 / T3): the real island with pointer mode on and one Espinodo, driven by simulated mouse events for ~30 s.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://game/tests/pointer_arena_run.gd -- shots=<dir>
# Prints POINTER_RUN lines; exit 0 when the foe lost HP to the auto-bite and no script error was printed (the caller greps stderr).
# `shots=<dir>` saves JPG stills there: target ring, the real dash (pointer-2): mid-dash streak with one pip empty, defeat line.

var game
var isl
var shots := ""
var log_lines: Array = []

func _initialize() -> void:
	_run.call_deferred()

func say(s: String) -> void:
	print("POINTER_RUN " + s)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await process_frame

func shot(name: String) -> void:
	if shots == "":
		return
	await frames(3)
	var img: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots)
	img.save_jpg(shots.path_join(name + ".jpg"), 0.88)
	say("shot " + name)

func ev_btn(index: int, pressed: bool, pos: Vector2) -> void:
	root.warp_mouse(pos)
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = pos
	isl._unhandled_input(e)

func screen_of(world: Vector3) -> Vector2:
	return game.camera.unproject_position(world)

func foe_screen() -> Vector2:
	var e: Dictionary = isl.stage.cur.entities[1]
	return screen_of(Vector3(e.x, game.visual_ground(e.x, e.z) + 0.6, e.z))

func ground_screen(dx: float, dz: float) -> Vector2:
	var p: Vector3 = isl.player_pos
	return screen_of(Vector3(p.x + dx, game.visual_ground(p.x + dx, p.z + dz), p.z + dz))

func _charges() -> int:
	return int(isl.stage.cur.combat.fighters[0].charges) if not isl.stage.cur.combat.fighters.is_empty() else -1

func foe_hp() -> float:
	return float(isl.stage.cur.entities[1].hp)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.pointer_mode = true
	game.pointer_arena = true
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.enter_island("pointer")
	var waited := 0
	while waited < 6000:
		await process_frame
		waited += 1
		isl = current_scene
		if isl != null and isl.get("stage_ui") != null and isl.get("stage") != null and not isl.stage.cur.is_empty() and isl.hosts.has(1) and isl.get("chase") != null and isl.camera != null:
			break
	if isl == null or isl.get("stage_ui") == null:
		say("FAIL the island never came up")
		quit(1)
		return
	await frames(40)
	var ents: Array = isl.stage.cur.entities
	say("island up after %d frames; entities %d; pointer %s; foe species %s hp %.0f; player hp %.0f" % [waited, ents.size(), str(isl.stage_ui.pf.enabled), str(ents[1].species), foe_hp(), float(ents[0].hp)])
	var hp0 := foe_hp()
	var php0 := float(ents[0].hp)
	# 1. a ground click: the player walks (GO)
	ev_btn(MOUSE_BUTTON_LEFT, true, ground_screen(3.0, 0.0))
	await frames(3)
	ev_btn(MOUSE_BUTTON_LEFT, false, ground_screen(3.0, 0.0))
	await secs(1.0)
	# 2. a click on the foe: lock + repeating bite (the approach starts the fight)
	ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen())
	await frames(4)
	ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen())
	var t0 := Time.get_ticks_msec()
	while int(isl.stage.cur.active) < 0 and Time.get_ticks_msec() - t0 < 12000:
		await process_frame
	while int(isl.stage.cur.active) < 0 and Time.get_ticks_msec() - t0 < 40000:
		ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen())
		await frames(3)
		ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen())
		await secs(2.0)
		var pe: Dictionary = isl.stage.cur.entities[0]
		var fe: Dictionary = isl.stage.cur.entities[1]
		say("approach: tick %d dist %.1f order verb %d err %d foe hp %.0f" % [int(isl.stage.cur.tick), Vector2(pe.x - fe.x, pe.z - fe.z).length(), int(isl.stage.cur.order.verb), int(isl.stage.cur.error), float(fe.hp)])
	say("fight active=%d after %d ms" % [int(isl.stage.cur.active), Time.get_ticks_msec() - t0])
	await secs(2.5)
	await shot("1-target-ring")
	# 3. charge a heavy bite (hold on the foe), then a right-button dash toward the cursor (the core may refuse it until T2 lands)
	ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen())
	await secs(0.7)
	await shot("charge-ring")
	ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen())
	await secs(1.0)
	# the real dash (T2): right tap toward a ground point beside the foe; the stage is paused on the first tick the core says `dashing` (stable still: streak, one pip empty)
	var to := ground_screen(-4.0, 3.0)
	var ch0 := _charges()
	ev_btn(MOUSE_BUTTON_RIGHT, true, to)
	await secs(0.45)
	await shot("2-dash-line-and-pips")        # real charges now (2 full pips), the line cut at the level's length
	ev_btn(MOUSE_BUTTON_RIGHT, false, to)
	var td0 := Time.get_ticks_msec()
	var saw_dash := false
	while Time.get_ticks_msec() - td0 < 6000:
		await process_frame
		var f0: Dictionary = isl.stage.cur.combat.fighters[0]
		if bool(f0.dashing):
			saw_dash = true
			await frames(2)           # the streak and the lunge pick the state up
			if bool(isl.stage.cur.combat.fighters[0].dashing):
				break
	isl.stage.paused = true
	say("dash seen %s; charges %d -> %d; refill %d" % [str(saw_dash), ch0, _charges(), int(isl.stage.cur.combat.fighters[0].refill)])
	await shot("4-mid-dash-streak-pips")
	isl.stage.paused = false
	await secs(0.6)
	# a second and a third dash at once: the third has no charge (quiet, the pips shake)
	for k in 2:
		ev_btn(MOUSE_BUTTON_RIGHT, true, ground_screen(3.0, 4.0))
		await frames(2)
		ev_btn(MOUSE_BUTTON_RIGHT, false, ground_screen(3.0, 4.0))
		await secs(0.5)
	say("after 3 dash taps: charges %d" % _charges())
	await secs(1.2)
	say("charges after refill: %d" % _charges())
	# 4. a ground click inside the fight, a hold (follow), then back onto the foe; the middle drag turns the camera
	ev_btn(MOUSE_BUTTON_LEFT, true, ground_screen(0.0, -5.0))
	await secs(0.4)
	ev_btn(MOUSE_BUTTON_LEFT, false, ground_screen(0.0, -5.0))
	await secs(1.0)
	var yaw0: float = isl.chase.yaw
	ev_btn(MOUSE_BUTTON_MIDDLE, true, Vector2(640, 360))
	var m := InputEventMouseMotion.new()
	m.position = Vector2(700, 360)
	m.relative = Vector2(60, 0)
	isl._unhandled_input(m)
	ev_btn(MOUSE_BUTTON_MIDDLE, false, Vector2(700, 360))
	say("middle drag yaw %.3f -> %.3f view_yaw %.3f lock_off %.3f" % [yaw0, isl.chase.yaw, isl.chase.view_yaw, isl.chase.lock_off])
	# 5. keep clicking the foe for the rest of the ~30 s
	var end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < end and int(isl.stage.cur.get("outcome", 0)) == 0:
		if foe_hp() <= 0.0:
			break
		ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen())
		await frames(3)
		ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen())
		await secs(1.5)
	var hp1 := foe_hp()
	say("foe hp %.1f -> %.1f; player hp %.1f -> %.1f; outcome %d; tick %d" % [hp0, hp1, php0, float(isl.stage.cur.entities[0].hp), int(isl.stage.cur.get("outcome", 0)), int(isl.stage.cur.tick)])
	var bites := 0
	for o in isl.stage_ui.attack_orders:
		if str(o.order).begins_with("pointer"):
			bites += 1
	say("pointer orders sent: %d; last fighters[0] keys %s" % [bites, str(isl.stage.cur.combat.fighters[0].keys()) if isl.stage.cur.combat.fighters.size() > 0 else "[]"])
	if shots != "" and int(isl.stage.cur.get("outcome", 0)) == 0 and foe_hp() > 0.0:
		# 6. the defeat line: the player is down to 1 HP; the Espinodo does the rest
		isl.stage.debug_now({"op": 4, "id": 0, "x": 1.0, "z": -1.0})
		var td := Time.get_ticks_msec()
		while int(isl.stage.cur.get("outcome", 0)) != 2 and Time.get_ticks_msec() - td < 20000:
			await process_frame
		say("defeat outcome %d" % int(isl.stage.cur.get("outcome", 0)))
		await secs(1.4)
		await shot("3-defeat-line")
	quit(0 if hp1 < hp0 else 3)
