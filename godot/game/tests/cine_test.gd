extends "res://game/tests/goals_test.gd"
# Cinematics (docs/briefs/cinematics.md). First the goals bot plays the prologue with cinematics off and walks to the pass; its inputs are kept (mode=record). Then the same
# inputs are fed tick by tick to a new game with cinematics on, so what the world does must be the same tick for tick, and every cinematic is looked at as it plays.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/cine_test.gd -- seed=1 mode=record|play|skip|off log=<file>
#   film (software GL): ... --fixed-fps 24 ... -- seed=1 mode=film log=<file> only=<id> frames=<dir>
const Shots := preload("res://game/stage/cine/cine_shots.gd")
const Puppet := preload("res://game/stage/cine/cine_puppet.gd")
const PASS := Vector2(5.0, -174.0)          # the "Pass guard" mark of the valley
const ACCENTS := ["bite", "mound"]      # a nudge of the camera in the alpha; `long` brings their long versions back
const MEET := ["bite"]                      # the run that goes to meet the scout (argument `meet`): the bite in the open
const JUMP_M := 1.6                         # m a frame at 60 per second (about 100 m/s): more than this in view is a jump. STARTING VALUE

var IDS := ["opening", "egg", "first_friend", "giant"]
var long := false
var mode := "play"
var log_path := ""
var only := ""
var frames_dir := ""
var hook_m := 0.0                          # > 0: no trigger by sight, the test calls play("giant") from this far
var overlook_m := 0.0                      # > 0: the giant is stood this far from the player in the open valley: the distance of the overlook (A257)
var film_size := Vector2i(1280, 720)
var every := 1                              # film: draw one frame in so many (drafts)
var only_shots := PackedInt32Array()       # film: only these shots are drawn (drafts)
var at_pass := false
var kept := {}
var cine
var shown := {}                             # id -> {seconds, frames, out, low, jump, wait}
var before := {}
var last_cam = null
var last_open := 1.0
var differ := -1
var early := false
var shot_was := -1
const SNAP_M := 0.10                       # m a head may move between the first two pictures of a shot (a run of 4 m/s is 0.07 at 60 per second). STARTING VALUE
const SNAP_DEG := 2.5                      # and a body turn. STARTING VALUE
const NECK_ASIDE := 0.35                   # rad the muzzle may point away from the egg when the jaws close: folded back on itself it was over 2. STARTING VALUE
var snaps: Array = []                      # what moved more than that
var first := {}                            # the first picture of the shot: name -> [head, yaw]
var egg_seen := [0, 0.0, 0.0, 0, 0.0, 0.0]     # frames held, m from the jaws when they closed, m it slips after that, frames unseen, rad the muzzle is off the way to it as it closes, rad the most a neck joint bends

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
		elif a.begins_with("log="):
			log_path = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5)
		elif a == "long":
			long = true
			IDS.append_array(ACCENTS)
		elif a.begins_with("hook="):
			hook_m = float(a.substr(5))
		elif a.begins_with("overlook="):
			overlook_m = float(a.substr(9))
		elif a.begins_with("size="):
			film_size = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.substr(5).get_slice("x", 1)))
		elif a.begins_with("quality="):
			quality = a.substr(8)
		elif a.begins_with("every="):
			every = int(a.substr(6))
		elif a.begins_with("shots="):
			for q in a.substr(6).split(","):
				only_shots.append(int(q))
		elif a.begins_with("frames="):
			frames_dir = a.substr(7)
	var g = root.get_node("Game")
	g.settings["cinematics_in_tests"] = mode != "record"
	player_game = false                     # the test starts the opening (cine_play_test.gd: it starts by itself)
	g.settings["cinematics"] = mode != "off"
	if mode == "film":
		stills = "x"                        # the base test: grass on
	await super._run()

func _report() -> void:
	pass

func _still(_name: String) -> void:
	pass

func _play() -> void:
	bare = true
	if mode == "record":
		stills = ""
		await super._play()
		check(at_pass, "the bot reaches the pass")
		var f := FileAccess.open(log_path, FileAccess.WRITE)
		f.store_var({"inputs": game.stage.log_inputs, "hashes": game.stage.hashes})
		f.close()
		print("cine record seed=%d ticks=%d hash=%s" % [seed_n, tick(), game.stage.world.hash()])
		return
	await _replay()

func _do(g: Dictionary) -> void:
	if mode == "record" and bool(fq.quest.done_at.has("nest")) and not at_pass:
		await ticks(60)
		_keys_up()
		await walk_to(PASS + Vector2(0, 26), 4.0, 4000)
		await ticks(20)
		at_pass = _here().distance_to(PASS) < 40.0
		ui.end_card.open = true             # stops the bot
		return
	await super._do(g)

# --- the same inputs, with cinematics --------------------------------------------------------------------------------------------------

func _replay() -> void:
	var f := FileAccess.open(log_path, FileAccess.READ)
	kept = f.get_var()
	f.close()
	cine = island.cine
	game.stage.timescale = 0.0              # the inputs drive the ticks from here
	game.stage.paused = false
	cine.long = long
	cine.started.connect(_on_started)
	cine.finished.connect(_on_finished)
	if only == "evolve":                    # the new body, as the editor hands it over (stage_ui.gd open_nest_editor)
		var old: Dictionary = island._genome.duplicate(true)
		var g: Dictionary = old.duplicate(true)
		for i in 4:
			g.parts.append({"type": "pua", "t": 0.3 + 0.13 * i, "ang": 0.0, "size": 0.45, "len": 0.36 - 0.03 * absf(i - 1.5), "level": 1, "tier": 0})
		for i in 120:                                    # the curtain of the start is long gone in play
			await process_frame
		island.stage_ui.open_nest_editor()               # the way a player gets there: the editor at the nest, Evolve
		check(island.stage_ui.nest_editor != null, "the editor opens at the nest")
		await process_frame
		island.stage_ui.nest_editor.nest_confirmed.emit(g)
		check(cine._next.get("id", "") == "evolve" and island.stage_ui.hatch == null, "the first evolution has its cinematic, not the hatch")
		before = _snap()
		await process_frame
		await _watch()
		return
	if only != "":
		for id in IDS:
			cine.seen[id] = id != only
			if id == only:
				cine.seen.erase(id)
	if mode == "off":
		check(not cine.play("opening"), "off: a film that is asked for does not play")
	elif not cine.seen.has("opening"):      # as the game starts it: before the first tick
		before = _snap()
		check(cine.play("opening"), "play(\"opening\")")
		await process_frame
		await _watch()
		if only != "":
			return
	var i: int = game.stage.log_inputs.size()
	while i < kept.inputs.size():
		var n := 0
		cine.by_sight = hook_m <= 0.0 and overlook_m <= 0.0
		while i < kept.inputs.size() and n < (1 if ui.dying else 20) and not game.stage.paused:
			game.stage._order_queue.clear()     # the quest pays its rewards with an order: it is in the record already
			game.stage.queue_order(kept.inputs[i])
			game.stage.step_once()
			i += 1
			n += 1
			if overlook_m > 0.0 and int(game.stage.cur.tick) > 700 and not cine.seen.has("giant") and cine._next.is_empty() and int(game.stage.cur.active) < 0:
				for k in 24:
					var there := _here() + Vector2.from_angle(TAU * k / 24.0) * overlook_m
					var spot := Vector3(there.x, game.visual_ground(there.x, there.y), there.y)
					if absf(spot.y - game.visual_ground(_here().x, _here().y)) < 8.0 and cine._clear_of_ground(Vector3(_here().x, game.visual_ground(_here().x, _here().y) + 1.0, _here().y), spot + Vector3.UP * 3.0):
						cine.giant.set_meta("at", spot)
						cine.giant.set_meta("yaw", atan2(_here().x - spot.x, _here().y - spot.z))
						cine.giant._pose(0.0, {})
						check(cine.play("giant"), "play(\"giant\") from %.0f m" % overlook_m)
						break
			if hook_m > 0.0 and not cine.seen.has("giant") and cine._next.is_empty():      # as a quest step would, from the overlook
				var at: Vector3 = cine.giant.at()
				var me := Vector3(_here().x, game.visual_ground(_here().x, _here().y) + 1.0, _here().y)
				if _here().distance_to(Vector2(at.x, at.z)) < hook_m and cine._clear_of_ground(me, at + Vector3.UP * 3.0) and not ui.dying and int(game.stage.cur.active) < 0:
					check(cine.play("giant"), "play(\"giant\") starts it, %.0f m away" % _here().distance_to(Vector2(at.x, at.z)))
		if game.stage.paused:
			before = _snap()
		await process_frame
		if game.stage.paused:
			await _watch()
			if only != "":
				break
	for k in game.stage.hashes.size():
		if game.stage.hashes[k] != kept.hashes[k] and differ < 0:
			differ = k
	check(differ < 0, "%s: every tick has the hash of the run without cinematics (%d ticks, first difference %d)" % [mode, game.stage.hashes.size(), differ])
	check(game.stage.log_debug.is_empty(), "no debug operation")
	if mode == "film":
		return
	if mode == "off":
		check(cine.log.is_empty() and cine.seen.is_empty(), "off: nothing plays and nothing is marked as seen")
		return
	if not long:
		for id in ACCENTS:
			check(cine.accents.filter(func(r): return r.id == id).size() == 1 and cine.log.all(func(r): return r.id != id), "%s: one nudge of the camera, no cinematic" % id)
	var fight: int = game.stage.cur.get("active", -1)       # the closing image: never over a fight (A265.4)
	game.stage.cur.active = 0
	check(not cine.play("beyond"), "beyond: not in a fight")
	game.stage.cur.active = fight
	# Films whose moment is not in this record (A263.2: the theft is before play, so a run may have no other; the giant's is started by the last task, first_quest.gd): asked for here.
	for id in ["egg", "giant"]:
		if cine.seen.has(id):
			continue
		before = _snap()
		cine._ask(id, game.stage.cur, {"scout": int(Guide.nest(state(), "raider").members[0])} if id == "egg" else {})
		check(cine._next.get("id", "") == id, "%s: it plays when its moment comes" % id)
		await process_frame
		await _watch()
	before = _snap()
	check(cine.play("beyond"), "beyond: it plays when there is none")
	await process_frame
	await _watch()
	check(cine.scene == null and game.stage.world.hash() == before.hash, "beyond: the far land is gone and the world is where it was")
	before = _snap()
	check(cine.evolve(island._genome), "the first evolution has its cinematic")
	await _watch()
	check(not cine.evolve(island._genome), "the second does not")
	check(game.stage.world.hash() == before.hash, "and the world is where it was")
	for id in IDS + ["beyond", "evolve"]:
		check(cine.log.filter(func(r): return r.id == id).size() == 1, "%s plays once" % id)
		if shown.has(id):
			var s: Dictionary = shown[id]
			print("  cine %s seed=%d t=%d %.2f s, %d frames; wait %d ms; out of picture %d, near the ground %d, jumps %d (%.2f m)" % [id, seed_n, s.tick, s.seconds, s.frames, s.wait, s.out, s.low, s.jumps, s.jump])
			if mode == "play":
				check(s.seconds >= 2.0 and s.seconds <= ({"giant": 13.4, "opening": 13.0, "first_friend": 8.6, "beyond": 8.2, "egg": 7.8, "evolve": 7.3}.get(id, 6.5)), "%s: length (%.2f s with the eyelid)" % [id, s.seconds])
				check(id == "beyond" or s.out <= s.frames * 0.1, "%s: its actor is in the picture (%d of %d frames out)" % [id, s.out, s.frames])
				check(s.jumps == 0, "%s: the camera is never seen to jump (%.2f m in a frame)" % [id, s.jump])
				check(s.low == 0, "%s: the lens stays over the ground" % id)
			else:
				check(s.seconds < 1.0, "%s: a key ends it (%.2f s)" % [id, s.seconds])
	if mode == "play":
		print("  egg: %d frames held, jaws closed %.3f m from it, slips %.3f m" % [egg_seen[0], egg_seen[1], egg_seen[2]])
		print("  egg: muzzle %.2f rad off, neck joints bent %.2f rad at most" % [egg_seen[4], egg_seen[5]])
		# The short neck of the Espinodo uses all that one joint may bend (0.8, 0.65 and 0.5 rad of TUSKS_DOWN tried: 0.70, 0.70, 0.67). The limit is there so that no neck folds, and it holds.
		check(egg_seen[4] < NECK_ASIDE and egg_seen[5] < Puppet.JOINT_MAX + 0.001, "its muzzle points at the egg and no joint of its neck goes past its end")
		check(snaps.is_empty(), "nobody snaps after a cut: %s" % [snaps])
		check(egg_seen[0] > 100 and egg_seen[1] < 0.035 and egg_seen[2] < 0.005 and egg_seen[3] == 0, "the thief takes the egg with its tusks and keeps it")
	await _saved()

func _on_started(id: String) -> void:
	shown[id] = {"tick": tick(), "seconds": 0.0, "frames": 0, "out": 0, "low": 0, "jumps": 0, "jump": 0.0, "wait": Time.get_ticks_msec()}
	last_cam = null
	early = false
	before.cam = cine._real.cam             # the player's camera as it was in the frame the cinematic took it
	before.fov = cine._real.fov
	before.yaw = island.chase.view_yaw
	before.zoom = island.chase.z_target

func _snap() -> Dictionary:
	var p: Dictionary = game.stage.cur.entities[0]
	return {"cam": island.camera.global_transform, "fov": island.camera.fov, "mask": island.camera.cull_mask, "ui": ui.visible, "ui_mode": ui.process_mode, "sui_mode": sui.process_mode,
		"chase": island.chase_enabled, "run": island.is_processing(), "hp": float(p.hp), "tick": int(game.stage.cur.tick), "hash": game.stage.world.hash(), "dest": island.player_input.destination,
		"yaw": island.chase.view_yaw, "zoom": island.chase.z_target, "selected": sui.selected_id, "marks": island.ground_marks.visible}

func _on_finished(id: String, _skipped: bool) -> void:
	shown[id].seconds = cine.t
	print("HEARD %s %.2f %s" % [id, cine.t, JSON.stringify(cine.heard)])
	var now := _snap()
	for k in before:
		var same: bool = now[k].is_equal_approx(before[k]) if k == "cam" else now[k] == before[k]
		if not same or k in ["cam", "ui", "hp", "hash"]:
			check(same, "%s: %s is as it was%s" % [id, k, "" if same else " (%s, now %s)" % [before[k], now[k]]])
	check(not game.stage.paused, "%s: the world goes on" % id)

func _watch() -> void:
	var n := 0
	if mode == "film":
		root.size = film_size
		RenderingServer.render_loop_enabled = every == 1
		DirAccess.make_dir_recursive_absolute(frames_dir)
	while (cine.playing != "" or not cine._next.is_empty() or cine.phase != "") and n < 1200:
		await process_frame
		n += 1
		if cine.playing != "":
			_measure()
		if mode == "skip" and cine.playing != "":
			if not early and cine.t > 0.2:
				early = true
				_key(KEY_F)
				check(cine.phase != "shut_out", "%s: a key in the first half second does not end it" % cine.playing)
			elif cine.t > 0.55 and not cine._skipped:
				_key(KEY_F)
		if mode == "film" and n % every == 0 and (only_shots.is_empty() or cine._shot in only_shots and cine.phase == "play"):
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = every == 1
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [frames_dir, n], 0.92)
	check(n < 1200, "it ends by itself")
	if mode == "film":
		RenderingServer.render_loop_enabled = false

## One frame of a cinematic: is its actor in the picture, does the camera jump, is it over the ground.
func _measure() -> void:
	var s: Dictionary = shown[cine.playing]
	s.frames += 1
	if s.frames == 3:
		s.wait = Time.get_ticks_msec() - int(s.wait)
	if cine.playing in ["opening", "egg"] and cine.scene != null:      # the egg: at rest until the jaws are round it, in them ever after, seen in every picture
		var c = cine.scene.cast.thief
		if c.held > 0.0:
			egg_seen[0] += 1
			egg_seen[1] = maxf(egg_seen[1], c.gap)
			if c.held > 0.15:
				egg_seen[2] = maxf(egg_seen[2], c.egg.global_position.distance_to(c.hold(c.JAWS_ON).origin))
			if not c.egg.visible and Shots.LIST[cine.playing].shots[cine._shot].get("walk", {}).has("thief"):      # a shot of the giant or of the big egg has no thief
				egg_seen[3] += 1
		elif c._reach:
			egg_seen[4] = c.aside
			egg_seen[5] = maxf(egg_seen[5], c.bent)
	if cine.scene != null and cine.phase == "play" and cine._shot >= 0:
		var here := {}
		for who in Shots.LIST[cine.playing].shots[cine._shot].get("walk", {}):
			here[who] = [cine.scene.cast[who].head(), cine.scene.cast[who].host.rotation.y]
		if cine._shot != shot_was:
			first = here
		elif not first.is_empty():
			for who in here:
				var m: float = here[who][0].distance_to(first[who][0])
				var turn := rad_to_deg(absf(angle_difference(here[who][1], first[who][1])))
				if m > SNAP_M * (2.0 if who == "giant" else 1.0) or turn > SNAP_DEG:
					snaps.append("%s shot %d %s: %.2f m, %.1f deg" % [cine.playing, cine._shot + 1, who, m, turn])
			first = {}
	var cam: Camera3D = island.camera
	var at := cam.global_position
	if at.y < game.visual_ground(at.x, at.z) + 0.2:
		s.low += 1
	if cine.phase != "play" or cine.bars.open < 0.1:
		last_cam = null if cine.bars.open < 0.1 else at
		return
	var shot: Dictionary = Shots.LIST[cine.playing].shots[cine._shot]
	if cine._shot != shot_was and Shots.LIST[cine.playing].has("scene"):      # a cut
		last_cam = null
	shot_was = cine._shot
	if last_cam != null:
		var d: float = at.distance_to(last_cam)
		s.jump = maxf(s.jump, d)
		if d > JUMP_M:
			s.jumps += 1
	last_cam = at
	if cine._st > float(shot.get("blend", 0.0)):
		var a: Dictionary = cine.actor(shot.on)
		var p: Vector3 = a.pos + Vector3.UP * float(a.h) * 0.5
		var q := cam.unproject_position(p)
		if cam.is_position_behind(p) or not Rect2(0, 72, 1280, 576).has_point(q):
			s.out += 1

## A save remembers what was seen; the same event again plays nothing.
func _saved() -> void:
	var path := OS.get_user_data_dir().path_join("cine-test/save.json")
	check(island.save_scenario(path, "save", "") == "", "the game saves")
	cine.seen.clear()
	check(island.load_scenario(preload("res://devtools/scenario.gd").read(path)) == "", "and loads")
	check((IDS + ["evolve"]).all(func(id): return cine.seen.has(id)), "the save remembers what was seen (%s)" % str(cine.seen.keys()))
	game.stage.paused = false
	for id in IDS:
		cine._ask(id, game.stage.cur, {})
	check(cine._next.is_empty() and not game.stage.paused, "nothing plays twice after loading")
