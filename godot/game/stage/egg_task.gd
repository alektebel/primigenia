extends RefCounted
## ALPHA-3 (note 154137/154955): what "Get your egg back" wants right now, read from the raider mound in the public state, so the task card can say it in plain
## words and the "!" mark (ui/interact_mark.gd) can sit on the scout that carries the egg and on the dropped egg. Pure functions of the state: the C world
## (stage_nest.c) decides, this only reads. raid_kind: 0 waiting, 1 scout walking to the nest, 2 scout walking home with the egg, 3 done, 4 grazer sortie.

const RAID_HOME := 1
const RAID_RETURN := 2
const RAID_DONE := 3
const EGG_ID := 3300

## The raider mound of the state, or {}.
static func mound(state: Dictionary) -> Dictionary:
	for n in state.get("nests", []):
		if str(n.get("kind", "")) == "raider":
			return n
	return {}

## The live scout carrying the egg (entity index) or -1.
static func carrier(state: Dictionary, n: Dictionary) -> int:
	if int(n.get("raid_kind", 0)) != RAID_RETURN or int(n.get("eggs_held", 0)) <= 0:
		return -1
	var mask := int(n.get("raiders", 0))
	var ents: Array = state.get("entities", [])
	for i in range(1, ents.size()):
		if (mask & (1 << (i - 1))) != 0 and not bool(ents[i].get("dead", false)):
			return i
	return -1

## "" (nothing to say), "wait", "coming", "scout", "dropped" or "mound".
static func phase(state: Dictionary) -> String:
	var n := mound(state)
	if n.is_empty() or str(n.get("state", "alive")) != "alive":
		return ""
	if int(n.get("food_left", 0)) == 1:
		return "dropped"
	if int(n.get("eggs_held", 0)) > 0:
		return "scout" if carrier(state, n) > 0 else "mound"    # no live carrier: the scout reached the mound (or died with it in an older save)
	if int(n.get("raid_kind", 0)) == RAID_HOME:
		return "coming"
	if int(n.get("raid_kind", 0)) == 0:
		return "wait"
	return ""

## The marks of the task: [{key, kind ("scout"|"egg"), id, x, z, dist, in_reach, ...}] in the shape of Interact.items. The egg is something E picks up; the scout only
## says where to go (never in reach, no order).
static func items(state: Dictionary, p: Dictionary, reach: float) -> Array:
	var out: Array = []
	var n := mound(state)
	if n.is_empty() or str(n.get("state", "alive")) != "alive":
		return out
	if int(n.get("food_left", 0)) == 1:
		out.append(_item(p, "egg", -1, float(n.food_x), float(n.food_z), reach))
	var c := carrier(state, n)
	if c > 0:
		var e: Dictionary = state.entities[c]
		out.append(_item(p, "scout", c, float(e.x), float(e.z), 0.0))
	return out

static func _item(p: Dictionary, kind: String, id: int, x: float, z: float, reach: float) -> Dictionary:
	var d := Vector2(float(p.x) - x, float(p.z) - z).length()
	return {"key": kind, "id": EGG_ID if kind == "egg" else id, "kind": kind, "x": x, "z": z, "dist": d, "in_reach": reach > 0.0 and d <= reach,
		"text_key": "act_egg" if kind == "egg" else "mark_scout", "verb": 15, "running": false, "progress": -1.0, "far": true}


## ALPHA-6 (note 154137 "should come to take my egg first, then I go for it"): what the player is told when the raid moves on, as [string key, big]. `big` lines go through
## the moment queue (large italic, with a glyph) so they are seen even with the camera elsewhere; a whisper is one small line for 3.5 s at the bottom. Move: 0 the scout
## starts for the nest, 1 it took the egg, 2 it dropped it, 3 the egg is back, 4 the raiders chase the grazers (EV 35, stage_nest.c).
static func raid_cue(move: int) -> Array:
	match move:
		0: return ["raid_start", true]
		1: return ["raid_taken", true]
		2: return ["raid_dropped", false]
		3: return ["raid_returned", false]
		4: return ["raid_grazers", false]
	return []
