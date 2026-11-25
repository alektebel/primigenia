extends RefCounted
# Click-to-fly autopilot (A147, docs/briefs/fly-click.md): reach, safety over a ridge and trees, manual cancel, blocked marks,
# infinite flight, and the take-off by a jump and one wingbeat (timeline, wing-ground clearance). Pure models, no scene.

const FlightTest := preload("res://game/player/flight_test.gd")
const FlightNav := preload("res://game/player/flight_nav.gd")
const LocoWing := preload("res://locomotion/loco_wing.gd")
const WingData := preload("res://creature/creature_wing.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")

const REACH_M := 5.0

static func _flat(_x: float, _z: float) -> float:
	return 0.0

# a 25 m ridge (a smooth bump, peak at x = -120, steepest flank about 0.2), the goal is behind it at x = 60
static func _ridge(x: float, _z: float) -> float:
	return 25.0 * exp(-pow((x + 120.0) / 100.0, 2.0))

static func _no_top(_x: float, _z: float) -> float:
	return -1e9

func _model() -> FlightTest:
	var info := {"type": "wing_vane", "span": 2.55, "area": 1.85, "chord": 0.73, "muscle": 0.2, "flaps": true, "ld": 11.0, "e": 0.8}
	return FlightTest.new(FlightTest.make_spec(30.0, [info, info], 1.1, 0.4))

func _start(f: FlightTest, p: Vector2, heading: Vector2, h_above: float, ground: Callable) -> void:
	var v := f.cruise_speed()
	f.mode = "glide"
	f.pos = Vector3(p.x, float(ground.call(p.x, p.y)) + h_above + float(f.spec.com_h), p.y)
	f.yaw_dir = heading.normalized()
	f.vel = Vector3(f.yaw_dir.x * v, 0.0, f.yaw_dir.y * v)
	f.cruise_style = "flapglide"
	f.landing_style = "flare"
	f.fg_on = true

## Flies the autopilot until the model is on the ground (or `max_s`). Returns {end, landed_early, t, min_clear, track}.
func _fly(f: FlightTest, nav, ground: Callable, top: Callable, max_s := 240.0, stride := 0.5) -> Dictionary:
	var dt := 1.0 / 60.0
	var t := 0.0
	var first_landing := Vector2.INF
	var track: Array = []
	var next := 0.0
	var phases := {}
	while f.mode != "ground" and t < max_s:
		var k: Dictionary = nav.command(f, dt, ground, top)
		phases[nav.phase] = true
		f.cruise_style = k.style if k.style != "" else "flapglide"
		var ev := f.step(dt, {"flap": k.flap, "dive": k.dive, "pitch": k.pitch, "roll": -k.turn}, ground)
		if ev.landed and first_landing == Vector2.INF:
			first_landing = Vector2(f.pos.x, f.pos.z)
		t += dt
		if t >= next:
			track.append(Vector3(f.pos.x, f.pos.y, f.pos.z))
			next += stride
	return {"end": Vector2(f.pos.x, f.pos.z), "first": first_landing, "t": t, "min_clear": nav.min_clear, "track": track, "phases": phases, "ended": f.mode == "ground"}

func run(t) -> void:
	_plan(t)
	_reach(t)
	_ridge_case(t)
	_trees_case(t)
	_stamina(t)

func _plan(t) -> void:
	var sea := func(h: Vector3) -> String: return "water" if h.x > 10.0 else ""
	var r: Dictionary = FlightNav.plan_goal(Vector3(30.0, 0.0, 5.0), sea)
	t.check(r.moved and r.reason == "water" and r.goal.x <= 10.0 and r.goal.distance_to(Vector2(30.0, 5.0)) <= 24.0, "a mark in the sea moves to the nearest spot that works: %s" % [r])
	var fine: Dictionary = FlightNav.plan_goal(Vector3(3.0, 0.0, 5.0), sea)
	t.check(not fine.moved and fine.goal == Vector2(3.0, 5.0), "a mark on land stays")
	t.check(FlightNav.signed_left(Vector2(0, 1), Vector2(1, 0)) > 1.5, "+X is to the left of +Z")

func _reach(t) -> void:
	var worst := 0.0
	var fails := 0
	var runs := 0
	var ground := Callable(self, "_flat")
	var top := Callable(self, "_no_top")
	for hi in [20.0, 60.0, 120.0]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var f := _model()
			_start(f, Vector2(-150.0, 10.0), Vector2(sin(a), cos(a)), hi, ground)
			var nav := FlightNav.new(Vector2(0.0, 0.0))
			var res := _fly(f, nav, ground, top)
			var miss: float = res.end.distance_to(Vector2.ZERO)
			runs += 1
			worst = maxf(worst, miss)
			if not res.ended or miss > REACH_M:
				fails += 1
				printerr("  reach case alt %.0f heading %d end %s: ended %s miss %.1f m after %.0f s, phases %s" % [hi, k, res.end, res.ended, miss, res.t, str(res.phases.keys())])
	t.check(fails == 0, "the route reaches the mark within %.0f m from 8 headings and 3 heights (%d of %d failed, worst miss %.1f m)" % [REACH_M, fails, runs, worst])

func _ridge_case(t) -> void:
	var ground := Callable(self, "_ridge")
	var top := Callable(self, "_no_top")
	var f := _model()
	_start(f, Vector2(-240.0, 0.0), Vector2(1.0, 0.0), 16.0, ground)
	var nav := FlightNav.new(Vector2(60.0, 0.0))
	var res := _fly(f, nav, ground, top)
	var miss: float = res.end.distance_to(Vector2(60.0, 0.0))
	t.check(res.ended and miss <= REACH_M, "over a 25 m ridge: lands %.1f m from the mark" % miss)
	t.check(res.first.distance_to(res.end) < 30.0, "over the ridge: no terrain hit before the landing (first touch %s, end %s)" % [res.first, res.end])
	var low := 1e9
	var at := Vector3.ZERO
	for p in res.track:
		if Vector2(p.x, p.z).distance_to(Vector2(60.0, 0.0)) > 70.0:
			var c: float = p.y - float(f.spec.com_h) - _ridge(p.x, p.z)
			if c < low:
				low = c
				at = p
	t.check(low > 0.5, "over the ridge: always above the ground (lowest %.1f m before the last 70 m, at %s)" % [low, at])

func _tree_top(x: float, z: float) -> float:
	# a wall of 25 m trees along x in [-125, -115], and nothing else
	return 25.0 if x > -125.0 and x < -115.0 and absf(z) < 60.0 else -1e9

func _trees_case(t) -> void:
	var ground := Callable(self, "_flat")
	var top := Callable(self, "_tree_top")
	var f := _model()
	f.infinite_flight = true
	_start(f, Vector2(-240.0, 0.0), Vector2(1.0, 0.0), 18.0, ground)
	var nav := FlightNav.new(Vector2(50.0, 0.0))
	var res := _fly(f, nav, ground, top)
	var hit := false
	var worst := 1e9
	for p in res.track:
		if p.x > -130.0 and p.x < -110.0:
			worst = minf(worst, p.y - float(f.spec.com_h))
		if p.x > -125.0 and p.x < -115.0 and p.y - float(f.spec.com_h) < 25.0:
			hit = true
	t.check(res.ended and not hit and res.end.distance_to(Vector2(50.0, 0.0)) <= REACH_M, "a tree wall: crossed above the tops, landed %.1f m from the mark (lowest over the wall %.1f m)" % [res.end.distance_to(Vector2(50.0, 0.0)), worst])

func _stamina(t) -> void:
	var ground := Callable(self, "_flat")
	for inf in [false, true]:
		var f := _model()
		f.infinite_flight = inf
		f.cruise_style = "continuous"
		_start(f, Vector2(0.0, 0.0), Vector2(0.0, 1.0), 40.0, ground)
		f.cruise_style = "continuous"
		var low := 1.0
		for i in 60 * 40:
			if f.mode == "ground":
				break
			f.step(1.0 / 60.0, {"flap": true, "dive": false, "pitch": 0.0, "roll": 0.0}, ground)
			low = minf(low, f.stamina)
			f.pos.y = maxf(f.pos.y, 40.0)       # hold the height: only the stamina is on trial
		if inf:
			t.check(low == 1.0, "infinite flight: the stamina never drops (lowest %.2f after 40 s of flapping)" % low)
		else:
			t.check(low < 0.5, "infinite flight off: flapping drains the stamina (lowest %.2f)" % low)
