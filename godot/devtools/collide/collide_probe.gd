extends SceneTree
## Self-collision probe: builds bodies, plays motions, runs the checker at every sample, writes per-(body, motion) fault tables.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/collide/collide_probe.gd -- <job.json>
## job.json: {out, bodies: [spec...], motions: "all" | "reduced" | [names], new_mouth: bool, rim_every: int, max_samples: int}
## body spec (string): data:<path under game/data without .json> | review:<id>[:<swap look>] | rand:<seed> | bank:<seed> | canon:<name> | zoo:<id> | ctl:<control>
## Run by tools/eval/eval_collide.py (shards). Result: a JSON array of {body, motion, n, findings{...}} and per-body info.

const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Motions := preload("res://devtools/collide/collide_motions.gd")
const Controls := preload("res://devtools/collide/collide_controls.gd")
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const StudioModel := preload("res://studio/model.gd")
const MotionBodies := preload("res://devtools/zoo/motion_bodies.gd")

const MOUTH_PARTS := ["pico", "romo", "jaw_nipper"]

var job: Dictionary
var raw: Dictionary
var results: Array = []
var infos: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	raw = H.load_raw()
	Exemplars.NEW_MOUTH = bool(job.get("new_mouth", true))
	var t0 := Time.get_ticks_msec()
	for spec in job.bodies:
		await _body(str(spec))
		var f := FileAccess.open(str(job.out), FileAccess.WRITE)
		f.store_string(JSON.stringify({"results": results, "infos": infos, "elapsed_s": (Time.get_ticks_msec() - t0) / 1000.0, "done": false}))
		f.close()
	var f2 := FileAccess.open(str(job.out), FileAccess.WRITE)
	f2.store_string(JSON.stringify({"results": results, "infos": infos, "elapsed_s": (Time.get_ticks_msec() - t0) / 1000.0, "done": true}))
	f2.close()
	quit()

# ---------------------------------------------------------------- bodies

## Returns {genome, post: Callable or null, label}
static func body_genome(spec: String, extra := {}) -> Dictionary:
	var kind := spec.get_slice(":", 0)
	var rest := spec.substr(kind.length() + 1)
	match kind:
		"data":
			return {"genome": JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % rest))}
		"review":
			var id := rest.get_slice(":", 0)
			var swap := rest.get_slice(":", 1) if rest.contains(":") else ""
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
			var out := {"genome": g}
			if swap != "":
				var done := false
				for i in g.parts.size():
					if g.parts[i].type in MOUTH_PARTS:
						var old: Dictionary = g.parts[i]
						g.parts[i] = {"type": "fauces", "t": old.t, "ang": old.get("ang", 0.0), "size": .5}
						done = true
						break
				if not done:
					g.parts.append({"type": "fauces", "t": 1.0, "ang": 0.0, "size": .5})
				out["look"] = swap
			elif id in ["espinodo", "merodeador", "garfio", "starters/e_first"]:
				out["look"] = {"espinodo": "boar", "garfio": "wolf", "merodeador": "cat", "starters/e_first": "starter"}[id]
			return out
		"rand":
			return {"genome": StudioModel.random_doc(int(rest))}
		"bank", "canon", "zoo", "fresh":
			return {"genome": MotionBodies.genome_of(spec)}
		"ctl":
			return Controls.make(rest)
	return {}

func _body(spec: String) -> void:
	var bg := body_genome(spec)
	if bg.is_empty() or bg.genome == null or (bg.genome as Dictionary).is_empty():
		infos.append({"body": spec, "error": "no genome"})
		return
	var h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(root, spec, raw)
	Fauces.look_override = ""
	var c: Creature = h.c
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()
	if bg.has("post"):
		(bg.post as Callable).call(c, h)
	print("built ", spec, " ", Time.get_ticks_msec())
	var chk := Check.new()
	chk.build(c)
	print("checker built ", chk.comps.size(), " comps ", Time.get_ticks_msec())
	var L: float = chk.L
	var T := clampf(0.005 * L, 0.005, 0.03)
	chk.T = T
	var thr := {"part-part": T, "part-body": T, "body-body": T, "ground": maxf(T, 0.01), "foot-float": maxf(T, 0.012), "mouth": T * 0.6, "root-gap": clampf(0.003 * L, 0.003, 0.015)}
	var legs: int = c.legs.size()
	var info := {"body": spec, "name": str(c.genome.get("name", spec)), "L": L, "T": T, "legs": legs, "parts": c.parts.size(), "plan": c.plan_kind,
		"comps": chk.comps.size(), "units": chk.units.size(), "tris": 0, "thr": thr}
	for cp in chk.comps:
		info.tris += cp.faces.size() / 3
	infos.append(info)
	var names: Array
	var mset = job.get("motions", "all")
	if mset is Array:
		names = mset
	elif mset == "reduced":
		names = Motions.reduced_names()
	else:
		names = Motions.all_names(raw)
	if bg.has("motions_only"):
		names = bg.motions_only
	if chk.radial:      # no skeleton, so no action body map: the action layer cannot run on it (covered: static, locomotion if it moves)
		names = names.filter(func(m: String) -> bool: return not m.begins_with("act:"))
	var mot := Motions.new(h)
	var rim_every := int(job.get("rim_every", 6))
	var max_samples := int(job.get("max_samples", 400))
	for m in names:
		var agg := {}
		var counter := {"i": 0, "ms": 0.0, "stats0": chk.stats.duplicate()}
		var t1 := Time.get_ticks_usec()
		var cb := func(i: int, t: float, inf: Dictionary) -> bool:
			var t2 := Time.get_ticks_usec()
			chk.update()
			var found: Array = chk.run(inf.ground, inf.planted, {"rim": i % rim_every == 0})
			for f in found:
				var key := "%s|%s|%s" % [f.cls, f.a, f.b]
				var a: Dictionary = agg.get(key, {"cls": f.cls, "a": f.a, "b": f.b, "worst": 0.0, "i": -1, "t": 0.0, "over": 0, "run": 0, "cur": 0, "last_i": -2, "at": []})
				var over: bool = f.depth > float(thr.get(f.cls, T))
				if over:
					a.over += 1
					a.cur = a.cur + 1 if a.last_i == i - 1 else 1
					a.last_i = i
					a.run = maxi(a.run, a.cur)
				if f.depth > a.worst:
					a.worst = f.depth
					a.i = i
					a.t = t
					a.at = [f.at.x, f.at.y, f.at.z]
				agg[key] = a
			counter.i = i + 1
			counter.ms += (Time.get_ticks_usec() - t2) / 1000.0
			return i + 1 < max_samples
		var n: int = await mot.play(m, cb)
		var rows: Array = []
		for k in agg:
			var a: Dictionary = agg[k]
			a.erase("cur")
			a.erase("last_i")
			a["rel"] = a.worst / L
			a["fault"] = a.run >= 2
			rows.append(a)
		rows.sort_custom(func(x, y): return x.worst > y.worst)
		print("motion ", m, " n=", counter.i, " ms/sample=", counter.ms / maxf(counter.i, 1), " ", Time.get_ticks_msec())
		results.append({"body": spec, "motion": m, "n": counter.i, "check_ms": counter.ms, "wall_ms": (Time.get_ticks_usec() - t1) / 1000.0, "findings": rows})
	h.c.queue_free()
	h = null
