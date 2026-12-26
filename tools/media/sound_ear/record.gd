extends "res://game/tests/goals_test.gd"
# Records the whole prologue once, with the game's own sound, for the owner's listening page (docs/briefs/sound-ear.md). The goals bot plays it; the moments the page needs run
# at the real pace with the picture on, the rest runs fast and dark. It writes, next to the movie, a log of every sound the game asked for and every event, by movie frame:
# build_page.py cuts the clips from it and booth.gd plays a moment again with other sounds.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --write-movie <out>.avi --path godot \
#     --script <abs>/record.gd -- seed=1 order=friend_first log=<out>.jsonl
# Nothing here is part of the game.

class LogAudio extends "res://audio/audio_manager.gd":
	var rec
	func play_at(name: String, pos: Vector3, volume: float = 0.5, rate: float = 1.0) -> AudioStreamPlayer3D:
		var p := super.play_at(name, pos, volume, rate)
		rec.heard(name, pos, volume, rate, p != null)
		return p
	func ui_click() -> void:
		super.ui_click()
		rec.heard("ui_click", Vector3.ZERO, 0.2, 1.0, true)

var out: FileAccess
var audio
var hold := {}                       # why the picture is on; empty = dark and fast
var did := {}
var _last_tick := -1
var _tail := 0                       # ticks of picture still owed after a hold ends
var _studio_pos := -1.0
var _any_key := KEY_F15
const BUDGET_DRAWN := {"fight": 260, "mound": 90, "mound_end": 220}      # pictures, 15 a second of game
var _drawn := {}
var tail := false
var dark := false                    # `dark`: a rehearsal, no picture at all

func f() -> int:
	return Engine.get_process_frames()

func w(d: Dictionary) -> void:
	d["f"] = f()
	if out != null:
		out.store_line(JSON.stringify(d))
		out.flush()

func mark(name: String) -> void:
	print("  mark ", name, " frame ", f(), " tick ", tick() if game.stage != null else -1)
	w({"k": "mark", "name": name, "tick": tick() if game.stage != null else -1})

func heard(name: String, pos: Vector3, volume: float, rate: float, ok: bool) -> void:
	w({"k": "play", "name": name, "p": [pos.x, pos.y, pos.z], "v": volume, "r": rate, "ok": ok})

func _run() -> void:
	var log_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("log="):
			log_path = a.substr(4)
		elif a == "dark":
			dark = true
		elif a == "tail":             # no picture until the prologue is over: only the giant up close and the lost fight
			dark = true
			tail = true
	out = FileAccess.open(log_path, FileAccess.WRITE)
	game = root.get_node("Game")
	var old = root.get_node("Audio")
	root.remove_child(old)
	old.queue_free()
	audio = LogAudio.new()
	audio.rec = self
	audio.name = "Audio"
	root.add_child(audio)
	root.scaling_3d_scale = 0.6
	process_frame.connect(_hook)
	await super._run()

func _hook() -> void:
	wall_limit_s = 1e9                # the picture is slow to draw on a busy machine: the shell's timeout is the only limit
	if island == null or game.stage == null or not is_instance_valid(island):
		game.settings.grass = 2500
		game.settings["cinematics_in_tests"] = true      # the giant's own body and its roar, which a test run leaves out
		return
	var on := not hold.is_empty() or _tail > 0
	var draw := on and not dark and f() % 2 == 0      # the picture is drawn at 15 a second, the sound is whole
	if draw and _tail == 0 and hold.size() == 1 and BUDGET_DRAWN.has(hold.keys()[0]):      # a long fight: the start of it is enough
		var why: String = hold.keys()[0]
		_drawn[why] = int(_drawn.get(why, 0)) + 1
		draw = int(_drawn[why]) <= int(BUDGET_DRAWN[why])
	RenderingServer.render_loop_enabled = draw
	game.stage.timescale = 1.0 if on else 8.0
	var t := tick()
	if t != _last_tick:
		_last_tick = t
		if _tail > 0 and hold.is_empty():
			_tail -= 1
		_events()
	if not on:
		return
	var cam: Transform3D = island.camera.global_transform
	var ed = _editor()
	if ed != null and ed._click_sound != null:       # the creator plays its click on its own player, not through the audio manager
		var sp: float = ed._click_sound.get_playback_position() if ed._click_sound.playing else -1.0
		if sp >= 0.0 and (_studio_pos < 0.0 or sp < _studio_pos):
			heard("creator_click", Vector3.ZERO, 0.398, 1.0, true)
		_studio_pos = sp
	w({"k": "frame", "t": t, "cam": [cam.origin.x, cam.origin.y, cam.origin.z, cam.basis.x.x, cam.basis.x.y, cam.basis.x.z, cam.basis.y.x, cam.basis.y.y, cam.basis.y.z, cam.basis.z.x, cam.basis.z.y, cam.basis.z.z],
		"wind": audio._wind.volume_db, "rustle": audio._rustle.volume_db, "bed": audio._meadow.get_playback_position() if audio._meadow.playing else -1.0,
		"rp": [audio._rustle.global_position.x, audio._rustle.global_position.y, audio._rustle.global_position.z]})

func _events() -> void:
	var s := state()
	var fs: Array = []
	for x in s.get("combat", {}).get("fighters", []):
		fs.append([int(x.world_id), int(x.team), int(x.move), int(x.phase), int(x.get("open_ticks", 0)), 1 if bool(x.get("dashing", false)) else 0, snappedf(float(x.hp), 0.1)])
	var ce: Array = s.get("combat", {}).get("events", []).map(func(e): return [int(e.type), int(e.a), int(e.b), int(e.move), snappedf(float(e.amount), 0.1)])
	var se: Array = s.get("social_events", []).map(func(e): return [int(e.type), int(e.by), int(e.target), int(e.move), snappedf(float(e.value), 0.01)])
	if not fs.is_empty() or not ce.is_empty() or not se.is_empty():
		w({"k": "tick", "t": s.tick, "on": 0 if hold.is_empty() else 1, "fs": fs, "ce": ce, "se": se, "hp": float(me().hp)})
	var m := _mound()
	if not m.is_empty():
		var hp := float(m.get("hp", 0))
		if not did.has("mound0") and hp > 0.0:
			did["mound0"] = hp
		if did.has("mound0"):
			var fresh: bool = hp < float(did.mound0)
			if fresh and not did.has("mound_in"):
				did["mound_in"] = int(s.tick)
				mark("mound_first_bite")
			var early: bool = did.has("mound_in") and int(s.tick) - int(did.mound_in) < 60
			var late: bool = hp <= float(did.mound0) * 0.15 and str(m.state) != "broken"
			if early:
				hold["mound"] = true
			else:
				_off("mound", 0)
			if late:
				hold["mound_end"] = true
			else:
				_off("mound_end", 45)
			if str(m.state) == "broken" and not did.has("mound_broken"):
				did["mound_broken"] = true
				mark("mound_broken")

func _off(why: String, tail := 15) -> void:
	if hold.has(why):
		hold.erase(why)
		_tail = maxi(_tail, tail)

func _press_any(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = _any_key
	e.physical_keycode = _any_key
	e.pressed = down
	Input.parse_input_event(e)

func _wait(ticks_n: int) -> void:
	var t0 := tick()
	while tick() - t0 < ticks_n:
		await process_frame

func _play() -> void:
	hold["start"] = true
	while root.get_children().any(func(n): return n is CanvasLayer and String(n.name).begins_with("EntryVeil")):
		await process_frame
	mark("control")
	await frames(45)
	mark("first_key")                 # the bed of sound starts with the first key or click of the player
	_press_any(true)
	await frames(4)
	_press_any(false)
	await _wait(45)
	_off("start", 10)
	await super._play()
	mark("prologue_done open=%s" % ui.end_card.open)
	hold["end"] = true
	await frames(200)
	await _after_end()

func _pointer_fight() -> void:
	did["fights"] = int(did.get("fights", 0)) + 1
	if int(did.fights) <= 2:
		hold["fight"] = true
		mark("fight%d" % did.fights)
	await super._pointer_fight()
	_off("fight", 30)

func _do(g: Dictionary) -> void:
	if not did.has("steps") and task_at.has("egg_back"):
		did["steps"] = true
		await _steps()
		return
	if String(g.key) == "herd_give" and not did.has("sung"):
		hold["song"] = true              # the first call comes right after the gift
	if String(g.act) == "answer" and not did.has("sung"):
		await _sing()
		return
	await super._do(g)

func _steps() -> void:
	hold["steps"] = true
	mark("steps_walk")
	island.player_input.clear_destination()
	island.player_input.keys_override = {"forward": true, "back": false, "left": false, "right": false, "run": false, "sprint": false, "walk": false}
	await _wait(35)
	mark("steps_run")
	island.player_input.keys_override = {"forward": true, "back": false, "left": false, "right": false, "run": true, "sprint": true, "walk": false}
	await _wait(35)
	_keys_up()
	mark("steps_end")
	_off("steps", 3)

func _call_state() -> Dictionary:
	for n in state().get("nests", []):
		if str(n.kind) == "grazer":
			return n
	return {}

## The first call, whole; then the answer: the first note right, the second wrong; the herd says the call again and it is answered right. Then the bot goes on as it does.
func _sing() -> void:
	did["sung"] = true
	hold["song"] = true
	mark("song_wait")
	_keys_up(true)
	await _wait(10)
	var t0 := tick()
	while int(_call_state().get("call_n", 0)) == 0 and tick() - t0 < 300:
		await process_frame
	mark("song_ready")
	await until(func(): return int(_call_state().get("call_n", 0)) > 0 and sui._call.is_empty(), 600)
	await _wait(6)
	mark("answer_wrong")
	var n := _call_state()
	if int(n.call_n) > 0:
		_key((KEY_1 + int(n.call[0])) as Key)
		await _wait(6)
		n = _call_state()
		_key((KEY_1 + (int(n.call[int(n.call_i)]) + 1) % 4) as Key)
		await _wait(12)
	mark("answer_again")
	t0 = tick()
	while not task_at.has("friend") and tick() - t0 < 500 and int(state().active) < 0:
		n = _call_state()
		if int(n.call_n) > 0 and sui._call.is_empty() and int(n.call_i) < int(n.call_n):
			_key((KEY_1 + int(n.call[int(n.call_i)])) as Key)
			await _wait(4)
		else:
			await process_frame
	mark("friend done=%s" % task_at.has("friend"))
	await _wait(25)
	_off("song", 2)

func _grow_body() -> void:
	if not _every(60):
		return
	hold["editor"] = true
	mark("editor")
	_key(KEY_E)
	await frames(45)
	var editor = _editor()
	if editor == null:
		_off("editor", 0)
		return
	var part := "pua"
	# A part you cannot pay. With the prices of today it cannot happen in the prologue (the only part to buy costs 8 DNA), so its price is raised for one press.
	for row in editor.nest_rows:
		if String(row.id) == part:
			row["cost"] = 900
	editor._refresh_budget()
	await frames(15)
	mark("cannot_pay fits=%s" % editor.can_afford(part))
	var at: Vector2 = editor.palette_buttons[part].get_global_rect().get_center()
	_mouse(at)
	await frames(20)
	editor._palette_input(_mb(at, true), part)
	mark("cannot_pay_press")
	await frames(80)
	editor._nest_refresh()
	editor._refresh_budget()
	await frames(20)
	await _drag_part(editor, part)
	await frames(80)
	mark("done_pressed")
	print("  done button: ", editor.done_button.text)
	editor.request_done(false)
	await frames(20)
	mark("evolve closed=%s hatch=%s" % [_editor() == null, sui.hatch != null])
	var guard := 0
	while sui.hatch != null and guard < 900:
		guard += 1
		await process_frame
	mark("hatched")
	await frames(60)
	# the way to the pass: the player turns to it. The giant does not call today.
	mark("giant_far")
	var post: Vector2 = preload("res://game/stage/pass_places.gd").giant_post("greybox")
	print("  giant at ", post, " from here ", _here().distance_to(post), " m; camera yaw ", island.chase.yaw)
	var want := atan2(-(post - _here()).x, -(post - _here()).y)
	var from: float = island.chase.yaw
	for i in 30:
		island.chase.yaw = lerp_angle(from, want, smoothstep(0.0, 1.0, (i + 1) / 30.0))
		await process_frame
	await frames(270)
	mark("giant_far_end")
	_off("editor", 0)

func _mb(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	return e

func _mouse(pos: Vector2) -> void:
	Input.warp_mouse(pos)

func _drag_part(editor, part: String) -> void:
	var from: Vector2 = editor.palette_buttons[part].get_global_rect().get_center()
	_mouse(from)
	await frames(8)
	mark("part_pick")
	editor._palette_input(_mb(from, true), part)
	editor._drag["moved"] = true
	await frames(12)
	var body: Vector2 = editor.stage.global_position + editor.camera.unproject_position(editor.creature_bounds().get_center())
	var n0: int = editor.model.doc.parts.size()
	for i in 36:
		var p := from.lerp(body, smoothstep(0.0, 1.0, (i + 1) / 36.0))
		_mouse(p)
		editor._update_new_drag(p)
		await process_frame
	for k in 60:                        # over the back, wherever the body takes it
		if bool(editor._drag.get("over", false)):
			break
		body += Vector2(0, -3) if k < 30 else Vector2(3, 3)
		editor._update_new_drag(body)
		await process_frame
	await frames(8)
	mark("part_drop over=%s" % editor._drag.get("over", false))
	editor._finish_new_drag(body)
	await frames(2)
	print("  parts %d -> %d" % [n0, editor.model.doc.parts.size()])

## After the end card: up to the giant, its shove; then a lost fight and the return. The last two are set up with the debug orders (teleport, low health), the sounds are the game's.
func _after_end() -> void:
	mark("end_card_closed")
	ui.end_card.keep()
	hold.clear()
	dark = dark and not tail
	await frames(5)
	var post: Vector2 = preload("res://game/stage/pass_places.gd").giant_post("greybox")
	var toward: Vector2 = (_here() - post).normalized()
	await walk_to(post + toward * 27.0, 2.0, 500)
	hold["giant"] = true
	mark("giant_near d=%.1f" % _here().distance_to(post))
	island.player_input.clear_destination()
	var t0 := tick()
	var shoved := false
	while tick() - t0 < 160 and not shoved:
		var h := (post - _here()).normalized()
		game.stage.queue_order({"verb": 3, "hx": int(h.x * 32767.0), "hz": int(h.y * 32767.0), "sprint": 0})
		if tick() != _seen:
			_seen = tick()
			for e in state().get("social_events", []):
				shoved = shoved or int(e.type) == 38
		await process_frame
	mark("giant_shove %s d=%.1f" % [shoved, _here().distance_to(post)])
	await _wait(45)
	hold.clear()
	_tail = 0
	await _die()

var _seen := -1

func _die() -> void:
	var foe := -1
	var bd := INF
	for i in range(1, state().entities.size()):
		var e := ent(i)
		if not bool(e.dead) and not bool(e.get("hidden", false)) and bool(e.get("hostile", false)) and not bool(e.get("bonded", false)) and dist_to(i) < bd:
			bd = dist_to(i)
			foe = i
	if foe < 0:
		foe = nearest_alive(3)
	print("  dies to #", foe, " species ", ent(foe).species)
	await walk_to(island._nest, 6.0, 1500)
	game.stage.debug_now({"op": 1, "id": foe, "x": float(me().x) + 5.0, "z": float(me().z)})
	game.stage.debug_now({"op": 4, "id": 0, "x": 100.0, "z": -1.0})
	hold["death"] = true
	mark("death_fight")
	var t0 := tick()
	var next := 0
	var hp0 := float(me().hp)
	var hurt := -1
	while not bool(me().get("dead", false)) and int(state().respawn_ticks) == 0 and tick() - t0 < 400:
		if hurt < 0 and float(me().hp) < hp0 - 3.0:      # hurt once with health to spare; a moment later there is none left
			hurt = tick()
			mark("hurt")
		if hurt > 0 and tick() - hurt == 25 and not did.has("weak"):
			did["weak"] = true
			game.stage.debug_now({"op": 4, "id": 0, "x": 5.0, "z": -1.0})
		if tick() >= next and hurt < 0:
			next = tick() + 10
			sui.pf.foe_id = foe
			sui.pf.left_release()
		await process_frame
	mark("dead %s" % bool(me().get("dead", false)))
	await until(func(): return int(state().respawn_ticks) == 0 and not bool(me().get("dead", false)), 900)
	mark("back hatch=%s" % (sui.hatch != null))
	await frames(30)
	var guard := 0
	while sui.hatch != null and guard < 900:
		guard += 1
		await process_frame
	mark("back_hatched")
	await frames(90)
	mark("end")

func _report() -> void:
	print("recorded: frames ", f(), " tasks ", task_at)
