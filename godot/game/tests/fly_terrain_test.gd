extends SceneTree
# Fast reach test of the click-to-fly autopilot on the REAL island terrain heights (A147): no island scene, only the pure model and
# Game.visual_ground. Per seed: several airborne starts x five marks (near, ahead, far diagonal, far behind, the highest landable
# ground nearby). Prints every miss; the limit is the brief's 3 m (starting value).
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/fly_terrain_test.gd -- 1,7,42 [starts] [only-mark-prefix] [verbose]
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const FlightNav := preload("res://game/player/flight_nav.gd")
const T := preload("res://game/tests/test_flight_nav.gd")
const LIMIT_M := 3.0
const REACH_UP := 45.0       # m: the highest a mark may be above the start ground (the stamina of the test creature climbs about this much)

var game
var rng := RandomNumberGenerator.new()
var data

func _initialize() -> void:
	_run.call_deferred()

func landable(x: float, z: float) -> bool:
	var k: int = data.cell_index(x, z)
	if data.is_sea(k) or data.is_pond(k) or data.river_class(k) >= 3:
		return false
	return data.normal(x, z).y >= 0.621 and not FlightNav.rough(Callable(game, "visual_ground"), x, z)

func _flight_goal_ok(x: float, z: float) -> bool:
	return absf(x) < 560.0 and absf(z) < 560.0 and landable(x, z)

func _traced(tt, f, nav, ground: Callable, top: Callable, g: Vector2) -> Dictionary:
	var dt := 1.0 / 60.0
	var t := 0.0
	var next := 0.0
	while f.mode != "ground" and t < 300.0:
		var k: Dictionary = nav.command(f, dt, ground, top)
		f.cruise_style = k.style if k.style != "" else "flapglide"
		f.step(dt, {"flap": k.flap, "dive": k.dive, "pitch": k.pitch, "roll": -k.turn}, ground)
		t += dt
		if t >= next:
			next += 1.0
			var gnd: float = ground.call(f.pos.x, f.pos.z)
			print("   t=%.0f %s %s pos=(%.0f,%.0f) gnd=%.0f agl=%.0f d=%.0f v=%.1f stam=%.2f clb=%s away=%s over=%.1f rel=%s %s" % [t, nav.phase, f.mode, f.pos.x, f.pos.z, gnd, f.pos.y - float(f.spec.com_h) - gnd, Vector2(f.pos.x, f.pos.z).distance_to(g), Vector3(f.vel.x, 0, f.vel.z).length(), f.stamina, nav.climbing, nav._away, nav.over, nav._released, nav.dbg])
	return {"end": Vector2(f.pos.x, f.pos.z), "first": Vector2.INF, "t": t, "ended": f.mode == "ground", "phases": {}}

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds: PackedStringArray = (args[0] if args.size() > 0 else "1").split(",")
	var n_starts := int(args[1]) if args.size() > 1 else 3
	var only: String = args[2] if args.size() > 2 else ""
	var verbose := args.size() > 3
	game = root.get_node("Game")
	var tt = T.new()
	var total := 0
	var fails := 0
	var worst := 0.0
	var sum := 0.0
	var terrain_hits := 0
	for s in seeds:
		var entry := TerrainCache.load_entry(TerrainCache.game_params(int(s)))
		if entry.is_empty():
			entry = TerrainCache.build(TerrainCache.game_params(int(s)), CporeTerrain.new())
		game.set_island(entry)
		data = game.data
		var ground := Callable(game, "visual_ground")
		var none := Callable(tt, "_no_top")
		rng.seed = 1000 + int(s)
		var starts: Array = []
		var guard := 0
		while starts.size() < n_starts and guard < 4000:
			guard += 1
			var x := rng.randf_range(-400, 400)
			var z := rng.randf_range(-400, 400)
			if _flight_goal_ok(x, z):
				starts.append(Vector2(x, z))
		for st in starts:
			var heading := Vector2.from_angle(rng.randf() * TAU)
			var marks := {}
			var sf: Vector2 = st
			for spec in [["close", 35.0, 0.5], ["near", 80.0, 0.0], ["ahead", 200.0, 0.3], ["diagonal", 380.0, 0.9], ["behind", 300.0, PI]]:
				for tries in 12:
					var q: Vector2 = sf + heading.rotated(float(spec[2]) + 0.35 * tries) * float(spec[1])
					if _flight_goal_ok(q.x, q.y) and game.visual_ground(q.x, q.y) < game.visual_ground(sf.x, sf.y) + REACH_UP:
						marks[spec[0]] = q
						break
			var bh := -1e9
			for r in range(40, 350, 20):
				for k in 24:
					var q := sf + Vector2.from_angle(TAU * k / 24.0) * r
					if _flight_goal_ok(q.x, q.y) and game.visual_ground(q.x, q.y) > bh and game.visual_ground(q.x, q.y) < game.visual_ground(sf.x, sf.y) + REACH_UP:
						bh = game.visual_ground(q.x, q.y)
						marks["high"] = q
			for name in marks:
				if only != "" and not str(name).begins_with(only):
					continue
				var g: Vector2 = marks[name]
				var f = tt._model()
				var h0 := 60.0
				tt._start(f, sf, heading, h0, ground)
				var nav := FlightNav.new(g)
				var res: Dictionary
				if OS.get_environment("TRACE") != "" and OS.get_environment("TRACE") == "%s%d" % [name, int(sf.x)]:
					res = _traced(tt, f, nav, ground, none, g)
				else:
					res = tt._fly(f, nav, ground, none, 300.0, 1.0)
				var miss: float = res.end.distance_to(g)
				var hit: bool = res.first != Vector2.INF and res.first.distance_to(res.end) > 40.0
				total += 1
				sum += miss
				worst = maxf(worst, miss)
				if not res.ended or miss > LIMIT_M:
					fails += 1
				if hit:
					terrain_hits += 1
				if verbose or not res.ended or miss > LIMIT_M:
					print("seed %s start (%.0f,%.0f) %s -> (%.0f,%.0f) gnd %.0f->%.0f: miss %.1f m  t=%.0f ended=%s early_touch=%s phases=%s" % [s, sf.x, sf.y, name, g.x, g.y, game.visual_ground(sf.x, sf.y), game.visual_ground(g.x, g.y), miss, res.t, res.ended, hit, str(res.phases.keys())])
	print("fly-terrain: %d flights, %d beyond %.0f m, %d touched early, mean miss %.1f m, worst %.1f m" % [total, fails, LIMIT_M, terrain_hits, sum / maxf(total, 1), worst])
	quit(1 if fails else 0)
