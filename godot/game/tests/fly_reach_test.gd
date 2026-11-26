extends SceneTree
# Reach of the click-to-fly order on the real island (A147): per seed, five marks (near, ahead, far diagonal, far behind, the highest
# landable ground within 350 m), each flown from where the last flight ended. Reports the miss (m) of each.
#   godot --headless --audio-driver Dummy --fixed-fps 30 --path godot --script res://game/tests/fly_reach_test.gd -- <seed,seed,...> [trace]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Scenario := preload("res://devtools/scenario.gd")
const LIMIT_M := 3.0
const REACH_UP := 45.0

var island: Node3D
var game
var checks := 0
var failures := 0
var trace := false
var t_now := 0.0
var worst := 0.0
var only := ""

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)
	else:
		print("ok   ", what)

func settle(frames: int) -> void:
	for i in frames:
		await process_frame

func _highest_landable(o: Vector3, radius: float) -> Vector2:
	var best := Vector2.INF
	var bh := -1e9
	for r in range(40, int(radius), 15):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var x: float = o.x + cos(a) * r
			var z: float = o.z + sin(a) * r
			if absf(x) > float(island.player_input.limit) - 40.0 or absf(z) > float(island.player_input.limit) - 40.0:
				continue
			if island.flight.blocked_reason(Vector3(x, 0, z)) != "":
				continue
			var h: float = game.visual_ground(x, z)
			if h > bh:
				bh = h
				best = Vector2(x, z)
	return best

func _fly(label: String, goal: Vector2) -> float:
	var f = island.flight
	var keys := {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}
	f.keys_override = keys
	var gy: float = game.visual_ground(goal.x, goal.y)
	f.order_to(Vector3(goal.x, gy, goal.y))
	f._space_edge = true
	var plan_goal := goal
	if f.pending_goal != null:
		plan_goal = f.pending_goal
	var t := 0.0
	var started := false
	while t < 300.0:
		await process_frame
		t += 1.0 / 30.0
		if f.active():
			started = true
		if trace and int(t * 30.0) % 30 == 0:
			print("   t=%.1f %s %s pos=(%.0f,%.0f,%.0f) gnd=%.0f d=%.0f agl=%.1f v=%.1f nav=%s %s" % [t, f.nav.phase if f.nav != null else "-", f.model.mode, f.model.pos.x, f.model.pos.y, f.model.pos.z, game.visual_ground(f.model.pos.x, f.model.pos.z), Vector2(f.model.pos.x, f.model.pos.z).distance_to(plan_goal), f.altitude(), f.model.vel.length(), f.nav != null, ("over=%.0f rel=%s p=%.2f" % [f.nav.over, f.nav._released, f.nav._p]) if f.nav != null else ""])
		if started and not f.active():
			break
	var miss: float = f.last_order.get("miss", 1e9) if started else 1e9
	print("%s: goal (%.1f, %.1f) ground %.1f ordered %s  landed %s  miss %.1f m  t=%.0f s" % [label, goal.x, goal.y, gy, plan_goal, f.last_order.get("end", "-"), miss, t])
	await settle(10)
	return miss

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds: PackedStringArray = (args[0] if args.size() > 0 else "1").split(",")
	trace = args.size() > 1 and args[1] == "trace"
	only = args[2] if args.size() > 2 else ""
	root.size = Vector2i(1280, 720)
	for s in seeds:
		await _seed(int(s))
	print("fly-reach: %d checks, %d failures, worst miss %.1f m" % [checks, failures, worst])
	quit(1 if failures else 0)

func _seed(seed_i: int) -> void:
	game = root.get_node("Game")
	game.settings.grass = 3000
	var entry := TerrainCache.load_entry(TerrainCache.game_params(seed_i))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(seed_i), CporeTerrain.new())
	game.set_island(entry)
	var parsed := Scenario.read("creature/flight_cliff")
	game.pending_scenario = parsed
	island = load("res://game/island/island.tscn").instantiate()
	root.add_child(island)
	await settle(20)
	var f = island.flight
	if OS.get_environment("INFINITE") != "":
		f.get_script().infinite_flight = true
	if f == null or not f.has_wings():
		check(false, "seed %d: winged creature" % seed_i)
		return
	f.keys_override = {"flap": false, "dive": false, "pitch": 0.0, "turn": 0.0}
	await settle(10)
	var o: Vector3 = island.stage.sample(0).pos
	var bs: Dictionary = island.stage.sample(0)
	var fwd := Vector2(sin(bs.yaw), cos(bs.yaw))
	print("seed %d start (%.0f, %.0f) ground %.1f" % [seed_i, o.x, o.z, game.visual_ground(o.x, o.z)])
	var marks := {
		"near 70 m": Vector2(o.x, o.z) + fwd * 70.0,
		"ahead 200 m": Vector2(o.x, o.z) + fwd * 200.0,
		"far diagonal 380 m": Vector2(o.x, o.z) + fwd.rotated(0.8) * 380.0,
		"far behind 300 m": Vector2(o.x, o.z) - fwd * 300.0,
	}
	var hi := _highest_landable(o, 350.0)
	if hi != Vector2.INF:
		marks["high ground"] = hi
	for k in marks:
		if only != "" and not k.begins_with(only):
			continue
		var g: Vector2 = marks[k]
		if game.visual_ground(g.x, g.y) > game.visual_ground(o.x, o.z) + REACH_UP:
			print("seed %d %s: skipped, %.0f m above the take-off (beyond the stamina of the test creature)" % [seed_i, k, game.visual_ground(g.x, g.y) - game.visual_ground(o.x, o.z)])
			continue
		var plan: Dictionary = FlightNavRef.plan_goal(Vector3(g.x, game.visual_ground(g.x, g.y), g.y), Callable(f, "blocked_reason"), float(island.player_input.limit) - 5.0)
		var miss: float = await _fly("seed %d %s" % [seed_i, k], plan.goal)
		worst = maxf(worst, miss)
		check(miss <= LIMIT_M, "seed %d %s: within %.0f m (%.1f m)" % [seed_i, k, LIMIT_M, miss])
		if not f.has_wings():
			break
	await settle(2)

const FlightNavRef := preload("res://game/player/flight_nav.gd")
