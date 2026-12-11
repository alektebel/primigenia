extends SceneTree
# pointer-5 (T5) scripted run: the real island, pointer arena with two foes, ~40 s of simulated clicks and dashes.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://game/tests/pointer_feel_run.gd -- shots=<dir>
# It prints POINTER_FEEL lines (events 42 / 43 seen, hits by class, trauma peak, slow motion, time_scale at the end) and, with shots=, saves JPG stills:
# wedge mid wind-up, the OPEN ring, a heavy hit number, the pips on the ground ring, the defeat line with its reason. Exit 0 when nothing failed and an event 42 was seen.

var game
var isl
var shots := ""
var defeat_only := false            # `defeat_only=1`: start the fight, skip the 40 s of play, take the defeat still (the long run took its defeat naturally)
var opened_events := 0
var gave_up_events := 0
var hits := {"light": 0, "heavy": 0}
var trauma_peak := 0.0
var slow_seen := false
var taken := {}
var heavy_shot_due := -1.0
var last_dash_ms := -100000

func _initialize() -> void:
	_run.call_deferred()

func say(s: String) -> void:
	print("POINTER_FEEL " + s)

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

func ground_screen(dx: float, dz: float) -> Vector2:
	var p: Vector3 = isl.player_pos
	return screen_of(Vector3(p.x + dx, game.visual_ground(p.x + dx, p.z + dz), p.z + dz))

func foe_screen(id: int) -> Vector2:
	var e: Dictionary = isl.stage.cur.entities[id]
	return screen_of(Vector3(e.x, game.visual_ground(e.x, e.z) + 0.6, e.z))

func fighters() -> Array:
	return isl.stage.cur.combat.fighters

func me() -> Dictionary:
	for f in fighters():
		if int(f.world_id) == 0:
			return f
	return {}

func live_foe() -> int:
	for f in fighters():
		if int(f.get("team", 0)) == 1 and bool(f.alive) and int(f.world_id) > 0:
			return int(f.world_id)
	return -1

func on_tick(state: Dictionary) -> void:
	for ev in state.get("social_events", []):
		if int(ev.type) == 42:
			opened_events += 1
			say("event 42 opened: foe %d at tick %d" % [int(ev.by), int(state.tick)])
		elif int(ev.type) == 43:
			gave_up_events += 1
			say("event 43 gave up: foe %d at tick %d" % [int(ev.by), int(state.tick)])
	for ev in state.combat.events:
		if int(ev.type) == 1 and int(ev.a) == 0:
			var heavy: bool = int(ev.move) == -1 or float(ev.amount) >= 18.0
			hits["heavy" if heavy else "light"] += 1
			if heavy and heavy_shot_due < 0.0:
				heavy_shot_due = Time.get_ticks_msec() + 120.0

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
		if a == "defeat_only=1":
			defeat_only = true
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.pointer_mode = true
	game.pointer_arena = true
	game.pointer_arena_foes = 2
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
	isl.stage.ticked.connect(on_tick)
	isl.stage.combat_events.connect(func(_evs: Array) -> void:           # connected after stage_ui's own handler: the kill slow motion has started when this runs
		if Engine.time_scale < 0.99:
			slow_seen = true)
	await frames(40)
	say("island up; entities %d; foes %s" % [isl.stage.cur.entities.size(), str(isl.stage.cur.entities.slice(1).map(func(e): return int(e.species)))])
	# start the fight: click the first foe until the core says a fight is on
	var t0 := Time.get_ticks_msec()
	while int(isl.stage.cur.active) < 0 and Time.get_ticks_msec() - t0 < 45000:
		ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen(1))
		await frames(3)
		ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen(1))
		await secs(2.0)
	say("fight active=%d after %d ms" % [int(isl.stage.cur.active), Time.get_ticks_msec() - t0])
	await secs(1.0)
	await shot("7-pips-on-ground-ring")
	# the 40 s of play: bite, hold for a heavy one now and then, dash out of any wedge that has the player in it
	var run_start := Time.get_ticks_msec()
	var shots_done := {"wedge": false, "open": false, "heavy": false}
	var next_heavy := run_start + 4000
	var tick0 := int(isl.stage.cur.tick)
	var dashed_for := -1
	# ticks, not seconds: under software GL the sim is frame-bound (about 2.5 ticks a second), so the run lasts until an opening was seen and shot, or 300 s / 700 ticks
	while not defeat_only and Time.get_ticks_msec() - run_start < 300000 and int(isl.stage.cur.tick) - tick0 < 900 and int(isl.stage.cur.get("outcome", 0)) == 0:
		await process_frame
		trauma_peak = maxf(trauma_peak, isl.chase.trauma)
		if Engine.time_scale < 0.99:
			slow_seen = true
		var foe := live_foe()
		if foe < 0:
			break
		var all_shots: bool = shots_done.open and shots_done.wedge and shots_done.heavy
		if not all_shots:
			for fid in [1, 2]:                                    # keep the foes alive until the stills are taken (they die in about 15 s of bites otherwise)
				if float(isl.stage.cur.entities[fid].hp) < 45.0 and not bool(isl.stage.cur.entities[fid].dead):
					isl.stage.debug_now({"op": 4, "id": fid, "x": 100.0, "z": -1.0})
		var f: Dictionary = {}
		for q in fighters():
			if int(q.world_id) == foe:
				f = q
		var mine := me()
		# a wedge mid wind-up: a still (the stage is held for the shot)
		if not shots_done.wedge and int(f.get("phase", 0)) == 1 and int(f.phase_length) >= 3 and int(f.phase_tick) >= 1 and int(f.phase_tick) < int(f.phase_length) - 1:
			isl.stage.paused = true
			await frames(3)
			await shot("5-wedge-mid-windup")
			isl.stage.paused = false
			shots_done.wedge = true
		# leave the wedge by dashing sideways, at the start of a wind-up that has the player in it
		if bool(f.get("in_wedge", false)) and int(f.get("phase", 0)) == 1 and int(f.phase_tick) <= 1 and int(mine.get("charges", 0)) > 0 and dashed_for != int(isl.stage.cur.tick) and Time.get_ticks_msec() - last_dash_ms > 1500:
			dashed_for = int(isl.stage.cur.tick)
			last_dash_ms = Time.get_ticks_msec()
			var away := Vector2(float(mine.x) - float(f.x), float(mine.z) - float(f.z)).normalized()
			var side := Vector2(-away.y, away.x)
			var pt := ground_screen(side.x * 5.0, side.y * 5.0)
			ev_btn(MOUSE_BUTTON_RIGHT, true, pt)
			await frames(2)
			ev_btn(MOUSE_BUTTON_RIGHT, false, pt)
			say("dash out of the wedge at tick %d (foe %d move %d)" % [int(isl.stage.cur.tick), foe, int(f.move)])
		# an opening: a still of the gold ring and the OPEN pop
		if not shots_done.open and int(f.get("open_ticks", 0)) >= 6:
			isl.stage.paused = true
			await frames(3)
			await shot("6-open-ring")
			isl.stage.paused = false
			shots_done.open = true
		# a heavy bite from a held press
		if Time.get_ticks_msec() >= next_heavy:
			next_heavy = Time.get_ticks_msec() + 6000
			ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen(foe))
			await secs(0.7)
			ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen(foe))
		elif int(isl.stage.cur.get("active", -1)) >= 0 and Engine.time_scale > 0.99 and int(isl.stage.cur.tick) % 20 == 0:
			ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen(foe))
			await frames(3)
			ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen(foe))
		if heavy_shot_due > 0.0 and Time.get_ticks_msec() >= heavy_shot_due and not shots_done.heavy:
			shots_done.heavy = true
			await shot("8-heavy-hit-number")
	say("run over: tick %d outcome %d; hits %s; events 42=%d 43=%d; trauma peak %.2f; slow motion seen %s; time_scale %.2f" % [int(isl.stage.cur.tick), int(isl.stage.cur.get("outcome", 0)), str(hits), opened_events, gave_up_events, trauma_peak, str(slow_seen), Engine.time_scale])
	if shots != "":
		if int(isl.stage.cur.get("outcome", 0)) == 0:
			# the defeat line: the player starts the loss at 60 HP, never dashed, so the card reads "You never dashed out"
			isl.stage.debug_now({"op": 4, "id": 0, "x": 60.0, "z": -1.0})
		var td := Time.get_ticks_msec()
		while int(isl.stage.cur.get("outcome", 0)) != 2 and Time.get_ticks_msec() - td < 60000:
			await process_frame
		say("defeat outcome %d" % int(isl.stage.cur.get("outcome", 0)))
		await secs(1.2)
		await shot("9-defeat-with-reason")
	var ok := (opened_events > 0 or defeat_only) and Engine.time_scale > 0.99
	say("RESULT %s" % ("ok" if ok else "FAIL"))
	quit(0 if ok else 3)
