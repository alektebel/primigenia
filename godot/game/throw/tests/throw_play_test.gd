extends SceneTree
## Play test of the throw test on the real island and the real C world (docs/briefs/throw-test.md).
##   nice -n 19 timeout 600 godot --headless --audio-driver Dummy --path godot --script res://game/throw/tests/throw_play_test.gd -- --genome=res://game/data/starters/d_knuckle.json --mode=on
## --mode=off never touches the option and prints the world hash after the same ticks; --mode=on enables it, throws and prints the hash again:
## the two hashes must be equal (nothing the throw does reaches C). --genome=...b_runner.json (no arms) checks the "no arms" answer.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Math := preload("res://game/throw/throw_math.gd")
const DT := 1.0 / 60.0
const HASH_TICK := 600          # the hash is taken at this absolute tick, so both runs compare the same state

var game
var island
var stage
var tt
var checks := 0
var failures := 0
var mode := "on"
var noarm := false
var air_frames := 0
var under_frames := 0
var min_clear := 999.0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

## One game frame, then the throw node's own step with a fixed dt (its _process is switched off so the phase times are exact).
func tick(n: int = 1) -> void:
	for i in n:
		await process_frame
		tt._process(DT)
		for st in tt.stones:
			if st.state == "flight" and is_instance_valid(st.node):
				var pos: Vector3 = st.node.global_position
				air_frames += 1
				var cl: float = pos.y - float(st.r) - game.ground(pos.x, pos.z)
				min_clear = minf(min_clear, cl)
				if cl < -0.005:
					under_frames += 1

func _run() -> void:
	root.size = Vector2i(640, 360)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
		if a.contains("b_runner"):
			noarm = true
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.grass = 300
	var entry := TerrainCache.load_entry(TerrainCache.game_params(1))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(1), CporeTerrain.new())
	game.set_island(entry)
	game.goto_island()
	for i in 9000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	await settle(30)
	island = current_scene
	stage = game.stage
	stage.paused = true
	var dev = root.get_node("Dev")
	print("mode ", mode, " genome noarm ", noarm, " Dev.enabled ", dev.enabled)
	check(island.get_node_or_null("ThrowTest") == null, "off by default: no throw node on a fresh island")
	if dev.enabled:
		check(dev.tuning.choice_value("throw test") == "off", "F10 option 'throw test' defaults to off")
	if mode == "off":
		stage.step_ticks(HASH_TICK - int(stage.cur.tick))
		print("WORLD_HASH ", stage.world.hash(), " tick ", stage.cur.tick)
		print("throw_play_test: %d checks, %d failures" % [checks, failures])
		quit(1 if failures > 0 else 0)
		return
	check(dev.enabled, "dev tools are on (F10 registry exists)")
	var err: String = dev.tuning.set_choice("throw test", "on")
	check(err == "", "F10 'throw test' on (%s)" % err)
	tt = island.get_node("ThrowTest")
	tt.set_process(false)
	check(tt.enabled and dev.tuning.choice_value("throw test") == "on", "the option reads back on")
	await settle(10)
	if noarm:
		check(not tt.has_arm(), "starter B has no arms")
		tt.press()
		check(tt.phase == tt.Ph.IDLE and tt.message.contains("no arms"), "no arms: the throw says so ('%s')" % tt.message)
		tt.release()
		stage.step_ticks(HASH_TICK - int(stage.cur.tick))
		print("throw_play_test: %d checks, %d failures" % [checks, failures])
		quit(1 if failures > 0 else 0)
		return
	check(tt.has_arm(), "the body has an arm (starter D)")
	var host = island.hosts[0]
	var p0: Vector3 = host.position
	print("player at ", p0, " hand ", tt.hand_world(), " hand local ", tt._hand_local)
	var o := Math.calc(tt.body_inputs(maxf(0.3, tt.hand_world().y - p0.y)))
	print("body calc: ", o)
	check(int(o.can_lift) == 1, "starter D can lift the stone (lift %d permille, arm model v %d mm/s)" % [int(o.lift_pm), int(o.v)])
	# ---- 1. one full throw, phase by phase
	var fwd := Vector3(host.basis.z.x, 0, host.basis.z.z).normalized()
	var aim := p0 + fwd * 30.0
	aim.y = game.ground(aim.x, aim.z)
	tt.aim_override = aim
	var rest_theta: float = tt._arm_node.rotation.x
	tt.press()
	check(tt.phase == tt.Ph.PICKUP, "V pressed: pickup starts")
	var n := 0
	while tt.phase == tt.Ph.PICKUP and n < 200:
		await tick()
		n += 1
	print("pickup frames ", n, " = ", n * DT, " s")
	check(absf(n * DT - 0.9) <= 2 * DT, "pickup lasts 0.9 s (%.3f)" % (n * DT))
	check(tt.phase == tt.Ph.HOLD and tt._held != null and tt._held.get_parent() == tt._arm_node, "the stone is held in the hand")
	var hd: float = tt._held.global_position.distance_to(tt.hand_world())
	check(hd < 0.01, "the held stone sits at the hand (%.4f m)" % hd)
	await tick(40)
	check(tt.charge > 0.5 and tt._ring.visible, "holding charges (%.2f) and shows the ring" % tt.charge)
	var rng_c: float = tt.range_for_charge(tt.charge)
	var t_theta_min := 0.0
	var t_theta_max := -9.0
	var tw_min := 0.0
	var tw_max := 0.0
	tt.release()
	check(tt.phase == tt.Ph.THROW, "V released: throw starts")
	n = 0
	var rel_n := -1
	var st0: int = tt.stones.size()
	while tt.phase == tt.Ph.THROW and n < 200:
		await tick()
		n += 1
		t_theta_min = minf(t_theta_min, tt._arm_node.rotation.x)
		tw_min = minf(tw_min, tt._twist)
		tw_max = maxf(tw_max, tt._twist)
		t_theta_max = maxf(t_theta_max, tt._arm_node.rotation.x)
		if rel_n < 0 and tt.stones.size() > st0:
			rel_n = n
	print("throw frames ", n, " = ", n * DT, " s; stone left at frame ", rel_n, " = ", rel_n * DT, " s; arm theta min ", t_theta_min, " max ", t_theta_max)
	check(absf(n * DT - 0.5) <= 2 * DT, "throw (aim, wind-up, whip) lasts 0.5 s (%.3f)" % (n * DT))
	check(rel_n > 0 and absf(rel_n * DT - 0.3) <= 2 * DT, "the stone leaves the hand mid-whip at 0.3 s")
	check(t_theta_min < -2.0 and t_theta_max > 1.0, "the arm winds up behind (%.2f) and follows through (%.2f)" % [t_theta_min, t_theta_max])
	check(tw_max - tw_min > 0.8 and absf(tt._twist) <= 1.3, "the body coils and turns through the throw (twist %.2f to %.2f rad)" % [tw_min, tw_max])
	check(tt._held == null, "no stone left in the hand")
	n = 0
	while tt.phase == tt.Ph.RECOVER and n < 200:
		await tick()
		n += 1
	print("recover frames ", n, " = ", n * DT, " s")
	check(absf(n * DT - 0.8) <= 2 * DT, "recovery lasts 0.8 s (%.3f)" % (n * DT))
	check(tt.phase == tt.Ph.IDLE, "back to idle")
	await tick(2)
	check(absf(tt._arm_node.rotation.x - rest_theta) < 0.02, "the arm is back at rest (%.3f vs %.3f)" % [tt._arm_node.rotation.x, rest_theta])
	var st: Dictionary = tt.stones[tt.stones.size() - 1]
	var rel: Vector3 = tt.last_throw.release
	print("throw: ", tt.last_throw)
	# the stone flies on the pure port until it touches anything
	var k := Math.drag_k(1000)
	var t_air := 0
	var same_checked := false
	for i in 600:
		await tick()
		if st.state == "flight":
			t_air += 1
			if not same_checked and st.n >= 100:
				same_checked = true
				var rb := Math.start(roundi(rel.x * 1000.0), roundi(rel.y * 1000.0), roundi(rel.z * 1000.0), int(tt.last_throw.v), 40, roundi(tt.last_throw.heading.x * 32768.0), roundi(tt.last_throw.heading.y * 32768.0))
				for j in int(st.n):
					Math.step(rb, k)
				check(rb.x == st.body.x and rb.y == st.body.y and rb.z == st.body.z and rb.vx == st.body.vx and rb.vy == st.body.vy, "after %d sub-steps the stone is exactly where the pure launch.c port puts it" % int(st.n))
		else:
			break
	check(same_checked, "the stone flew at least 100 sub-steps before touching anything")
	check(st.state == "rest", "the stone came to rest (%s after %d frames, hit %s)" % [st.state, t_air, st.hit])
	var fin: Vector3 = st.node.global_position
	var dist := Vector2(fin.x - rel.x, fin.z - rel.z).length()
	print("landed ", dist, " m from the release; asked ", rng_c, " m; min clearance in flight ", min_clear, " over ", air_frames, " stone-frames")
	check(under_frames == 0 and air_frames > 60, "no frame in flight had a stone under the ground (%d stone-frames in the air, lowest clearance %.3f m)" % [air_frames, min_clear])
	check(fin.y - st.r >= game.ground(fin.x, fin.z) - 0.005, "the resting stone is not under the ground (%.3f)" % (fin.y - st.r - game.ground(fin.x, fin.z)))
	check(dist > 0.6 * rng_c and dist < 1.5 * rng_c, "range is near the asked one on this terrain (%.1f m for %.1f m; the ground is not flat)" % [dist, rng_c])
	check(tt.impacts.size() >= 1, "an impact point was recorded (dust puff)")
	var puffs := 0
	for c in island.get_children():
		if c is CPUParticles3D:
			puffs += 1
	check(puffs >= 1, "a dust puff is in the scene (%d)" % puffs)
	# ---- 2. ranges 20 and 45 m by charge
	for ch in [0.0, 1.0]:
		var want: float = tt.range_for_charge(ch)
		var v := Math.speed_for_range(int(want * 1000.0), 40, 1500, 1000)
		var f := Math.fly(v, 40, 1500, 1000, 32768, 0)
		check(absf(f.land_x / 1000.0 - want) < 0.5, "charge %.1f asks %.0f m and the maths gives %.2f m" % [ch, want, f.land_x / 1000.0])
	# ---- 2b. with the arm cap, a short and a full charge reach 20 and 45 m on flat ground (the maths of the throw that was just made)
	var capped_any := false
	var ranges := []
	for hold_frames in [0, 90]:
		tt.press()
		var guard := 0
		while tt.phase != tt.Ph.HOLD and guard < 200:
			await tick()
			guard += 1
		await tick(hold_frames)
		var ch2: float = tt.charge
		tt.release()
		guard = 0
		while tt.phase != tt.Ph.IDLE and guard < 400:
			await tick()
			guard += 1
		var lt: Dictionary = tt.last_throw
		var flat := Math.fly(int(lt.v), 40, int(float(lt.rel_h) * 1000.0), 1000, 32768, 0)
		ranges.append(float(flat.land_x) / 1000.0)
		print("charge %.2f: asked %.1f m, v %d (need %d, arm cap %d) -> flat-ground range %.1f m, limb %.2f m" % [ch2, lt.range_m, lt.v, lt.v_need, lt.v_cap, float(flat.land_x) / 1000.0, tt._tip_reach])
		capped_any = capped_any or bool(lt.capped)
	check(tt.ARM_CAP, "ARM_CAP is on by default")
	check(float(ranges[0]) >= 19.0 and float(ranges[0]) <= 21.5, "a short charge throws about 20 m with the cap (%.1f m)" % float(ranges[0]))
	check(float(ranges[1]) >= 43.0 and float(ranges[1]) <= 46.0 and not capped_any, "a full charge throws about 45 m and the arm limit does not bite (%.1f m)" % float(ranges[1]))
	check(tt._tip_reach >= 0.6 and tt._tip_reach <= 0.85, "the arm reaches 0.6-0.85 m shoulder to tip (%.2f m)" % tt._tip_reach)
	# ---- 3. a trunk stops a stone
	var trunk := {}
	tt._build_grid()
	var best := 1e9
	for key in tt._grid:
		for e in tt._grid[key]:
			var dd := Vector2(e.x - p0.x, e.z - p0.z).length()
			if dd < best and float(e.h) > 5.0:
				best = dd
				trunk = e
	print("nearest trunk ", trunk, " at ", best)
	if trunk.is_empty():
		check(false, "the island has trunks to test against")
	else:
		var gt: float = game.ground(trunk.x, trunk.z)
		var from := Vector3(trunk.x - 4.0, gt + 1.5, trunk.z)
		from.y = maxf(from.y, game.ground(from.x, from.z) + 1.5)
		var s2: Dictionary = tt.spawn_stone(from, 14000, 32768, 0, 3)
		for i in 400:
			await tick()
			if s2.state != "flight":
				break
		var fp: Vector3 = s2.node.global_position
		var hd2 := Vector2(fp.x - trunk.x, fp.z - trunk.z).length()
		check(s2.hit == "trunk" and s2.state == "rest", "a stone thrown at a trunk hits it and rests (%s, %s)" % [s2.hit, s2.state])
		check(fp.x < trunk.x and hd2 >= float(trunk.r) + s2.r - 0.02, "it stays on its side of the trunk (%.2f m from the axis, trunk r %.2f)" % [hd2, float(trunk.r)])
	# ---- 4. the cap: 70 stones, 64 stay
	var spawned := 0
	for i in 70:
		var a := Vector3(p0.x + 2.0 + float(i % 10), 0, p0.z + 2.0 + float(i / 10))
		a.y = game.ground(a.x, a.z) + 1.0
		tt.spawn_stone(a, 4000, 32768, 0, 60)
		spawned += 1
	for i in 300:
		await tick()
	var nodes := 0
	for c in island.get_children():
		if c is MeshInstance3D and c.mesh is SphereMesh and c.get_parent() == island:
			nodes += 1
	var all_rest := true
	var all_over := true
	for s in tt.stones:
		all_rest = all_rest and s.state == "rest"
		var q: Vector3 = s.node.global_position
		all_over = all_over and q.y - s.r >= game.ground(q.x, q.z) - 0.005
	check(tt.stones.size() == 64, "after %d more stones, 64 stay (%d, total thrown %d)" % [spawned, tt.stones.size(), tt.thrown_total])
	check(nodes == 64, "and only 64 stone nodes are in the scene (%d)" % nodes)
	check(all_rest and all_over, "all of them rest, none under the ground")
	# ---- 5. off clears the stones and the pose
	dev.tuning.set_choice("throw test", "off")
	await settle(3)
	check(tt.stones.size() == 0 and not tt.enabled, "off: stones cleared, input ignored")
	# ---- 6. nothing reached C
	stage.step_ticks(HASH_TICK - int(stage.cur.tick))
	print("WORLD_HASH ", stage.world.hash(), " tick ", stage.cur.tick)
	print("throw_play_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
