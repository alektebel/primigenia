extends SceneTree
## A261, docs/briefs/creator-shape-limits.md: the body handles of the creator stop inside the box, on the model every handle calls (studio/model.gd).
##   godot --headless --audio-driver Dummy --path godot --script res://game/tests/creator_limits_test.gd [-- only=<case,case> n=2000]
## Cases: rings, survey, stops, switch, gestures, visits, parts, legs, fixed, profile, old, still
const Model := preload("res://studio/model.gd")
const Shape := preload("res://studio/shape_limits.gd")
const Lib := preload("res://game/tests/creator_shape_lib.gd")
const Profile := preload("res://game/stage/profile.gd")
const SPOT := .005                      # m: how far a part may move on the skin
const PAIR := .001                      # m: how far a pair may be from being mirror images

var bad := 0
var checks := 0
var args := {"only": "", "n": "2000", "seed": "1"}

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		bad += 1
		if bad < 40:
			printerr("FAIL: ", what)
	return ok

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	for c in ["rings", "survey", "stops", "switch", "gestures", "parts", "legs", "fixed", "profile", "old", "still"]:
		if args.only == "" or c in args.only.split(","):
			var was := bad
			call("_" + c)
			print("%s %s" % ["ok  " if bad == was else "FAIL", c])
	print("creator limits: %d checks, %d failures" % [checks, bad])
	quit(1 if bad else 0)

func starter() -> Dictionary:
	return Model.seed_doc("Starter E")

func open(body: Dictionary, line: Dictionary) -> RefCounted:       # as the nest opens it
	var m := Model.new(Lib.db())
	m.import_doc(JSON.parse_string(JSON.stringify(body)))
	m.set_line(JSON.parse_string(JSON.stringify(line)))
	m.clear_history()
	return m

func say(s: Dictionary) -> String:
	var o := {}
	for k in ["head", "head_up", "tail", "tail_up", "mid", "arch", "fat", "lift"]:
		o[k] = snappedf(float(s.get(k, 0)), .0001)
	o["thick"] = s.get("thick", []).map(func(v): return snappedf(v, .001))
	return JSON.stringify(o)

## The reading does not come from the model that made the body: a second reader, from the text alone.
func reading(doc: Dictionary, line: Dictionary) -> Dictionary:
	return Shape.new(line, Model.new(Lib.db())).read(JSON.parse_string(JSON.stringify(doc)))

func _rings() -> void:
	check(Shape.RINGS == Creature.NS and Shape.CAP == Creature.NC and Shape.SPAN == Creature.NSP, "the rings of the rig")
	var none := Shape.new(starter(), Model.new(Lib.db()))
	var d := starter()
	var s: Dictionary = none.read(d)
	check(not s.is_empty() and s.head == 0.0 and s.tail == 0.0 and s.arch == 0.0 and s.fat == 1.0 and s.lift == 0.0 and s.mid == 0, "the first body reads as itself: " + say(s))
	none.write(d, s, s)
	check(Model.snapshot_of(d) == Model.snapshot_of(starter()), "and is written back as itself")

## The bodies are the survey's: the same controls give the same vertebrae as creator_shape_lib.gd, for the ones it makes with these handles.
func _survey() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sh := Shape.new(starter(), Model.new(Lib.db()))
	var same := 0
	for n in 60:
		var k := {"mid": rng.randi() % 2, "tail": rng.randf_range(-.1, .4), "tail_up": rng.randf_range(-.1, .3), "head": rng.randf_range(-.1, .1), "head_up": rng.randf_range(-.05, .1), "fat": rng.randf_range(1.0, 1.5), "lift": rng.randf_range(0, .1)}
		var s: Dictionary = sh.rest()
		for q in k:
			s[q] = k[q]
		s = Shape.with(s, "thick", range(8).map(func(i): return k.fat if i < 7 else 1.0))
		var a: Array = sh.spine(s).nodes
		var b: Array = Lib.shaped(starter(), k).genome.nodes
		var off := 0.0 if a.size() == b.size() else INF
		for i in mini(a.size(), b.size()):
			off = maxf(off, Vector3(a[i].y - b[i].y, a[i].z - b[i].z, a[i].r - b[i].r).length())
		same += int(off < 1e-5)
		check(off < .025, "not the survey's body: %.5f m, %s" % [off, k])      # the free creator bends the neck less when a growing tail leaves the fore leg's number on it
	check(same >= 45, "%d of 60 are the survey's to the digit" % same)
	print("  survey: %d of 60 bodies equal to the digit" % same)

func gesture(m: RefCounted, rng: RandomNumberGenerator) -> String:
	var N: Array = m.doc.nodes
	var kind := rng.randi() % 9
	var far: float = [.03, .1, .4, 3.0][rng.randi() % 4]
	var d := Vector2(rng.randf_range(-far, far), rng.randf_range(-far, far))
	match kind:
		0, 1:                               # an end, dragged in several steps as the hand does, sometimes coming back
			var i: int = N.size() - 1 if kind == 0 else 0
			var p := Vector2(N[i].y, N[i].z)
			m.begin()
			for q in 4:
				i = m.bend_end(i, p.x + d.x * (q + 1) / 4, p.y + d.y * (q + 1) / 4)
			m.end()
		2, 3:                               # the back
			var u := rng.randf_range(0, N.size() - 1)
			var o: Vector3 = Model.Column.sample(N, u)
			m.begin()
			for q in 3:
				m.pull(u, o + Vector3(0, d.x, d.y) * (q + 1) / 3)
			m.end()
		4:
			var i := rng.randi() % N.size()
			if rng.randf() < .4:                # the whole body at once
				m.begin()
				for q in N.size(): m.set_node_radius(q, m.doc.nodes[q].r * (1.0 + clampf(d.x, -.5, 1.0)))
				m.end()
				return "wheel"
			m.begin()
			for q in 1 + rng.randi() % 12:
				m.set_node_radius(i, m.doc.nodes[i].r * (1.08 if d.x > 0 else .92))
			m.end()
		5:
			if d.x > 0: m.add_vertebra(rng.randi() % (N.size() - 1))
			else: m.remove_vertebra(rng.randi() % N.size())
		6:
			var legs := range(m.doc.parts.size()).filter(func(i): return Lib.is_leg(m.doc.parts[i]))
			for q in 1 + rng.randi() % 8:
				m.scale_part(legs[rng.randi() % legs.size()], 1.06 if d.x > 0 else .94)
		7:
			m.set_leg_length(d.x)
		8:                                   # what is fixed
			var i := rng.randi() % int(m.doc.parts.size())
			if Lib.is_leg(m.doc.parts[i]):
				m.set_leg_joint(i, "k" if d.x > 0 else "f", [d.x, d.y, d.x])
				m.set_param(i, "w", .3)
				m.remove_part(i)
			m.add_part(["pata", "leg_sprinter", "foot_hoof"][rng.randi() % 3], .5, 2.0)
			if m.can_undo() and d.y > 0: m.undo()
	return ["head", "tail", "back", "back", "wheel", "vertebra", "leg wheel", "leg", "fixed"][kind]

## Not a limit of A261, a look at the line of the back: no two vertebrae in one place (the core refuses under 5 cm), no sharp kink. The free creator's own rule is 46 degrees
## (MAX_BEND) on a chain whose back is not pulled yet; pulled up, 3 bodies of 2,000 reached 52.
var sharpest := 0.0
func kinks(N: Array) -> String:
	for i in N.size() - 1:
		var v := Vector2(N[i + 1].z - N[i].z, N[i + 1].y - N[i].y)
		if v.length() < .055:
			return "segment %d is %.3f m" % [i, v.length()]
		if i > 0:
			var turn := rad_to_deg(absf(v.angle_to(Vector2(N[i].z - N[i - 1].z, N[i].y - N[i - 1].y))))
			sharpest = maxf(sharpest, turn)
			if turn > 60.0:
				return "a turn of %.0f degrees at %d" % [turn, i]
	return ""

func _gestures() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.seed)
	var total := int(args.n)
	var out := 0
	var kinds := {}
	var widest := {}
	var done := 0
	var visits := 0
	while done < total:
		var line := starter()
		var body := line
		for visit in 10:                     # ten visits in a row; an evolution (the text through the core, a spike on it) after the fifth
			visits += 1
			if visit == 5:
				body = body.duplicate(true)
				body.parts.append({"type": "pua", "t": .5, "ang": 0.0, "size": .3, "len": .12, "level": 1, "tier": 0})
			var m := open(body, line)
			for g in 5:
				var what := gesture(m, rng)
				kinds[what] = int(kinds.get(what, 0)) + 1
				done += 1
				var s := reading(m.doc, line)
				var ok: bool = not s.is_empty() and Shape.allowed(s)
				if ok:
					for k in ["head", "head_up", "tail", "tail_up", "mid", "arch", "fat", "lift"]:
						widest[k] = [minf(s[k], widest.get(k, [9, -9])[0]), maxf(s[k], widest.get(k, [9, -9])[1])]
				else:
					out += 1
				check(ok, "gesture %d (%s) leaves the box: %s" % [done, what, say(s)])
				var v: Dictionary = m.validate()
				check(v.ok, "gesture %d (%s) makes no valid body: %s" % [done, what, v.error])
				var chain := kinks(m.doc.nodes)
				check(chain == "", "gesture %d (%s) breaks the chain: %s %s" % [done, what, chain, say(s)])
				if done >= total:
					break
			body = m.get_doc()
			if done >= total:
				break
	print("  sharpest turn of the back: %.0f degrees" % sharpest)
	print("  gestures: %d of %d outside the box; %d visits; %s" % [out, done, visits, JSON.stringify(kinds)])
	for k in widest:
		print("  reached %s %.4f .. %.4f" % [k, widest[k][0], widest[k][1]])

## Each handle, pulled far too far both ways, stops at its number.
func _stops() -> void:
	var rows := [
		["head", func(m, f): m.bend_end(m.doc.nodes.size() - 1, m.doc.nodes[-1].y + .0714 / .1 * f, m.doc.nodes[-1].z + f)],
		["tail", func(m, f): m.bend_end(0, m.doc.nodes[0].y - .016 / .144 * f, m.doc.nodes[0].z - f)],
		["head_up", func(m, f): m.bend_end(m.doc.nodes.size() - 1, m.doc.nodes[-1].y + f, m.doc.nodes[-1].z)],
		["tail_up", func(m, f): m.bend_end(0, m.doc.nodes[0].y + f, m.doc.nodes[0].z)],
		["arch", func(m, f): m.pull(3.5, Model.Column.sample(m.doc.nodes, 3.5) + Vector3(0, f, 0))],
		["lift", func(m, f): m.set_leg_length(f)],
		["mid", func(m, f): for i in 3: if f > 0: m.add_vertebra(2) else: m.remove_vertebra(2)],
		["fat", func(m, f): for q in 20: for i in 8: m.set_node_radius(i, m.doc.nodes[i].r * (1.08 if f > 0 else .92))]]
	for r in rows:
		for f in [-2.0, 2.0]:
			var m := open(starter(), starter())
			r[1].call(m, f)
			var s := reading(m.doc, starter())
			var want: float = Shape.BOX[r[0]][0 if f < 0 else 1]
			check(not s.is_empty() and absf(s[r[0]] - want) < .002, "%s pulled %+.0f stops at %s, not at %.3f" % [r[0], f, s.get(r[0]), want])
			print("  %-8s %+.0f m -> %s" % [r[0], f, say(s)])
			# and lets go of it again
			if r[0] in ["head", "tail"]:
				var end: int = m.doc.nodes.size() - 1 if r[0] == "head" else 0
				var n: Dictionary = m.doc.nodes[end]
				var way := (Vector2(n.y, n.z) - Vector2(starter().nodes[-1 if end else 0].y, starter().nodes[-1 if end else 0].z)) * .5
				m.bend_end(end, n.y - way.x, n.z - way.y)
				check(absf(reading(m.doc, starter())[r[0]] - want * .5) < .01, "%s comes back from its stop" % r[0])
	# along a stop the other direction still moves
	var m := open(starter(), starter())
	m.begin()
	m.bend_end(0, starter().nodes[0].y, -3.0)
	m.bend_end(0, starter().nodes[0].y + .2 + .016 / .144 * -2.44, -3.0)
	m.end()
	var s := reading(m.doc, starter())
	check(absf(s.tail - .4) < .002 and s.tail_up > .05, "the tail slides along its stop: " + say(s))

## CPORE_SHAPE_LIMITS=off: long legs no longer stop the back, each handle still stops at its own end.
func _switch() -> void:
	var was := OS.get_environment("CPORE_SHAPE_LIMITS")
	for v in ["", "off"]:
		OS.set_environment("CPORE_SHAPE_LIMITS", v)
		Shape.combined = Shape.asked()
		check(Shape.combined == (v == ""), "the switch reads '%s'" % v)
		var m := open(starter(), starter())
		m.set_leg_length(2.0)
		m.pull(3.5, Model.Column.sample(m.doc.nodes, 3.5) + Vector3(0, 2.0, 0))
		var s := reading(m.doc, starter())
		print("  CPORE_SHAPE_LIMITS='%s': legs, then the back, pulled 2 m -> %s" % [v, say(s)])
		check(not s.is_empty() and absf(s.lift - float(Shape.BOX.lift[1])) < .002, "the legs stop at their own end")
		check(not s.is_empty() and (s.arch < .002 if v == "" else absf(s.arch - float(Shape.BOX.arch[1])) < .002), "the back %s" % ("stays down over long legs" if v == "" else "goes to its own end"))
	OS.set_environment("CPORE_SHAPE_LIMITS", was)
	Shape.combined = Shape.asked()

func body_of(doc: Dictionary) -> Creature:
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(doc.duplicate(true))
	return c

## On the drawn skin, in metres: how far a part is from the nearest vertebra of the first body that is still there, along the back, before and after.
func _parts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worst := {}
	var pairs := 0.0
	var first := starter()
	first.parts.append({"type": "pua", "t": .5, "ang": 0.0, "size": .3, "len": .12, "level": 1, "tier": 0})
	first.parts.append({"type": "pua", "t": .45, "ang": 1.0, "size": .3, "len": .12, "level": 1, "tier": 0})
	var sh := Shape.new(starter(), Model.new(Lib.db()))
	var names := {2: "hind leg", 3: "fore leg", 4: "mid-back spike", 5: "flank spike"}
	var c0 := body_of(first)
	for n in 200:
		var m := open(first, starter())
		var what := ""
		for g in 1 + n % 4:
			var k := rng.randi() % 8
			what += gesture_only(m, rng, k) + " "
		var s := reading(m.doc, starter())
		if not check(not s.is_empty(), "parts: the body is not read after " + what):
			continue
		var b: Dictionary = sh.spine(s)
		var a: Dictionary = sh.spine(sh.rest())
		var c := body_of(m.doc)
		for i in names:
			var d := moved(spots(c0, first.parts[i], a, b), spots(c, m.doc.parts[i], b, a))
			worst[names[i]] = maxf(worst.get(names[i], 0.0), absf(d))
			check(absf(d) < SPOT, "%s moved %.1f mm on the skin after %s(%s)" % [names[i], d * 1000, what, say(s)])
			var p: Dictionary = m.doc.parts[i]
			if absf(sin(float(p.ang))) > .14:
				var x: Vector3 = c.anchor(p.t, p.ang).p
				var y: Vector3 = c.anchor(p.t, -float(p.ang)).p
				pairs = maxf(pairs, (x - Vector3(-y.x, y.y, y.z)).length())
		for l in c.legs:
			for q in c.legs:
				if l.part_index == q.part_index and l.side != q.side:
					pairs = maxf(pairs, (l.rest_foot - Vector3(-q.rest_foot.x, q.rest_foot.y, q.rest_foot.z)).length())
		c.free()
	c0.free()
	check(pairs < PAIR, "a pair is %.2f mm from its mirror image" % (pairs * 1000))
	print("  moved on the skin at most, mm: ", JSON.stringify(worst.keys().map(func(k): return "%s %.2f" % [k, worst[k] * 1000])), "; pairs %.3f mm" % (pairs * 1000))

func gesture_only(m: RefCounted, rng: RandomNumberGenerator, k: int) -> String:
	var N: Array = m.doc.nodes
	var f := rng.randf_range(-.4, .5)
	match k:
		0, 1: m.bend_end(0, N[0].y + rng.randf_range(-.1, .3), N[0].z - f); return "tail"
		2: m.bend_end(N.size() - 1, N[-1].y + f * .3, N[-1].z + f * .3); return "head"
		3: m.pull(3.0, Model.Column.sample(N, 3.0) + Vector3(0, absf(f), 0)); return "back"
		4:
			m.begin()
			for i in N.size() - 1: m.set_node_radius(i, N[i].r * (1.0 + absf(f)))
			m.end()
			return "thick"
		5: m.add_vertebra(3); return "vertebra"
		6: m.set_leg_length(absf(f) * .4); return "legs"
	m.remove_vertebra(3)
	return "less"

## Along the rig's own spine line: {vertebra of the first body that both spines have: metres from it to the part}.
func spots(c: Creature, p: Dictionary, here: Dictionary, there: Dictionary) -> Dictionary:
	var out := {}
	for i in here.at.size():
		var q: float = here.at[i]
		if q == roundf(q) and q >= 1 and q <= 6 and there.at.find(q) >= 0:
			out[int(q)] = along(c, float(p.t)) - along(c, Shape.t_of(i, here.at.size()))
	return out

## How far it moved from its nearest vertebra; when two are as near (within 1 cm: a spike in the middle of the two the new one goes between), from the one it stayed with.
func moved(was: Dictionary, now: Dictionary) -> float:
	var near: float = was.values().map(func(v): return absf(v)).min()
	var best := INF
	for k in was:
		if absf(was[k]) < near + .01 and absf(now[k] - was[k]) < absf(best):
			best = now[k] - was[k]
	return best

func along(c: Creature, t: float) -> float:
	var f := t * (c.rest.size() - 1)
	var sum := 0.0
	for i in c.rest.size() - 1:
		var l: float = (c.rest[i] as Vector3).distance_to(c.rest[i + 1])
		if f <= i + 1:
			return sum + l * (f - i)
		sum += l
	return sum

## The legs' length: 0 and +.20, the knee at its share of the hip's height, every sole on the ground; the wheel does that and nothing else.
func _legs() -> void:
	var share := {}
	for dy in [0.0, .1, .2]:
		var m := open(starter(), starter())
		m.set_leg_length(dy)
		var c := body_of(m.doc)
		for l in c.legs:
			var p: Dictionary = m.doc.parts[l.part_index]
			var hip: float = c.anchor(p.t, p.ang).p.y + c.ground_offset
			var k := float(p.k[1]) / hip
			if dy == 0.0: share[l.part_index] = [k, hip]
			check(absf(k / share[l.part_index][0] - 1.0) < .02, "leg %d, +%.2f: the knee is at %.3f of the hip, was %.3f" % [l.part_index, dy, k, share[l.part_index][0]])
			check(absf(hip - share[l.part_index][1] - dy) < .003, "leg %d, +%.2f: the hip rose %.3f" % [l.part_index, dy, hip - share[l.part_index][1]])
			var w: Dictionary = starter().parts[l.part_index]
			check(p.w == w.w and p.f[0] == w.f[0] and p.f[2] == w.f[2] and p.k[0] == w.k[0], "leg %d, +%.2f: thickness and the foot's place are the first body's" % [l.part_index, dy])
			check(absf(p.t - w.t) < 1e-9, "the hips stay where they were")
		c.free()
	var m := open(starter(), starter())
	for i in 40: m.scale_part(2, 1.06)
	check(absf(reading(m.doc, starter()).lift - .2) < 1e-4, "the wheel stops at +.20")
	for i in 60: m.scale_part(3, .94)
	check(Model.snapshot_of(m.doc) == Model.snapshot_of(starter()) or reading(m.doc, starter()).lift == 0.0, "and at 0")
	var free := Model.new(Lib.db())
	free.import_doc(starter())
	free.scale_part(2, 1.06)
	check(absf(free.doc.parts[2].w / .04 - 1.06) < 1e-6, "without a line (the start screen's creator) the wheel is as it was")

func _fixed() -> void:
	var m := open(starter(), starter())
	var was: String = m.snapshot()
	m.set_node_radius(m.doc.nodes.size() - 1, .2)
	check(m.parts_db.ids_in("legs").size() == 8 and m.parts_db.ids_in("legs").all(func(id): return m.add_part(id, .5, 2.0) == -1), "no leg is added, of any of the eight kinds")
	check(not m.remove_part(2) and not m.remove_part(3), "no leg is taken off")
	m.set_leg_joint(2, "k", [.1, -.3, .1])
	m.set_leg_joint(3, "f", [.1, -.3, .1])
	m.set_param(2, "w", .2)
	check(m.snapshot() == was and not m.can_undo(), "head size, legs, their thickness, knee and foot are as they were, and nothing to undo")
	check(m.add_part("pua", .5, 0.0) >= 0 and m.remove_part(4), "other parts come and go")

## Looks only: what the core makes of 20 random allowed shapes, through apply and evolve, against the first body.
func _profile() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var line := starter()
	const SPIKE := {"type": "pua", "t": .5, "ang": 0.0, "size": .3, "len": .12, "level": 1, "tier": 0}
	var plain := family_world(line)              # the first body, unshaped, that buys the same spike: what an evolution gives by itself
	if plain == null:
		return
	var bought := line.duplicate(true)
	bought["schema"] = "cpore.creature/5"
	bought.parts.append(SPIKE.duplicate())
	check(plain.nest_edit(JSON.stringify(bought)) == 0, "the unshaped body evolves")
	var grown := core_says(plain)
	for n in 20:
		var m := open(line, line)
		for g in 12:
			gesture(m, rng)
		var w := family_world(line)
		if w == null:
			return
		var was := core_says(w)
		var d: Dictionary = m.get_doc()
		d["schema"] = "cpore.creature/5"
		check(w.nest_apply(JSON.stringify(d)) == 0, "shape %d: the free apply (%s)" % [n, w.last_error()])
		check(core_says(w) == was, "shape %d: apply changed the core: %s -> %s" % [n, was, core_says(w)])
		d.parts.append(SPIKE.duplicate())
		var rc: int = w.nest_edit(JSON.stringify(d))
		check(rc == 0, "shape %d: the evolution (%d)" % [n, rc])
		check(core_says(w) == grown, "shape %d: evolving changed the core: %s -> %s" % [n, grown, core_says(w)])
	print("  the core of 20 shapes, before and after an apply: ", core_says(family_world(line)), "; after evolving, all as the unshaped one: ", grown)

func family_world(line: Dictionary) -> CporeWorld:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.merge({"terrain": 1, "wild": [], "obstacles": [], "family": [Vector2(-4, 2), Vector2(4, 2), Vector2(0, 7)]}, true)
	setup["nests"] = [{"kind": 0, "x": 0.0, "z": 0.0, "hp": 0.0, "leader": -1, "members": []}]
	var pr := Profile.from_studio(line, Profile.load_json("res://game/data/parts.json"))
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	var ids: Array = Profile.load_json("res://game/data/parts.json").parts.map(func(p): return str(p.id))
	for p in line.parts:
		counts[ids.find(p.type)] += 1
	if not check(w.reset(setup) == 0 and w.lineage_form(JSON.stringify(line), pr.profile, counts, "Line", false) == 0, "a world with a family: " + str(w.last_error())):
		return null
	w.set_edit_anywhere(true)
	check(w.quest_award(24, 1000) == 0, "DNA to evolve")
	for id in ["pata", "fauces", "ojo", "pua"]:
		w.debug({"op": 8, "id": 0, "a": ids.find(id), "v": 0.0 if id != "pua" else 1.0})
	return w

func core_says(w: CporeWorld) -> String:
	var e: Dictionary = w.state().entities[0]
	return JSON.stringify([w.get_setup().player, e.get("radius_cm"), e.get("grip_deg"), e.get("grip_traits"), w.jump_height(), w.state().get("safe_drop")])

## An old body is its own reference; an extreme one loads as it is, and a handle that moves never makes it jump.
func _old() -> void:
	var g: Dictionary = Lib.shaped(starter(), {"tail": 1.2, "fat": 2.5, "mid": 3}).genome
	var m := open(g, g)
	check(m.snapshot() == Model.snapshot_of(JSON.parse_string(JSON.stringify(g))), "an extreme body opens unchanged")
	m.bend_end(0, m.doc.nodes[0].y, m.doc.nodes[0].z - 3.0)
	var s := reading(m.doc, g)
	check(not s.is_empty() and s.tail <= .4 + 1e-6, "measured from itself: " + say(s))
	# the extreme body of a line whose first body is known (dev tools): nothing moves until a handle does, and then only that handle's part
	m = open(g, starter())
	check(m.snapshot() == Model.snapshot_of(JSON.parse_string(JSON.stringify(g))), "an extreme body of a known line opens unchanged")
	m.set_leg_length(.05)
	check(absf(m.doc.nodes[0].z - g.nodes[0].z) < 1e-6 and absf(m.doc.nodes[0].y - g.nodes[0].y - .05) < 1e-6, "and only the handle that moved moves it")

## A gesture that asks for nothing changes nothing, and undo is exact.
func _still() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var m := open(starter(), starter())
	var texts := [m.snapshot()]
	for g in 60:
		gesture_only(m, rng, rng.randi() % 8)
		if m.snapshot() != texts[-1]: texts.append(m.snapshot())
	var n := texts.size()
	for i in range(n - 2, -1, -1):
		m.undo()
		check(m.snapshot() == texts[i], "undo %d" % i)
	for i in range(1, n):
		m.redo()
		check(m.snapshot() == texts[i], "redo %d" % i)
