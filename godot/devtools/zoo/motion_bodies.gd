extends RefCounted
## Bodies of the movement eval (docs/briefs/motion-eval.md, step 1). Three sets, every body is a cpore.creature/4 genome the
## zoo can run (registered in zoo_genomes.gd INFO under its id):
##   fixed  the 7 zoo bodies + the 15 canon builds (godot/data/creatures/canon)
##   bank   BANK_COUNT random bodies from BANK_SEEDS (a fixed list: the same bodies every run, so runs compare)
##   fresh  N random bodies from a seed the caller gives (catches tuning to the bank)
## Id of a body: "zoo:<id>", "canon:<name>", "bank:<seed>", "fresh:<seed>". The genome of a generated body is a pure function of
## its seed (make(seed)), so any case replays alone from its id; cases.json also stores the genome.
##
## What the generator varies: size (leg length 0.25..1.5 m after scaling), leg pairs 0..4 (0 to 8 legs; 0 = legless), leg
## length, body length, a long neck, a long tail, a heavy head, arms (arm_grasper) and wings (wing_flap). Lopsided bodies put
## all the legs at one end of a long body, or give a heavy head to short legs ("lopsided" in docs/canon/MOTION.md section 3).
## One-sided legs are not generated: the rig builds legs in mirrored pairs and ignores `single` on a leg.
## Creator rules obeyed (godot/studio/genome.gd validate + model.gd): 4..14 nodes at least 5 cm apart, radius .03..3, leg angle
## |sin| >= .2 (LEG_MIN_SIN), leg width .05..8, leg reach inside LEG_REACH 0.15..6.0 m, part sizes in range, `wing` fields as the
## canon builds write them. Every body is run through studio/genome.gd validate; a seed that fails is a bug (the test checks 200 seeds).

const Genomes := preload("res://devtools/zoo/zoo_genomes.gd")
const StudioGenome := preload("res://studio/genome.gd")
const PartsDB := preload("res://studio/parts_db.gd")
const Profile := preload("res://game/stage/profile.gd")

const BANK_COUNT := 60
const BANK_SEED0 := 20261207          # bank seeds are BANK_SEED0 + 7919 * k
const CANON_DIR := "res://data/creatures/canon"
const ZOO_IDS := ["mite", "trotter", "hero", "giant", "longneck", "centipede", "hexapod"]
const SPEED_MPS := 4.0                # profile.speed of a generated body (the game's default; the C world derives the real speed from the body)
const LEG_MIN_SIN := 0.2

static func bank_seeds() -> Array:
	var out := []
	for k in BANK_COUNT:
		out.append(BANK_SEED0 + 7919 * k)
	return out

static func fresh_seeds(first: int, count: int) -> Array:
	var out := []
	for k in count:
		out.append(first + 104729 * k)
	return out

# ---- the sets -----------------------------------------------------------------------------------------
static func canon_names() -> Array:
	var out := []
	var d := DirAccess.open(CANON_DIR)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out

## Set (a) of the owner's split: what the player actually meets = the starters (today's hatchling and starter B) + the 15 canon creatures.
const STARTER_IDS := ["start0", "startB"]

static func fixed_ids() -> Array:
	var out := []
	for st in STARTER_IDS:
		out.append("zoo:" + st)
	for z in ZOO_IDS:
		out.append("zoo:" + z)
	for c in canon_names():
		out.append("canon:" + str(c))
	return out

static func bank_ids() -> Array:
	return bank_seeds().map(func(s): return "bank:%d" % s)

static func fresh_ids(first: int, count: int) -> Array:
	return fresh_seeds(first, count).map(func(s): return "fresh:%d" % s)

# Genome of a body id (also the registration of its zoo id). Returns {} when the id is unknown.
static func genome_of(id: String) -> Dictionary:
	var kind := id.get_slice(":", 0)
	var rest := id.get_slice(":", 1)
	match kind:
		"zoo":
			return Genomes.genome(rest)
		"canon":
			var g: Dictionary = Profile.load_json("%s/%s.json" % [CANON_DIR, rest])
			if not g.is_empty():
				g.name = "canon " + rest
			return g
		"bank", "fresh":
			return make(int(rest))
	return {}

# Registers a body id in the zoo's INFO table so Zoo.build() can run it; returns the zoo id to give the Zoo ("zoo:mite" -> "mite").
static func register(id: String) -> String:
	var kind := id.get_slice(":", 0)
	if kind == "zoo":
		return id.get_slice(":", 1)
	var g := genome_of(id)
	if g.is_empty():
		return ""
	Genomes.INFO[id] = {"label": id, "speed": SPEED_MPS, "genome": g}
	return id

# ---- the generator -------------------------------------------------------------------------------------
static func _pick(rng: RandomNumberGenerator, weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var x := rng.randf() * total
	for i in weights.size():
		x -= float(weights[i])
		if x <= 0.0:
			return i
	return weights.size() - 1

static func make(seed_value: int) -> Dictionary:
	return make_full(seed_value).genome

## {genome, meta}: meta says what the generator chose (it is not part of the genome: the creature loader rejects unknown keys).
static func make_full(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var base: Dictionary = Profile.load_json(Genomes.BASE)
	var s := exp(lerpf(log(0.25), log(1.5), rng.randf()))                 # overall size: the Merodeador is 1.0
	var pairs := _pick(rng, [0.06, 0.12, 0.40, 0.20, 0.22])               # leg pairs 0..4
	var leg_f := exp(lerpf(log(0.55), log(1.6), rng.randf()))              # leg length against the Merodeador's
	var body_f := lerpf(0.7, 1.6, rng.randf())                             # body length
	var neck := rng.randf() < 0.30
	var tail := rng.randf() < 0.45
	var heavy_head := rng.randf() < 0.20
	var lopsided := rng.randf() < 0.20
	var arms := rng.randf() < 0.25
	var wings := rng.randf() < 0.10
	var g: Dictionary = Genomes.scaled(base, s)
	g.schema = "cpore.creature/4"
	# spine: stretch along z, then a neck (the last nodes rise and reach), a tail (the first nodes reach back and thin), a heavy head
	var nodes: Array = g.nodes
	var z_mid := 0.0
	for n in nodes:
		z_mid += float(n.z)
	z_mid /= float(nodes.size())
	for n in nodes:
		n.z = z_mid + (float(n.z) - z_mid) * body_f
	var k := nodes.size()
	if neck:
		var lift := lerpf(0.6, 1.6, rng.randf()) * s
		nodes[k - 1].y += lift * 1.0
		nodes[k - 1].z += lift * 0.5
		nodes[k - 2].y += lift * 0.6
		nodes[k - 2].z += lift * 0.25
		nodes[k - 3].y += lift * 0.25
	if tail:
		var ext := lerpf(0.5, 1.6, rng.randf()) * s
		nodes[0].z -= ext
		nodes[1].z -= ext * 0.5
		nodes[0].y += (ext * 0.15) if rng.randf() < 0.5 else (-ext * 0.1)
	if heavy_head:
		nodes[k - 1].r = clampf(float(nodes[k - 1].r) * 1.8, 0.03, 3.0)
		nodes[k - 2].r = clampf(float(nodes[k - 2].r) * 1.4, 0.03, 3.0)
	# lift the body by the extra leg length so a longer leg does not bury the belly (the Merodeador's f.y is -1.35 at scale 1)
	var proto: Dictionary = {}
	for p in g.parts:
		if str(p.type) == "pata":
			proto = (p as Dictionary).duplicate(true)
			break
	var keep: Array = g.parts.filter(func(p): return str(p.type) not in ["pata", "zanca", "pezuna", "pua", "cuerno"])
	var lift_y := (leg_f - 1.0) * 1.35 * s
	for n in nodes:
		n.y = float(n.y) + lift_y
	# legs: `pairs` mirrored pairs; a lopsided body keeps them all at one end
	var t0 := 0.28
	var t1 := 0.74
	if lopsided and pairs > 0:
		if rng.randf() < 0.5:
			t0 = 0.12
			t1 = 0.42
		else:
			t0 = 0.58
			t1 = 0.88
	for i in pairs:
		var p: Dictionary = proto.duplicate(true)
		p.t = t0 if pairs == 1 else lerpf(t0, t1, float(i) / float(pairs - 1))
		p.t = clampf(float(p.t) + rng.randf_range(-0.02, 0.02), 0.0, 1.0)
		var lf := leg_f * rng.randf_range(0.92, 1.08)
		if lopsided and pairs >= 2 and i == 0:
			lf *= 0.75
		for key in ["k", "f"]:
			p[key] = [float(proto[key][0]) * s * lf, float(proto[key][1]) * s * lf, float(proto[key][2]) * s * lf]
		p.w = clampf(float(proto.w) * s * lerpf(0.7, 1.3, rng.randf()), 0.05, 0.45)
		p.ang = 2.1 + rng.randf_range(-0.25, 0.2)
		if absf(sin(float(p.ang))) < LEG_MIN_SIN:
			p.ang = 2.1
		keep.append(p)
	if arms:
		keep.append({"type": "arm_grasper", "t": 0.72, "ang": 1.1, "size": clampf(0.95 * s, 0.1, 2.2), "level": 1, "tier": 0})
	if wings:
		keep.append({"type": "wing_flap", "t": 0.57, "ang": 1.25, "size": clampf(0.5 * s, 0.1, 2.2), "level": 1, "tier": 0,
			"wing": {"span": 0.75, "breadth": 0.3, "spars": 3, "anchor": "flank", "mode": "forelimb", "fold": "flank", "muscle": 0.15}})
	if tail and rng.randf() < 0.5:
		keep.append({"type": "pua", "t": 0.02, "ang": 0.0, "size": clampf(s, 0.1, 4.0), "len": clampf(0.6 * s, 0.1, 5.0), "level": 1, "tier": 0})
	g.parts = keep
	g.name = "body %d" % seed_value
	var meta := {"seed": seed_value, "size": snappedf(s, 0.001), "pairs": pairs, "leg_f": snappedf(leg_f, 0.001),
		"body_f": snappedf(body_f, 0.001), "neck": neck, "tail": tail, "heavy_head": heavy_head, "lopsided": lopsided, "arms": arms, "wings": wings}
	return {"genome": g, "meta": meta}

# The creator's validator on a genome (studio/genome.gd). Returns {ok, error}.
static func validate(g: Dictionary) -> Dictionary:
	var types: Dictionary = PartsDB.new().by_id
	var r: Dictionary = StudioGenome.parse(g.duplicate(true), types)
	return {"ok": bool(r.ok), "error": str(r.get("error", ""))}

## "Invalid on purpose" (owner decision pending whether these count): reasons a player could not build this body, or it cannot physically stand.
##   cannot_stand   the centre of mass (nodes weighted by r^3) lies more than 10 % of the body length outside the span of the leg attachments
##                  (McGhee and Frank 1968: the projected centre of mass has to fall over the support); a legless body is exempt
##   (the all-legs-on-one-half rule was dropped: two shipped canon creatures have legs on one half)
## Only generated bodies (bank, fresh) are flagged: a shipped creature is valid by definition (two canon creatures, aceitera and hondero, trip the
## centre-of-mass rule, so the rule is a heuristic and not a verdict).
## Returns an Array of reason strings, empty for a valid body.
static func invalid_reasons(g: Dictionary) -> Array:
	var nodes: Array = g.get("nodes", [])
	if nodes.size() < 2:
		return []
	var cum := [0.0]
	for i in range(1, nodes.size()):
		var a := Vector3(float(nodes[i - 1].get("x", 0.0)), float(nodes[i - 1].y), float(nodes[i - 1].z))
		var b := Vector3(float(nodes[i].get("x", 0.0)), float(nodes[i].y), float(nodes[i].z))
		cum.append(float(cum[i - 1]) + (b - a).length())
	var tot := maxf(float(cum[-1]), 1e-6)
	var wsum := 0.0
	var zc := 0.0
	var zmin := INF
	var zmax := -INF
	for nd in nodes:
		var w := pow(maxf(float(nd.r), 0.01), 3.0)
		wsum += w
		zc += w * float(nd.z)
		zmin = minf(zmin, float(nd.z))
		zmax = maxf(zmax, float(nd.z))
	zc /= wsum
	var L := maxf(zmax - zmin, 0.1)
	var lz := []
	var ts := []
	for p in g.get("parts", []):
		if str(p.type) in ["pata", "zanca", "pezuna"]:
			var t := float(p.t) * tot
			var k := 1
			while k < nodes.size() - 1 and float(cum[k]) < t:
				k += 1
			var f := clampf((t - float(cum[k - 1])) / maxf(float(cum[k]) - float(cum[k - 1]), 1e-6), 0.0, 1.0)
			lz.append(lerpf(float(nodes[k - 1].z), float(nodes[k].z), f))
			ts.append(float(p.t))
	var out := []
	if lz.is_empty():
		return out
	if zc < float(lz.min()) - 0.1 * L or zc > float(lz.max()) + 0.1 * L:
		out.append("cannot_stand")
	return out

# One-line description of a body for the tables.
static func describe(g: Dictionary, meta: Dictionary = {}) -> String:
	var legs := 0
	for p in g.parts:
		if str(p.type) in ["pata", "zanca", "pezuna"]:
			legs += 2
	var m: Dictionary = meta
	var tags := []
	for key in ["neck", "tail", "heavy_head", "lopsided", "arms", "wings"]:
		if bool(m.get(key, false)):
			tags.append(key)
	return "%d legs%s" % [legs, ("; " + ", ".join(tags)) if not tags.is_empty() else ""]
