extends RefCounted
## Bodies for the shape-limit survey (docs/briefs/creator-shape.md, A261). Every shape is made by the functions the creator's handles call
## (studio/model.gd: bend_end, pull, add_vertebra, remove_vertebra, set_node_radius, scale_part), so the genomes are the ones the editor writes.
## Two things the editor does not do yet are added here as switches, because A261 asks for them:
##   glue   a part keeps its spot of the skin when vertebrae come or go (today `t` is a share of the whole spine, so the part slides);
##   lift   the legs' length: today no handle changes it (the rig puts every sole on the ground, so the leg is as long as its hip is high).

const Model := preload("res://studio/model.gd")
const Genome := preload("res://studio/genome.gd")
const PartsDB := preload("res://studio/parts_db.gd")
const Profile := preload("res://game/stage/profile.gd")

## The controls, in the units of the handles. Metres in the genome's space (the game draws the player at scale 1).
##   head, tail   how far the end arrow is dragged outwards along the spine (negative: pushed in)
##   head_up, tail_up   the end dragged up (negative: down)
##   mid          vertebrae added (+) or removed (-) in the middle of the trunk with the panel's buttons
##   arch         the middle of the back pulled up or down
##   neck_up      the neck vertebra behind the head pulled up or down
##   fat          every vertebra's thickness times this, head excepted; belly / neck / rump: one vertebra's
##   lift         the legs longer (+) or shorter (-)
##   foot_x, foot_z   both feet moved out / apart (the foot handle); leg_w: leg thickness times this (the wheel over a leg)
const ZERO := {"head": 0.0, "tail": 0.0, "head_up": 0.0, "tail_up": 0.0, "mid": 0, "arch": 0.0, "neck_up": 0.0, "fat": 1.0, "belly": 1.0, "neck": 1.0,
	"rump": 1.0, "lift": 0.0, "foot_x": 0.0, "foot_z": 0.0, "leg_w": 1.0, "head_r": 1.0}

static var _db: RefCounted = null
static func db() -> RefCounted:
	if _db == null:
		_db = PartsDB.new()
	return _db

static func base(id := "starter") -> Dictionary:
	if id == "starter":
		return Model.seed_doc("Starter E")
	if id.begins_with("spike"):                 # the first evolved form: the starter and its earned spike, at the t given ("spike:.5")
		var g := Model.seed_doc("Starter E")
		var t := float(id.get_slice(":", 1)) if id.contains(":") else .5
		var ang := float(id.get_slice(":", 2)) if id.get_slice_count(":") > 2 else 0.0
		var m := Model.new(db())
		m.import_doc(g)
		m.add_part("pua", t, ang)
		for p in m.doc.parts:
			p["level"] = 1
			p["tier"] = 0
		return m.doc
	var w: Dictionary = Profile.load_json("res://game/data/%s.json" % id)
	return Genome.parse(w, db().by_id).get("genome", {})

static func is_leg(p: Dictionary) -> bool:
	return db().is_leg(p.type)

## Spine address of a part, in vertebrae (0 = the tail's, n - 1 = the head's); the rig rounds the ends with NC rings beyond (creature.gd).
static func address(t: float, n: int) -> float:
	return (t * (Creature.NS - 1) - Creature.NC) / float(Creature.NSP - 1) * (n - 1)

static func t_of(u: float, n: int) -> float:
	return clampf((u / float(n - 1) * (Creature.NSP - 1) + Creature.NC) / float(Creature.NS - 1), 0.0, 1.0)

## Every part's t after an edit that turned `n0` vertebrae into `n1`: `f` maps the old address to the new one.
static func _glue(m, n0: int, f: Callable) -> void:
	var n1: int = m.doc.nodes.size()
	if n1 == n0:
		return
	for p in m.doc.parts:
		var u := address(float(p.t), n0)
		if u > 0.0 and u < n0 - 1:                 # the two rounded ends are the same rings at any length: a mouth or an eye there keeps its t
			p["t"] = t_of(f.call(u), n1)

static func _end_drag(m, head: bool, out: float, up: float, glue: bool) -> void:
	if out == 0.0 and up == 0.0:
		return
	var N: Array = m.doc.nodes
	var n0 := N.size()
	var i := n0 - 1 if head else 0
	var j := n0 - 2 if head else 1
	var e := Vector2(N[i].y, N[i].z)
	var ax := (e - Vector2(N[j].y, N[j].z)).normalized()
	var goal := e + ax * out + Vector2(up, 0)
	m.begin()
	m.bend_end(i, goal.x, goal.y)
	m.end()
	var d: int = m.doc.nodes.size() - n0
	if glue and d != 0:
		if head:
			_glue(m, n0, func(u: float) -> float: return u + d if u > n0 - 2 else minf(u, n0 - 2 + mini(d, 0)))
		else:
			_glue(m, n0, func(u: float) -> float: return u if u < 1.0 else maxf(u + d, 1.0))

## {genome, ok, error}. `s`: a ZERO dictionary with some keys changed.
static func shaped(g0: Dictionary, s: Dictionary, glue := true) -> Dictionary:
	var k: Dictionary = ZERO.duplicate()
	k.merge(s, true)
	var m := Model.new(db())
	var r: Dictionary = m.import_doc(g0.duplicate(true))
	if not r.ok:
		return {"ok": false, "error": "base: " + str(r.error), "genome": {}}
	var steps := absi(int(k.mid))
	for q in steps:
		var n0: int = m.doc.nodes.size()
		var at: int = n0 / 2 - 1 if int(k.mid) > 0 else n0 / 2
		if int(k.mid) > 0:
			if m.add_vertebra(at) and glue:
				_glue(m, n0, func(u: float) -> float: return u if u <= at else (u + 1.0 if u >= at + 1 else at + 2.0 * (u - at)))
		elif m.remove_vertebra(at) and glue:
			_glue(m, n0, func(u: float) -> float: return u if u <= at - 1 else (u - 1.0 if u >= at + 1 else at - 1 + .5 * (u - at + 1)))
	_end_drag(m, false, float(k.tail), float(k.tail_up), glue)
	_end_drag(m, true, float(k.head), float(k.head_up), glue)
	var n: int = m.doc.nodes.size()
	if float(k.arch) != 0.0:
		_pull(m, (n - 1) * .5, float(k.arch))
	if float(k.neck_up) != 0.0:
		_pull(m, n - 2, float(k.neck_up))
	if float(k.lift) != 0.0:
		_lift(m, float(k.lift))
	for i in n:
		var f := float(k.fat) if i < n - 1 else float(k.head_r)
		var u := i / float(n - 1)
		if i == int(round(.5 * (n - 1))):
			f *= float(k.belly)
		elif i == n - 2:
			f *= float(k.neck)
		elif i == 2:
			f *= float(k.rump)
		if f != 1.0:
			m.set_node_radius(i, float(m.doc.nodes[i].r) * f)
	for p in m.doc.parts:
		if is_leg(p):
			var front: bool = float(p.t) > .5
			p.f[0] = float(p.f[0]) + float(k.foot_x)
			p.f[2] = float(p.f[2]) + (float(k.foot_z) if front else -float(k.foot_z))
			if float(k.leg_w) != 1.0:
				p.w = clampf(float(p.w) * float(k.leg_w), PartsDB.RANGES.w[0], PartsDB.RANGES.w[1])
	var v: Dictionary = m.validate()
	return {"ok": v.ok, "error": v.error, "genome": m.doc}

static func _pull(m, address_: float, dy: float) -> void:
	var o: Vector3 = Model.Column.sample(m.doc.nodes, address_)
	m.begin()
	m.pull(address_, o + Vector3(0, dy, 0))
	m.end()

## The legs' length: the whole spine goes up or down, each leg keeps its bend (knee and foot scale with the hip's height).
static func _lift(m, dy: float) -> void:
	var c := Creature.new()
	c.load_genome(m.doc)
	var hips := {}
	for p in m.doc.parts:
		if is_leg(p):
			hips[p] = float(c.anchor(float(p.t), float(p.ang)).p.y) + c.ground_offset
	c.free()
	for nd in m.doc.nodes:
		nd.y = float(nd.y) + dy
	for p in hips:
		var f: float = maxf((hips[p] + dy) / hips[p], .1)
		p.k = [p.k[0], float(p.k[1]) * f, float(p.k[2]) * f]
		p.f = [p.f[0], float(p.f[1]) - dy, p.f[2]]

## How far each part slides along the back when nobody keeps it in place (today's editor), in metres: [[type, metres]]. `s` as in shaped().
static func drift(g0: Dictionary, s: Dictionary) -> Array:
	var kept := shaped(g0, s, true)
	var slid := shaped(g0, s, false)
	var c := Creature.new()
	c.load_genome(kept.genome)
	var cum := [0.0]
	for i in range(1, c.rest.size()):
		cum.append(float(cum[-1]) + (c.rest[i] as Vector3).distance_to(c.rest[i - 1]))
	var at := func(t: float) -> float:
		var f := t * (cum.size() - 1)
		var i := mini(int(f), cum.size() - 2)
		return lerpf(cum[i], cum[i + 1], f - i)
	var out := []
	for i in kept.genome.parts.size():
		out.append([kept.genome.parts[i].type, snappedf(at.call(float(slid.genome.parts[i].t)) - at.call(float(kept.genome.parts[i].t)), .001)])
	c.free()
	return out

## What the C core reads of the shape (stage_genome.c cp_stage_genome_form, cp_stage_safe_drop).
static func core_reads(g: Dictionary) -> Dictionary:
	var z0 := INF
	var z1 := -INF
	var r := 0.0
	for nd in g.nodes:
		z0 = minf(z0, nd.z)
		z1 = maxf(z1, nd.z)
		r = maxf(r, nd.r)
	var cm := clampi(int(maxf(z1 - z0, 2.0 * r) * 50.0 + .5), 40, 400)
	var grip: Dictionary = CporeWorld.grip_profile(JSON.stringify(g))
	var sum := 0.0
	var n := 0
	for p in g.parts:
		if is_leg(p):
			var kn := Vector3(p.k[0], p.k[1], p.k[2])
			sum += kn.length() + (Vector3(p.f[0], p.f[1], p.f[2]) - kn).length()
			n += 1
	return {"radius_cm": cm, "grip_traits": int(grip.get("grip_traits", -1)), "grip_deg": float(grip.get("grip_deg", -1)), "safe_drop": 1.5 * sum / maxi(n, 1),
		"behind": -z0, "ahead": z1}
