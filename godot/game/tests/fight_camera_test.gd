extends "res://game/tests/goals_test.gd"
# A266.3: the camera in a fight: its yaw never faster than 40 degrees a second, the player never hidden by the mound, a hill or a tree for more than 0.3 s, and the mound's own bar never wider
# than nest_markers.gd BAR_MAX. One fight at the mound (the pack, the guards and the leader alive, the mound bitten between the fights) and 20 fights at places drawn at random, in the real game.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/fight_camera_test.gd -- seed=1 [fights=20|0] [trace]
const TURN_MAX := 40.0
const HIDDEN_MAX := 0.3
const DT := 1.0 / 60.0
var fights := 20
var trace := false
var rng := RandomNumberGenerator.new()
var one := {}
var inside_n := 0
var warns := {}                      # AL-23: foe id -> was its head in the picture, nothing before it, in every frame of the warning that runs
var warns_n := 0
var warns_seen := 0

func _play() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fights="):
			fights = int(a.substr(7))
		trace = trace or a == "trace"
	rng.seed = seed_n
	game.stage.timescale = 1.0
	game.settings["camera/shake"] = false      # the kick of a hit is not a turn (0.35 m and back in a third of a second)
	await _bar()
	var all := []                              # fights=0: the mound's own; it may fall in it and take the raiders away, so the fights elsewhere are another run
	if fights == 0:
		all.append(await _at_mound())
	for k in fights:
		all.append(await _anywhere(k))
	all = all.filter(func(r): return r.frames > 30)
	var turn: float = all.map(func(r): return r.turn).max()
	var hid: float = all.map(func(r): return r.hidden).max()
	var over: int = all.filter(func(r): return r.turn > TURN_MAX).size()
	var long: int = all.filter(func(r): return r.hidden > HIDDEN_MAX).size()
	var frames_n: int = all.reduce(func(x, r): return x + r.frames, 0)
	print("fight_camera seed=%d: %d fights, %d frames; turn at most %.1f deg/s; hidden at most %.2f s at a time, %.1f %% of the frames; both in the frame %.1f %%; looks at a body inside a bush, not counted: %d" % [seed_n, all.size(), frames_n, turn, hid,
		100.0 * all.reduce(func(x, r): return x + r.hidden_n, 0) / frames_n, 100.0 * all.reduce(func(x, r): return x + r.framed, 0) / frames_n, inside_n])
	print("fight_camera seed=%d warnings in the picture from start to end: %d of %d" % [seed_n, warns_seen, warns_n])
	check(all.size() >= maxf(fights * 0.9, 1.0), "%d fights were fought" % all.size())
	check(over == 0, "the view never turns faster than %.0f deg/s in a fight (%.1f; %d of %d fights over)" % [TURN_MAX, turn, over, all.size()])
	var away: float = all.map(func(r): return r.away).max()
	check(away <= HIDDEN_MAX, "the player is never out of the picture longer than %.1f s (%.2f)" % [HIDDEN_MAX, away])
	check(long == 0, "the player is never hidden longer than %.1f s (%.2f; %d of %d fights over)" % [HIDDEN_MAX, hid, long, all.size()])

func _report() -> void:
	pass

func _tp2(id: int, p: Vector2) -> bool:
	return game.stage.world.debug({"op": 1, "id": id, "x": p.x, "z": p.y}) == 0

func _begin() -> void:
	one = {"frames": 0, "turn": 0.0, "hidden": 0.0, "hidden_n": 0, "framed": 0, "run": 0, "away": 0.0, "out": 0, "yaw": INF, "at": 0, "by": ""}

func _look() -> void:
	var cam: Camera3D = game.camera
	var f := -cam.global_transform.basis.z
	var yaw := atan2(f.x, f.z)
	if one.yaw != INF:
		var rate := rad_to_deg(absf(wrapf(yaw - one.yaw, -PI, PI))) / DT
		if rate > one.turn:
			one.turn = rate
			one.at = one.frames
	one.yaw = yaw
	var host = island.hosts[0]
	var h: float = host.height()
	var hid := true
	for up in [0.5, 1.0]:
		hid = hid and _blocked(cam.global_position, host.global_position + Vector3.UP * h * up)
	one.run = one.run + 1 if hid else 0
	one.hidden_n += int(hid)
	if trace and hid and one.run % 6 == 1:
		var c = island.chase
		print("      hidden at frame %d: pitch %.2f lift %.2f boom %.1f cap %.1f fit %.1f, camera %.1f m up and %.1f m off; by the ground %s" % [one.frames, c.pitch, c.lift, float(c.boom), float(c._cap), c._fit, cam.global_position.y - host.global_position.y,
			Vector2(cam.global_position.x - host.global_position.x, cam.global_position.z - host.global_position.z).length(), not island.chase.occluders.between(cam.global_position, host.global_position + Vector3.UP * h)])
	if one.run * DT > one.hidden:
		one.hidden = one.run * DT
		one.by = "frame %d" % one.frames
	var id := int(state().active) + 1
	var ok := true
	for who in [0, id]:
		var p: Vector3 = island.hosts[who].global_position + Vector3.UP * island.hosts[who].height() * 0.5
		var inside: bool = not cam.is_position_behind(p) and Rect2(0, 0, 1280, 720).has_point(cam.unproject_position(p))
		ok = ok and inside
		if who == 0:
			one.out = 0 if inside else one.out + 1
			one.away = maxf(one.away, one.out * DT)
	one.framed += int(ok)
	_warnings(cam)
	one.frames += 1

## The warnings aimed at the player: how many are in the picture from their first frame to their last (a body inside a tree counts as hidden here).
func _warnings(cam: Camera3D) -> void:
	for f in state().combat.fighters:
		var id := int(f.world_id)
		if id <= 0 or int(f.team) != 1:
			continue
		if bool(f.alive) and int(f.phase) == 1 and int(f.aim) == 0:
			var p: Vector3 = island.hosts[id].global_position + Vector3.UP * island.hosts[id].height() * 0.6
			var seen: bool = not cam.is_position_behind(p) and Rect2(0, 0, 1280, 720).has_point(cam.unproject_position(p)) and not island.chase.occluders.between(cam.global_position, p)
			warns[id] = bool(warns.get(id, true)) and seen
		elif warns.has(id):
			warns_n += 1
			warns_seen += int(warns[id])
			warns.erase(id)

func _blocked(c: Vector3, p: Vector3) -> bool:
	var occ = island.chase.occluders
	if occ.between(c, p):
		if not occ.contains(p, 0.0, occ._mound):
			return true
		inside_n += 1                       # it stands in the middle of a bush: no view shows it, as in camera_test.gd
	for i in range(1, 40):
		var q := c.lerp(p, i / 40.0)
		if q.y < game.visual_ground(q.x, q.z) - 0.02:
			return true
	return false

## One fight to its end or `most` s: bites, and dashes to a side drawn at random; nobody on the player's side falls.
func _fight(most: float, ageless := false) -> void:
	var t := 0.0
	var next := 0.0
	var dash := rng.randf_range(0.5, 2.0)
	while t < most and int(state().active) >= 0 and not bool(me().dead):
		if tick() % 5 == 0:
			game.stage.world.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
			if ageless:
				game.stage.world.debug({"op": 4, "id": int(state().active) + 1, "x": -1.0, "z": -1.0})
		if t >= next:
			_pbite(int(state().active) + 1)
			next = t + 0.5
		if t >= dash:
			var v := Vector2.from_angle(rng.randf() * TAU)
			game.stage.queue_order({"verb": 25, "hx": int(v.x * 32767.0), "hz": int(v.y * 32767.0), "dir": 0})
			dash = t + rng.randf_range(1.0, 2.5)
		await frames(1)
		if int(state().active) >= 0:
			_look()
		t += DT

func _at_mound() -> Dictionary:
	var m := _mound()
	var c := Vector2(float(m.x), float(m.z))
	_begin()
	var side := Vector2.from_angle(rng.randf() * TAU)
	_tp2(0, c + side * 5.0)
	var k := 0
	for p in state().pack:
		_tp2(int(p.id), c + side * 7.0 + side.orthogonal() * (k - 1) * 1.5)
		k += 1
	await frames(30)
	var t0 := tick()
	while float(_mound().hp) > 40.0 and tick() - t0 < 900:
		if int(state().active) >= 0:
			one.yaw = INF
			await _fight(60.0)
			continue
		if _every(5) and game.stage._order_queue.is_empty():
			game.stage.queue_order({"verb": 5, "target": 3202, "move": 0})
		await frames(1)
	if trace:
		print("  mound %s, %s" % [_mound().state, one])
	return one.duplicate()

func _anywhere(k: int) -> Dictionary:
	_begin()
	var foes := range(1, state().entities.size()).filter(func(i): return sui.is_foe(i) and int(ent(i).species) == 2)
	if foes.is_empty():
		return one
	var foe: int = foes[rng.randi() % foes.size()]
	var trees: Array = _trees()
	for tries in 200:
		var at := Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80))
		if k % 2 == 0 and not trees.is_empty():        # every second one beside something that hides
			at = trees[rng.randi() % trees.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 4.0)
		if _tp2(0, at) and _tp2(foe, at + Vector2.from_angle(rng.randf() * TAU) * 3.0):
			break
	game.stage.world.debug({"op": 4, "id": foe, "x": -1.0, "z": -1.0})
	island.chase.yaw = rng.randf() * TAU
	await frames(20)
	var t0 := tick()
	while int(state().active) < 0 and tick() - t0 < 200:
		if _every(5):
			_pbite(foe)
		await frames(1)
	one.yaw = INF
	await _fight(8.0, true)
	if trace:
		print("  fight %d with %d: %s" % [k, foe, one])
	var out := one.duplicate()
	if int(state().active) >= 0:                       # out of it: the next one starts elsewhere
		game.stage.queue_order({"verb": 6})
		for i in 300:
			if int(state().active) < 0:
				break
			await frames(1)
	return out

func _trees() -> Array:
	var occ = island.chase.occluders
	var out := []
	for i in occ.count:
		var h: float = occ.rows[i * 8 + 7] - occ.rows[i * 8 + 6]
		var p := Vector2(occ.rows[i * 8], occ.rows[i * 8 + 1])
		if h > 1.2 and p.length() < 90.0:
			out.append(p)
	return out

## The bar over the mound, with a camera from 0.3 m to 40 m before it.
func _bar() -> void:
	var marks = island.first_loop_markers
	var bar: MeshInstance3D = marks.bars["raider"]
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 85.0
	await frames(2)
	var most := 0.0
	var raw := 0.0
	for d in [0.3, 0.6, 1.0, 2.0, 4.0, 8.0, 16.0, 40.0]:
		cam.global_position = bar.global_position + Vector3(0, 0, d)
		marks.fit_bars(cam)
		raw = maxf(raw, marks.bar_share(cam, bar.global_position))
		most = maxf(most, marks.bar_share(cam, bar.global_position) * marks._bar_k)
	cam.queue_free()
	check(most <= marks.BAR_MAX + 1e-4, "the mound's bar is at most %.0f %% of the frame's width (it was %.0f %% of it from 0.3 m)" % [100.0 * most, 100.0 * raw])
