extends RefCounted
## One shaped body -> its numbers (measure) and what they break against the unchanged body (judge). docs/briefs/creator-shape.md, A261.
## Headless and deterministic: the posed rig (actions/test/harness.gd), the self-collision checker (devtools/collide) and the movement scorecard
## (devtools/zoo/motion_eval_core.gd) on the real C world. Every threshold is a STARTING VALUE.

const Lib := preload("res://game/tests/creator_shape_lib.gd")
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Motions := preload("res://devtools/collide/collide_motions.gd")

const MOTIONS := ["idle", "walk", "run", "turn_l", "walk_turn_r", "back", "walk_up", "act:bite", "act:sing"]
const COURSES := ["flat_walk", "flat_trot", "turn90_walk", "turn180_run", "climb_up", "climb_down", "fight_bite", "dig"]
const TICKS := 100
const SAMPLES := 80

const RADIUS := 51                # cm: the starter's own circle in C; "looks only" (A261.3) means a reshaped body keeps it
const APPROACH_GAP := 0.6         # m: CB_APPROACH_GAP, how far from the foe's surface a walk up to it ends
const BITE_REACH := 1.8           # m: CP_COMBAT_MOVES[CB_BITE].reach, from the body's centre to the foe's surface
const EGG_AXIS := 0.30 * 0.51 + 0.19      # m: how far clutch.gd rolls an egg's middle off the body's axis (BODY_WIDE x radius + ROUND)
const EGG_H := 0.30               # m: the height of a lying egg

const NEW_DEPTH := 0.5            # judge: a collision is new when it is deeper than the unchanged body's worst of that pair by this share ...
const NEW_CM := 0.02             # m: ... and deeper than this (the unchanged starter already has its fore and hind shins 2.3 cm into each other)
const WORSE := {"foot_under": 3.0, "far_from_core": 1.5, "accel_spike": 3.0, "legs_cross": 1.5}      # ... and a movement fault it already has counts from 2 times (or this) its worst
const MIN_NEW := 4                # frames at 30 per second
const SKIP := {"dig": ["foot_slide", "accel_spike"]}          # the digging feet scratch on purpose
const CLEAR_MIN := 0.04           # m: air under the belly and the tail at rest
const TAIL_OUT := 0.6             # m: how far the tail may lie outside the C circle (nothing hits it there and it passes through rocks)
const EXT_MAX := 0.995            # hip to ankle over the leg's length at rest
const DROP_MOUTH := 0.20          # m: the mouth may stay this much higher over the ground than the unchanged body's when it eats

var root: Node
var raw: Dictionary
var ME
var Genomes

func _init(root_: Node) -> void:
	root = root_
	raw = H.load_raw()
	ME = load("res://devtools/zoo/motion_eval_core.gd")       # at run time: it needs the Game autoload
	Genomes = load("res://devtools/zoo/zoo_genomes.gd")

## `radius`: the C circle in cm; 0 = the one today's core would read from this shape.
func measure(g: Dictionary, radius := RADIUS, motions := MOTIONS, courses := COURSES) -> Dictionary:
	var out := {"core": Lib.core_reads(g)}
	var r_m := (float(radius) if radius > 0 else float(out.core.radius_cm)) * .01
	out["r"] = r_m
	var h = H.new()
	h.genome_override = g
	h.build(root, "shape", raw)
	h.c.pose_legs_rest()
	out["rest"] = _rest(h, r_m)
	out["hits"] = await _collide(h, motions)
	out["bite"] = await _bite(h)
	h.c.queue_free()
	await root.get_tree().process_frame
	out["move"] = _move(g, radius, courses)
	return out

func _rest(h, r_m: float) -> Dictionary:
	var c = h.c
	var go: float = c.ground_offset
	var ext := 0.0
	var fold := PI
	var hang := 0.0
	var hips := []
	var foot_x := 0.0
	for l in c.legs:
		var L: float = l.upper_length + l.lower_length
		ext = maxf(ext, (l.rest_foot as Vector3).length() / L)
		var kn: Vector3 = l.rest_knee
		fold = minf(fold, (-kn).angle_to((l.rest_foot as Vector3) - kn))
		hang = maxf(hang, l.hang)
		hips.append(c.anchor(float(l.part.t), l.side * float(l.part.ang)).p)
		foot_x = maxf(foot_x, absf(l.home.x) + l.width * .5)
	var z0 := INF
	var z1 := -INF
	var hip_y := 0.0
	var hx := 0.0
	for p in hips:
		z0 = minf(z0, p.z)
		z1 = maxf(z1, p.z)
		hip_y += (p.y + go) / hips.size()
		hx = maxf(hx, absf(p.x))
	var belly := INF
	var tail := INF
	var head := INF
	var egg := 0.0
	var arc_out := 0.0
	var arc := 0.0
	for i in c.rest.size():
		var p: Vector3 = c.rest[i]
		var low: float = p.y + go - .9 * c.rad[i]
		if p.z < z0:
			tail = minf(tail, low)
		elif p.z > z1:
			head = minf(head, low)
		else:
			belly = minf(belly, low)
		if Vector2(0, p.z).length() < 1.2:         # over the bowl: the skin at the place an egg is rolled to
			var rr: float = c.rad[i]
			if rr > EGG_AXIS:
				var side: float = .9 * rr * sqrt(1.0 - pow(EGG_AXIS / rr, 2))
				egg = maxf(egg, EGG_H - (p.y + go - side))
		if i > 0:
			var d: float = (p - c.rest[i - 1]).length()
			arc += d
			if absf(p.z) > r_m:
				arc_out += d
	var asym := 0.0
	var by := {}
	for e in c.parts:
		by["%d|%d" % [e.index, e.side]] = (e.node as Node3D).transform.origin
	for k in by:
		if k.ends_with("|1") and by.has(k.replace("|1", "|-1")):
			var a: Vector3 = by[k]
			var b: Vector3 = by[k.replace("|1", "|-1")]
			asym = maxf(asym, (a - Vector3(-b.x, b.y, b.z)).length())
	var box: AABB = c.rest_aabb()
	return {"ext": ext, "fold_deg": rad_to_deg(fold), "hang": hang, "hip": hip_y, "belly": belly, "tail": tail, "neck": head, "foot_out": foot_x, "egg": egg,
		"arc": arc, "arc_out": arc_out / arc, "behind": -c.rest[0].z - r_m, "asym": asym, "box": [box.size.x, box.size.y, box.size.z], "top": box.end.y, "span": z1 - z0,
		"front": box.end.z, "leg": c.legs[0].upper_length + c.legs[0].lower_length if c.legs.size() > 0 else 0.0}

## {"class|a|b": [worst depth, motion]}: only what stands over the checker's threshold on two samples in a row.
func _collide(h, motions: Array) -> Dictionary:
	var chk := Check.new()
	chk.build(h.c)
	var T := clampf(.005 * chk.L, .005, .03)
	chk.T = T
	var thr := {"ground": maxf(T, .01), "foot-float": maxf(T, .012), "mouth": T * .6, "root-gap": clampf(.003 * chk.L, .003, .015)}
	var mot := Motions.new(h)
	var worst := {}
	for m in motions:
		var last := {}
		var cb := func(i: int, _t: float, inf: Dictionary) -> bool:
			chk.update()
			for f in chk.run(inf.ground, inf.planted, {"rim": i % 6 == 0}):
				if f.depth <= float(thr.get(f.cls, T)):
					continue
				var k := "%s|%s|%s" % [f.cls, _side(f.a), _side(f.b)]
				var was: Array = last.get(k, [-9, 0.0])
				if was[0] >= i - 1 or f.cls == "root-gap":
					var d: float = minf(f.depth, was[1]) if was[0] == i - 1 else f.depth
					if d > worst.get(k, [0.0])[0]:
						worst[k] = [snappedf(d, .0001), m]
				if was[0] == i:
					last[k] = [i, maxf(was[1], f.depth)]
				else:
					last[k] = [i, f.depth]
			return i + 1 < SAMPLES
		await mot.play(m, cb)
	return worst

## The two sides of a pair count as one, and a spine station by its tenth of the body (stations move when the body is reshaped).
static func _side(n: String) -> String:
	n = n.replace("_m.", ".").trim_suffix("_m")
	if n.begins_with("spine_"):
		return "spine"
	return n

func _bite(h) -> Dictionary:
	h.layer.clear()
	h.layer.idle_on = false
	h.sf.end_fight()
	h.ctx_extra = {}
	h.pos = Vector3.ZERO
	h.vel = Vector3.ZERO
	h.yaw = 0.0
	h.ctl.reset(Vector3.ZERO, 0.0)
	h.dist = 1.6
	h.sf.pos = [Vector2.ZERO, Vector2(0, h.dist)]
	h.run(.6)
	var m0: Vector3 = h.mouth_world()
	h.target_h = maxf(m0.y, .2) * 1.0
	h.sf.in_fight = true
	h.sf.begin(0, 0)
	var fwd := -INF
	var at_y := 0.0
	for i in 90:
		h.frame(1.0 / 60.0)
		var m: Vector3 = h.mouth_world()
		if m.z > fwd:
			fwd = m.z
			at_y = m.y
	h.layer.clear()
	h.sf.end_fight()
	h.run(.6)
	h.food_pos = Vector3(0, .05, m0.z)
	h.eat_t0 = h.sf.tick
	var low := INF
	for i in 240:
		h.frame(1.0 / 60.0)
		low = minf(low, (h.mouth_world() as Vector3).y)
	h.eat_t0 = -1
	return {"mouth_y": m0.y, "mouth_z": m0.z, "bite_z": fwd, "bite_y": at_y, "eat_y": low}

func _move(g: Dictionary, radius: int, courses: Array) -> Dictionary:
	var out := {}
	Genomes.INFO["shape"] = {"label": "shape", "speed": 4.0, "genome": g.duplicate(true)}
	for course in courses:
		var ctx: Dictionary = ME.open(root, "zoo:shape", course, TICKS)
		if ctx.has("error"):
			out[course] = {"error": ctx.error}
			continue
		if radius > 0:
			var r: Dictionary = ctx.r
			var setup: Dictionary = r.sw.world.get_setup()
			if int(setup.player.get("radius_cm", 0)) != radius:
				setup.player.radius_cm = radius
				r.sw.reset(setup)
				for pt in g.parts:
					r.sw.debug_now({"op": 8, "id": 0, "a": load("res://game/stage/lineage_session.gd").part_ids().find(str(pt.type))})
				if not ctx.z.wild_specs.is_empty():
					r.sw.debug_now({"op": 6, "a": 2})
				r.steps = ctx.z.course_mod.course(ctx.z.course_name, r.x0)
				r.si = -1
				r.press_t = -1
				r.hit_seen = false
				ctx.z._advance(r)
				ctx.z.step_ticks(maxi(0, int(ctx.sc.skip) - ME.WARMUP_TICKS))
		while ME.frame(ctx):
			pass
		var res: Dictionary = ME.finish(ctx)
		ME.close(ctx)
		var b := {}
		for k in res.broken:
			if res.broken[k].broken:
				b[k] = [res.broken[k].frames, res.broken[k].worst]
		out[course] = {"broken": b, "plaus": res.plausibility}
	Genomes.INFO.erase("shape")
	return out

## The unchanged body's worst of a check: on the slopes, over both slope courses; the checks the unchanged body fails somewhere on the flat too, over every course.
static func _worst_of(b: Dictionary, course: String, k: String) -> Array:
	var out := [0, 0.0]
	for c in b.move:
		if c == course or k in ["far_from_core", "accel_spike", "legs_cross"] or (c.begins_with("climb") and course.begins_with("climb")):
			var w: Array = b.move[c].get("broken", {}).get(k, [0, 0.0])
			if int(w[0]) > 0 and (int(out[0]) == 0 or (float(w[1]) < float(out[1]) if k == "leg_in_body" else float(w[1]) > float(out[1]))):
				out = w
	return out

## What `m` breaks that the unchanged body `b` does not: [[check, value, what]], worst class first by the order here. Empty = the shape is fine.
static func judge(m: Dictionary, b: Dictionary) -> Array:
	var out := []
	var r: Dictionary = m.rest
	if r.hang > .002:
		out.append(["stand", r.hang, "a sole hangs %.1f cm over the ground" % (r.hang * 100)])
	if r.ext > EXT_MAX:
		out.append(["leg_straight", r.ext, "leg stretched"])
	if r.belly < CLEAR_MIN:
		out.append(["belly", r.belly, "belly %.1f cm over the ground" % (r.belly * 100)])
	if minf(r.tail, r.neck) < CLEAR_MIN:
		out.append(["tail_ground", minf(r.tail, r.neck), "tail or neck %.1f cm over the ground" % (minf(r.tail, r.neck) * 100)])
	if r.asym > .004:
		out.append(["mirror", r.asym, "a pair is not symmetric"])
	for k in m.hits:
		if k.begins_with("root-gap|ojo") or k.begins_with("root-gap|fauces"):
			continue                               # they sit on the skull, which the checker does not count as body (6.5 cm on the unchanged starter)
		var d: float = m.hits[k][0]
		var was: float = b.hits.get(k, [0.0])[0]
		if d > was * (1.0 + NEW_DEPTH) and d > NEW_CM:
			out.append(["collide:" + String(k).get_slice("|", 0), d, "%s %.1f cm (was %.1f), %s" % [k, d * 100, was * 100, m.hits[k][1]]])
	for c in m.move:
		if m.move[c].has("error"):
			out.append(["move:" + c, 0, m.move[c].error])
			continue
		for k in m.move[c].broken:
			if k in SKIP.get(c, []):
				continue
			var v: Array = m.move[c].broken[k]
			var w := _worst_of(b, c, k)
			var bad: bool = w[0] == 0 or (float(v[1]) < float(w[1]) * .5 if k == "leg_in_body" else float(v[1]) > float(WORSE.get(k, 2.0)) * float(w[1]))
			if bad and int(v[0]) >= MIN_NEW:
				out.append(["move:" + k, v[1], "%s %s %d frames, %.2f (was %d, %.2f)" % [c, k, v[0], v[1], w[0], w[1]]])
	var q: Dictionary = m.bite
	if q.mouth_z > m.r + APPROACH_GAP:
		out.append(["bite_through", q.mouth_z, "the mouth stands %.0f cm inside a foe it has walked up to" % ((q.mouth_z - m.r - APPROACH_GAP) * 100)])
	if q.bite_z < m.r:
		out.append(["bite_short", q.bite_z, "a bite ends %.0f cm short of a foe that touches the body" % ((m.r - q.bite_z) * 100)])
	if q.eat_y > b.bite.eat_y + DROP_MOUTH:
		out.append(["eat_ground", q.eat_y, "mouth stays %.0f cm over the food" % (q.eat_y * 100)])
	if r.behind > TAIL_OUT:
		out.append(["tail_out", r.behind, "tail %.0f cm outside the C circle" % (r.behind * 100)])
	if r.egg > .02:
		out.append(["egg", r.egg, "the body covers an egg in the nest by %.0f cm" % (r.egg * 100)])
	if r.foot_out > EGG_AXIS + .02 and r.foot_out > b.rest.foot_out:
		out.append(["egg_foot", r.foot_out, "a foot stands on an egg"])
	return out
