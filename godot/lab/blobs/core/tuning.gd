extends RefCounted
## The live numbers. Defaults come from data (tunables + the move table); `over` holds what the owner changed. Everything reads through
## get_f() / move(), so a change shows at once. Picks (F5) save the changes; a pick loads back to the same numbers.

const MOVE_FIELDS := ["windup", "active", "recovery", "reach", "arc", "damage", "cooldown", "stamina", "status_ticks"]
const LAB_FIELDS := ["proj_speed"]
const MOVE_STEP := {"windup": 1.0, "active": 1.0, "recovery": 1.0, "reach": 0.25, "arc": 0.1, "damage": 1.0, "cooldown": 5.0, "stamina": 1.0, "status_ticks": 1.0, "proj_speed": 1.0}

var data                      # data.gd
var over := {}                # key -> value ("global.x", "melee.x", or "move:bite.reach")
var _cache := {}              # move id -> merged row
var rev := 0                  # bumps on every change (the HUD and caches look at it)

func _init(d) -> void:
	data = d

func has_key(key: String) -> bool:
	return data.tunables.has(key) or _is_move_key(key)

func _is_move_key(key: String) -> bool:
	if not key.begins_with("move:"):
		return false
	var p := key.substr(5).split(".")
	return p.size() == 2 and data.moves.has(p[0]) and (p[1] in MOVE_FIELDS or p[1] in LAB_FIELDS)

func default_of(key: String) -> float:
	if data.tunables.has(key):
		return float(data.tunables[key].v)
	if key.begins_with("move:"):
		var p := key.substr(5).split(".")
		var row: Dictionary = data.moves[p[0]]
		if p[1] in LAB_FIELDS:
			return float(row.get("lab", {}).get(p[1], 0.0))
		return float(row.get(p[1], 0.0))
	return 0.0

func get_f(key: String) -> float:
	return float(over[key]) if over.has(key) else default_of(key)

func get_i(key: String) -> int:
	return int(round(get_f(key)))

func range_of(key: String) -> Dictionary:
	if data.tunables.has(key):
		var t: Dictionary = data.tunables[key]
		return {"min": float(t.min), "max": float(t.max), "step": float(t.step)}
	var f := key.get_slice(".", 1)
	return {"min": 0.0, "max": 1000.0, "step": float(MOVE_STEP.get(f, 1.0))}

func note_of(key: String) -> String:
	if data.tunables.has(key):
		return str(data.tunables[key].get("note", ""))
	return "the game's table value (starting value; core/src/combat.c)"

func set_value(key: String, v: float) -> void:
	var r := range_of(key)
	v = clampf(snappedf(v, r.step / 4.0), r.min, r.max)
	if is_equal_approx(v, default_of(key)):
		over.erase(key)
	else:
		over[key] = v
	if key.begins_with("move:"):
		_cache.erase(key.substr(5).get_slice(".", 0))
	rev += 1

func nudge(key: String, dir: int) -> void:
	set_value(key, get_f(key) + float(dir) * range_of(key).step)

func reset_all() -> void:
	over.clear()
	_cache.clear()
	rev += 1

## The merged row of one move with the changes applied (a copy-on-change cache; do not mutate).
func move(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var base: Dictionary = data.moves.get(id, {})
	if base.is_empty():
		return {}
	var row := base.duplicate(true)
	for f in MOVE_FIELDS:
		var k := "move:%s.%s" % [id, f]
		if over.has(k):
			row[f] = over[k]
	if over.has("move:%s.proj_speed" % id):
		if not row.has("lab"):
			row["lab"] = {}
		row.lab["proj_speed"] = over["move:%s.proj_speed" % id]
	_cache[id] = row
	return row

## Keys the owner can pick with [ and ]: the current style's, the shared ones, and the numbers of one move.
func keys_for(style_id: String, move_id: String, extra: Array = []) -> Array:
	var out: Array = []
	for k in data.tunable_order:
		if k.begins_with(style_id + "."):
			out.append(k)
	for pre in extra:                                  # the numbers of the movement modes in use and of the foe brain (stage 2)
		for k in data.tunable_order:
			if k.begins_with(str(pre) + ".") and k not in out:
				out.append(k)
	for k in data.tunable_order:
		if k.begins_with("global."):
			out.append(k)
	if move_id != "" and data.moves.has(move_id):
		for f in MOVE_FIELDS:
			out.append("move:%s.%s" % [move_id, f])
		if data.moves[move_id].get("lab", {}).has("proj_speed"):
			out.append("move:%s.proj_speed" % move_id)
	return out

func fmt(key: String) -> String:
	var v := get_f(key)
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.2f" % v

func pick_dict(style_id: String, kit_id: String, kit: Array) -> Dictionary:
	return {"style": style_id, "kit": kit_id, "slots": kit, "numbers": over.duplicate(), "time": Time.get_datetime_string_from_system(), "version": 1}

func save_pick(dir: String, style_id: String, kit_id: String, kit: Array) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	var path := "%s/%s_%s_%s.json" % [dir, style_id, kit_id, stamp]
	var n := 1
	while FileAccess.file_exists(path):
		path = "%s/%s_%s_%s_%d.json" % [dir, style_id, kit_id, stamp, n]
		n += 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(pick_dict(style_id, kit_id, kit), "\t"))
	return path

## Loads a pick: the numbers replace the current changes. Returns the pick dictionary ({} if unreadable).
func load_pick(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return {}
	over.clear()
	_cache.clear()
	for k in d.get("numbers", {}):
		if has_key(k):
			over[k] = float(d.numbers[k])
	rev += 1
	return d
