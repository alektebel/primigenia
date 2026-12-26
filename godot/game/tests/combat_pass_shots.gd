extends "res://game/tests/goals_test.gd"
# The combat pass on screen (docs/briefs/combat-pass.md): films one part of it in the real game, frame by frame, on a virtual screen (software GL). Evidence, not a test of numbers
# (those are combat_pass_test.gd); it checks the few things only the real screen has: the dodge picture, the ring of an open foe, no word over it.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/combat_pass_shots.gd -- seed=1 film=thief out=<abs dir>
const EVERY := 4                     # one picture of every 4 frames: 15 a second
var film := "thief"
var out := ""
var rec := false
var pics := 0
var note := []                       # [picture, words] of what happens, for picking the evidence stills
var _n := 0

func _play() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("film="):
			film = a.substr(5)
		elif a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	game.stage.timescale = 1.0
	process_frame.connect(_film)
	if film != "thief" and film != "clicks" and island.first_steps != null:
		island.first_steps._stop(true)         # its lessons have their own pictures
	if film == "spines":
		spike = {"size": 1.4, "t": 0.5}         # as a player drags it out: the default is 3 cm
		game.stage.timescale = 8.0
		await super._play()                  # the bot of goals_test.gd plays to the new body; _do takes over from there
	else:
		await call("_film_" + film)
	rec = false
	for n in note:
		print("NOTE %04d %s" % n)
	print("film %s: %d pictures" % [film, pics])

func _report() -> void:
	pass

func _film() -> void:
	if not rec:
		return
	_n += 1
	if _n % EVERY == EVERY - 1:
		RenderingServer.render_loop_enabled = true
	elif _n % EVERY == 0:
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, pics], 0.9)
		pics += 1
		RenderingServer.render_loop_enabled = false

func mark(words: String) -> void:
	note.append([pics, words])
	print("  %s (t=%d, picture %d)" % [words, tick(), pics])

func foe(id: int) -> Dictionary:
	for f in state().get("combat", {}).get("fighters", []):
		if int(f.world_id) == id:
			return f
	return {}

## The first fight: bites the thief, answers its first warning with a dash, bites it while it is open.
func _film_thief() -> void:
	var id: int = island.EggTask.carrier(state(), _mound())
	check(id > 0, "play opens with the egg on a scout")
	check(not bool(game.settings.get("dodge_known", false)), "a new player has not dodged yet")
	while int(state().active) < 0 and tick() < 300:
		if _every(6):
			_pbite(id)
		if dist_to(id) < 6.0:
			rec = true
		await frames(1)
	rec = true
	var fx = island.pointer_fx
	var was := 0
	var wait_for := 0
	var pictures := 0
	var opened := 0
	var t0 := tick()
	var known_at := -1
	while int(state().active) >= 0 and tick() - t0 < 200 and pics < 150:
		var f := foe(id)
		var ph := int(f.get("phase", 0)) if int(f.get("move", -1)) >= 0 else 0
		if ph == 1 and was != 1:
			mark("warning of %d ticks" % int(f.phase_length))
			wait_for = tick() + 7
			opened = 0
		if ph == 1 and tick() >= wait_for and wait_for > 0:
			wait_for = 0
			_dash_out()
			mark("dash")
		if ph == 1 and int(f.phase_tick) == 5:
			var want: bool = not bool(game.settings.get("dodge_known", false))
			if fx._dodge.visible:
				pictures += 1
			check(fx._dodge.visible == want, "the dodge picture is %s during this warning" % ("shown" if want else "not shown"))
			while int(foe(id).get("phase_tick", 0)) == 5 and int(foe(id).get("phase", 0)) == 1:
				await frames(1)
		if int(f.get("open_ticks", 0)) > 0 and opened == 0:
			opened = 1
			mark("open")
			check(fx._foes.has(id) and fx._foes[id].ring != null, "a ring lies under the open thief")
			check(ui.pops.filter(func(p): return "OPEN" in str(p) or "ABIERTO" in str(p)).is_empty() if "pops" in ui else true, "no word over it")
		if known_at < 0 and bool(game.settings.get("dodge_known", false)):
			known_at = tick()
			mark("dodge known")
		if ph != 1 and _every(3):
			_pbite(id)
		was = ph
		await frames(1)
	mark("over")
	check(pictures > 0, "the dodge picture was seen")
	check(known_at > 0, "one dodge is enough: the picture will not show again")
	await frames(60)

## A265.2: 200 clicks on places where a dead guard lies before the mound: every one is an order on the mound, none on the body. Needs no picture (runs --headless).
func _film_clicks() -> void:
	const Pointer := preload("res://game/player/pointer.gd")
	game.stage.world.debug({"op": 6, "a": 3})            # nobody moves, nobody dies
	var guard := -1
	for i in range(1, state().entities.size()):
		if int(roundf(float(ent(i).get("radius_cm", 0)))) == 48 and int(ent(i).species) == 2:
			guard = i
	game.stage.world.debug({"op": 3, "id": guard})
	var m: Dictionary = _mound()
	var c := Vector2(float(m.x), float(m.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tried := 0
	var on_mound := 0
	var on_body := 0
	var ground := Callable(game, "visual_ground")
	var hits := []
	game.creature_clicked.connect(func(id: int, _p: Vector3) -> void: hits.append(id))
	for turn in 100:
		if tried >= 200:
			break
		var dir := Vector2.from_angle(turn * TAU / 11.0)
		var me_at := c + dir * 6.0
		var body := c + dir * 2.6
		game.stage.world.debug({"op": 1, "id": 0, "x": me_at.x, "z": me_at.y})
		game.stage.world.debug({"op": 1, "id": guard, "x": body.x, "z": body.y})
		await ticks(3)
		island.chase.view_yaw = atan2(dir.x, dir.y)
		island.chase.yaw = island.chase.view_yaw
		island.chase.cut()
		await ticks(3)
		check(bool(ent(guard).dead), "the guard is dead") if turn == 0 else null
		var solid := {}
		for s in island.first_loop_markers.solids(state().get("nests", [])):
			if s.kind == "mound":
				solid = s
		var here := 0
		for k in 4000:
			if here >= 20 or tried >= 200:
				break
			var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720))
			var from: Vector3 = island.camera.project_ray_origin(p)
			var ray: Vector3 = island.camera.project_ray_normal(p)
			var on: Dictionary = Pointer.pick_entity(from, ray, state().entities, ground)
			if on.is_empty() or int(on.id) != guard or Pointer.hit_solid(from, ray, solid.foot, solid.radius, solid.height) == INF or float(on.t) >= Pointer.hit_solid(from, ray, solid.foot, solid.radius, solid.height):
				continue
			here += 1
			tried += 1
			sui.leave_mound()
			hits.clear()
			var orders: int = sui.attack_orders.size()
			island._click(p, false)
			on_mound += int(sui.mound_biting())
			var eats: Array = sui.attack_orders.slice(orders).filter(func(o): return "eat" in str(o.order).to_lower())
			on_body += int(not eats.is_empty() or hits.has(guard))
		print("  turn %d: %d clicks tried, the body before the mound" % [turn, here])
	print("clicks that hit the body and the mound: %d; orders on the mound %d, on the body %d" % [tried, on_mound, on_body])
	check(tried == 200 and on_body == 0 and on_mound == tried, "0 of 200 clicks on the mound go to the body before it")

## Change 7: the scout, a guard and the leader in a row, from the side, before (0.726, 0.52, 0.726) and after.
func _film_sizes() -> void:
	game.stage.world.debug({"op": 6, "a": 2})
	ui.visible = false
	var row := []
	for cm in [42, 48, 67]:
		for i in range(1, state().entities.size()):
			if int(roundf(float(ent(i).get("radius_cm", 0)))) == cm and int(ent(i).species) == 2:
				row.append(i)
				break
	check(row.size() == 3, "a scout, a guard and the leader stand in the valley")
	for k in 3:
		check(game.stage.world.debug({"op": 1, "id": row[k], "x": 20.0 + 2.6 * (k - 1), "z": 0.0}) == 0, "in the row")
	game.stage.world.debug({"op": 1, "id": 0, "x": 20.0, "z": 14.0})
	await ticks(3)
	island.set_process(false)
	var c := Vector3(20.0, game.visual_ground(20.0, 0.0), 0.0)
	for k in 3:
		island.hosts[row[k]].rotation = Vector3(0, PI * 0.5, 0)
		island.hosts[row[k]].visible = true
	island.camera.fov = 40.0
	island.camera.position = c + Vector3(0, 1.6, 9.0)
	island.camera.look_at(c + Vector3(0, 0.7, 0))
	var now := row.map(func(i): return float(island.hosts[i].get_meta("base_scale")))
	for v in [["after", now], ["before", [0.726, 0.52, 0.726]]]:
		for k in 3:
			island.hosts[row[k]].scale = Vector3.ONE * float(v[1][k])
		RenderingServer.render_loop_enabled = true
		await frames(3)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/sizes_%s.jpg" % [out, v[0]], 0.92)
		print("sizes %s: scales %s, heights %s m" % [v[0], str(v[1]), str(row.map(func(i): return snappedf(island.hosts[i].height(), 0.01)))])
	RenderingServer.render_loop_enabled = false
	pics = 2

func _to_mound(gap: float) -> void:
	var m: Dictionary = _mound()
	var c := Vector2(float(m.x), float(m.z))
	var side := (Vector2.ZERO - c).normalized()
	game.stage.world.debug({"op": 1, "id": 0, "x": (c + side * gap).x, "z": (c + side * gap).y})
	var k := 0
	for p in state().pack:
		var at := c + side * (gap + 2.0) + side.orthogonal() * (k - 1) * 1.6
		game.stage.world.debug({"op": 1, "id": int(p.id), "x": at.x, "z": at.y})
		k += 1
	island.chase.yaw = atan2(side.x, side.y)
	island.chase.view_yaw = island.chase.yaw
	island.chase.cut()

## The pack and the player break the mound while its guards defend it: ten seconds of it.
func _film_mound() -> void:
	game.settings["dodge_known"] = true
	var left := 1
	for id in _mound().members:                # two of its three are beaten already: ten seconds show the bites and a guard's answer
		if int(roundf(float(ent(int(id)).radius_cm))) != 42:
			if left > 0 and int(roundf(float(ent(int(id)).radius_cm))) == 48:
				left -= 1
			else:
				game.stage.world.debug({"op": 3, "id": int(id)})
	_to_mound(5.0)
	await frames(20)
	var mates := 0
	var fought := 0
	var bit := {}
	game.world_ticked.connect(func(st: Dictionary) -> void:
		for ev in st.get("social_events", []):
			if int(ev.type) == 34 and int(ev.move) == 0:
				bit[int(ev.by)] = int(bit.get(int(ev.by), 0)) + 1)
	rec = true
	var t0 := tick()
	while tick() - t0 < 700 and pics < 900 and str(_mound().state) == "alive":      # the clip is its last ten seconds
		if int(state().active) >= 0:
			fought += 1
			if _every(4):
				_dash_out()
				_pbite(int(state().active) + 1)
		elif _every(5) and game.stage._order_queue.is_empty():
			game.stage.queue_order({"verb": 5, "target": 3202, "move": 0})
		for p in state().pack:
			mates = maxi(mates, int(bit.size()))
		await frames(1)
	mark("mound %s after %d ticks, bites by %s (0 = the player)" % [_mound().state, tick() - t0, str(bit)])
	check(str(_mound().state) == "broken", "it falls")
	await frames(60)
	check(bit.size() >= 3, "the pack bites with the player (%s)" % str(bit))
	check(fought > 0, "a guard comes")

## The end of the player at the mound, the new hatching, and the pack beside them.
func _film_death() -> void:
	game.settings["dodge_known"] = true
	_to_mound(5.0)
	await frames(20)
	var t0 := tick()
	while tick() - t0 < 600 and int(state().active) < 0:
		if _every(5) and game.stage._order_queue.is_empty():
			game.stage.queue_order({"verb": 5, "target": 3202, "move": 0})
		await frames(1)
	var who: Array = state().pack.map(func(p): return int(p.id))
	rec = true
	while not bool(me().get("dead", false)) and int(state().respawn_ticks) == 0 and tick() - t0 < 900:
		if tick() - t0 > 12:
			game.stage.world.debug({"op": 4, "id": 0, "x": 0.5, "z": -1.0})
		await frames(1)
	mark("dead, with %s in the pack" % str(who))
	for i in 3000:
		if int(state().respawn_ticks) == 0 and not bool(me().get("dead", false)) and not game.stage.paused:
			break
		if i == 40:
			rec = false                         # the fall is seen; the wait is not
		await frames(1)
	rec = true
	var t1 := tick()
	mark("hatched")
	var near := -1
	while tick() - t1 < 70:
		if near < 0 and who.all(func(id): return state().pack.any(func(p): return int(p.id) == id) and dist_to(id) <= 9.0):
			near = tick() - t1
			mark("the pack is here")
		await frames(1)
	check(near >= 0, "everybody who was in the pack is back %.1f s after the hatching" % (near * 0.1))

var _spined := false
func _do(g: Dictionary) -> void:
	if film != "spines" or not fq.quest.done_at.has("evolve"):
		await super._do(g)
		return
	if _spined:
		await frames(1)
		return
	_spined = true
	game.stage.timescale = 1.0
	var pricks := 0
	var t0 := tick()
	var hits := [0, 0]
	game.combat_events.connect(func(evs: Array) -> void:
		for ev in evs:
			if int(ev.type) == 1 and int(ev.move) == -2:
				hits[0] += 1
				mark("a foe bit the spines: -%.1f" % float(ev.amount)))
	var raiders := 0                       # who came for the spines (an old body of the player's own line, a cousin, may pick a fight before it: not this one)
	while tick() - t0 < 900 and pics < 150:
		var st := state()
		for n in st.get("nests", []):
			if int(n.get("raid_kind", 0)) == 5:
				raiders |= int(n.get("raiders", 0))
		var foe := int(st.active)
		if foe >= 0:
			if (raiders >> foe) & 1:
				rec = true
			if _every(4):
				_pbite(foe + 1)
		elif rec and pics > 25:
			break
		for i in range(1, st.entities.size()):
			if (raiders >> (i - 1)) & 1 and dist_to(i) < 9.0 and foe < 0:
				rec = true
		await frames(1)
	mark("over")
	await frames(40)
	check(hits[0] > 0, "the spines were felt %d times" % hits[0])
	rec = false
	for n in note:
		print("NOTE %04d %s" % n)
	print("film spines: %d pictures" % pics)
	_finish()
