extends SceneTree
## Headless acceptance tests for godot/locomotion (G73).
##   godot --headless --path godot --script locomotion/test/run_tests.gd
## Exit code 0 when every check passes. Measurements are written to
## docs/evidence/godot/locomotion/measurements.json.

const Sim = preload("sim.gd")
const Bodies = preload("bodies.gd")
const Morph = preload("../loco_morphology.gd")
const Gait = preload("../loco_gait.gd")
const Support = preload("../loco_support.gd")
const Adapter = preload("../loco_rig_adapter.gd")
const Ctl = preload("../loco_controller.gd")
const Fake = preload("fake_creature.gd")
const Radial = preload("../loco_radial.gd")

const PLANS := ["biped", "horizontal_biped", "light_quadruped", "heavy_quadruped", "hexapod", "wader"]
const SLIDE_LIMIT := 0.02
const STABLE_LIMIT := 0.95
const FR_TOL := 0.15

var fails := 0
var checks := 0
var out := {}

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("  ok    ", what)
	else:
		fails += 1
		print("  FAIL  ", what)

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	Gait.style_mode = "froude"      # the Froude rules are what the legacy checks measure; the A42/A43 styles have their own test
	test_morphology()
	test_gait_tables()
	test_foot_slide()
	test_sidestep()
	test_run_gaits()
	test_stability()
	test_transitions()
	test_footfall_patterns()
	test_body_dynamics()
	test_swing()
	test_stop_and_turn_in_place()
	test_feel_turning()
	test_robustness()
	test_proposal()
	test_quality()
	test_adapter()
	test_radial()
	test_styles()
	out["checks"] = checks
	out["failures"] = fails
	var path := ProjectSettings.globalize_path("res://").path_join("../docs/evidence/godot/locomotion/measurements.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "  ") + "\n")
		f.close()
	print("\n%d checks, %d failures, %.1f s" % [checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails > 0 else 0)

static func r(x: float, d := 4) -> float:
	return snappedf(x, pow(10.0, -d))

# ---------------------------------------------------------------- morphology
func test_morphology() -> void:
	print("morphology")
	# a plain cylinder: mass and centre are known in closed form
	var cyl := {"spine": [{"pos": Vector3(0, 1, -1), "radius": 0.5, "region": "trunk"}, {"pos": Vector3(0, 1, 1), "radius": 0.5, "region": "trunk"}], "legs": [], "parts": []}
	var m = Morph.analyse(cyl)
	var expect := 1000.0 * (PI * 0.25 * 2.0 + 4.0 / 3.0 * PI * 0.125)
	check(abs(m.mass - expect) < 1e-3 * expect, "capsule mass %.1f kg matches the closed form %.1f" % [m.mass, expect])
	check(m.com.distance_to(Vector3(0, 1, 0)) < 1e-6, "capsule centre of mass at its middle")
	check(m.inertia.x > m.inertia.z and abs(m.inertia.x - m.inertia.y) < 1e-6, "long body: pitch and yaw inertia exceed roll inertia")
	var cyl2: Dictionary = cyl.duplicate(true)
	cyl2.parts = [{"pos": Vector3(0, 1, 1), "mass": 200.0}]
	var m2 = Morph.analyse(cyl2)
	check(m2.com.z > 0.05 and m2.mass > m.mass, "a part at the front adds mass and moves the centre of mass forward")
	var plans := {"biped": &"upright_biped", "horizontal_biped": &"horizontal_biped", "light_quadruped": &"quadruped",
		"heavy_quadruped": &"quadruped", "hexapod": &"multi", "wader": &"horizontal_biped", "legless": &"legless"}
	var table := {}
	for name in plans:
		var mm = Morph.analyse(Bodies.get_body(name))
		check(mm.plan == plans[name], "%s classified as %s" % [name, mm.plan])
		var share := 0.0
		for l in mm.legs:
			share += l.share
		check(mm.legs.is_empty() or abs(share - 1.0) < 1e-6, "%s leg load shares sum to 1" % name)
		check(abs(mm.com.x) < 1e-6, "%s centre of mass on the midline" % name)
		table[name] = {"plan": str(mm.plan), "mass_kg": r(mm.mass, 1), "com": [r(mm.com.x), r(mm.com.y), r(mm.com.z)],
			"inertia_pitch_yaw_roll": [r(mm.inertia.x, 3), r(mm.inertia.y, 3), r(mm.inertia.z, 3)],
			"hip_height_m": r(mm.hip_height, 3), "legs": mm.legs.size(), "robustness": r(mm.robustness, 2), "graviportal": mm.graviportal}
	out["morphology"] = table
	var light = Morph.analyse(Bodies.get_body("light_quadruped"))
	var heavy = Morph.analyse(Bodies.get_body("heavy_quadruped"))
	check(heavy.graviportal and not light.graviportal, "heavy quadruped is graviportal, light one is not")
	var fore_share: float = light.stations[1].share
	var expect_share: float = (light.com.z - light.stations[0].z) / (light.stations[1].z - light.stations[0].z)
	check(abs(fore_share - expect_share) < 1e-4, "fore/hind load split follows the centre of mass (fore %.2f)" % fore_share)
	var wader = Morph.analyse(Bodies.get_body("wader"))
	check(wader.neck.length > 0.6 and abs(wader.legs[0].home.z - wader.com.z) < 1e-4, "wader: long neck found, feet rest under the centre of mass")

func test_gait_tables() -> void:
	print("gait tables")
	var q = Morph.analyse(Bodies.get_body("light_quadruped"))
	var names := ["LH", "RH", "LF", "RF"]
	var idx := {}
	for i in range(4):
		var l: Dictionary = q.legs[i]
		idx[("L" if l.side > 0 else "R") + ("H" if l.station == 0 else "F")] = i
	var w := Gait.offsets(&"walk", q)
	var order := names.duplicate()
	order.sort_custom(func(a, b): return w[idx[a]] < w[idx[b]])
	check(order == ["LH", "LF", "RH", "RF"] or order == ["RH", "RF", "LH", "LF"], "quadruped walk is a lateral sequence: %s" % str(order))
	var tr := Gait.offsets(&"trot", q)
	check(tr[idx["LH"]] == tr[idx["RF"]] and tr[idx["RH"]] == tr[idx["LF"]] and abs(tr[idx["LH"]] - tr[idx["RH"]]) == 0.5, "trot couples the diagonals")
	check(Gait.duty(&"walk", 0.04) > 0.75, "slow walk duty factor above 0.75 (three feet down)")
	check(Gait.duty(&"walk", 0.45) > 0.5 and Gait.duty(&"run", 0.55) < 0.5, "walk keeps duty above 0.5, run below")
	check(is_equal_approx(Gait.stride_length(&"walk", 0.25, 1.0), 2.3 * pow(0.25, 0.3)), "stride length follows 2.3 Fr^0.3")
	var h = Morph.analyse(Bodies.get_body("hexapod"))
	var tp := Gait.offsets(&"tripod", h)
	var ok := true
	for i in range(6):
		for j in range(6):
			var a: Dictionary = h.legs[i]
			var b: Dictionary = h.legs[j]
			var same: bool = ((a.station + (0 if a.side > 0 else 1)) % 2) == ((b.station + (0 if b.side > 0 else 1)) % 2)
			if (tp[i] == tp[j]) != same:
				ok = false
	check(ok, "hexapod: two alternating tripods")

# ---------------------------------------------------------------- foot slide
func _rough(x: float, z: float) -> float:
	return 0.06 * sin(x * 1.3) + 0.05 * sin(z * 0.9 + 1.0) + 0.02 * sin(x * 4.1 + z * 3.3)

func test_foot_slide() -> void:
	print("foot slide (limit %.0f mm per step, measured on the IK-solved foot)" % (SLIDE_LIMIT * 1000.0))
	var table := {}
	for name in PLANS:
		var probe = Sim.new(Bodies.get_body(name))
		var vmax: float = probe.morph.proposal.max_speed
		var h: float = probe.morph.hip_height
		var worst := 0.0
		var nsteps := 0
		var row := {}
		var scenarios := {
			"slow walk": [func(_t): return probe.speed_for_froude(0.05), Callable(), Callable(), 0.0],
			"walk": [func(_t): return probe.speed_for_froude(0.25), Callable(), Callable(), 0.0],
			"fast": [func(_t): return min(probe.speed_for_froude(1.2), vmax), Callable(), Callable(), 0.0],
			"top speed": [func(_t): return vmax, Callable(), Callable(), 0.0],
			"circle": [func(_t): return probe.speed_for_froude(0.3), func(_t): return 0.7, Callable(), 0.0],
			"slalom at speed": [func(_t): return min(probe.speed_for_froude(1.5), vmax), func(t): return 1.2 * sin(t * 1.5), Callable(), 0.0],
			"start-stop": [func(t): return vmax * clamp(sin(t * 0.8), 0.0, 1.0), func(t): return 0.5 * sin(t * 0.37), Callable(), 0.0],
			"uphill 20%": [func(_t): return probe.speed_for_froude(0.25), Callable(), func(_x, z): return 0.2 * z, 0.0],
			"downhill 20%": [func(_t): return probe.speed_for_froude(0.25), Callable(), func(_x, z): return -0.2 * z, 0.0],
			"rough ground": [func(_t): return probe.speed_for_froude(0.3), func(t): return 0.3 * sin(t * 0.5), func(x, z): return _rough(x / h, z / h) * h, 0.0],
			"10 Hz world ticks": [func(t): return vmax * (0.25 + 0.75 * clamp(sin(t * 0.6), 0.0, 1.0)), func(t): return 0.9 * sin(t * 0.8), Callable(), 0.1],
		}
		for sc in scenarios:
			var a: Array = scenarios[sc]
			var s = Sim.new(Bodies.get_body(name), a[2])
			s.keep_frames = false
			s.run(10.0, a[0], a[1], 1.0 / 60.0, a[3])
			var sl: float = s.max_slide()
			row[sc] = r(sl * 1000.0, 2)
			worst = max(worst, sl)
			nsteps += s.steps.size()
			if s.nan_seen:
				check(false, "%s / %s produced a non-finite pose" % [name, sc])
		row["steps"] = nsteps
		table[name] = row
		check(worst < SLIDE_LIMIT, "%s: worst slide %.2f mm over %d steps in %d scenarios" % [name, worst * 1000.0, nsteps, scenarios.size()])
	out["foot_slide_mm"] = table

# The face-off (A164): the body moves sideways or backwards while it faces the foe. The feet follow where the body goes.
# Pass if the planted foot does not slide more than going forward, the legs are no more stretched than 5 %, and no foot passes through another.
func test_sidestep() -> void:
	print("sidestep and backward walk: slide, leg stretch, foot separation")
	var table := {}
	for name in PLANS:
		var row := {}
		var fwd_slide := 0.0
		for fr in [0.25, 1.2]:
			for off_name in ["forward", "left", "right", "back"]:
				var off: float = {"forward": 0.0, "left": PI * 0.5, "right": -PI * 0.5, "back": PI}[off_name]
				var s = Sim.new(Bodies.get_body(name))
				s.keep_frames = false
				s.vel_off = off
				var v: float = min(s.speed_for_froude(fr), s.morph.proposal.max_speed)
				s.run(8.0, func(_t): return v)
				var key := "%s fr%.2f" % [off_name, fr]
				row[key] = {"slide_mm": r(s.max_slide(2.0) * 1000.0, 2), "ext": r(s.max_ext, 3), "sep": r(s.min_sep, 3)}
				if off_name == "forward":
					fwd_slide = s.max_slide(2.0)
					continue
				check(not s.nan_seen, "%s %s: no non-finite pose" % [name, key])
				check(s.max_slide(2.0) <= maxf(fwd_slide, 0.001) + 0.001, "%s %s: stance slide %.2f mm not above forward %.2f mm" % [name, key, s.max_slide(2.0) * 1000.0, fwd_slide * 1000.0])
				check(s.max_ext <= 1.05, "%s %s: leg stretch %.3f <= 1.05" % [name, key, s.max_ext])
				check(s.min_sep >= 0.12, "%s %s: nearest feet %.2f hip heights apart (>= 0.12)" % [name, key, s.min_sep])
		table[name] = row
	out["sidestep"] = table

# ---------------------------------------------------------------- run gaits (run-gait track)
func test_run_gaits() -> void:
	print("run gaits: speed = stride x cadence, aerial phase, slide, posture")
	var table := {}
	# plan -> [Froude, gait expected]
	var cases := {"biped": [[1.5, &"run"], [3.5, &"run"]], "horizontal_biped": [[1.8, &"run"], [3.5, &"run"]],
		"light_quadruped": [[1.2, &"trot"], [5.0, &"gallop"], [10.0, &"gallop"]], "hexapod": [[1.5, &"tripod"], [3.0, &"tripod"]],
		"wader": [[1.5, &"run"]]}
	for plan in cases:
		for c in cases[plan]:
			var s = Sim.new(Bodies.get_body(plan))
			var v: float = s.speed_for_froude(c[0])
			s.run(14.0, func(_t): return v)
			check(s.ctl.gait == c[1], "%s Fr %.1f: gait %s (want %s)" % [plan, c[0], s.ctl.gait, c[1]])
			var prod: float = s.ctl.cadence * s.ctl.stride
			check(abs(prod - v) < 0.04 * v, "%s Fr %.1f: stride x cadence = %.2f vs speed %.2f m/s" % [plan, c[0], prod, v])
			var sl: float = s.max_slide(4.0)
			check(sl < SLIDE_LIMIT, "%s Fr %.1f: slide %.2f mm" % [plan, c[0], sl * 1000.0])
			var air := 0
			for f in s.frames:
				if f.t > 8.0 and f.n == 0:
					air += 1
			if c[1] == &"run" or c[1] == &"gallop":
				check(air > 0, "%s Fr %.1f: aerial phase (%d frames with no foot down)" % [plan, c[0], air])
			table["%s@%.1f" % [plan, c[0]]] = {"gait": str(s.ctl.gait), "cadence": r(s.ctl.cadence, 2), "stride": r(s.ctl.stride, 2), "air_frames": air, "slide_mm": r(sl * 1000.0, 2)}
	out["run_gaits"] = table
	# posture: gallop arches the spine and returns to straight at a walk; a run leans the body forward
	var g = Sim.new(Bodies.get_body("light_quadruped"))
	var v5: float = g.speed_for_froude(6.0)
	var lo := 0.0
	var hi := 0.0
	g.run(8.0, func(_t): return v5)
	for k in 240:
		g.run(1.0 / 60.0, func(_t): return v5)
		lo = min(lo, g.ctl.pose.flex)
		hi = max(hi, g.ctl.pose.flex)
	check(hi > 0.02 and lo < -0.02 and hi < 0.15 and lo > -0.15, "gallop flexes and extends the spine within 0.15 rad (%.3f..%.3f)" % [lo, hi])
	var w = Sim.new(Bodies.get_body("light_quadruped"))
	w.run(6.0, func(_t): return w.speed_for_froude(0.15))
	check(abs(w.ctl.pose.flex) < 0.002 and abs(w.ctl.spine_pitch(0.4)) < 0.01, "walk keeps the spine straight")
	var b = Sim.new(Bodies.get_body("biped"))
	b.run(6.0, func(_t): return b.speed_for_froude(0.15))
	var p_walk: float = b.ctl.pose.pitch
	b.run(8.0, func(_t): return b.speed_for_froude(3.0))
	check(b.ctl.pose.pitch - p_walk > 0.06, "biped run pitches the body forward (%.3f -> %.3f rad)" % [p_walk, b.ctl.pose.pitch])
	# the bounce is never exactly periodic
	var ys := []
	var s2 = Sim.new(Bodies.get_body("light_quadruped"))
	s2.run(6.0, func(_t): return s2.speed_for_froude(1.2))
	var peaks := []
	var prev_y := 0.0
	var prev_d := 0.0
	for k in 1200:
		s2.run(1.0 / 60.0, func(_t): return s2.speed_for_froude(1.2))
		var y: float = s2.ctl.pose.bounce
		var d := y - prev_y
		if prev_d > 0.0 and d <= 0.0:
			peaks.append(prev_y)
		prev_y = y
		prev_d = d
	var pmin: float = peaks.min() if peaks.size() > 3 else 0.0
	var pmax: float = peaks.max() if peaks.size() > 3 else 0.0
	check(peaks.size() > 6 and pmax - pmin > 0.04 * pmax, "bounce height varies between strides (%d peaks, %.1f %% spread)" % [peaks.size(), 100.0 * (pmax - pmin) / maxf(pmax, 1e-6)])
	# ladders of the new gaits, on analysed-like dictionaries
	var heavy := {"plan": &"quadruped", "graviportal": true}
	Gait.froude_mode = false      # the heavy ladder is a pre-port rule; the Froude rules run every body (hero included) up to a flighted trot
	var lad: Array = Gait.ladder(heavy)
	check(lad.size() == 2 and lad[1][1] == &"trot", "heavy quadrupeds amble, then trot (no gallop)")
	check(Gait.select(heavy, &"walk", 3.0) == &"trot" and Gait.duty(&"trot", 3.0, true) >= 0.4 and Gait.duty(&"trot", 3.0, false) < 0.4, "heavy trot keeps a longer foot contact")
	Gait.froude_mode = true
	var legs := []
	for st in 4:
		for sd in [1, -1]:
			legs.append({"station": st, "side": sd})
	var multi := {"plan": &"multi", "stations": [{}, {}, {}, {}], "legs": legs}
	check(Gait.base_gait(multi) == &"ripple", "four or more stations ripple")
	var rp := Gait.offsets(&"ripple", multi)
	var wave_ok := true
	for st in 3:
		wave_ok = wave_ok and rp[2 * (st + 1)] > rp[2 * st] and abs(rp[2 * st + 1] - rp[2 * st] - 0.5) < 1e-5
	check(wave_ok, "ripple: each station lands after the one behind, sides in antiphase")

# ---------------------------------------------------------------- stability
func test_stability() -> void:
	print("static stability (centre of mass inside the support polygon, limit %.0f%% of frames)" % (STABLE_LIMIT * 100.0))
	var table := {}
	var cases := [["light_quadruped", 0.03], ["light_quadruped", 0.06], ["heavy_quadruped", 0.03], ["heavy_quadruped", 0.06],
		["hexapod", 0.05], ["hexapod", 0.25], ["hexapod", 1.0]]
	for c in cases:
		var s = Sim.new(Bodies.get_body(c[0]))
		var v: float = s.speed_for_froude(c[1])
		s.run(14.0, func(_t): return v)
		var frac: float = s.stable_fraction(2.0)
		# stricter variant: feet as points, no contact patch
		var okp := 0
		var n := 0
		var min_legs := 99
		var worst := INF
		for i in range(s.frames.size()):
			var f: Dictionary = s.frames[i]
			if f.t < 2.0:
				continue
			n += 1
			min_legs = min(min_legs, f.n)
			worst = min(worst, f.margin)
		var s2 = Sim.new(Bodies.get_body(c[0]))
		var pts_ok := _point_stability(s2, v, 14.0, 2.0)
		check(frac > STABLE_LIMIT, "%s Fr %.2f (%s): inside %.1f%% of frames (point feet %.1f%%), never fewer than %d feet down" % [c[0], c[1], s.ctl.gait, frac * 100.0, pts_ok * 100.0, min_legs])
		table["%s@Fr%.2f" % [c[0], c[1]]] = {"gait": str(s.ctl.gait), "inside_pct": r(frac * 100.0, 2), "inside_pct_point_feet": r(pts_ok * 100.0, 2),
			"min_feet_down": min_legs, "worst_margin_m": r(worst, 4), "duty": r(s.ctl.duty, 3)}
	# reported, not gated: gaits that are not statically stable
	for c in [["light_quadruped", 0.25], ["heavy_quadruped", 0.25], ["biped", 0.05], ["wader", 0.05], ["horizontal_biped", 0.05]]:
		var s = Sim.new(Bodies.get_body(c[0]))
		var v: float = s.speed_for_froude(c[1])
		s.run(10.0, func(_t): return v)
		table["%s@Fr%.2f (dynamic, not gated)" % [c[0], c[1]]] = {"gait": str(s.ctl.gait), "inside_pct": r(s.stable_fraction(2.0) * 100.0, 2), "duty": r(s.ctl.duty, 3)}
		print("  note  %s Fr %.2f is dynamically balanced: inside %.1f%% of frames (not gated)" % [c[0], c[1], s.stable_fraction(2.0) * 100.0])
	out["stability"] = table

func _point_stability(s, v: float, dur: float, t_from: float) -> float:
	var ok := 0
	var n := 0
	var steps := int(dur * 60.0)
	for k in range(steps):
		s.keep_frames = false
		s.run(1.0 / 60.0, func(_t): return v)
		if s.t < t_from:
			continue
		n += 1
		var p: Dictionary = s.ctl.pose
		if Support.margin(Support.polygon(p, s.morph, false), Vector2(p.com.x, p.com.z)) >= 0.0:
			ok += 1
	return float(ok) / max(n, 1)

# ---------------------------------------------------------------- transitions
func test_transitions() -> void:
	print("gait transitions (within +-%.2f of the target Froude number)" % FR_TOL)
	var table := {}
	for name in ["biped", "horizontal_biped", "wader", "light_quadruped", "heavy_quadruped"]:
		var s = Sim.new(Bodies.get_body(name))
		s.keep_frames = false
		var lad: Array = Gait.ladder(s.morph)
		var top: float = lad[-1][2] + 1.0
		var v_top: float = s.speed_for_froude(top)
		var dur := 30.0
		# speed ramps up then down, linearly in time
		s.run(2.0 * dur, func(t): return v_top * (1.0 - abs(t / dur - 1.0)))
		var rows: Array = []
		var seen := {}
		var ok := true
		for e in s.gait_events:
			var target := -1.0
			for rung in lad:
				if (rung[0] == e.from and rung[1] == e.to) or (rung[1] == e.from and rung[0] == e.to):
					target = rung[2]
			var err: float = e.fr - target
			rows.append({"from": str(e.from), "to": str(e.to), "froude": r(e.fr, 3), "target": target, "error": r(err, 3)})
			seen["%s>%s" % [e.from, e.to]] = true
			if target < 0.0 or abs(err) > FR_TOL:
				ok = false
		check(ok and s.gait_events.size() == 2 * lad.size(), "%s: %d transitions, all within tolerance: %s" % [name, s.gait_events.size(), str(rows.map(func(x): return "%s>%s@%.2f" % [x.from, x.to, x.froude]))])
		table[name] = rows
	# no chatter when holding a speed right at the boundary
	var s3 = Sim.new(Bodies.get_body("light_quadruped"))
	s3.keep_frames = false
	var vb: float = s3.speed_for_froude(0.5)
	s3.run(12.0, func(t): return vb * (1.0 + 0.03 * sin(t * 7.0)))
	check(s3.gait_events.size() <= 1, "no gait chatter when the speed wobbles around Fr 0.5 (%d changes)" % s3.gait_events.size())
	out["transitions"] = table

# ---------------------------------------------------------------- footfalls
func _phase_err(a: float, b: float) -> float:
	return abs(a - b - round(a - b))

func test_footfall_patterns() -> void:
	print("footfall patterns measured from contacts")
	var table := {}
	var cases := [
		["biped", 0.25, &"walk"], ["biped", 1.5, &"run"], ["horizontal_biped", 0.25, &"walk"], ["horizontal_biped", 1.5, &"run"],
		["wader", 0.1, &"walk"], ["wader", 1.5, &"run"],
		["light_quadruped", 0.1, &"walk"], ["light_quadruped", 1.2, &"trot"], ["light_quadruped", 5.0, &"gallop"],
		["heavy_quadruped", 0.1, &"walk"], ["heavy_quadruped", 0.8, &"trot"], ["hexapod", 0.3, &"tripod"]]
	for c in cases:
		var s = Sim.new(Bodies.get_body(c[0]))
		var v: float = s.speed_for_froude(c[1])
		s.run(12.0, func(_t): return v)
		var ff: Dictionary = s.footfalls(4.0)
		var model := Gait.offsets(c[2], s.morph)
		var worst_p := 0.0
		var worst_d := 0.0
		for i in range(model.size()):
			worst_p = max(worst_p, _phase_err(ff.phase[i], model[i] - model[0]))
			worst_d = max(worst_d, abs(ff.duty[i] - Gait.duty(c[2], c[1], Gait.heavy(s.morph), s.morph.stations.size() >= 4)))
		var aerial := 0
		var n := 0
		for f in s.frames:
			if f.t >= 4.0:
				n += 1
				if f.n == 0:
					aerial += 1
		var air: float = float(aerial) / max(n, 1)
		var period_model: float = Gait.stride_length(c[2], c[1], s.morph.hip_height) * s.ctl._stride_mult / v
		check(s.ctl.gait == c[2] and worst_p < 0.04 and worst_d < 0.04, "%s Fr %.2f: %s, phase error %.3f, duty error %.3f, airborne %.0f%%" % [c[0], c[1], s.ctl.gait, worst_p, worst_d, air * 100.0])
		table["%s@Fr%.2f" % [c[0], c[1]]] = {"gait": str(s.ctl.gait), "stride_period_s": r(ff.period, 3), "stride_m": r(s.ctl.stride, 3),
			"cadence_hz": r(s.ctl.cadence, 3), "duty_measured": ff.duty.map(func(x): return r(x, 3)), "touchdown_phase": ff.phase.map(func(x): return r(x, 3)),
			"airborne_pct": r(air * 100.0, 1), "period_from_alexander_s": r(period_model, 3)}
		if c[2] == &"walk" or c[2] == &"tripod":
			check(aerial == 0, "%s %s never leaves the ground" % [c[0], c[2]])
		if c[2] == &"run" or c[2] == &"gallop":
			check(air > 0.05, "%s %s has a flight phase (%.0f%% of the stride)" % [c[0], c[2], air * 100.0])
	out["footfalls"] = table

# ---------------------------------------------------------------- body dynamics
func _mean(frames: Array, key: String, pred: Callable) -> float:
	var s := 0.0
	var n := 0
	for f in frames:
		if pred.call(f):
			s += f[key]
			n += 1
	return s / max(n, 1)

func _range(frames: Array, key: String, t_from: float) -> float:
	var lo := INF
	var hi := -INF
	for f in frames:
		if f.t >= t_from:
			lo = min(lo, f[key])
			hi = max(hi, f[key])
	return hi - lo

func test_body_dynamics() -> void:
	print("body dynamics")
	var table := {}
	# inverted pendulum: highest in single support, lowest in double support
	for name in ["biped", "horizontal_biped", "wader"]:
		var s = Sim.new(Bodies.get_body(name))
		var v: float = s.speed_for_froude(0.25)
		s.run(10.0, func(_t): return v)
		var single := _mean(s.frames, "com_y", func(f): return f.t > 3.0 and f.n == 1)
		var double := _mean(s.frames, "com_y", func(f): return f.t > 3.0 and f.n == 2)
		var rng := _range(s.frames, "com_y", 3.0)
		check(single > double + 0.002 * s.morph.hip_height, "%s walk vaults: centre of mass %.1f mm higher in single support; excursion %.1f mm" % [name, (single - double) * 1000.0, rng * 1000.0])
		table[name + " walk Fr0.25"] = {"com_single_minus_double_mm": r((single - double) * 1000.0, 1), "com_excursion_mm": r(rng * 1000.0, 1)}
		# spring-mass: lowest in stance, highest in flight
		var s2 = Sim.new(Bodies.get_body(name))
		var v2: float = s2.speed_for_froude(1.5)
		s2.run(10.0, func(_t): return v2)
		var air := _mean(s2.frames, "com_y", func(f): return f.t > 3.0 and f.n == 0)
		var stance := _mean(s2.frames, "com_y", func(f): return f.t > 3.0 and f.n >= 1)
		var rng2 := _range(s2.frames, "com_y", 3.0)
		check(air > stance + 0.002 * s2.morph.hip_height, "%s run bounces: centre of mass %.1f mm higher in flight than in stance; excursion %.1f mm" % [name, (air - stance) * 1000.0, rng2 * 1000.0])
		table[name + " run Fr1.5"] = {"com_flight_minus_stance_mm": r((air - stance) * 1000.0, 1), "com_excursion_mm": r(rng2 * 1000.0, 1)}
	# quadruped trot bounce and gallop pitch
	var q = Sim.new(Bodies.get_body("light_quadruped"))
	var vq: float = q.speed_for_froude(5.0)
	q.run(10.0, func(_t): return vq)
	var pr := _range(q.frames, "pitch", 4.0)
	check(pr > deg_to_rad(1.5) and pr < deg_to_rad(20.0), "gallop rocks the body: pitch range %.1f degrees" % rad_to_deg(pr))
	var qt = Sim.new(Bodies.get_body("light_quadruped"))
	var vt: float = qt.speed_for_froude(1.2)
	qt.run(10.0, func(_t): return vt)
	var ptr := _range(qt.frames, "pitch", 4.0)
	check(ptr < pr, "trot pitches less than gallop (%.1f vs %.1f degrees)" % [rad_to_deg(ptr), rad_to_deg(pr)])
	table["light_quadruped pitch range deg"] = {"trot": r(rad_to_deg(ptr), 2), "gallop": r(rad_to_deg(pr), 2)}
	# heavier bodies: lower cadence, more damping
	var light = Sim.new(Bodies.get_body("light_quadruped"))
	var dense: Dictionary = Bodies.get_body("light_quadruped")
	dense["density"] = 8000.0
	var heavy = Sim.new(dense)
	light.run(6.0, func(_t): return 1.0)
	heavy.run(6.0, func(_t): return 1.0)
	check(heavy.ctl.cadence < light.ctl.cadence and heavy.ctl._zeta > light.ctl._zeta and heavy.ctl._omega < light.ctl._omega,
		"same legs, 8x the mass: cadence %.2f -> %.2f Hz, damping ratio %.2f -> %.2f" % [light.ctl.cadence, heavy.ctl.cadence, light.ctl._zeta, heavy.ctl._zeta])
	var lq = Sim.new(Bodies.get_body("light_quadruped"))
	var hq = Sim.new(Bodies.get_body("heavy_quadruped"))
	lq.run(6.0, func(_t): return lq.speed_for_froude(0.25))
	hq.run(6.0, func(_t): return hq.speed_for_froude(0.25))
	check(hq.ctl.cadence < lq.ctl.cadence, "at the same Froude number the heavy quadruped steps slower (%.2f vs %.2f Hz)" % [hq.ctl.cadence, lq.ctl.cadence])
	table["cadence_hz"] = {"light_quadruped 1 m/s": r(light.ctl.cadence, 3), "same body 8x mass 1 m/s": r(heavy.ctl.cadence, 3),
		"light_quadruped Fr0.25": r(lq.ctl.cadence, 3), "heavy_quadruped Fr0.25": r(hq.ctl.cadence, 3)}
	# banking: lean into the turn
	for name in ["biped", "light_quadruped"]:
		var s = Sim.new(Bodies.get_body(name))
		var v: float = s.speed_for_froude(1.0)
		s.run(6.0, func(_t): return v, func(_t): return 0.8)
		var roll := _mean(s.frames, "roll", func(f): return f.t > 3.0)
		var bk: float = float(s.ctl.BANK_K[s.ctl.morph.plan]) * s.ctl.bank_gain / 0.7
		var expect: float = clampf(-atan(v * 0.8 / 9.81) * bk, -float(s.ctl.BANK_MAX[s.ctl.morph.plan]), float(s.ctl.BANK_MAX[s.ctl.morph.plan]))
		check(roll < -0.02 and abs(roll - expect) < 0.5 * abs(expect), "%s banks into a left turn: roll %.1f degrees (model %.1f)" % [name, rad_to_deg(roll), rad_to_deg(expect)])
		var s2 = Sim.new(Bodies.get_body(name))
		s2.run(6.0, func(_t): return v, func(_t): return -0.8)
		check(_mean(s2.frames, "roll", func(f): return f.t > 3.0) > 0.02, "%s banks the other way in a right turn" % name)
		table[name + " bank deg at 0.8 rad/s"] = r(rad_to_deg(roll), 2)
	# acceleration: bipeds lean forward; quadrupeds lean into the first steps too (A54: nose down; it used to squat at the back, nose up)
	var b = Sim.new(Bodies.get_body("biped"))
	b.run(1.0, func(_t): return 0.0)
	b.frames.clear()
	b.run(1.0, func(t): return 2.5 * (t - 1.0))
	var lean := _mean(b.frames, "pitch", func(f): return f.t > 1.4)
	check(lean > 0.03, "biped leans forward when accelerating at 2.5 m/s2 (%.1f degrees)" % rad_to_deg(lean))
	var qa = Sim.new(Bodies.get_body("light_quadruped"))
	qa.run(1.0, func(_t): return 0.0)
	qa.frames.clear()
	qa.run(1.0, func(t): return 3.0 * (t - 1.0))
	var squat := _mean(qa.frames, "pitch", func(f): return f.t > 1.4)
	check(squat > 0.01, "quadruped leans into the first steps when accelerating at 3 m/s2 (nose down %.1f degrees)" % rad_to_deg(squat))
	table["accel pitch deg"] = {"biped (forward lean +)": r(rad_to_deg(lean), 2), "light_quadruped (forward lean +, A54)": r(rad_to_deg(squat), 2)}
	# slopes: body pitches with the terrain, stride shortens uphill
	for name in ["light_quadruped", "heavy_quadruped", "hexapod", "biped"]:
		var flat = Sim.new(Bodies.get_body(name))
		var up = Sim.new(Bodies.get_body(name), func(_x, z): return 0.2 * z)
		var v: float = flat.speed_for_froude(0.2)
		flat.run(8.0, func(_t): return v)
		up.run(8.0, func(_t): return v)
		var p_flat := _mean(flat.frames, "pitch", func(f): return f.t > 3.0)
		var p_up := _mean(up.frames, "pitch", func(f): return f.t > 3.0)
		var want := -atan(0.2)
		if name == "biped":
			check(p_up - p_flat < -0.01 and p_up - p_flat > 0.6 * want, "biped stays mostly upright on a 20%% climb (pitch %.1f of %.1f degrees)" % [rad_to_deg(p_up - p_flat), rad_to_deg(want)])
		else:
			check(abs((p_up - p_flat) - want) < 0.3 * abs(want), "%s pitches with a 20%% climb: %.1f degrees (terrain %.1f)" % [name, rad_to_deg(p_up - p_flat), rad_to_deg(want)])
		check(up.ctl.stride <= flat.ctl.stride and up.ctl.stride > 0.9 * flat.ctl.stride, "%s lays nearly the same stride on the climb: %.2f -> %.2f m (a horse's stride frequency does not rise on a 10 %% incline, Wickler et al. 2005)" % [name, flat.ctl.stride, up.ctl.stride])
		table[name + " 20% climb"] = {"pitch_deg": r(rad_to_deg(p_up - p_flat), 2), "stride_flat_m": r(flat.ctl.stride, 3), "stride_uphill_m": r(up.ctl.stride, 3)}
	# the game's own speeds (M = 2.16, A164): a walk is not a scurry, on the flat or on a hill (play notes 2026-12-24: 6.5 strides a second on the note's slope)
	var m_was: float = Gait.game_k
	Gait.game_k = 2.16
	for grade: float in [0.0, 0.35, 0.94]:
		var wk = Sim.new(Bodies.get_body("light_quadruped"), func(_x, z): return grade * z)
		var hh: float = wk.ctl.morph.hip_height
		var v_w := 1.2 * sqrt(hh / 0.47)               # the walk of the starter (hip 0.47 m), scaled by the Froude number
		wk.run(6.0, func(_t): return v_w)
		# Heglund, Taylor & McMahon 1974 (Science 186:1112): a quadruped of mass M trots into its gallop at 4.48 M^-0.14 strides a second; a walk stays under that
		# (times the longer way over the ground: v is the speed on the map)
		var top: float = 4.48 * pow(maxf(wk.ctl.morph.mass, 0.1), -0.14) * sqrt(1.0 + grade * grade)
		check(wk.ctl.cadence < top, "walking at the game's speed on a %.0f %% slope: %.2f strides a second, under the animal's trot-gallop %.2f" % [grade * 100.0, wk.ctl.cadence, top])
	Gait.game_k = m_was
	# neck and tail: counter-motion with lag
	var th = Sim.new(Bodies.get_body("horizontal_biped"))
	var vth: float = th.speed_for_froude(0.3)
	th.run(3.0, func(_t): return vth)
	th.frames.clear()
	th.run(3.0, func(_t): return vth, func(_t): return 0.9)
	var late := 0.0
	var neck_late := 0.0
	var t_half := -1.0
	for f in th.frames:
		if f.t > 5.0:
			late += f.tail.yaw
			neck_late += f.neck.yaw
	var nlate := 0
	for f in th.frames:
		if f.t > 5.0:
			nlate += 1
	late /= max(nlate, 1)
	neck_late /= max(nlate, 1)
	for f in th.frames:
		if t_half < 0.0 and abs(f.tail.yaw) > 0.5 * abs(late) and sign(f.tail.yaw) == sign(late):
			t_half = f.t - 3.0
	check(late < -0.02 and neck_late > 0.05, "in a left turn the tail lags behind the turn (%.1f degrees) and the neck looks in (%.1f degrees)" % [rad_to_deg(late), rad_to_deg(neck_late)])
	check(t_half > 0.03, "the tail lags the turn: half deflection after %.0f ms" % (t_half * 1000.0))
	var tail_sway := 0.0
	var st = Sim.new(Bodies.get_body("horizontal_biped"))
	st.run(8.0, func(_t): return vth)
	for f in st.frames:
		if f.t > 3.0:
			tail_sway = max(tail_sway, abs(f.tail.yaw))
	check(tail_sway > 0.01, "walking straight, the tail swings against the pelvis (%.1f degrees)" % rad_to_deg(tail_sway))
	var up2 = Sim.new(Bodies.get_body("light_quadruped"), func(_x, z): return 0.2 * z)
	up2.run(6.0, func(_t): return 0.8)
	var np := 0.0
	var nn := 0
	for f in up2.frames:
		if f.t > 3.0:
			np += f.neck.pitch
			nn += 1
	np /= max(nn, 1)
	check(np < -0.02, "climbing, the neck pitches down to keep the head level (%.1f degrees)" % rad_to_deg(np))
	table["theropod left turn 0.9 rad/s"] = {"tail_yaw_deg": r(rad_to_deg(late), 2), "neck_yaw_deg": r(rad_to_deg(neck_late), 2), "tail_half_response_ms": r(t_half * 1000.0, 0)}
	# legless: undulation scales with speed, no feet
	var sn = Sim.new(Bodies.get_body("legless"))
	sn.run(4.0, func(_t): return 0.6)
	check(sn.ctl.gait == &"slither" and sn.ctl.pose.wave.amp > 0.02 and abs(sn.ctl.wave_offset(0.2)) <= sn.ctl.pose.wave.amp, "legless body slithers (wave amplitude %.0f mm)" % (sn.ctl.pose.wave.amp * 1000.0))
	out["body_dynamics"] = table

# ---------------------------------------------------------------- swing
func test_swing() -> void:
	print("swing arcs")
	var table := {}
	for name in PLANS:
		var slow = Sim.new(Bodies.get_body(name))
		var fast = Sim.new(Bodies.get_body(name))
		var h: float = slow.morph.hip_height
		slow.keep_frames = false
		fast.keep_frames = false
		slow.run(8.0, func(_t): return slow.speed_for_froude(0.1))
		fast.run(8.0, func(_t): return fast.speed_for_froude(1.0))
		# a ridge 0.12 hip heights tall every 1.7 hip heights
		var ridge := func(_x, z): return 0.12 * h * pow(max(0.0, sin(z / h * 3.7)), 8.0)
		var obs = Sim.new(Bodies.get_body(name), ridge)
		obs.keep_frames = false
		obs.run(12.0, func(_t): return obs.speed_for_froude(0.1))
		check(fast.max_swing_lift > slow.max_swing_lift * 1.2, "%s lifts its feet higher when faster (%.0f -> %.0f mm)" % [name, slow.max_swing_lift * 1000.0, fast.max_swing_lift * 1000.0])
		check(obs.min_clearance > -1e-5 and slow.min_clearance > -1e-5 and fast.min_clearance > -1e-5, "%s swing feet never go below the ground (min %.2f mm over ridges)" % [name, obs.min_clearance * 1000.0])
		check(obs.max_slide() < SLIDE_LIMIT, "%s keeps its feet planted over ridges (slide %.2f mm)" % [name, obs.max_slide() * 1000.0])
		table[name] = {"lift_slow_mm": r(slow.max_swing_lift * 1000.0, 1), "lift_fast_mm": r(fast.max_swing_lift * 1000.0, 1), "ridge_height_mm": r(0.12 * h * 1000.0, 1),
			"min_clearance_over_ridges_mm": r(obs.min_clearance * 1000.0, 2)}
	out["swing"] = table

# ---------------------------------------------------------------- stop / turn
func test_stop_and_turn_in_place() -> void:
	print("stopping and turning in place")
	for name in PLANS:
		var s = Sim.new(Bodies.get_body(name))
		var v: float = s.speed_for_froude(0.3)
		s.run(4.0, func(_t): return v)
		s.run(4.0, func(_t): return 0.0)
		var all_down := true
		for c in s.ctl.pose.contact:
			if not c:
				all_down = false
		var ph: float = s.ctl.phase
		s.run(1.0, func(_t): return 0.0)
		var worst := 0.0
		var root: Transform3D = Transform3D(Basis(Vector3.UP, s.yaw), s.pos)
		for i in range(s.morph.legs.size()):
			var home: Vector3 = root * Vector3(s.morph.legs[i].home.x, 0.0, s.morph.legs[i].home.z)
			var f: Vector3 = s.ctl.pose.feet[i]
			worst = max(worst, Vector2(f.x - home.x, f.z - home.z).length())
		check(all_down and s.ctl.phase == ph and worst < 0.16 * s.morph.hip_height, "%s comes to rest: all feet down, clock stopped, feet within %.0f mm of home" % [name, worst * 1000.0])
		# turn on the spot: the feet must step round, not twist
		var s2 = Sim.new(Bodies.get_body(name))
		s2.run(6.0, func(_t): return 0.0, func(_t): return 1.0)
		check(s2.steps.size() >= s2.morph.legs.size() and s2.max_slide() < SLIDE_LIMIT, "%s turns on the spot by stepping (%d steps, slide %.2f mm)" % [name, s2.steps.size(), s2.max_slide() * 1000.0])

# ---------------------------------------------------------------- feel: pivot and curved run (PLAN-feel S5)
func test_feel_turning() -> void:
	print("pivot, bank and the bending spine")
	var table := {}
	for name in PLANS:
		var s = Sim.new(Bodies.get_body(name))
		s.run(5.0, func(_t): return 0.0, func(_t): return 4.0)
		var bare := 0
		var roll := 0.0
		for f in s.frames:
			if f.t > 1.0:
				if f.n == 0:
					bare += 1
				roll = max(roll, abs(f.roll))
		var bmax: float = Ctl.BANK_MAX[s.morph.plan]
		check(bare == 0, "%s pivots at 4 rad/s with a foot always down (%d bare frames)" % [name, bare])
		check(s.max_slide(1.0) < 0.005, "%s pivot: planted-ball slide %.2f mm" % [name, s.max_slide(1.0) * 1000.0])
		check(roll <= bmax + 0.03, "%s pivot: roll %.1f degrees within the bank limit %.1f" % [name, rad_to_deg(roll), rad_to_deg(bmax)])
		# curved run: the spine ends turn the way the body turns
		var c = Sim.new(Bodies.get_body(name))
		var v: float = c.speed_for_froude(0.5)
		c.run(5.0, func(_t): return v, func(_t): return 0.6)
		var sy: PackedFloat32Array = c.ctl.pose.station_yaw
		var ends: float = sy[sy.size() - 1] - sy[0] if sy.size() >= 2 else 0.0
		check(sy.size() < 2 or ends > 0.02, "%s curved run: front stations yaw into the left turn (%.1f degrees end to end)" % [name, rad_to_deg(ends)])
		table[name] = {"pivot_roll_deg": r(rad_to_deg(roll), 2), "spine_end_to_end_deg": r(rad_to_deg(ends), 2)}
	out["feel_turning"] = table

# ---------------------------------------------------------------- robustness
func test_robustness() -> void:
	print("robustness")
	for name in ["octopod", "monopod", "tripod", "legless"] + PLANS:
		var s = Sim.new(Bodies.get_body(name))
		s.keep_frames = false
		var vmax: float = s.morph.proposal.max_speed
		s.run(4.0, func(t): return vmax * abs(sin(t * 1.3)), func(t): return 2.0 * sin(t * 2.1), 1.0 / 20.0)
		s.ctl.step(1.0 / 60.0, s.pos + Vector3(500, 0, 300), s.yaw)   # teleport
		s.run(2.0, func(_t): return vmax * 2.5, func(t): return 3.0 * cos(t), 1.0 / 144.0)
		var root: Transform3D = s.ctl.pose.root
		check(not s.nan_seen and abs(root.origin.y) < 10.0, "%s survives 20 Hz frames, a teleport and 2.5x its top speed" % name)
	var oc = Sim.new(Bodies.get_body("octopod"))
	oc.run(8.0, func(_t): return oc.speed_for_froude(0.2))
	check(oc.stable_fraction(2.0) > STABLE_LIMIT and oc.max_slide() < SLIDE_LIMIT, "octopod: alternating tetrapods, stable %.1f%%, slide %.2f mm" % [oc.stable_fraction(2.0) * 100.0, oc.max_slide() * 1000.0])

# ---------------------------------------------------------------- proposal
func test_proposal() -> void:
	print("speed proposal for the C profile")
	var table := {}
	var p := {}
	for name in Bodies.names():
		var m = Morph.analyse(Bodies.get_body(name))
		p[name] = m.proposal
		var row := {}
		for k in m.proposal:
			row[k] = r(m.proposal[k], 3)
		table[name] = row
		check(m.proposal.max_speed >= 0.5 and m.proposal.max_speed <= 12.0 and m.proposal.max_accel > 0.0 and m.proposal.max_turn_per_tick <= 0.38 + 1e-6,
			"%s: top speed %.1f m/s (roam %.1f), acceleration %.1f m/s2, turn %.2f rad/s" % [name, m.proposal.max_speed, m.proposal.roam_speed, m.proposal.max_accel, m.proposal.max_turn_rate])
	check(p["light_quadruped"].max_speed > p["heavy_quadruped"].max_speed, "light quadruped outruns the heavy one")
	check(p["light_quadruped"].max_speed > p["hexapod"].max_speed and p["hexapod"].max_speed > p["legless"].max_speed, "quadruped > hexapod > legless")
	check(p["heavy_quadruped"].max_accel < p["light_quadruped"].max_accel and p["heavy_quadruped"].max_turn_rate < p["light_quadruped"].max_turn_rate, "the heavy body accelerates and turns slower")
	check(p["horizontal_biped"].max_speed > p["biped"].max_speed, "the horizontal biped outruns the upright one")
	out["speed_proposal"] = table

# ---------------------------------------------------------------- quality
## Body-motion quality (plan step 2). Printed and recorded; gated only where
## the current model passes with margin.
func test_quality() -> void:
	print("motion quality")
	var table := {}
	for name in PLANS:
		var row := {}
		for sc in [["slow walk", 0.05], ["walk", 0.25]]:
			var s = Sim.new(Bodies.get_body(name))
			s.keep_frames = false
			s.run(14.0, func(_t): return s.speed_for_froude(sc[1]))
			row[sc[0]] = {"max_drop": r(s.max_drop, 4), "max_vert_acc_g": r(s.max_vert_acc, 3), "forced_lifts": s.ctl.forced_lifts,
				"stance_knee_deg": r(s.knee_mean(), 1)}
			print("  note  %-17s %-9s max_drop %.4f  max |vert acc| %.2f g  knee at mid-stance %.1f deg  forced lifts %d" % [name, sc[0], s.max_drop, s.max_vert_acc, s.knee_mean(), s.ctl.forced_lifts])
		table[name] = row
		# froude rules: quadruped walks keep the sole planted (no heel-off slip), so the body drops a little more for a heavy body (A39)
		check(row["walk"].max_drop < (0.04 if name == "heavy_quadruped" else 0.03) and row["slow walk"].max_drop < (0.065 if name == "heavy_quadruped" else 0.03),
			"%s: reach-guard drop %.1f%% / %.1f%% of hip height (walk / slow walk)" % [name, row["walk"].max_drop * 100.0, row["slow walk"].max_drop * 100.0])
		check(row["walk"].forced_lifts == 0 and row["slow walk"].forced_lifts == 0, "%s: no lift-off forced by the reach guard in steady walks" % name)
	# pitch from the pendulum constraint: a walking quadruped's body rocks a little
	for name in ["light_quadruped", "heavy_quadruped"]:
		var sq = Sim.new(Bodies.get_body(name))
		sq.run(12.0, func(_t): return sq.speed_for_froude(0.12))
		var pr := rad_to_deg(_range(sq.frames, "pitch", 4.0))
		print("  note  %s walk Fr 0.12 pitch range %.2f deg" % [name, pr])
		table[name]["pitch_range_deg_Fr0.12"] = r(pr, 2)
		check(pr > 0.3 and pr < 4.0, "%s walk rocks with the pendulum constraint: pitch range %.2f degrees at Fr 0.12" % [name, pr])
	# toe-off: crouch needed in a run, and how far the ankle travels while the ball stays put
	var run_row := {}
	for name in ["biped", "horizontal_biped", "wader", "light_quadruped"]:
		var sr = Sim.new(Bodies.get_body(name))
		sr.keep_frames = false
		sr.run(10.0, func(_t): return sr.speed_for_froude(1.5))
		run_row[name] = {"gait": str(sr.ctl.gait), "crouch": r(sr.ctl.crouch, 4), "ankle_travel_mm": r(sr.max_ankle_travel() * 1000.0, 1), "slide_mm": r(sr.max_slide() * 1000.0, 2)}
		print("  note  %s Fr 1.5 (%s): crouch %.3f of hip height, ankle travel %.0f mm, ball slide %.2f mm" % [name, sr.ctl.gait, sr.ctl.crouch, sr.max_ankle_travel() * 1000.0, sr.max_slide() * 1000.0])
		if name == "biped":
			check(sr.ctl.crouch < 0.10 and sr.max_slide() < SLIDE_LIMIT, "biped run at Fr 1.5 crouches %.1f%% of hip height (was 11.8%% without toe-off)" % (sr.ctl.crouch * 100.0))
	table["run_Fr1.5"] = run_row
	# girdle yaw in a lateral-sequence walk
	var gy := {}
	for name in ["biped", "horizontal_biped", "light_quadruped", "heavy_quadruped", "wader"]:
		var sg = Sim.new(Bodies.get_body(name))
		sg.run(12.0, func(_t): return sg.speed_for_froude(0.25))
		var lo := INF
		var hi := -INF
		for f in sg.frames:
			if f.t > 4.0:
				lo = min(lo, f.st_yaw0)
				hi = max(hi, f.st_yaw0)
		var rng_deg := rad_to_deg(hi - lo)
		gy[name] = r(rng_deg, 2)
		print("  note  %s walk Fr 0.25: pelvis yaw range %.1f deg" % [name, rng_deg])
		check(rng_deg > 3.0 and rng_deg < 12.0, "%s pelvis yaw range %.1f degrees in a lateral-sequence walk (3 to 12)" % [name, rng_deg])
	table["pelvis_yaw_range_deg_Fr0.25"] = gy
	out["quality"] = table

# ---------------------------------------------------------------- rig adapter
func test_adapter() -> void:
	print("rig adapter against a fake creature with the real rig's field names")
	var unit := 0.25
	var body: Dictionary = Bodies.get_body("light_quadruped")
	var fake = Fake.new()
	fake.build(body, unit, "pezuna")
	# a hanging leg must be left out
	var hang = Fake.FakeLeg.new()
	hang.hang = 0.5
	hang.hip = Vector3(0.0, 2.0, 0.0)
	fake.legs.append(hang)
	var desc: Dictionary = Adapter.loco_describe(fake, unit)
	check(desc.problems.is_empty(), "contract points 1-6 hold for the fake rig: %s" % str(desc.problems))
	check(desc.legs.size() == 4 and desc.leg_ids == [0, 1, 2, 3], "4. the hanging leg is left out (%d legs described)" % desc.legs.size())
	var m = Morph.analyse(desc)
	var ref = Morph.analyse(body)
	check(abs(m.hip_height - ref.hip_height) < 0.05 * ref.hip_height and m.plan == &"quadruped", "1. units: hip height %.3f m (reference %.3f), plan %s" % [m.hip_height, ref.hip_height, m.plan])
	check(fake.spine_reset == 1, "describe puts the spine at rest first")
	var ank_ok := true
	for i in range(m.legs.size()):
		var w: float = 2.0 * body.legs[i].radius
		if abs(m.legs[i].ankle - Adapter.SOLE * w) > 1e-6:
			ank_ok = false
	check(ank_ok, "3. the controller's ankle height equals the rig's sole offset (0.6 x leg width)")
	# 2. axes: a mirrored rig is caught
	var mirrored = Fake.new()
	mirrored.build(body, unit, "pezuna")
	for l in mirrored.legs:
		l.side = -l.side
	var d2: Dictionary = Adapter.loco_describe(mirrored, unit)
	check(d2.problems.any(func(x): return x.begins_with("2.")), "2. a mirrored rig (side opposite to hip x) is reported")
	var flipped = Fake.new()
	flipped.build(body, unit, "pezuna")
	flipped.rest.reverse()
	check(Adapter.loco_describe(flipped, unit).problems.any(func(x): return x.begins_with("2.")), "2. a rig whose head points to -Z is reported")
	# 1. wrong unit
	check(not Adapter.loco_describe(fake, 100.0).problems.is_empty(), "1. a wrong unit (100 m per rig unit) is reported")
	# 6. unknown foot name
	var weird = Fake.new()
	weird.build(body, unit, "tentacle")
	check(Adapter.loco_describe(weird, unit).problems.any(func(x): return x.begins_with("6.")), "6. an unknown foot name is reported")
	var names_ok := true
	for k in ["garra", "dedos", "pezuna", "runner", "sucker", "spring", "cloven", "gecko"]:
		if not Morph.FOOT.has(k):
			names_ok = false
	check(names_ok, "6. all eight rig foot names map to the FOOT table")
	# 5. part masses: provisional table
	var hv = Fake.new()
	hv.build(Bodies.get_body("heavy_quadruped"), 0.5, "garra")
	var dh: Dictionary = Adapter.loco_describe(hv, 0.5)
	check(dh.parts.size() == 1 and abs(dh.parts[0].mass - 1000.0 * 0.02 * pow(0.5, 3)) < 1e-6, "5. a horn of size 1 rig unit weighs density x 0.02 x size^3 = %.2f kg (provisional table)" % dh.parts[0].mass)
	# apply: run the controller on the described body and drive the fake
	var ctl = Ctl.new(m, func(_x, _z): return 0.0)
	var pos := Vector3.ZERO
	var worst := 0.0
	var bad_target := false
	var nan := false
	var flat: Callable = func(_x, _z): return 0.0
	var v: float = sqrt(0.8 * 9.81 * m.hip_height)
	for k in range(600):
		pos += Vector3(0, 0, v / 60.0)
		ctl.step(1.0 / 60.0, pos, 0.0, Vector3(0, 0, v))
		var res: Dictionary = Adapter.loco_apply(fake, ctl.pose, desc, flat)
		if k > 120:
			worst = max(worst, res.max_sole_error)
		for j in range(4):
			var l = fake.legs[j]
			var expect: Vector3 = (ctl.pose.feet[j] as Vector3) - Vector3.UP * (Adapter.SOLE * l.width * unit)
			if l.foot_target.distance_to(expect) > 1e-6:
				bad_target = true
			if not is_finite(l.foot_target.x):
				nan = true
	check(not bad_target and not nan, "apply writes foot_target = ankle - 0.6 x width (sole) for every walking leg")
	check(worst < Adapter.SOLE_TOLERANCE, "3. planted soles stay within %.1f mm of the ground over a trot (%.2f mm)" % [Adapter.SOLE_TOLERANCE * 1000.0, worst * 1000.0])
	check(fake.legs[0].solved > 0 and fake.legs[4].solved > 0 and fake.legs[4].foot_target == Vector3.ZERO, "solve_legs runs; the hanging leg's target is untouched")
	var gt: Transform3D = fake.transform
	check(abs(gt.basis.get_scale().x - unit) < 1e-6 and gt.origin.distance_to(ctl.pose.root.origin) < 1e-6, "the creature node gets the root transform scaled by unit")
	var bent := false
	for q in fake.skeleton.pose:
		if q.get_angle() > 1e-4:
			bent = true
	check(bent, "spine bones receive girdle, tail and neck rotations")
	fake.queue_free()


# ---------------------------------------------------------------- radial bodies (S3)

func _radial_run(desc: Dictionary, v: float, secs: float, ground: Callable = Callable(), yaw0 := 0.0, spin := 0.0) -> Dictionary:
	var l = Radial.new(desc, ground)
	var pos := Vector3.ZERO
	var yaw := yaw0
	l.reset(pos, yaw)
	var nan := false
	var worst_dev := 0.0
	var foot_events := [0]
	l.footfall.connect(func(_a, _p): foot_events[0] += 1)
	var dist := 0.0
	var neigh_ok := true
	var rear_ok := true
	var steps := int(secs * 60.0)
	for i in range(steps):
		yaw += spin / 60.0
		var vel := Vector3(sin(yaw), 0.0, cos(yaw)) * v
		pos += vel / 60.0
		dist += v / 60.0
		l.step(1.0 / 60.0, pos, yaw, vel)
		var p: Dictionary = l.pose
		for k in range(l.fold):
			for b in range(6):
				if not (is_finite(p.arm_pitch[k][b]) and is_finite(p.arm_yaw[k][b])):
					nan = true
		var t: Transform3D = p.root
		if not (t.origin.is_finite() and t.basis.x.is_finite() and t.basis.z.is_finite()):
			nan = true
		var dev := absf(Radial.wrap_pi(yaw - (p.body_yaw + TAU * p.lead / l.fold)))
		worst_dev = maxf(worst_dev, dev)
		if p.mode == &"row" and l.fold >= 4:
			var ks: Array = []
			var rear: Array = []
			for k in range(l.fold):
				if absi(l.rel(k)) == 1:
					ks.append(k)
				elif l.rel(k) != 0:
					rear.append(k)
			if p.contact[ks[0]] != p.contact[ks[1]] or absf(p.arm_yaw[ks[0]][0] + p.arm_yaw[ks[1]][0]) > 1e-4:
				neigh_ok = false
			for k in rear:
				if p.contact[k]:
					rear_ok = false
	return {"nan": nan, "dev": worst_dev, "events": foot_events[0], "dist": dist, "neigh": neigh_ok, "rear": rear_ok, "loco": l}

func test_radial() -> void:
	print("radial bodies (loco_radial.gd)")
	var flat: Callable = func(_x, _z): return 0.0
	for fold in [4, 5, 6]:
		var desc: Dictionary = Bodies.radial_body(fold)
		var m = Morph.analyse(desc)
		check(m.plan == &"radial" and m.legs.is_empty() and m.mass > 0.0 and m.hip_height > 0.0, "fold %d: LocoMorphology plan radial (%s)" % [fold, m.base_gait])
		check(desc.problems.is_empty(), "fold %d: the rig contract holds" % fold)
		for v in [0.2, 0.8, 1.5]:
			var r1 := _radial_run(desc, v, 10.0, flat)
			check(not r1.nan, "fold %d: no NaN at %.1f m/s for 600 steps" % [fold, v])
		var spin := _radial_run(desc, 0.0, 12.0, flat, 0.0, 1.3)
		check(not spin.nan, "fold %d: no NaN spinning in place" % fold)
		# yaw sweep 0..2 pi: the lead arm is always within pi/fold (+2 deg) of the heading
		var sweep := _radial_run(desc, 0.4, 10.0, flat, 0.0, TAU / 10.0)
		check(sweep.dev <= PI / fold + deg_to_rad(2.0), "fold %d: yaw sweep, lead arm within pi/fold + 2 deg of the heading (%.1f deg)" % [fold, rad_to_deg(sweep.dev)])
		# row: neighbours of the lead in phase, rear arms never planted; footfalls per metre = 2 f / v
		var row := _radial_run(desc, 1.2, 20.0, flat)
		check(row.loco.mode == &"row", "fold %d: 1.2 m/s rows" % fold)
		check(row.neigh, "fold %d: the two arms next to the lead row in phase" % fold)
		check(row.rear, "fold %d: the rear arms do not plant during rowing" % fold)
		var f: float = clampf(1.2 / (0.6 * 0.9), 0.4, 2.0)
		var want: float = 2.0 * f * float(row.dist) / 1.2
		check(absf(row.events - want) <= 0.1 * want + 2.0, "fold %d: footfalls %d vs %.1f expected (2 f per cycle pair, f = %.2f Hz)" % [fold, row.events, want, f])
	# the lead arm switches at the sector midpoints
	var d5: Dictionary = Bodies.radial_body(5)
	var l5 = Radial.new(d5, flat)
	l5.reset(Vector3.ZERO, 0.0)
	var below: int = (l5._lead_for(PI / 5.0 - 0.02))
	var above: int = (l5._lead_for(PI / 5.0 + 0.02))
	check(below == 0 and above == 1, "the lead arm switches at the sector midpoint pi/fold (%d -> %d)" % [below, above])
	# arm tips on a 20 degree slope in glide
	var slope: Callable = func(_x, z): return tan(deg_to_rad(20.0)) * z
	var g := _radial_run(d5, 0.3, 8.0, slope)
	var lg = g.loco
	var worst := 0.0
	for k in range(5):
		if lg.pose.contact[k]:
			var tw: Vector3 = lg.pose.tip[k]
			worst = maxf(worst, absf(tw.y - lg.tip_h - slope.call(tw.x, tw.z)))
	check(worst < 0.03, "glide on a 20 degree slope: planted arm tips within 3 cm of the ground (%.1f mm)" % (worst * 1000.0))
	# jet: pulse rate and a bounded squeeze; cilia: collapse over ~2 s
	var jet := _radial_run(Bodies.radial_body(4, "hydrostat", true), 0.25, 8.0, flat)
	check(jet.loco.mode == &"jet" and not jet.nan, "bells jet")
	var f_jet: float = 0.5 * sqrt(0.8 / 0.8)
	check(absf(jet.loco.row_hz - f_jet) < 0.01, "jet pulse %.2f Hz = 0.5 x (0.8 m / D)^0.5" % jet.loco.row_hz)
	var cil := Radial.new(Bodies.radial_body(6, "cilia"), flat)
	cil.reset(Vector3.ZERO, 0.0)
	cil.hunker = true
	for i in range(180):
		cil.step(1.0 / 60.0, Vector3.ZERO, 0.0, Vector3.ZERO)
	check(cil.mode == &"cilia" and cil.pose.axis.collapse > 0.9, "cilia bodies collapse at slack tide while hunkered (%.2f)" % cil.pose.axis.collapse)
	out["radial"] = {"row_footfalls": 1}

# ---------------------------------------------------------------- A42 / A43 move styles
func test_styles() -> void:
	print("move styles (A42 / A43)")
	Gait.style_mode = "a42"
	for name in ["light_quadruped", "biped", "hexapod", "octopod"]:
		var s = Sim.new(Bodies.get_body(name))
		s.keep_frames = true
		var cls: String = Gait.style_class(s.morph)
		check(cls != "", "%s takes a style class (%s)" % [name, cls])
		s.run(10.0, func(_t): return s.speed_for_froude(0.3))
		var d: Dictionary = Gait.style_params(cls, &"walk", Gait.variant_for(cls))
		var ff: Dictionary = s.footfalls(4.0)
		var worst := 0.0
		for i in range(ff.duty.size()):
			worst = max(worst, abs(ff.duty[i] - d.duty))
		check(worst < 0.05 and s.max_slide() < SLIDE_LIMIT, "%s walk style: duty %.2f measured within %.3f, slide %.2f mm" % [name, d.duty, worst, s.max_slide() * 1000.0])
	var q = Sim.new(Bodies.get_body("light_quadruped"))
	var cq: Dictionary = Gait.style_params("quad", &"canter", "a42")
	check(cq.flight and cq.duty < 0.5, "the quadruped canter has a flight phase (duty %.2f)" % cq.duty)
	var bb: Dictionary = Gait.style_params("biped", &"canter", "bouncier")
	var ba: Dictionary = Gait.style_params("biped", &"canter", "a42")
	check(bb.bob > ba.bob and bb.lift > ba.lift, "bipeds are bouncier (bob %.3f > %.3f)" % [bb.bob, ba.bob])
	var ll: Dictionary = Gait.style_params("quad", &"walk", "longer")
	check(ll.k > 1.2 * Gait.style_params("quad", &"walk", "a42").k and ll.height < 0.64, "longer-lower: stride k x1.25, lower body")
	Gait.style_mode = "froude"
