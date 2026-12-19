extends RefCounted
## Things the E key acts on in the open world (A238, pointer-calm): surface finds (fossils, bones, stones, old carcasses) and the five meteor shards. One list, built from the
## stage state, serves the E key (stage_ui.gd), the exclamation mark over the object (ui/interact_mark.gd) and its click. The C world decides what an order does; this only
## picks the object and sends the same order the old per-node E handlers sent (verb 16 inspect / pick up, verb 15 eat).
## Reach 2.5 m is the C world's (stage_parts.c cp_stage_parts_order). The mark is noticed from NOTICE m (the old label's radius) and acts only inside REACH.

const Strings := preload("res://ui/strings.gd")
const EggTask := preload("res://game/stage/egg_task.gd")

const REACH := 2.5                    # m: C refuses an inspect or a pick-up from further away
const NOTICE := 8.0                   # m: the mark shows (dimmed past REACH) inside this
const INSPECT_TICKS := 20             # stage_parts.c: an inspect takes 20 ticks standing still
const V_EAT := 15
const V_INSPECT := 16

## Every object E could act on now: {key, id, kind ("part"|"stone"|"shard"), x, z, dist, in_reach, text (the action without "E: "), verb, running, progress (0..1, -1 when not running)}.
static func items(state: Dictionary) -> Array:
	var out: Array = []
	if state.is_empty() or state.get("entities", []).is_empty():
		return out
	var p: Dictionary = state.entities[0]
	var inspecting := int(state.get("parts", {}).get("inspecting", 0))
	var itick := int(state.get("parts", {}).get("inspect_ticks", 0))
	var nodes: Array = state.get("parts", {}).get("nodes", [])
	var remains: Array = state.get("recipes", {}).get("old_carcasses", [])
	for n in nodes:
		var node: Dictionary = n
		var inspected := bool(node.get("inspected", false))
		var edible := false
		if inspected:
			for old in remains:
				if int(old.id) == int(node.id) and int(old.units) > 0:
					inspected = false
					edible = true
		if inspected:
			continue
		out.append(_item(p, node, "part", V_EAT if edible else V_INSPECT, _part_key(node, edible), inspecting, itick))
	for st in state.get("recipes", {}).get("stones", []):
		if bool(st.get("inspected", int(st.get("units", 0)) <= 0)):
			continue
		out.append(_item(p, st, "stone", V_EAT, "act_stones", inspecting, itick))
	for it in state.get("shards", {}).get("items", []):
		if bool(it.found):
			continue
		out.append(_item(p, it, "shard", V_INSPECT, "act_shard", inspecting, itick))
	# ALPHA-3: the egg task's marks (the scout that carries the egg, the dropped egg): shown from any distance, the egg is E's inside the mound's bite reach.
	var egg_reach := float(p.get("radius_cm", 60)) * 0.01 + 1.5 - 0.15       # stage_nest.c cp_stage_nest_reach: body radius + CP_NEST_REACH, less a hair
	for eg in EggTask.items(state, p, egg_reach):
		if not eg.has("text"):
			eg["text"] = action_name(str(eg.get("text_key", "")))       # every item carries its hover text (the mark reads it)
		out.append(eg)
	return out

static func _part_key(node: Dictionary, edible: bool) -> String:
	var key: String = str(node.get("clue", ""))
	if edible:
		key = "eat_bones"
	elif key == "":
		key = "fossil" if int(node.get("kind", -1)) == 3 else "bones"
	return "act_" + key if Strings.TABLE.has("act_" + key) else "act_bones"

static func _item(p: Dictionary, o: Dictionary, kind: String, verb: int, text_key: String, inspecting: int, itick: int) -> Dictionary:
	var d := Vector2(float(p.x) - float(o.x), float(p.z) - float(o.z)).length()
	var running := kind == "part" and inspecting == int(o.id)
	return {"key": "%s%d" % [kind, int(o.id)], "id": int(o.id), "kind": kind, "x": float(o.x), "z": float(o.z), "dist": d, "in_reach": d <= REACH,
		"text_key": text_key, "text": action_name(text_key), "verb": verb, "running": running,
		"progress": clampf(float(itick) / float(INSPECT_TICKS), 0.0, 1.0) if running else -1.0}

## The line of an action without the key prefix: "E: examine the spined fossil" -> "examine the spined fossil".
static func action_name(text_key: String) -> String:
	var s := Strings.t(text_key)
	return s.substr(3) if s.begins_with("E: ") else s

## Height over the ground (m) at which the mark floats for an item.
static func mark_height(it: Dictionary) -> float:
	return 1.9 if str(it.kind) == "shard" else (1.0 if str(it.kind) == "stone" or str(it.kind) == "egg" else (1.6 if str(it.kind) == "scout" else 1.2))

## The items shown at any distance (and at the screen edge when off screen): the egg task's.
static func far(list: Array) -> Array:
	var out: Array = []
	for it in list:
		if bool(it.get("far", false)):
			out.append(it)
	return out

## Those inside NOTICE, nearest first.
static func noticed(list: Array) -> Array:
	var out: Array = []
	for it in list:
		if float(it.dist) <= NOTICE and str(it.kind) != "scout":
			out.append(it)
	out.sort_custom(func(a, b) -> bool: return float(a.dist) < float(b.dist))
	return out

## The nearest item inside REACH, or {}.
static func in_reach(list: Array) -> Dictionary:
	var best := {}
	for it in list:
		if bool(it.in_reach) and (best.is_empty() or float(it.dist) < float(best.dist)):
			best = it
	return best

## The order for an item: the same input the old E handlers queued. {} for one that is already being inspected (a second E would restart its 20 ticks: C resets inspect_ticks on every order).
static func order_for(it: Dictionary) -> Dictionary:
	if bool(it.running):
		return {}
	return {"verb": int(it.verb), "target": int(it.id)}
