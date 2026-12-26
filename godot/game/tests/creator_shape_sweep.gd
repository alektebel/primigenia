extends SceneTree
## The shape-limit sweep (A261, docs/briefs/creator-shape.md): bodies of the creator's shape controls, each measured (creator_shape_measure.gd) and judged
## against the unchanged body. Seeded, headless; the same line gives the same numbers.
##   godot --headless --audio-driver Dummy --path godot --script res://game/tests/creator_shape_sweep.gd -- [set=short|line|pair|box|hand|list|spike|valley|today] [seed=1] [n=40]
##       [out=<file.jsonl>] [part=0/1] [radius=51] [glue=1]
## set=short (the default, the test): the corners of the proposed limits must pass and the first shapes beyond them must fail. Exit 1 otherwise.
## set=hand: bodies made with the creator's own handles, twelve random gestures each, most of them pulled past a stop: what a player can reach.
## set=list list='[{"lift":.1,"head":-.08}]': just these.
## The other sets write one line per body to `out` (a body already there is skipped, so a stopped run goes on). set=judge reads `out` again and prints the verdicts.

const Lib := preload("res://game/tests/creator_shape_lib.gd")
const Shape := preload("res://studio/shape_limits.gd")
const Model := preload("res://studio/model.gd")
const LIMITS := "res://game/tests/creator_shape_limits.json"

const LINES := {
	"head": [-.5, -.34, -.17, .1, .2, .3, .45, .6, .8, 1.1],
	"tail": [-.5, -.32, -.16, .15, .3, .45, .6, .8, 1.1],
	"head_up": [-.45, -.35, -.25, -.15, .1, .2, .3, .45],
	"tail_up": [-.45, -.35, -.2, -.1, .1, .2, .35, .5],
	"mid": [-3, -2, -1, 1, 2, 3, 4, 6],
	"arch": [-.3, -.2, -.1, .1, .2, .3, .45],
	"neck_up": [-.3, -.15, -.08, .15, .3, .45],
	"fat": [.5, .7, .85, 1.2, 1.4, 1.6, 1.8, 2.1, 2.5, 3.0],
	"belly": [.4, .7, 1.5, 2.0, 2.5, 3.0, 4.0],
	"neck": [.6, .8, 1.4, 1.8, 2.4, 3.0],
	"rump": [.5, 1.5, 2.0, 3.0],
	"lift": [-.35, -.3, -.25, -.2, -.15, -.1, -.05, .1, .2, .3, .45, .6, .8, 1.1],
	"foot_x": [-.08, -.04, .05, .1, .15, .25],
	"foot_z": [-.15, -.1, -.05, .05, .1, .15, .25],
	"leg_w": [.6, 1.25, 1.5, 2.2, 3.0]}
## The two ends of what each control may do alone, two controls at a time.
const PAIRS := [["lift", [-.05, .2], "fat", [.85, 1.4, 1.8]], ["lift", [-.05, .2], "head_up", [-.25, .3]], ["lift", [-.05, .2], "mid", [-1, 2]], ["fat", [.85, 1.8], "mid", [-1, 2]],
	["head", [-.17, .2], "tail", [-.16, .45]], ["head", [-.17, .2], "lift", [-.05, .2]], ["arch", [-.1, .3], "lift", [-.05, .2]], ["arch", [-.1, .3], "fat", [.85, 1.8]],
	["head", [-.17, .2], "mid", [-1, 2]], ["tail", [-.16, .45], "mid", [-1, 2]], ["foot_z", [-.05, .1], "lift", [-.05, .2]], ["foot_x", [-.08, .15], "fat", [.85, 1.8]],
	["head", [-.17, .2], "head_up", [-.25, .3]], ["leg_w", [.6, 1.25], "lift", [-.05, .2]]]
const VALLEY := ["rondo", "zanco", "espinodo", "garfio", "babosa"]
const VALLEY_SHAPES := [{}, {"head": .3}, {"tail": .4}, {"fat": 1.3}, {"lift": .15}, {"lift": -.1}]
const SPIKES := ["spike:.25", "spike:.5", "spike:.8", "spike:.5:1.0", "spike:.08"]

var args := {"set": "short", "seed": "1", "n": "40", "out": "", "part": "0/1", "radius": "51", "glue": "1", "list": "[]"}
var Me
var ms
var bases := {}
var done := {}
var f: FileAccess

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_run.call_deferred()

static func key(base: String, s: Dictionary, radius: int, glue: bool) -> String:
	return "%s %s r%d%s" % [base, JSON.stringify(s, "", true), radius, "" if glue else " slid"]

func _run() -> void:
	await process_frame
	Me = load("res://game/tests/creator_shape_measure.gd")
	ms = Me.new(root)
	if args.out != "" and FileAccess.file_exists(args.out):
		for line in FileAccess.get_file_as_string(args.out).split("\n", false):
			var d = JSON.parse_string(line)
			if d is Dictionary:
				done[d.key] = d
	if args.set == "judge":
		_judge_all()
		quit()
		return
	if args.out != "":
		f = FileAccess.open(args.out, FileAccess.READ_WRITE if FileAccess.file_exists(args.out) else FileAccess.WRITE)
		f.seek_end()
	if args.set == "short":
		await _short()
		return
	var jobs := _jobs(String(args.set))
	var part := int(String(args.part).get_slice("/", 0))
	var of := int(String(args.part).get_slice("/", 1))
	var bad := 0
	for i in jobs.size():
		if i % of == part:
			var r: Dictionary = await one(jobs[i][0], jobs[i][1])
			bad += int(not r.fails.is_empty())
	print("sweep %s: %d bodies, %d with a fault" % [args.set, jobs.size(), bad])
	quit()

func _jobs(set_: String) -> Array:
	var out := []
	match set_:
		"line":
			for k in LINES:
				for v in LINES[k]:
					out.append(["starter", {k: v}])
		"pair":
			for p in PAIRS:
				for a in p[1]:
					for b in p[3]:
						out.append(["starter", {p[0]: a, p[2]: b}])
		"valley":
			for b in VALLEY:
				for s in VALLEY_SHAPES:
					out.append([b, s])
		"spike", "box":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(args.seed)
			for i in int(args.n):
				out.append([SPIKES[i % SPIKES.size()] if set_ == "spike" or i % 2 == 1 else "starter", draw(rng, i % 3 == 0)])
		"hand":
			for i in int(args.n):
				out.append(["starter", {"hand": int(args.seed) * 1000 + i}])
		"list":
			for s in JSON.parse_string(args.list):
				out.append(["starter", s])
		"today":
			for s in limits().today:
				out.append(["starter", s])
	return out

static var _lim := {}
static func limits() -> Dictionary:
	if _lim.is_empty():
		_lim = JSON.parse_string(FileAccess.get_file_as_string(LIMITS))
	return _lim

## A body inside the proposed limits: every control drawn at once; `edge`: each at one of its two ends or untouched.
static func draw(rng: RandomNumberGenerator, edge: bool) -> Dictionary:
	for turn in 200:
		var s := {}
		for k in Shape.BOX:
			var lo: float = Shape.BOX[k][0]
			var hi: float = Shape.BOX[k][1]
			var v: float = [lo, Lib.ZERO[k], hi][rng.randi() % 3] if edge else rng.randf_range(lo, hi)
			s[k] = int(round(v)) if k == "mid" else snappedf(v, .001)
		if allowed(s):
			return s
	return {}

## The rule of the creator, and nothing moved that it does not move.
static func allowed(s: Dictionary) -> bool:
	return s.keys().all(func(k): return Shape.BOX.has(k) or is_equal_approx(float(s[k]), float(Lib.ZERO[k]))) and Shape.allowed(s)

static func by_hand(body: Dictionary, sd: int) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := Model.new(Lib.db())
	m.import_doc(body)
	m.set_line(body)
	var parts: Array = m.doc.parts
	var leg: int = range(parts.size()).filter(func(i): return Lib.is_leg(parts[i]))[0]
	for g in 12:
		var N: Array = m.doc.nodes
		var far: float = [.05, .15, 1.0, 1.0][rng.randi() % 4]
		var d := Vector2(rng.randf_range(-far, far), rng.randf_range(-far, far))
		match rng.randi() % 6:
			0: m.bend_end(N.size() - 1, N[-1].y + d.x, N[-1].z + d.y)
			1: m.bend_end(0, N[0].y + d.x, N[0].z + d.y)
			2:
				var u := rng.randf_range(0, N.size() - 1)
				m.pull(u, Model.Column.sample(N, u) + Vector3(0, d.x, d.y))
			3:
				var i := rng.randi() % N.size()
				var whole := rng.randf() < .5
				m.begin()
				for q in (N.size() if whole else 1):
					var at := q if whole else i
					m.set_node_radius(at, N[at].r * (1.0 + clampf(d.x, -.5, 1.0)))
				m.end()
			4:
				if d.x > 0: m.add_vertebra(3)
				else: m.remove_vertebra(3)
			5: m.scale_part(leg, 1.0 + d.x)
	return m

func one(base: String, s: Dictionary) -> Dictionary:
	var glue: bool = args.glue != "0"
	var radius := int(args.radius)
	if not bases.has(base):
		var bk := key(base, {}, radius if base == "starter" or base.begins_with("spike") else 0, true)
		if not done.has(bk):
			await _measure(base, {}, bk, true)
		bases[base] = done[bk].m
	if not (base == "starter" or base.begins_with("spike")):
		radius = 0 if radius == 0 else int(bases[base].core.radius_cm)        # another body keeps its own circle
	var k := key(base, s, radius, glue)
	if not done.has(k):
		await _measure(base, s, k, glue, radius)
	var d: Dictionary = done[k]
	var fails: Array = [["refused", 0, d.error]] if d.has("error") else Me.judge(d.m, bases[base])
	_say(d, fails)
	return {"fails": fails, "d": d}

func _measure(base: String, s: Dictionary, k: String, glue: bool, radius := -1) -> void:
	var t := Time.get_ticks_msec()
	var d := {"key": k, "base": base, "s": s, "glue": glue}
	var r: Dictionary
	if s.has("hand"):
		var m := by_hand(Lib.base(base), int(s.hand))
		r = {"ok": m.validate().ok, "genome": m.doc, "error": "refused"}
		d["controls"] = m.shape()
		if not Shape.allowed(d.controls):
			r = {"ok": false, "error": "the handles left the box"}
	else:
		r = Lib.shaped(Lib.base(base), s, glue)
	if not r.ok:
		d["error"] = r.error
	else:
		var m: Dictionary = await ms.measure(r.genome, radius if radius >= 0 else (Me.RADIUS if base == "starter" or base.begins_with("spike") else 0))
		d["m"] = m
		d["n"] = r.genome.nodes.size()
	d["ms"] = Time.get_ticks_msec() - t
	done[k] = d
	if f != null:
		f.store_line(JSON.stringify(d))
		f.flush()

func _say(d: Dictionary, fails: Array) -> void:
	print("%s %s  %s" % ["ok  " if fails.is_empty() else "FAIL", d.key, "; ".join(fails.map(func(x): return "%s: %s" % [x[0], x[2]])).left(400)])

func _judge_all() -> void:
	for k in done:
		var d: Dictionary = done[k]
		if d.has("m") and (d.s as Dictionary).is_empty():
			bases[d.base] = d.m
	for k in done:
		var d: Dictionary = done[k]
		_say(d, [["refused", 0, d.error]] if d.has("error") else Me.judge(d.m, bases[d.base]))

func _short() -> void:
	var bad := 0
	var n := 0
	for want in [["pass", limits().must_pass], ["fail", limits().must_fail]]:
		for j in want[1]:
			var r: Dictionary = await one(j[0], j[1])
			n += 1
			if r.fails.is_empty() != (want[0] == "pass"):
				bad += 1
				printerr("FAIL: %s %s should %s" % [j[0], JSON.stringify(j[1]), want[0]])
	print("creator shape limits: %d bodies, %d wrong" % [n, bad])
	quit(1 if bad else 0)
