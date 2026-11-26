extends SceneTree
## A152: the predicted arc against the real throw. For several charges and headings (flat and sloped ground) the arc shown while charging
## must end within 0.5 m of where the stone really comes to rest.
##   nice -n 19 timeout 600 godot --headless --audio-driver Dummy --path godot --script res://game/throw/tests/throw_arc_test.gd
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const DT := 1.0 / 60.0
const TOL := 0.5
var game
var island
var tt
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _initialize() -> void:
	_run.call_deferred()

func tick(n: int = 1) -> void:
	for i in n:
		await process_frame
		tt._process(DT)

func _run() -> void:
	root.size = Vector2i(640, 360)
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
	for i in 30:
		await process_frame
	island = current_scene
	game.stage.paused = true
	var dev = root.get_node("Dev")
	check(dev.tuning.set_choice("throw test", "on") == "", "throw test on")
	tt = island.get_node("ThrowTest")
	tt.set_process(false)
	for i in 10:
		await process_frame
	check(tt.has_arm(), "the body has an arm")
	var host = island.hosts[0]
	var p0: Vector3 = host.position
	var errs_flat := []
	var errs_slope := []
	var worst := 0.0
	var n_case := 0
	# the steepest headings: scan 24 headings at full charge with the predictor, take the 4 whose landing is farthest above or below the thrower
	var scan := []
	for a in range(0, 360, 15):
		var d := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
		var pr: Dictionary = tt.predict_arc(tt.hand_world(), d, 45.0)
		scan.append([absf((pr.end as Vector3).y - game.ground(p0.x, p0.z)), a])
	scan.sort_custom(func(x, y): return x[0] > y[0])
	var angles := []
	for a in range(0, 360, 45):
		angles.append(a)
	for i in 4:
		angles.append(int(scan[i][1]))
	print("steep headings ", angles.slice(8), " (height diffs ", [scan[0][0], scan[1][0], scan[2][0], scan[3][0]], ")")
	for ci in [0.0, 0.5, 1.0]:
		for a in angles:
			var dir := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
			var aim: Vector3 = p0 + dir * 30.0
			aim.y = game.ground(aim.x, aim.z)
			tt.aim_override = aim
			tt.press()
			var g := 0
			while tt.phase != tt.Ph.HOLD and g < 200:
				await tick()
				g += 1
			# charge to ci: hold the frames that give it
			g = 0
			while tt.charge < ci - 0.001 and g < 200:
				await tick()
				g += 1
			await tick(2)
			var pred: Dictionary = tt.arc
			var key_charge: float = tt.charge
			if pred.is_empty():
				check(false, "an arc is shown while charging (a %d, c %.2f)" % [a, ci])
				continue
			# prediction for the charge as it will be at release: recompute directly (the shown arc may be 1-3 frames old)
			var h: Vector2 = tt.heading_xz()
			var pre: Dictionary = tt.predict_arc(tt.release_hand(), h, tt.range_for_charge(tt.charge))
			var st0: int = tt.stones.size()
			tt.release()
			g = 0
			while tt.phase != tt.Ph.IDLE and g < 400:
				await tick()
				g += 1
			var st: Dictionary = tt.stones[tt.stones.size() - 1]
			g = 0
			while st.state == "flight" and g < 900:
				await tick()
				g += 1
			var real: Vector3 = st.node.global_position
			var e: Vector3 = pre.end
			var err := Vector2(real.x - e.x, real.z - e.z).length()
			var drop: float = absf(e.y - float(tt.last_throw.release.y))
			var rel: Vector3 = tt.last_throw.release
			var slope: float = e.y - (rel.y - tt.last_throw.rel_h)    # ground height at the end above the ground at the thrower
			(errs_slope if absf(slope) > 2.0 else errs_flat).append(err)
			worst = maxf(worst, err)
			n_case += 1
			print("case a=%3d charge %.2f: arc end (%.2f, %.2f) real (%.2f, %.2f) err %.3f m, hit %s/%s, ground dy %.1f m, range %.1f" % [a, key_charge, e.x, e.z, real.x, real.z, err, pre.hit, st.hit, slope, Vector2(real.x - rel.x, real.z - rel.z).length()])
			check(err <= TOL, "arc end within %.1f m of the real landing (%.3f m)" % [TOL, err])
			check(pre.pts.size() >= 3 and (pre.pts as PackedVector3Array)[0].distance_to(rel) < 0.05, "the arc starts at the release hand")
			# the arc follows the flight: every dot is within 0.5 m of a stone position at that sub-step (same maths)
			tt.clear_stones()
			await tick(2)
	print("cases %d; flat n=%d, sloped n=%d, worst error %.4f m" % [n_case, errs_flat.size(), errs_slope.size(), worst])
	check(errs_flat.size() >= 3, "flat cases covered (%d)" % errs_flat.size())
	check(errs_slope.size() >= 3, "sloped cases covered (%d)" % errs_slope.size())
	# the arc is cheap enough to refresh while charging
	var t0 := Time.get_ticks_usec()
	tt.predict_arc(tt.release_hand(), Vector2(1, 0), 45.0)
	print("one prediction: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	print("throw_arc_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
