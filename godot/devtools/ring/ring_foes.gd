extends RefCounted
## Fight-ring opponents and setup (docs/briefs/fight-ring.md). Everything here builds a plain C stage setup; nothing touches core/.
##
## Every wild species is the C creature with its own AI. Four scripted kinds are added:
##   dummy    a body that never moves. C: species Corona (timid, never hostile) with the idle bot, so it does not fight back; its profile speed is
##            the C minimum 0.5 m/s and the ring pins it with a logged teleport back to its spot after every tick, so it stays within centimetres.
##            A list of dummies only also sets the debug flag AI_OFF, so it does not even turn on the spot.
##   runner   a Zanco. C already makes a timid creature flee a player that comes within half its sight (13 m) while it is within 40 m of home; the
##            ring is 40 m, so it flees all the time. Its own bot runs the fight.
##   kiter    a puppet (Corona, speed 0.5): after every tick the ring teleports it with a logged debug op so that the gap to
##            the player stays 8..12 m. Outside a fight only; a fight is C's.
##   charger  a Garfio, the aggressive species: C chases the player and starts the fight itself.
##   scout    the Espinodo raider scout of FL2's raider group (hp 45, body 0.7): the foe of the loop lab's fight arena.

const Profile := preload("res://game/stage/profile.gd")

const HALF := 40.0                  ## the plane is 80 x 80 m
const WALL_R := 1.2                 ## the wall of circle obstacles just outside the plane keeps wanderers inside it
const SPECIES_BODY := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const SPECIES_SCALE := [0.8, 0.75, 0.65, 1.0, 0.8, 0.85, 0.6, 0.55]
const SPECIES_NAMES := ["Rondo", "Zanco", "Espinodo", "Garfio", "Acechalunas", "Babosa", "Brujula", "Corona"]
const SCRIPTED := ["dummy", "runner", "kiter", "charger", "scout"]
const BOT_IDLE := 0
const KITE_NEAR := 8.0              ## starting values (test: the kiter test in test_ring.gd measures the gap)
const KITE_FAR := 12.0
const KITE_SPEED := 3.6             ## m/s of the puppet

static func kinds() -> Array:
	var out: Array = SCRIPTED.duplicate()
	out.append_array(SPECIES_NAMES)
	return out

## {species, bot, body, scale, profile, puppet} for a kind name. `puppet` kinds are driven by the ring after every tick.
static func describe(kind: String) -> Dictionary:
	var sp: Array = CporeWorld.species()
	match kind:
		"dummy":
			var p: Dictionary = (sp[0].profile as Dictionary).duplicate()
			p["speed"] = 0.5
			return {"kind": kind, "species": 7, "bot": BOT_IDLE, "body": "rondo", "scale": SPECIES_SCALE[0], "profile": p, "puppet": "pin"}
		"runner":
			return {"kind": kind, "species": 1, "bot": -1, "body": "zanco", "scale": SPECIES_SCALE[1], "profile": sp[1].profile, "puppet": ""}
		"kiter":
			var q: Dictionary = (sp[0].profile as Dictionary).duplicate()
			q["speed"] = 0.5
			return {"kind": kind, "species": 7, "bot": -1, "body": "rondo", "scale": SPECIES_SCALE[0], "profile": q, "puppet": "kiter"}
		"charger":
			return {"kind": kind, "species": 3, "bot": -1, "body": "garfio", "scale": SPECIES_SCALE[3], "profile": sp[3].profile, "puppet": ""}
		"scout":
			var sc: Dictionary = (sp[2].profile as Dictionary).duplicate(true)
			sc["hp"] = 45.0
			var rad := int(sc.get("radius_cm", 0))
			sc["radius_cm"] = maxi(1, roundi((60 if rad == 0 else rad) * 0.7))
			return {"kind": "scout", "species": 2, "bot": -1, "body": "espinodo", "scale": 0.7, "profile": sc, "puppet": ""}
	var i := SPECIES_NAMES.find(kind)
	if i < 0:
		i = 0
	return {"kind": SPECIES_NAMES[i], "species": i, "bot": -1, "body": SPECIES_BODY[i], "scale": SPECIES_SCALE[i], "profile": sp[i].profile, "puppet": ""}

## The wall: circle obstacles just outside the plane, touching each other.
static func wall() -> Array:
	var out: Array = []
	var step := WALL_R * 1.8
	var n := int(ceil(2.0 * (HALF + WALL_R) / step))
	for i in n + 1:
		var t := -HALF - WALL_R + i * step
		out.append({"x": t, "z": HALF + WALL_R, "r": WALL_R, "type": 0})
		out.append({"x": t, "z": -HALF - WALL_R, "r": WALL_R, "type": 0})
		out.append({"x": HALF + WALL_R, "z": t, "r": WALL_R, "type": 0})
		out.append({"x": -HALF - WALL_R, "z": t, "r": WALL_R, "type": 0})
	return out

## Spawn positions on a ring of radius `r` around (0, 0), starting at angle `a0`, for `n` foes; the first one is straight ahead of the player.
static func spots(n: int, r: float, a0 := 0.0) -> Array:
	var out: Array = []
	for i in n:
		var a := a0 + TAU * float(i) / float(maxi(n, 1))
		out.append(Vector2(sin(a), cos(a)) * r)
	return out

## The C setup of a ring: flat terrain, the player at the origin facing +z, the walls and the foes. `foes` = [{kind, x, z}].
## Returns {setup, foes: [describe() + x, z]}.
## `extra` (the loop lab): {family: n siblings of the player's body around the origin, nest: Vector2 of the HOME nest stone}. The siblings take the entity
## ids after the foes. With a family the setup also carries the HOME nest, as FL7's island does.
static func build(player_profile: Dictionary, foes: Array, seed := 7, extra := {}) -> Dictionary:
	var setup: Dictionary = CporeWorld.default_setup(seed)
	setup.terrain = 1
	setup.nest = Vector2.ZERO
	setup.player = player_profile
	setup.obstacles = wall()
	setup.start_clock = 6000          # noon: nocturnal species (Acechalunas) sleep by day, so the clock is the evening instead
	for f in foes:
		if str(f.kind) == "Acechalunas":
			setup.start_clock = 10000     # 20:00: the nocturnal species is awake
	setup.wild = []
	var listed: Array = []
	for f in foes:
		var d: Dictionary = (f as Dictionary).duplicate(true) if bool(f.get("matrix", false)) else describe(str(f.kind))     # the fight matrix hands a resolved foe (devtools/arena/matrix_data.gd)
		d["x"] = float(f.x)
		d["z"] = float(f.z)
		listed.append(d)
		setup.wild.append({"x": d.x, "z": d.z, "home_x": d.x, "home_z": d.z, "species": d.species, "bot": d.bot, "profile": d.profile})
		if bool(f.get("matrix", false)) and foes.size() > 1:
			setup.wild[setup.wild.size() - 1]["group"] = 1       # CR-1: the foes of a matrix scenario are one group in one multi-fighter fight (C: setup.multi)
			setup["multi"] = 1
	var n_family := int(extra.get("family", 0)) + (int(extra.get("kin", 0)) if int(extra.get("family", 0)) >= 3 else 0)   # kin: the 4th, unbonded (C: family index 3)
	if n_family > 0:
		var nest: Vector2 = extra.get("nest", Vector2(-12.0, -10.0))
		setup.nest = nest
		var spots_f := [nest + Vector2(3.0, 4.0), nest + Vector2(7.0, 2.0), nest + Vector2(0.0, 5.0), nest + Vector2(-5.0, 4.0)]     # inside the 11 m of the HOME nest (C rule)
		var fam: Array = []
		for j in n_family:
			fam.append(spots_f[j])
		setup["family"] = fam
		setup["nests"] = [{"kind": 0, "x": nest.x, "z": nest.y, "hp": 0.0, "leader": -1, "members": []}]
	return {"setup": setup, "foes": listed}

## True when every foe is a dummy: the ring then also sets AI_OFF (C flag 2).
static func all_dummies(foes: Array) -> bool:
	if foes.is_empty():
		return false
	for f in foes:
		if str(f.kind) != "dummy":
			return false
	return true

## The kiter puppet: where to put it after this tick so the gap to the player is back inside KITE_NEAR..KITE_FAR. Returns Vector2 or null (stay).
static func kite_step(foe: Vector2, player: Vector2, dt := 0.1) -> Variant:
	var d := foe.distance_to(player)
	var away := (foe - player).normalized() if d > 0.01 else Vector2(0, 1)
	var move := 0.0
	if d < KITE_NEAR:
		move = KITE_SPEED * dt
	elif d > KITE_FAR:
		move = -KITE_SPEED * dt
	if move == 0.0:
		return null
	var to := foe + away * move
	if absf(to.x) > HALF - 1.5 or absf(to.y) > HALF - 1.5:
		# cornered: slide along the wall instead of leaving the plane
		var tangent := Vector2(-away.y, away.x)
		to = foe + tangent * absf(move)
		to.x = clampf(to.x, -HALF + 1.5, HALF - 1.5)
		to.y = clampf(to.y, -HALF + 1.5, HALF - 1.5)
	return to

static func body_path(body: String) -> String:
	return "res://game/data/%s.json" % body

static func load_body(body: String) -> Dictionary:
	return Profile.load_json(body_path(body))
