extends RefCounted
## Movement eval core (docs/briefs/motion-eval.md): one body x one course -> a case record with the L0 scorecard metrics, the
## BROKEN checks (target 0, counted per case) and the PLAUSIBLE checks (scored 0..1 against a stated law or reference).
## It extends loco_score_core.gd (same sampler, same metrics, the visual rig sampled at 30 fps) and measures only: no
## behaviour of the game or of locomotion changes.
##
## Taste is not scored here. Where a thing cannot be staged the course list says so (COVERAGE).

const Core := preload("res://devtools/zoo/loco_score_core.gd")
const Zoo := preload("res://devtools/zoo/zoo.gd")
const MC := preload("res://devtools/zoo/motion_courses.gd")
const Bodies := preload("res://devtools/zoo/motion_bodies.gd")
const Genomes := preload("res://devtools/zoo/zoo_genomes.gd")

const FPS := 30.0
const SUB := 3
const WARMUP_TICKS := 8
const G := 9.81

## course -> {legacy: true (zoo_course.gd, the L0 scorecard's five) | false (motion_courses.gd), course, run (1 walk gait, 1.8 run gait),
## sprint, skip (ticks run before recording), ticks (recorded), want (legacy: C states to start just before), kind (what the course tests)}
const COURSES := {
	"walk":       {"legacy": true, "kind": "walk"},
	"gallop":     {"legacy": true, "kind": "run"},
	"turn":       {"legacy": true, "kind": "turn"},
	"climb":      {"legacy": true, "kind": "slope"},
	"steps":      {"legacy": true, "kind": "steps"},
	"flat_walk":  {"legacy": false, "course": "flat_walk", "run": 1.0, "sprint": false, "skip": 12, "ticks": 200, "kind": "walk"},
	"flat_trot":  {"legacy": false, "course": "flat_trot", "run": 1.8, "sprint": false, "skip": 12, "ticks": 200, "kind": "run"},
	"flat_run":   {"legacy": false, "course": "flat_run", "run": 1.8, "sprint": true, "skip": 12, "ticks": 200, "kind": "run"},
	"stopgo":     {"legacy": false, "course": "stopgo", "run": 1.8, "sprint": false, "skip": 0, "ticks": 240, "kind": "stopgo"},
	"slope_up":   {"legacy": false, "course": "slope_up", "run": 1.0, "sprint": false, "skip": 0, "ticks": 200, "kind": "slope"},
	"slope_down": {"legacy": false, "course": "slope_down", "run": 1.0, "sprint": false, "skip": 0, "ticks": 200, "kind": "slope"},
	"cross_slope": {"legacy": false, "course": "cross_slope", "run": 1.0, "sprint": false, "skip": 12, "ticks": 200, "kind": "cross"},
	"rough":      {"legacy": false, "course": "rough", "run": 1.8, "sprint": false, "skip": 12, "ticks": 200, "kind": "run"},
	"drop":       {"legacy": false, "course": "drop", "run": 1.0, "sprint": false, "skip": 0, "ticks": 170, "kind": "drop"},
	"jump":       {"legacy": false, "course": "jump", "run": 1.8, "sprint": false, "skip": 8, "ticks": 200, "kind": "jump"},
	"turn90_walk":   {"legacy": false, "course": "turn90_walk", "run": 1.0, "sprint": false, "skip": 0, "ticks": 170, "kind": "turn"},
	"turn90_run":    {"legacy": false, "course": "turn90_run", "run": 1.8, "sprint": false, "skip": 0, "ticks": 170, "kind": "turn"},
	"turn90_sprint": {"legacy": false, "course": "turn90_sprint", "run": 1.8, "sprint": true, "skip": 0, "ticks": 170, "kind": "turn"},
	"turn180_walk":  {"legacy": false, "course": "turn180_walk", "run": 1.0, "sprint": false, "skip": 0, "ticks": 175, "kind": "turn"},
	"turn180_run":   {"legacy": false, "course": "turn180_run", "run": 1.8, "sprint": false, "skip": 0, "ticks": 175, "kind": "turn"},
	"turn180_sprint": {"legacy": false, "course": "turn180_sprint", "run": 1.8, "sprint": true, "skip": 0, "ticks": 175, "kind": "turn"},
	"zigzag_walk":   {"legacy": false, "course": "zigzag_walk", "run": 1.0, "sprint": false, "skip": 0, "ticks": 140, "kind": "turn"},
	"zigzag_run":    {"legacy": false, "course": "zigzag_run", "run": 1.8, "sprint": false, "skip": 0, "ticks": 140, "kind": "turn"},
	"zigzag_sprint": {"legacy": false, "course": "zigzag_sprint", "run": 1.8, "sprint": true, "skip": 0, "ticks": 140, "kind": "turn"},
	"climb_up":      {"legacy": false, "course": "climb_up", "run": 1.0, "sprint": false, "skip": 0, "ticks": 150, "kind": "slope"},
	"climb_down":    {"legacy": false, "course": "climb_down", "run": 1.0, "sprint": false, "skip": 0, "ticks": 150, "kind": "slope"},
	"climb_side":    {"legacy": false, "course": "climb_side", "run": 1.0, "sprint": false, "skip": 8, "ticks": 120, "kind": "cross"},
	"fight_approach": {"legacy": false, "course": "fight_approach", "run": 1.8, "sprint": false, "skip": 0, "ticks": 105, "kind": "fight"},
	"fight_bite": {"legacy": false, "course": "fight_bite", "run": 1.8, "sprint": false, "skip": 0, "ticks": 140, "kind": "fight"},
	"fight_guard": {"legacy": false, "course": "fight_guard", "run": 1.8, "sprint": false, "skip": 0, "ticks": 110, "kind": "fight"},
	"fight_dodge": {"legacy": false, "course": "fight_dodge", "run": 1.8, "sprint": false, "skip": 0, "ticks": 120, "kind": "fight"},
	"fight_retreat": {"legacy": false, "course": "fight_retreat", "run": 1.8, "sprint": false, "skip": 0, "ticks": 105, "kind": "fight"},
	"fight_flee": {"legacy": false, "course": "fight_flee", "run": 1.8, "sprint": false, "skip": 0, "ticks": 100, "kind": "fight"},
	"befriend_approach": {"legacy": false, "course": "befriend_approach", "run": 1.8, "sprint": false, "skip": 0, "ticks": 160, "kind": "fight"},
	"dig":           {"legacy": false, "course": "dig", "run": 1.0, "sprint": false, "skip": 0, "ticks": 60, "kind": "dig"},
}
const COURSE_ORDER := ["walk", "gallop", "turn", "climb", "steps", "flat_walk", "flat_trot", "flat_run", "stopgo", "slope_up", "slope_down",
	"cross_slope", "rough", "drop", "jump", "turn90_walk", "turn90_run", "turn90_sprint", "turn180_walk", "turn180_run", "turn180_sprint",
	"zigzag_walk", "zigzag_run", "zigzag_sprint", "climb_up", "climb_down", "climb_side", "dig",
	"fight_approach", "fight_bite", "fight_guard", "fight_dodge", "fight_retreat", "fight_flee", "befriend_approach"]

## Staging limits: what the eval cannot do, and why (the summary prints this list; nothing here is faked).
const NOT_COVERED := {
	"swimming": "the C stage world has no swim state: water deeper than 0.7 m blocks a body and a jump is refused over water > 0.3 m (core/src/stage_world.c); the rig has no water behaviour to measure",
	"shallow water wading": "no wading state in C or in the rig, so a shallow-water course would measure plain walking",
	"shove": "the C world has no impulse operation (debug ops are teleport, spawn, kill, heal, clock, flags, param, grant); a teleport would test the teleport, not a shove",
	"death ragdoll": "A213 is not built yet: the hook is the 'death' course name, reserved, and returns not covered",
	"flight": "the stage world has no flying body; wings are generated as decoration on walkers only",
	"crawl, climb on trunks, dig": "other systems (dig_probe, loco_close); not movement of the walker body",
}

# ---- thresholds of the BROKEN checks (metres, frames at 30 fps). Starting values unless a source is given. ----
const T_FOOT_UNDER := 0.02          # sole or knee more than 2 cm under the ground
const T_FLOAT := 0.04               # a stance foot more than 4 % of its leg length (at least 2 cm) over the ground
const T_SLIDE_CM := 3.0             # brief: foot slide in stance over 3 cm (docs/canon/MOTION.md section 5 uses p95 < 3 cm)
const T_STRETCH := 1.02             # hip to ankle over the leg's length (rest pose is 1.0 at most) ...
const T_STRETCH_ABS := 0.04         # ... and more than 4 cm longer: loco_rig_adapter.gd REACH_MARGIN, the slack of the rig's own hip and IK geometry
const T_CROSS := 0.08               # a foot more than 8 % of the leg length over the midline, on the wrong side
const T_INSIDE := 0.6               # a foot or knee inside 60 % of the local body radius, from the spine (worst = the closest approach in radii)
const T_BODY_SINK := 0.02           # a spine centre more than 2 cm under the ground
const T_ACC_BODY := 0.06            # a body spike moves the root more than 6 % of the hip height in one frame squared (floor 30 m/s^2 = 3 g)
const T_ACC_FOOT := 0.12            # a swing-foot spike: 12 % of the hip height per frame squared (floor 100 m/s^2)
const SPIKE_RATIO := 4.0            # a spike is at least this many times the median acceleration of the 25 frames around it
const T_FAR := 0.25                 # A215.3: the visible body further than 0.25 body lengths from the core
const T_STALL := 0.25               # fraction of frames stuck (an order is active, the body does not move, it is not pivoting)
const T_HOVER_ABS := 0.08           # a legless body whose lowest point is more than 8 cm and 15 % of its own radius over the ground
const T_HOVER_REL := 0.15
const T_HOVER_FLIGHT := 0.45        # a legged body with no foot down for 0.45 s while C has it on the ground (a gallop flight lasts about 0.15 s)
const T_DIG_MOVE := 0.02            # a dig moves the head (relative to the body) or the body by at least 2 % of the hip height (at least 1.5 cm)
const T_DIG_LIMB := 0.15            # ... or a foot that travels 15 % of the hip height while the body stands (forelimbs scratching)
const T_DIG_REACH := 0.35           # the lowest head height in the dig is within 35 % of the hip height
const MIN_FRAMES := {"face_foe": 9, "fight_slide": 2, "windup_plant": 3, "hover": 3, "dig_still": 3, "dig_no_reach": 3, "foot_under": 3, "foot_float": 3, "foot_slide": 1, "knee_flip": 3, "overstretch": 3, "legs_cross": 3, "leg_in_body": 3,
	"body_in_terrain": 3, "accel_spike": 1, "stalled": 1, "far_from_core": 3, "nan": 1}
## Courses where standing still is part of the course (the body stops on purpose, or the ramps drop a body that cannot climb).
const IDLE_OK := ["stopgo", "climb", "steps", "fight_approach", "fight_bite", "fight_guard", "fight_dodge", "fight_retreat", "befriend_approach"]
const FIGHT_FACE := ["fight_approach", "fight_bite", "fight_guard", "fight_dodge", "befriend_approach"]
const T_FACE_DEG := 40.0            # the body faces the foe within 40 degrees while it is inside 12 m (starting value; the face-off turns the body 150 degrees per second or more)
const T_FACE_GAP := 12.0
const DODGE_MOVE := 5                 # CB_DODGE (core/include/cpore/combat.h)
const FACE_SKIP_AFTER := 9            # frames (3 ticks) after a dodge that face_foe does not count: a strafe faces forward by design (tests/test_faceoff.c excluded())
const T_WINDUP_SETTLE := 3          # frames a foot may still be finishing its step when the wind-up starts (0.1 s)
const BROKEN_CHECKS := ["face_foe", "fight_slide", "windup_plant", "foot_under", "foot_float", "foot_slide", "knee_flip", "overstretch", "legs_cross", "leg_in_body", "body_in_terrain",
	"accel_spike", "stalled", "far_from_core", "nan", "hover", "dig_still", "dig_no_reach"]

static func _r(v: float, nd: int = 4) -> float:
	return snappedf(v, pow(10.0, -nd))

static func has_course(name: String) -> bool:
	return COURSES.has(name)

static func ground_of(cfg: Dictionary) -> Callable:
	return func(x: float, z: float) -> float: return 0.0

# ---- one case ---------------------------------------------------------------------------------------
static func run_case(parent: Node, body_id: String, course: String, ticks_override: int = 0, record_frames: Array = []) -> Dictionary:
	var out := {"body": body_id, "course": course}
	if course == "death":
		out["not_covered"] = "A213 ragdoll does not exist yet"
		return out
	var ctx := open(parent, body_id, course, ticks_override)
	if ctx.has("error"):
		out["error"] = ctx.error
		return out
	while frame(ctx):
		pass
	var res := finish(ctx)
	res["body"] = body_id
	res["course"] = course
	if not record_frames.is_empty():
		res["_rec"] = ctx.rec
		res["_legs"] = ctx.snap
		res["_l0"] = ctx.l0
		res["_genome"] = ctx.genome
		res["_cfg"] = ctx.cfg
		res["_sc"] = ctx.sc
	close(ctx)
	return res

## A case as a session: open() builds the world, frame() produces the next recorded frame (30 fps; false when the case is over),
## finish() scores what was recorded, close() frees the world. run_case, the contact sheets and the live replay all use these.
static func open(parent: Node, body_id: String, course: String, ticks_override: int = 0) -> Dictionary:
	var cfg: Dictionary = COURSES[course]
	var zid: String = Bodies.register(body_id)
	if zid == "":
		return {"error": "unknown body"}
	var genome: Dictionary = Genomes.genome(zid)
	var legacy: bool = cfg.legacy
	var sc: Dictionary = Core.SCEN[course] if legacy else cfg
	var start: int = Core._find_start(parent, zid, sc) if legacy else int(cfg.skip)
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [zid]
	z.run_speed = float(sc.run)
	z.sprint = bool(sc.get("sprint", false))
	if legacy:
		z.course_name = str(sc.course)
	else:
		MC.current = str(cfg.course)
		MC.drop_h = _drop_height(genome)
		MC.grade_deg = climb_deg(genome)
		z.course_mod = MC
		z.wild_specs = MC.wild(str(cfg.course))
		z.repeat = false                  # a course runs once (a repeat would teleport the body back to the start inside the recorded window)
		z.course_name = str(cfg.course)
	parent.add_child(z)
	z.build()
	z.set_process(false)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	var host = r.host
	var legs: Array = Core._legs(host)
	var rec := {"states": [], "speed": [], "omega": [], "grade": [], "contact": [], "foot": [], "hip": [], "root": [],
		"root_basis": [], "head_v": [], "gait": [], "verb": [], "flip": [], "pen": [],
		"core": [], "spine": [], "knee": [], "air": [], "jumping": [], "falling": [], "head_p": [], "dig": [],
		"target": [], "home": [], "pcom": [], "yaw": [], "foe": [], "phase": [], "dodge": []}
	z.step_ticks(maxi(0, start - WARMUP_TICKS))
	var snap := []     # the legs without the rig (the rig is freed on close; evaluate() is a pure function of these)
	for lg in legs:
		snap.append({"side": lg.side, "pair": lg.pair, "len": lg.len, "full": float(lg.leg.upper_length + lg.leg.lower_length), "width": float(lg.leg.width)})
	return {"z": z, "r": r, "host": host, "legs": legs, "snap": snap, "rec": rec, "cfg": cfg, "sc": sc, "genome": genome, "course": course,
		"body": body_id, "legacy": legacy, "parent": parent, "t": 0, "k": 0, "n_ticks": ticks_override if ticks_override > 0 else int(sc.ticks),
		"done": false, "st": {}, "mod": load("res://devtools/zoo/motion_eval_core.gd")}

## The per-frame faults of a finished session: {frame: [{check, leg, value}]} (what the overlay marks).
static func fault_frames(ctx: Dictionary) -> Dictionary:
	var OV = load("res://devtools/zoo/motion_overlay.gd")
	var br := _broken(ctx.rec, ctx.snap, ctx.r.ground, ctx.genome, ctx.l0.metrics, ctx.course, true)
	return OV.hits_by_frame(br)

## Advances to the next recorded frame. Returns false (and records nothing) when the case is over.
static func frame(ctx: Dictionary) -> bool:
	var z = ctx.z
	var r: Dictionary = ctx.r
	var host = r.host
	var legacy: bool = ctx.legacy
	var dt := 1.0 / FPS
	while not ctx.done:
		var t: int = ctx.t
		var k: int = ctx.k
		if t >= WARMUP_TICKS + int(ctx.n_ticks):
			ctx.done = true
			break
		if k == 0:
			z.step_ticks(1)
			ctx.st = z.stats(0)
			if float(ctx.st.z) > MC.END_Z and not legacy and t >= WARMUP_TICKS:     # the field ends: a fast body would run into its edge
				ctx.done = true
				break
		var a := float(k + 1) / float(SUB)
		var s: Dictionary = r.sw.sample(0, a)
		# what island.gd adds to the player's sample before the actor sees it (the jump and the fall presentation read these)
		var pl: Dictionary = r.sw.cur.get("player", {})
		s["falling"] = bool(pl.get("falling", false))
		s["jumping"] = bool(pl.get("jumping", false)) or (bool(r.sw.prev.get("player", {}).get("jumping", false)) and a < 1.0)
		var acts := {}
		if ctx.course == "dig" and t >= WARMUP_TICKS:
			var f := (t - WARMUP_TICKS) * SUB + k
			s["dig_on"] = f >= 15 and f < 165
			if bool(s["dig_on"]):
				acts = {"dig": {"on": true, "t": f, "ticks": 24}}
		host.update(dt, s, acts)
		_plant(ctx)
		ctx.k = k + 1
		if ctx.k >= SUB:
			ctx.k = 0
			ctx.t = t + 1
		if t < WARMUP_TICKS:
			continue
		Core._sample(ctx.rec, r, host, ctx.legs, ctx.st)
		_extra(ctx.rec, r, host, ctx.legs, s)
		return true
	return false

## Test-only switch of the gate's tests (tools/loco/test_eval_gate.py): MOTION_EVAL_PLANT="foot_down|<metres>|<body id>" sinks the first foot of that
## one body by <metres> after the rig has placed it, as a rig regression would. Unset in every real run.
static func _plant(ctx: Dictionary) -> void:
	var spec := OS.get_environment("MOTION_EVAL_PLANT")
	if spec == "":
		return
	var p := spec.split("|")
	if p.size() != 3 or p[0] != "foot_down" or p[2] != str(ctx.body) or ctx.legs.is_empty():
		return
	var foot: Node3D = ctx.legs[0].leg.foot
	foot.global_position.y -= float(p[1])

static func finish(ctx: Dictionary) -> Dictionary:
	var rec: Dictionary = ctx.rec
	Core.last_rec = rec
	var l0: Dictionary = Core.analyse(rec, ctx.legs, ctx.r)
	ctx["l0"] = l0
	var res := evaluate(rec, ctx.snap, ctx.r.ground, ctx.sc, ctx.cfg, ctx.genome, l0, ctx.course)
	res["frames"] = rec.states.size()
	res["ticks"] = ctx.n_ticks
	res["legs"] = ctx.legs.size()
	return res

static func close(ctx: Dictionary) -> void:
	var z = ctx.z
	ctx.parent.remove_child(z)
	z.free()

## The ramp of the climb courses, in degrees: 85 % of C's own climb grade for this body (core/src/steer.c cp_steer_body: climb_base +
## climb_legs * (legs - 2) / 6, divided by 1 + 0.06 * (r - 0.6) for a big body; never past the grip limit 1.26 = 51.6 degrees plain).
static func climb_deg(genome: Dictionary) -> float:
	var legs := 0
	var r := 0.0
	for p in genome.get("parts", []):
		if str(p.type) in ["pata", "zanca", "pezuna"]:
			legs += 2
	for nd in genome.get("nodes", []):
		r = maxf(r, float(nd.r))
	if legs < 1:
		legs = 4
	legs = mini(legs, 8)
	var g := (0.55 + 1.35 * float(legs - 2) / 6.0) / (1.0 + 0.06 * maxf(r - 0.6, 0.0))
	return rad_to_deg(atan(minf(g, 1.26) * 0.85))

static func _drop_height(genome: Dictionary) -> float:
	var sum := 0.0
	var c := 0
	for p in genome.get("parts", []):
		if str(p.type) in ["pata", "zanca", "pezuna"]:
			sum += Vector3(float(p.f[0]), float(p.f[1]), float(p.f[2])).length()
			c += 1
	return clampf(sum / float(c), 0.2, 2.0) if c > 0 else 0.3

static func _extra(rec: Dictionary, r: Dictionary, host, legs: Array, s: Dictionary) -> void:
	var body = host.body
	var sk: Skeleton3D = body.skeleton
	var sp := PackedVector3Array()
	for b in body.spine_bones:
		sp.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
	rec.spine.append(sp)
	var kn := PackedVector3Array()
	for j in legs.size():
		kn.append((legs[j].leg.lower as Node3D).global_position)
	rec.knee.append(kn)
	rec.core.append(s.pos)
	rec.yaw.append(float(s.get("yaw", 0.0)))
	var ents: Array = r.sw.cur.entities
	if ents.size() > 1:
		rec.foe.append(Vector3(float(ents[1].x), 0.0, float(ents[1].z)))
	else:
		rec.foe.append(Vector3.INF)
	var ph := -1
	var dg := false
	for f in r.sw.cur.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			ph = int(f.phase)
			dg = int(f.move) == DODGE_MOVE        # the player is inside its dodge (CB_DODGE)
	rec.phase.append(ph)
	rec.dodge.append(dg)
	var ctl = host.driver.controller
	var pose: Dictionary = ctl.pose
	var tg := PackedVector3Array()
	var hm := PackedVector3Array()
	var rt: Transform3D = pose.root
	for j in legs.size():
		tg.append(pose.feet[j])
		var home: Vector3 = ctl.morph.legs[j].home
		var hw: Vector3 = rt.origin + rt.basis * Vector3(home.x, 0.0, home.z)
		hw.y = float(r.ground.call(hw.x, hw.z))
		hm.append(hw)
	rec.target.append(tg)
	rec.home.append(hm)
	rec.pcom.append(pose.get("com", rt.origin))
	rec.head_p.append(sk.global_transform * sk.get_bone_global_pose(int(body.get("head_bone"))).origin)
	rec.dig.append(bool(s.get("dig_on", false)))
	var pl: Dictionary = r.sw.cur.get("player", {})
	rec.falling.append(bool(pl.get("falling", false)))
	rec.jumping.append(bool(pl.get("jumping", false)))
	rec.air.append(float(pl.get("y", 0.0)) - float(r.ground.call(s.pos.x, s.pos.z)) if bool(pl.get("falling", false)) else 0.0)

# ---- evaluation (pure function of the samples: the planted-fault tests call it on edited samples) --------
static func evaluate(rec: Dictionary, legs: Array, ground: Callable, sc: Dictionary, cfg: Dictionary, genome: Dictionary, l0: Dictionary, course: String) -> Dictionary:
	var m: Dictionary = l0.metrics
	var broken := _broken(rec, legs, ground, genome, m, course)
	var plaus := _plausible(rec, legs, ground, genome, m, course, str(cfg.get("kind", "walk")))
	var vals := []
	for k in plaus:
		if plaus[k].score != null:
			vals.append(float(plaus[k].score))
	var nb := 0
	var bsum := 0
	for k in broken:
		if bool(broken[k].broken):
			nb += 1
		bsum += int(broken[k].frames)
	var slim: Dictionary = m.duplicate(true)
	slim.erase("footfall")
	if slim.get("limp") is Dictionary:
		slim.limp.erase("per_foot")
	return {"broken": broken, "n_broken": nb, "plausible": plaus,
		"plausibility": _r(Core._mean(vals)) if not vals.is_empty() else null, "l0": slim, "reasons": l0.reasons}

# ---- the broken checks: every hit is [frame, leg (-1 = the body), value]; a check's record is summarised from its hits ----
const LOWER_IS_WORSE := ["leg_in_body"]

static func _hit(hits: Dictionary, chk: String, i: int, j: int, v: float) -> void:
	if not hits.has(chk):
		hits[chk] = []
	(hits[chk] as Array).append([i, j, v])

static func _leg_label(legs: Array, j: int, genome: Dictionary) -> String:
	if j < 0 or j >= legs.size():
		return "body"
	var side := int(legs[j].side)
	return "%s%d" % ["L" if side > 0 else ("R" if side < 0 else "C"), int(legs[j].pair)]

## {frames, broken, first, worst, at (frame of the worst), leg (label), ranges (runs of frames, at most 12), idx (all frames; stripped before saving)}
static func _summ(arr: Array, chk: String, legs: Array, genome: Dictionary, with_idx: bool) -> Dictionary:
	var frames := {}
	var best = null
	var at := -1
	var bleg := -1
	for h in arr:
		frames[int(h[0])] = true
		var v: float = float(h[2])
		if best == null or (v < float(best) if chk in LOWER_IS_WORSE else v > float(best)):
			best = v
			at = int(h[0])
			bleg = int(h[1])
	var idx: Array = frames.keys()
	idx.sort()
	var ranges := []
	for f in idx:
		if f < 0:
			continue
		if not ranges.is_empty() and int(ranges[-1][1]) + 1 >= f:
			ranges[-1][1] = f
		elif ranges.size() < 12:
			ranges.append([f, f])
	var out := {"frames": idx.size(), "broken": idx.size() >= int(MIN_FRAMES[chk]), "first": (idx[idx.size() - 1] if false else (ranges[0][0] if not ranges.is_empty() else -1)),
		"worst": _r(float(best), 3) if best != null else 0.0, "at": at, "leg": _leg_label(legs, bleg, genome), "ranges": ranges}
	if with_idx:
		out["idx"] = idx
		out["hits"] = arr
	return out

static func _broken(rec: Dictionary, legs: Array, ground: Callable, genome: Dictionary, m: Dictionary, course: String, with_idx: bool = false) -> Dictionary:
	var n: int = rec.states.size()
	var nl := legs.size()
	var hits := {}
	var fracs := _node_fracs(genome)
	var zmin := INF
	var zmax := -INF
	var rmax := 0.0
	for nd in genome.get("nodes", []):
		zmin = minf(zmin, float(nd.z))
		zmax = maxf(zmax, float(nd.z))
		rmax = maxf(rmax, float(nd.r))
	var body_len := maxf(zmax - zmin, 2.0 * rmax)
	var hip_h := 0.0
	var hip_c := 0
	for i in n:
		for j in nl:
			var hp: Vector3 = rec.hip[i][j]
			if hp.is_finite():
				hip_h += hp.y - float(ground.call(hp.x, hp.z))
				hip_c += 1
	hip_h = hip_h / float(maxi(hip_c, 1)) if hip_c > 0 else 0.5
	for i in n:
		var root: Vector3 = rec.root[i]
		var bas: Basis = rec.root_basis[i]
		if not (root.is_finite() and bas.x.is_finite() and bas.y.is_finite() and bas.z.is_finite()):
			_hit(hits, "nan", i, -1, 1.0)
		var inv: Transform3D = Transform3D(bas, root).affine_inverse()
		var spine: PackedVector3Array = rec.spine[i]
		for j in nl:
			var f: Vector3 = rec.foot[i][j]
			var h: Vector3 = rec.hip[i][j]
			var kn: Vector3 = rec.knee[i][j]
			if not (f.is_finite() and h.is_finite() and kn.is_finite()):
				_hit(hits, "nan", i, j, 1.0)
				continue
			var pen: float = float(rec.pen[i][j])
			if pen > T_FOOT_UNDER:
				_hit(hits, "foot_under", i, j, pen)
			var g_f: float = float(ground.call(f.x, f.z))
			var full: float = float(legs[j].full)
			if rec.contact[i][j] == 1:
				var up := f.y - g_f
				if up > maxf(0.02, T_FLOAT * full):
					_hit(hits, "foot_float", i, j, up)
				if rec.flip[i][j] == 1:
					_hit(hits, "knee_flip", i, j, 1.0)
			var ankle: Vector3 = f + Vector3.UP * (float(legs[j].width) * Core.SOLE)
			var ext := (h - ankle).length() / maxf(full, 1e-3)
			if ext > T_STRETCH and (h - ankle).length() - full > T_STRETCH_ABS:
				_hit(hits, "overstretch", i, j, ext)
			var fl: Vector3 = inv * f
			var side := float(legs[j].side)
			if side != 0.0 and fl.x * side < -T_CROSS * full:
				_hit(hits, "legs_cross", i, j, -fl.x * side / maxf(full, 1e-3))
			if spine.size() >= 2:
				var dmin := INF
				for q in [f, kn]:
					dmin = minf(dmin, _spine_dist(spine, q, genome, fracs))
				if dmin < T_INSIDE:
					_hit(hits, "leg_in_body", i, j, dmin)
		# body in terrain, and the underside of the body over the ground (hover)
		var cum := [0.0]
		for k in range(1, spine.size()):
			cum.append(float(cum[k - 1]) + (spine[k] - spine[k - 1]).length())
		var tot: float = maxf(float(cum[-1]), 1e-6)
		var sunk := false
		for k in spine.size():
			var p: Vector3 = spine[k]
			var gg: float = float(ground.call(p.x, p.z))
			if gg - p.y > T_BODY_SINK and not sunk:
				_hit(hits, "body_in_terrain", i, -1, gg - p.y)
				sunk = true
			var rr := _radius_at(genome, fracs, float(cum[k]) / tot)
			var _unused := rr
		if nl == 0 and not bool(rec.falling[i]):
			# the underside of a legless body: the lowest point of the body over the ground, against its own thickness
			var rr_low := 0.0
			var lowest := INF
			for k in spine.size():
				var p2: Vector3 = spine[k]
				var rk := _radius_at(genome, fracs, float(cum[k]) / tot)
				var gp := p2.y - rk - float(ground.call(p2.x, p2.z))
				if gp < lowest:
					lowest = gp
					rr_low = rk
			if lowest > maxf(T_HOVER_ABS, T_HOVER_REL * rr_low):
				_hit(hits, "hover", i, -1, lowest)
		var c: Vector3 = rec.core[i]
		var dx := Vector2(root.x - c.x, root.z - c.z).length()
		if dx > T_FAR * body_len:
			_hit(hits, "far_from_core", i, -1, dx / maxf(body_len, 1e-3))
	# a legged body with no foot in stance for longer than T_HOVER_FLIGHT seconds while C has it on the ground
	if nl > 0:
		var run_start := -1
		for i in range(n + 1):
			var air_now := i < n and not bool(rec.falling[i]) and not bool(rec.jumping[i])
			if air_now:
				for j in nl:
					if rec.contact[i][j] == 1:
						air_now = false
						break
			if air_now and run_start < 0:
				run_start = i
			elif not air_now and run_start >= 0:
				if float(i - run_start) / FPS > T_HOVER_FLIGHT:
					for q in range(run_start, i):
						_hit(hits, "hover", q, -1, float(i - run_start) / FPS)
				run_start = -1
	# foot slide in stance: complete stances whose foot wanders more than 3 cm from its mid-stance spot (frame = touchdown, value = cm)
	for j in nl:
		var i := 1
		while i < n:
			if rec.contact[i][j] == 1 and rec.contact[i - 1][j] == 0:
				var e := i
				while e < n and rec.contact[e][j] == 1:
					e += 1
				if e < n and e - i >= 2:
					var p0: Vector3 = rec.foot[(i + e) / 2][j]
					var mx := 0.0
					for q in range(i, e):
						mx = maxf(mx, Core._hz((rec.foot[q][j] as Vector3) - p0).length())
					if mx * 100.0 > T_SLIDE_CM:
						_hit(hits, "foot_slide", i, j, mx * 100.0)
				i = e
			else:
				i += 1
	# fight courses: the body faces the foe, feet do not slide while C changes the velocity, feet plant in the wind-up
	if course.begins_with("fight") or course.begins_with("befriend"):
		var step_lim := maxf(0.01, 0.03 * hip_h)
		var wl := 0
		var dodge: Array = rec.get("dodge", [])
		var since_dodge := 1000000      # frames since the player last was in a dodge
		for i in n:
			if i < dodge.size() and bool(dodge[i]):
				since_dodge = 0
			else:
				since_dodge += 1
			var foe: Vector3 = rec.foe[i]
			var rp: Vector3 = rec.root[i]
			if course in FIGHT_FACE and foe.is_finite() and since_dodge > FACE_SKIP_AFTER:
				var to := Vector2(foe.x - rp.x, foe.z - rp.z)
				if to.length() < T_FACE_GAP and to.length() > 0.5:
					var fw: Vector3 = (rec.root_basis[i] as Basis).z
					var ang := rad_to_deg(absf(angle_difference(atan2(fw.x, fw.z), atan2(to.x, to.y))))
					if ang > T_FACE_DEG:
						_hit(hits, "face_foe", i, -1, ang)
			if i >= 1 and i + 3 < n and absf(float(rec.speed[i + 3]) - float(rec.speed[i])) > 1.0:
				for j in nl:
					if rec.contact[i][j] == 1 and rec.contact[i - 1][j] == 1:
						var st_d := Core._hz((rec.foot[i][j] as Vector3) - (rec.foot[i - 1][j] as Vector3)).length()
						if st_d > step_lim:
							_hit(hits, "fight_slide", i, j, st_d * 100.0)
			if int(rec.phase[i]) == 1:
				wl += 1
				if wl > T_WINDUP_SETTLE:
					for j in nl:
						if rec.contact[i][j] == 0:
							_hit(hits, "windup_plant", i, j, 1.0)
			else:
				wl = 0
	# a frame-to-frame jump: an isolated spike in the second difference of the visual root, or of a foot in its swing
	var ab := []
	var root_ok := []
	for i in n:
		ab.append(0.0)
		root_ok.append(false)
	for i in range(1, n - 1):
		var a: Vector3 = ((rec.root[i + 1] as Vector3) - 2.0 * (rec.root[i] as Vector3) + (rec.root[i - 1] as Vector3)) * (FPS * FPS)
		ab[i] = a.length() if a.is_finite() else 0.0
		root_ok[i] = true
	for i in _spikes(ab, root_ok, maxf(30.0, T_ACC_BODY * hip_h * FPS * FPS), SPIKE_RATIO):
		_hit(hits, "accel_spike", i, -1, float(ab[i]))
	for j in nl:
		var af := []
		var swing_ok := []
		for i in n:
			af.append(0.0)
			swing_ok.append(false)
		for i in range(1, n - 1):
			var fa: Vector3 = ((rec.foot[i + 1][j] as Vector3) - 2.0 * (rec.foot[i][j] as Vector3) + (rec.foot[i - 1][j] as Vector3)) * (FPS * FPS)
			af[i] = fa.length() if fa.is_finite() else 0.0
			swing_ok[i] = rec.contact[i - 1][j] == 0 and rec.contact[i][j] == 0 and rec.contact[i + 1][j] == 0
		for i in _spikes(af, swing_ok, maxf(100.0, T_ACC_FOOT * hip_h * FPS * FPS), SPIKE_RATIO):
			_hit(hits, "accel_spike", i, j, float(af[i]))
	# stalled: an order is active and the body does not move (the L0 stuck fraction), or a movement course where the body stays put
	var stuck := float(m.get("stuck_frac", 0.0))
	var idle := 0.0 if (course in IDLE_OK or course == "dig") else 1.0 - float(m.get("moving_frac", 1.0))
	var worst_stall := maxf(stuck, idle if idle > 0.75 else 0.0)
	if worst_stall > T_STALL:
		for i in int(round(worst_stall * float(n))):
			_hit(hits, "stalled", i, -1, worst_stall)           # the first frames stand for the stalled share
	# the dig: the body must move at all, and the mouth must come down to the ground
	if course == "dig" and rec.has("dig") and n > 20:
		var d0 := -1
		var d1 := -1
		for i in n:
			if bool(rec.dig[i]):
				if d0 < 0:
					d0 = i
				d1 = i
		if d0 >= 0:
			var move := 0.0
			var low := INF
			for i in range(d0, d1 + 1):
				move = maxf(move, ((rec.root[i] as Vector3) - (rec.root[d0] as Vector3)).length())
				move = maxf(move, ((rec.head_p[i] as Vector3) - (rec.head_p[d0] as Vector3) - ((rec.root[i] as Vector3) - (rec.root[d0] as Vector3))).length())
				var hp: Vector3 = rec.head_p[i]
				low = minf(low, hp.y - float(ground.call(hp.x, hp.z)))
			if move < maxf(0.015, T_DIG_MOVE * hip_h):
				for i in range(d0, d1 + 1):
					_hit(hits, "dig_still", i, -1, move)
			var foot_move := 0.0       # a limb that works the ground: a foot that travels while the body stands
			for j in nl:
				for i in range(d0, d1 + 1):
					foot_move = maxf(foot_move, Core._hz((rec.foot[i][j] as Vector3) - (rec.foot[d0][j] as Vector3) - ((rec.root[i] as Vector3) - (rec.root[d0] as Vector3))).length())
			if low > T_DIG_REACH * hip_h and foot_move < T_DIG_LIMB * hip_h:
				for i in range(d0, d1 + 1):
					_hit(hits, "dig_no_reach", i, -1, low)
	var out := {}
	for chk in BROKEN_CHECKS:
		out[chk] = _summ(hits.get(chk, []), chk, legs, genome, with_idx)
	return out

# Indices of isolated spikes of `a` (valid frames only): above `floor_a` and above `ratio` times the median of the valid frames within 12 frames.
static func _spikes(a: Array, valid: Array, floor_a: float, ratio: float) -> Array:
	var out := []
	var n := a.size()
	for i in n:
		if not valid[i] or float(a[i]) <= floor_a:
			continue
		var win := []
		for q in range(maxi(0, i - 12), mini(n, i + 13)):
			if valid[q] and q != i:
				win.append(float(a[q]))
		if win.size() < 5:
			continue
		win.sort()
		if float(a[i]) > ratio * float(win[win.size() / 2]):
			out.append(i)
	return out

# Arc-length positions (0..1) of the genome nodes along the (y, z) spine polyline.
static func _node_fracs(genome: Dictionary) -> Array:
	var nodes: Array = genome.get("nodes", [])
	var cum := [0.0]
	for i in range(1, nodes.size()):
		cum.append(float(cum[i - 1]) + Vector2(float(nodes[i].y) - float(nodes[i - 1].y), float(nodes[i].z) - float(nodes[i - 1].z)).length())
	var total: float = maxf(float(cum[-1]) if not cum.is_empty() else 0.0, 1e-6)
	return cum.map(func(c): return float(c) / total)

# Body radius at an arc-length fraction f of the spine (genome node radii interpolated by arc length, not by node index: nodes are not evenly spaced).
static func _radius_at(genome: Dictionary, fracs: Array, f: float) -> float:
	var nodes: Array = genome.get("nodes", [])
	if nodes.is_empty():
		return 0.3
	for i in range(1, nodes.size()):
		if f <= float(fracs[i]) or i == nodes.size() - 1:
			var span: float = maxf(float(fracs[i]) - float(fracs[i - 1]), 1e-6)
			return lerpf(float(nodes[i - 1].r), float(nodes[i].r), clampf((f - float(fracs[i - 1])) / span, 0.0, 1.0))
	return float(nodes[0].r)

# Distance from a point to the spine, in units of the local body radius.
static func _spine_dist(spine: PackedVector3Array, p: Vector3, genome: Dictionary, fracs: Array) -> float:
	var best := INF
	var cum := [0.0]
	for k in range(1, spine.size()):
		cum.append(float(cum[k - 1]) + (spine[k] - spine[k - 1]).length())
	var total: float = maxf(float(cum[-1]), 1e-6)
	for k in range(spine.size() - 1):
		var a: Vector3 = spine[k]
		var b: Vector3 = spine[k + 1]
		var ab := b - a
		var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var d := (p - (a + ab * tt)).length()
		var f := (float(cum[k]) + tt * (float(cum[k + 1]) - float(cum[k]))) / total
		best = minf(best, d / maxf(_radius_at(genome, fracs, f), 0.03))
	return best

# ---- PLAUSIBLE checks ------------------------------------------------------------------------------------
static func _plaus(score, value, ref: String, source: String) -> Dictionary:
	return {"score": _r(float(score)) if score != null else null, "value": value, "ref": ref, "source": source}

static func _band(v: float, lo: float, hi: float) -> float:
	if v < lo:
		return clampf(v / lo, 0.0, 1.0)
	if v > hi:
		return clampf(1.0 - (v - hi) / hi, 0.0, 1.0)
	return 1.0

static func _plausible(rec: Dictionary, legs: Array, ground: Callable, genome: Dictionary, m: Dictionary, course: String, kind: String) -> Dictionary:
	var out := {}
	var n: int = rec.states.size()
	var nl := legs.size()
	var moving := []
	for i in n:
		if float(rec.speed[i]) > Core.MOVING_SPEED and rec.states[i] != "slide":
			moving.append(i)
	var nm := moving.size()
	# hip height (leg length scale), speed, Froude number
	var hh := 0.0
	var v := 0.0
	if nm >= 10 and nl > 0:
		var c := 0
		for i in moving:
			for j in nl:
				var p: Vector3 = rec.hip[i][j]
				hh += p.y - float(ground.call(p.x, p.z))
				c += 1
		hh /= float(maxi(c, 1))
		for i in moving:
			v += float(rec.speed[i])
		v /= float(nm)
	var fr := v * v / (G * hh) if hh > 0.05 else 0.0
	out["_scale"] = {"score": null, "value": {"hip_height_m": _r(hh, 3), "speed_mps": _r(v, 3), "froude": _r(fr, 3)}, "ref": "", "source": "Froude number v^2/(g h), h = mean hip height over the ground (Alexander 2003)"}
	var steady := kind in ["walk", "run"] and nm >= 30 and nl > 0
	# 1 gait against the Froude number: duty factor. Alexander: walk to run at Fr 0.5 where duty is 0.5; duty falls as Fr rises.
	var duty_m = m.get("duty_factor")
	if steady and duty_m is Dictionary:
		var duty: float = float(duty_m.mean)
		var want := clampf(0.50 - 0.12 * log(maxf(fr, 0.05) / 0.5) / log(2.0), 0.25, 0.7)
		if nl >= 6:
			want = maxf(want, 0.5)
		out["gait_froude"] = _plaus(clampf(1.0 - absf(duty - want) / 0.2, 0.0, 1.0), {"duty": _r(duty, 3), "fr": _r(fr, 3)}, "duty %.2f" % want,
			"Alexander 2003: walk-run transition at Fr 0.5 with duty 0.5, falling with speed; 6+ legs stay at 0.5 or more (starting values for the line)")
	else:
		out["gait_froude"] = _plaus(null, null, "", "not a steady-gait course or no stride")
	# 2 stride length scales with leg length: lambda / h = 2.3 Fr^0.3 (Alexander and Jayes 1983, quadrupeds)
	var stride = m.get("stride_len_m")
	if steady and stride != null and hh > 0.05 and fr > 0.02:
		var expect := 2.3 * hh * pow(fr, 0.3)
		out["stride_scaling"] = _plaus(clampf(1.0 - absf(log(float(stride) / expect)) / log(2.0), 0.0, 1.0), {"stride_m": float(stride)}, "stride %.2f m" % expect,
			"Alexander and Jayes 1983: relative stride length 2.3 Fr^0.3 (score 0 at a factor 2 off)")
	else:
		out["stride_scaling"] = _plaus(null, null, "", "no stride or not steady")
	# 3 flight phase: gallop (Fr over 2.5, 2 to 4 legs) must have one (canon MOTION section 5: airborne over 0.05); a walk (Fr under 0.5) none
	var air = m.get("airborne_frac")
	if steady and air != null and nl >= 2 and nl <= 4 and fr >= 2.5:
		out["flight_gallop"] = _plaus(clampf(float(air) / 0.05, 0.0, 1.0), {"airborne": float(air), "fr": _r(fr, 2)}, "airborne over 0.05",
			"docs/canon/MOTION.md section 5; Alexander 2003: running gaits of 2 to 4 legs fly above Fr 2.5")
	elif steady and air != null and fr < 0.5:
		out["flight_gallop"] = _plaus(clampf(1.0 - float(air) / 0.05, 0.0, 1.0), {"airborne": float(air), "fr": _r(fr, 2)}, "airborne 0 in a walk", "docs/canon/MOTION.md section 5")
	else:
		out["flight_gallop"] = _plaus(null, null, "", "not a gallop (Fr under 2.5) or a walk (Fr over 0.5), or 5+ legs")
	# 4 centre of mass over the support in a walk (static stability, McGhee and Frank 1968): the volume-weighted spine centre inside the
	# stance polygon (4 legs and more, 3 or more feet down), with a margin of 5 % of the leg length
	if kind == "walk" and nl >= 4 and nm >= 30:
		var ok := 0
		var tot := 0
		for i in moving:
			var pts := []
			for j in nl:
				if rec.contact[i][j] == 1:
					pts.append(Vector2((rec.foot[i][j] as Vector3).x, (rec.foot[i][j] as Vector3).z))
			if pts.size() < 3:
				continue
			var sp: PackedVector3Array = rec.spine[i]
			var com := Vector2.ZERO
			var wsum := 0.0
			var nodes: Array = genome.get("nodes", [])
			for k in sp.size():
				var rr := float(nodes[mini(k, nodes.size() - 1)].r) if not nodes.is_empty() else 0.3
				var wgt := rr * rr * rr
				com += Vector2(sp[k].x, sp[k].z) * wgt
				wsum += wgt
			com /= maxf(wsum, 1e-9)
			tot += 1
			if _in_hull(pts, com, 0.05 * hh):
				ok += 1
		if tot >= 10:
			out["com_support"] = _plaus(float(ok) / float(tot), {"frames": tot}, "inside the stance polygon", "McGhee and Frank 1968 static stability; margin 5 % of hip height (starting value)")
		else:
			out["com_support"] = _plaus(null, null, "", "fewer than 10 frames with 3 or more feet down")
	else:
		out["com_support"] = _plaus(null, null, "", "not a walk of 4+ legs")
	# 5 bob, roll and pitch sizes while walking or running (bands are starting values; gorilla bob 4 % of shoulder height in loco-reference.json)
	if steady:
		var parts := []
		var vals := {}
		var bobf = m.get("torso_bob_frac")
		if bobf != null:
			vals["bob_frac"] = float(bobf)
			parts.append(_band(float(bobf), 0.01, 0.08))
		var rl = m.get("torso_roll_deg")
		if rl != null:
			vals["roll_deg"] = float(rl)
			parts.append(_band(float(rl), 1.0, 9.0))
		if not parts.is_empty():
			out["bob_roll"] = _plaus(Core._mean(parts), vals, "bob 1 to 8 % of height, roll 1 to 9 deg", "starting bands around the gorilla reference (loco-reference.json: bob 0.04, roll 7 deg); real quadrupeds roll 2 to 5 deg")
		else:
			out["bob_roll"] = _plaus(null, null, "", "no stride cycle long enough")
	else:
		out["bob_roll"] = _plaus(null, null, "", "not a steady course")
	# 6 lean in a turn against v w / g: tan(theta) = v w / g (a bend taken at speed). Yaw rate from the visual root, lean from its roll.
	if kind == "turn" and nm >= 30:
		var exp_l := []
		var got_l := []
		for i in range(2, n - 2):
			var sp_: float = float(rec.speed[i])
			if sp_ < 1.0:
				continue
			var y1 := _yaw(rec.root_basis[i + 2])
			var y0 := _yaw(rec.root_basis[i - 2])
			var w := wrapf(y1 - y0, -PI, PI) / (4.0 / FPS)
			if absf(w) < 0.3:
				continue
			var b: Basis = rec.root_basis[i]
			var roll := rad_to_deg(asin(clampf(b.x.y, -1.0, 1.0)))      # +X is the left side: left up = positive
			exp_l.append(rad_to_deg(atan(sp_ * absf(w) / G)))
			got_l.append(-roll * signf(w))                               # left turn (w > 0): the left side down = lean in
		if exp_l.size() >= 10:
			var ratio := Core._mean(got_l) / maxf(Core._mean(exp_l), 1e-3)
			var sc := 1.0
			if ratio < 0.5:
				sc = clampf(ratio / 0.5, 0.0, 1.0)
			elif ratio > 1.5:
				sc = clampf(1.0 - (ratio - 1.5) / 1.5, 0.0, 1.0)
			out["turn_lean"] = _plaus(sc, {"lean_deg": _r(Core._mean(got_l), 2), "expected_deg": _r(Core._mean(exp_l), 2), "ratio": _r(ratio, 3)}, "ratio 0.5 to 1.5 of atan(v w / g)",
				"cornering physics tan(theta) = v w / g; the 0.5 to 1.5 window is a starting value (the game exaggerates lightly, MOTION.md section 1)")
		else:
			out["turn_lean"] = _plaus(null, null, "", "fewer than 10 turning frames")
	else:
		out["turn_lean"] = _plaus(null, null, "", "not a turn course")
	# 7 slope: the body tilts with the slope (pitch_follow near 1; MOTION.md section 5 rows climb and descend)
	var pf = m.get("pitch_follow")
	if kind == "slope" and pf != null:
		out["slope_tilt"] = _plaus(_band(float(pf), 0.5, 1.3), {"pitch_follow": float(pf)}, "0.5 to 1.3", "pitch_follow = body pitch / ground slope; 1 = the body tilts with the ground (L0 scorecard); band is a starting value")
	elif kind == "slope":
		out["slope_tilt"] = _plaus(null, null, "", "no frames on a slope steeper than 0.1")
	else:
		out["slope_tilt"] = _plaus(null, null, "", "not a slope course")
	# 7b cross slope: the body rolls with the ground
	if kind == "cross" and nm >= 30:
		var rs := []
		for i in moving:
			rs.append(rad_to_deg(asin(clampf((rec.root_basis[i] as Basis).x.y, -1.0, 1.0))))
		var mean_roll := Core._mean(rs)
		var cross_deg: float = MC.grade_deg if course == "climb_side" else MC.CROSS_DEG        # climb_side tilts the ground by the body's own climb grade
		var follow := mean_roll / cross_deg
		out["cross_tilt"] = _plaus(_band(follow, 0.4, 1.3), {"roll_deg": _r(mean_roll, 2), "follow": _r(follow, 3)}, "roll 0.4 to 1.3 of the %.0f deg slope" % cross_deg,
			"the left side is up the slope (+x): a body that tilts with the ground rolls left-up; band is a starting value")
	else:
		out["cross_tilt"] = _plaus(null, null, "", "not a cross-slope course")
	# 8 jump: a crouch, an arc and an absorbed landing
	if kind in ["jump", "drop"]:
		out["jump_beats"] = _jump(rec, ground, kind, hh)
	else:
		out["jump_beats"] = _plaus(null, null, "", "not a jump or drop course")
	# 9 start and stop times (value only here; the size scaling is a set-level check in tools/loco/eval_summary.py)
	if kind == "stopgo":
		out["start_stop"] = _start_stop(rec, hh)
	else:
		out["start_stop"] = _plaus(null, null, "", "not the start-stop course")
	return out

static func _yaw(b: Basis) -> float:
	return atan2(b.z.x, b.z.z)

## Convex hull of 2D points, counter-clockwise (Andrew's monotone chain); fewer than 3 points give an empty array.
static func hull2(pts: Array) -> Array:
	var a: Array = pts.duplicate()
	a.sort_custom(func(u, w): return u.x < w.x or (u.x == w.x and u.y < w.y))
	var hull := []
	for pass_i in 2:
		var start := hull.size()
		for q in a:
			while hull.size() >= start + 2 and _cross(hull[hull.size() - 2], hull[hull.size() - 1], q) <= 0.0:
				hull.pop_back()
			hull.append(q)
		hull.pop_back()
		a.reverse()
	return hull if hull.size() >= 3 else []

# Convex hull inside test (Andrew's monotone chain); `margin` grows the polygon outwards (metres).
static func _in_hull(pts: Array, p: Vector2, margin: float) -> bool:
	var a: Array = pts.duplicate()
	a.sort_custom(func(u, w): return u.x < w.x or (u.x == w.x and u.y < w.y))
	var hull := []
	for pass_i in 2:
		var start := hull.size()
		for q in a:
			while hull.size() >= start + 2 and _cross(hull[hull.size() - 2], hull[hull.size() - 1], q) <= 0.0:
				hull.pop_back()
			hull.append(q)
		hull.pop_back()
		a.reverse()
	if hull.size() < 3:
		return false
	for k in hull.size():
		var u: Vector2 = hull[k]
		var w: Vector2 = hull[(k + 1) % hull.size()]
		var e := w - u
		var d := e.x * (p.y - u.y) - e.y * (p.x - u.x)          # >= 0 on the inner side of a counter-clockwise hull
		if d < -margin * e.length():
			return false
	return true

static func _cross(o: Vector2, a: Vector2, b: Vector2) -> float:
	return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)

static func _root_h(rec: Dictionary, ground: Callable, i: int) -> float:
	var p: Vector3 = rec.root[i]
	return p.y - float(ground.call(p.x, p.z))

static func _jump(rec: Dictionary, ground: Callable, kind: String, hh: float) -> Dictionary:
	var n: int = rec.states.size()
	var segs := []
	var i := 0
	while i < n:
		var flag: bool = bool(rec.jumping[i]) if kind == "jump" else (bool(rec.falling[i]) and not bool(rec.jumping[i]))
		if flag:
			var e := i
			while e < n and (bool(rec.falling[e]) or bool(rec.jumping[e])):
				e += 1
			if e < n:
				segs.append([i, e])
			i = e
		else:
			i += 1
	if segs.is_empty():
		return _plaus(null, {"events": 0}, "", "no jump or fall happened in this window (the C rules refused it, or the body never left the ledge)")
	if hh <= 0.05:
		return _plaus(null, {"events": segs.size()}, "", "no hip height (the body was not moving before the event)")
	var crouch_s := []
	var arc_s := []
	var land_s := []
	for sg in segs:
		var a: int = sg[0]
		var e: int = sg[1]
		var pre := []
		for q in range(maxi(0, a - 30), maxi(1, a - 3)):
			pre.append(_root_h(rec, ground, q))
		if pre.size() < 8:
			continue
		var h0 := Core._pct(pre, 0.5)
		var stride_dip := h0 - float(pre.min())              # how deep the stride itself dips the root
		# the crouch: the root lags the height C commands in the first frames of the take-off (loco_jump.gd: the crouch is the first frames of the rise)
		var lag := 0.0
		for q in range(a, mini(n, a + 5)):
			lag = maxf(lag, float(rec.air[q]) - (_root_h(rec, ground, q) - h0))
		var peak_c := 0.0
		var peak_v := 0.0
		for q in range(a, e):
			peak_c = maxf(peak_c, float(rec.air[q]))
			peak_v = maxf(peak_v, _root_h(rec, ground, q) - h0)
		var low := 0.0
		for q in range(e, mini(n, e + 9)):
			low = maxf(low, h0 - _root_h(rec, ground, q))
		if kind == "jump":
			crouch_s.append(clampf(lag / (0.15 * hh), 0.0, 1.0))
			arc_s.append(clampf(1.0 - absf(peak_v - peak_c) / maxf(peak_c, 0.05), 0.0, 1.0))
		land_s.append(clampf((low / maxf(stride_dip, 0.02 * hh) - 1.0) / 0.5, 0.0, 1.0))
	if land_s.is_empty():
		return _plaus(null, {"events": segs.size()}, "", "fewer than 8 frames before the take-off to measure against")
	var parts := []
	var vals := {"events": segs.size(), "landing": _r(Core._mean(land_s), 3)}
	parts.append(Core._mean(land_s))
	if kind == "jump":
		parts.append(Core._mean(crouch_s))
		parts.append(Core._mean(arc_s))
		vals["crouch"] = _r(Core._mean(crouch_s), 3)
		vals["arc"] = _r(Core._mean(arc_s), 3)
	return _plaus(Core._mean(parts), vals, "crouch: root lags C by 15 % of hip height; arc within the C height; landing dip 1.5x the stride's own dip",
		"loco_jump.gd presents CROUCH 0.30 and SQUASH 0.34 hip heights; these bars are starting values (the landing must read deeper than a footfall)")

static func _start_stop(rec: Dictionary, hh: float) -> Dictionary:
	var n: int = rec.states.size()
	var starts := []
	var stops := []
	var i := 1
	while i < n:
		if int(rec.verb[i]) == 3 and int(rec.verb[i - 1]) != 3:
			var e := i
			while e < n and int(rec.verb[e]) == 3:
				e += 1
			var pk := 0.0
			for q in range(i, mini(n, e + 4)):
				pk = maxf(pk, float(rec.speed[q]))
			var t90 := -1
			for q in range(i, mini(n, e + 4)):
				if float(rec.speed[q]) >= 0.9 * pk:
					t90 = q - i
					break
			if pk > 1.0 and t90 >= 0:
				starts.append(float(t90) / FPS)
			# stop: the wait that follows
			var w := e
			while w < n and int(rec.verb[w]) == 1:
				w += 1
			var t0 := -1
			for q in range(e, w):
				if float(rec.speed[q]) <= 0.1:
					t0 = q - e
					break
			if pk > 1.0 and t0 >= 0:
				stops.append(float(t0) / FPS)
			i = maxi(w, i + 1)
		else:
			i += 1
	if starts.is_empty() or stops.is_empty():
		return _plaus(null, {"starts": starts.size(), "stops": stops.size()}, "", "no complete start and stop in this window")
	return _plaus(null, {"start_s": _r(Core._pct(starts, 0.5), 3), "stop_s": _r(Core._pct(stops, 0.5), 3), "hip_height_m": _r(hh, 3)}, "",
		"value only: the check is set-level (start and stop times grow with size, slope near 0.5 against hip height by Froude scaling), see eval_summary.py")
