extends SceneTree
# pointer-calm (A238) copy of pointer_raid_run.gd: adds `cpu` samples (Performance TIME_PROCESS per frame, ms, over the fight) and the stills of the calm screen.
# pointer-6b scripted run: the real island, `--arena=pointer:raid` equivalent (two scouts and a raider, friends from `friends=` default 2), software GL, by ticks.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://game/tests/pointer_raid_run.gd -- [friends=2] [play=dash|bite|idle] [shots=<dir>] [mode=run|rest] [ticks=900]
# play=dash: the kept target bites on its own, and the player dashes out of every wedge that has it inside (the table's "dashes"); bite: bites only; idle: no orders after the first click.
# mode=rest: a still of a friend under 25 % health (its hp is set by the debug op, for the picture only: the numbers of mode=run are never forced).
# Prints RAID lines: hits and damage by the player and by the friends, win or loss, script errors are the engine's own (grep the log for SCRIPT ERROR).

var game
var isl
var shots := ""
var friends := 2
var play := "dash"
var mode := "run"
var max_ticks := 900
var dmg := {"player": 0.0, "friends": 0.0, "foes": 0.0}
var hits := {"player": 0, "friends": 0, "foes": 0}
var friend_ids: Array = []
var hit_log: Array = []
var line_seen := 0
var rest_seen := 0
var shots_done := {}
var last_dash_ms := -100000
var cpu: Array = []

func _initialize() -> void:
	_run.call_deferred()

func say(s: String) -> void:
	print("RAID " + s)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String, delay: int = 3) -> void:
	if shots == "" or shots_done.has(name):
		return
	shots_done[name] = true
	if delay > 0:
		await frames(delay)
	else:
		await RenderingServer.frame_post_draw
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

func fighter_of(id: int) -> Dictionary:
	for f in fighters():
		if int(f.world_id) == id:
			return f
	return {}

func live_foe() -> int:
	for f in fighters():
		if int(f.get("team", 0)) == 1 and bool(f.alive) and int(f.world_id) > 0:
			return int(f.world_id)
	return -1

func on_tick(state: Dictionary) -> void:
	var fs: Array = state.get("combat", {}).get("fighters", [])
	for c in state.get("pack", []):
		if not friend_ids.has(int(c.id)):
			friend_ids.append(int(c.id))
	for ev in state.get("combat", {}).get("events", []):
		if int(ev.type) != 1:
			continue
		var a := int(fs[int(ev.a)].world_id) if int(ev.a) < fs.size() else -1
		var b := int(fs[int(ev.b)].world_id) if int(ev.b) < fs.size() else -1
		var who := "player" if a == 0 else ("friends" if friend_ids.has(a) else "foes")
		if who == "foes" and not friend_ids.has(b) and b != 0:
			continue
		hits[who] += 1
		dmg[who] += float(ev.amount)
		if hit_log.size() < 60:
			hit_log.append("tick %d %s: fighter %d (world %d) -> %d (world %d) %.0f dmg move %d" % [int(state.tick), who, int(ev.a), a, int(ev.b), b, float(ev.amount), int(ev.move)])
	for f in fs:
		if friend_ids.has(int(f.world_id)):
			if int(f.get("friend_target", -1)) > 0:
				line_seen += 1
			if bool(f.get("resting", false)):
				rest_seen += 1

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
		elif a.begins_with("friends="):
			friends = int(a.substr(8))
		elif a.begins_with("play="):
			play = a.substr(5)
		elif a.begins_with("mode="):
			mode = a.substr(5)
		elif a.begins_with("ticks="):
			max_ticks = int(a.substr(6))
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	game.persist_settings = false
	game.pointer_mode = true
	game.pointer_arena = true
	game.pointer_arena_foes = 3
	game.pointer_arena_raid = true
	game.pointer_arena_friends = friends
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
	await frames(40)
	var ents: Array = isl.stage.cur.entities
	say("island up; entities %d; pack %d; foes %s; friends=%d play=%s" % [ents.size(), (isl.stage.cur.get("pack", []) as Array).size(), str(ents.slice(1).filter(func(e): return not bool(e.get("family", false))).map(func(e): return int(e.hp_max))), friends, play])
	if mode == "fossil":
		# the "!" mark over the first surface find (the spined fossil): in reach without hover, with the cursor on it, and while the inspect runs
		var n0: Dictionary = isl.stage.cur.parts.nodes[0]
		isl.stage.debug_now({"op": 1, "id": 0, "x": float(n0.x) + 1.2, "z": float(n0.z) + 0.6})
		await frames(90)
		var mk = isl.stage_ui.ui.interact_mark
		say("fossil: marks %s, items %d" % [str(mk.visible_keys()), mk.items.size()])
		await shot("calm-4-mark-fossil")
		if mk.items.size() > 0:
			var sp = mk.screen_pos(mk.items[0])
			if sp != null:
				root.warp_mouse(sp as Vector2)
				await frames(30)
				await shot("calm-5-mark-fossil-hover")
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = true
				e.position = sp as Vector2
				isl.stage_ui.ui._unhandled_input(e)           # a click on the mark: interacts (no move order is queued)
				e.pressed = false
				isl.stage_ui.ui._unhandled_input(e)
				await frames(60)
				say("fossil: after the click inspecting=%d ticks=%d" % [int(isl.stage.cur.parts.inspecting), int(isl.stage.cur.parts.inspect_ticks)])
				await shot("calm-6-mark-inspecting")
		say("RESULT done")
		quit(0)
		return
	var t0 := Time.get_ticks_msec()
	var foe_id := 1
	for i in range(1, ents.size()):
		if not bool(ents[i].get("family", false)):
			foe_id = i
			break
	while int(isl.stage.cur.active) < 0 and Time.get_ticks_msec() - t0 < 120000:
		ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen(foe_id))
		await frames(3)
		ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen(foe_id))
		for k in 60:
			await process_frame
			if int(isl.stage.cur.active) >= 0:
				break
	var tick0 := int(isl.stage.cur.tick)
	var hp0 := float(isl.stage.cur.entities[0].hp)
	say("fight active=%d at tick %d (player hp %.0f of %.0f)" % [int(isl.stage.cur.active), tick0, hp0, float(isl.stage.cur.entities[0].hp_max)])
	var forced := false
	var dashed_for := -1
	var run_start := Time.get_ticks_msec()
	while int(isl.stage.cur.tick) - tick0 < max_ticks and int(isl.stage.cur.get("outcome", 0)) == 0 and Time.get_ticks_msec() - run_start < 900000:
		await process_frame
		var foe := live_foe()
		if foe < 0:
			break
		var tk := int(isl.stage.cur.tick) - tick0
		if mode == "tint" and tk >= 6 and shots != "":
			# stills of the foe's body: the state is the real fight's, the stage is held and the live foe's fields are set for the picture only (a wind-up, then an open foe)
			isl.stage.paused = true
			var ff: Dictionary = {}
			for f2 in fighters():
				if int(f2.get("team", 0)) == 1 and bool(f2.alive) and int(f2.world_id) > 0:
					ff = f2
					break
			ff.phase = 1
			ff.move = 0
			await process_frame
			await shot("calm-2-windup", 0)
			ff.phase = 0
			await frames(20)
			ff.open_ticks = 12
			await frames(20)
			await shot("calm-3-open", 0)
			say("tint stills done (forced fields on foe %d, for the pictures only)" % int(ff.world_id))
			say("RESULT done")
			quit(0)
			return
		var sample := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		cpu.append(sample)
		var any_wind := false
		var any_open := false
		for ff in fighters():
			if int(ff.get("team", 0)) == 1 and bool(ff.alive):
				any_wind = any_wind or (int(ff.get("phase", 0)) == 1)
				any_open = any_open or int(ff.get("open_ticks", 0)) > 0
		if shots != "" and mode == "run":
			if tk >= 25 and not shots_done.has("calm-1-mid-fight") and fighters().size() >= 4:
				isl.stage.paused = true
				await frames(30)
				await shot("calm-1-mid-fight")
				isl.stage.paused = false
			elif any_wind and tk >= 6 and not shots_done.has("calm-2-windup") and fighters().size() >= 3:
				await frames(2)
				await shot("calm-2-windup")
			elif any_open and not shots_done.has("calm-3-open"):
				isl.stage.paused = true
				await frames(10)
				await shot("calm-3-open")
				isl.stage.paused = false
		if mode == "rest" and friends > 0 and tk > 6 and not forced and friend_ids.size() > 0:
			forced = true
			isl.stage.debug_now({"op": 4, "id": int(friend_ids[0]), "x": 20.0, "z": -1.0})
			say("friend %d set to 20 hp for the still" % int(friend_ids[0]))
		if mode == "rest" and forced:
			if not shots_done.has("10-friend-low-health-mark"):
				isl.stage.paused = true
				await shot("10-friend-low-health-mark")
				isl.stage.paused = false
			if rest_seen > 25 and not shots_done.has("11-friend-resting"):
				isl.stage.paused = true
				await frames(30)
				await shot("11-friend-resting")
				isl.stage.paused = false
				break
		if play == "dash":
			var f := fighter_of(foe)
			var mine := fighter_of(0)
			if bool(f.get("in_wedge", false)) and int(f.get("phase", 0)) == 1 and int(f.phase_tick) <= 1 and int(mine.get("charges", 0)) > 0 and dashed_for != int(isl.stage.cur.tick) and Time.get_ticks_msec() - last_dash_ms > 1000:
				dashed_for = int(isl.stage.cur.tick)
				last_dash_ms = Time.get_ticks_msec()
				var away := Vector2(float(mine.x) - float(f.x), float(mine.z) - float(f.z)).normalized()
				var side := Vector2(-away.y, away.x)
				var pt := ground_screen(side.x * 5.0, side.y * 5.0)
				ev_btn(MOUSE_BUTTON_RIGHT, true, pt)
				await frames(2)
				ev_btn(MOUSE_BUTTON_RIGHT, false, pt)
		if play != "idle" and int(isl.stage.cur.tick) % 20 == 0 and int(isl.stage.cur.get("active", -1)) >= 0 and int(fighter_of(0).get("kept_target", 0)) <= 0:
			ev_btn(MOUSE_BUTTON_LEFT, true, foe_screen(foe))
			await frames(3)
			ev_btn(MOUSE_BUTTON_LEFT, false, foe_screen(foe))
	var outcome := int(isl.stage.cur.get("outcome", 0))
	var all := float(dmg.player) + float(dmg.friends)
	say("run over: ticks %d outcome %d (1 win, 2 loss, 0 undecided) player hp %.0f -> %.0f; hits %s; damage player %.0f friends %.0f (friend share %.0f %%); friend-line ticks %d; resting ticks %d; foes left %d" % [int(isl.stage.cur.tick) - tick0, outcome, hp0, float(isl.stage.cur.entities[0].hp), str(hits), dmg.player, dmg.friends, 100.0 * float(dmg.friends) / maxf(all, 1.0), line_seen, rest_seen, isl.stage.cur.combat.fighters.filter(func(f): return int(f.get("team", 0)) == 1 and bool(f.alive)).size()])
	if shots != "" and mode == "run" and friends == 0:
		var td := Time.get_ticks_msec()
		while int(isl.stage.cur.get("outcome", 0)) != 2 and Time.get_ticks_msec() - td < 60000:
			await process_frame
		await get_root().get_tree().create_timer(1.2).timeout
		await shot("12-defeat-with-reason")
		say("defeat line: %s" % str(isl.stage_ui.defeat_reason(isl.stage.cur)))
	for l in hit_log:
		say("hit " + l)
	var left := 0.0
	for i in range(1, isl.stage.cur.entities.size()):
		if not friend_ids.has(i):
			left += maxf(float(isl.stage.cur.entities[i].hp), 0.0)
	if cpu.size() > 10:
		var sorted := cpu.duplicate()
		sorted.sort()
		var sum := 0.0
		for v in cpu:
			sum += float(v)
		say("CPU frames %d: mean %.3f ms, median %.3f ms, p95 %.3f ms, max %.3f ms (Performance TIME_PROCESS, scripts per frame)" % [cpu.size(), sum / cpu.size(), float(sorted[sorted.size() / 2]), float(sorted[int(sorted.size() * 0.95)]), float(sorted[sorted.size() - 1])])
	say("foe hp left (all non-friends) %.0f of start 171" % left)
	say("RESULT done")
	quit(0)
