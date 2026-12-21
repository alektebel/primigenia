extends RefCounted
## The tuner's working copy of the overrides (same shape as godot/data/looks/overrides.json, see creature/look_overrides.gd) and every rule about
## it that needs no screen: effective and built-in values, setting a value (a value equal to the built-in one is dropped), undo and redo,
## the saved copy, file round trip, "new look", and the note of what changed. Pure data: tested headless.
const Over := preload("res://creature/look_overrides.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const PP := preload("res://creature/part_proportions.gd")
const Ex := preload("res://creature/exemplars.gd")
const Schema := preload("res://devtools/look_tuner/look_schema.gd")

var data: Dictionary = {}      ## the working copy
var saved: Dictionary = {}     ## what the file holds now
var undo_stack: Array = []
var redo_stack: Array = []
var saved_version := 1

func _init(file_data := {}) -> void:
	data = file_data.duplicate(true)
	saved = file_data.duplicate(true)
	_sync()

func _sync() -> void:
	Over.set_data(data)

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func save_file(path: String) -> bool:
	prune()
	var out := data.duplicate(true)
	if not out.is_empty():
		out["version"] = saved_version
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(out, "\t", true) + "\n")
	f.close()
	saved = out.duplicate(true)
	saved.erase("version")
	return true

func dirty() -> bool:
	prune()
	return not _same(_plain(data), _plain(saved))

static func _plain(d: Dictionary) -> Dictionary:
	var o := d.duplicate(true)
	o.erase("version")
	return o

static func _same(a, b) -> bool:
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)

# ---------------------------------------------------------------- undo / redo
func commit() -> void:
	prune()
	if not undo_stack.is_empty() and _same(undo_stack.back(), data):
		return
	undo_stack.append(data.duplicate(true))
	redo_stack.clear()

## Call once with the opening state, before the first edit.
func begin() -> void:
	if undo_stack.is_empty():
		undo_stack.append(data.duplicate(true))

func can_undo() -> bool:
	return undo_stack.size() > 1

func can_redo() -> bool:
	return not redo_stack.is_empty()

func undo() -> bool:
	if not can_undo():
		return false
	redo_stack.append(undo_stack.pop_back())
	data = undo_stack.back().duplicate(true)
	_sync()
	return true

func redo() -> bool:
	if not can_redo():
		return false
	undo_stack.append(redo_stack.pop_back())
	data = undo_stack.back().duplicate(true)
	_sync()
	return true

## Compare: show the saved state while a button is held, then come back.
func show_saved() -> Dictionary:
	var keep := data
	data = saved.duplicate(true)
	_sync()
	return keep

func restore(keep: Dictionary) -> void:
	data = keep
	_sync()

# ---------------------------------------------------------------- mouth looks
func is_new_look(look: String) -> bool:
	return Over.new_looks().has(look) and not Looks.LOOKS.has(look)

func mouth_default(look: String, key: String):
	return Looks.builtin(look)[key] if not is_new_look(look) else Over.new_looks()[look].get(key, Looks.PARAMS[key])

func mouth_value(look: String, key: String):
	return Looks.params(look)[key]

func set_mouth(look: String, key: String, v) -> void:
	if Looks.PARAMS[key] is int:
		v = int(roundf(float(v)))
	elif Looks.PARAMS[key] is float:
		v = float(v)
	if is_new_look(look):
		var nl: Dictionary = data["new_looks"]
		nl[look][key] = v
	else:
		if not data.has("mouth"):
			data["mouth"] = {}
		if not data["mouth"].has(look):
			data["mouth"][look] = {}
		data["mouth"][look][key] = v
	_sync()

func reset_mouth(look: String, key: String) -> void:
	if is_new_look(look):
		return
	if data.has("mouth") and data["mouth"].has(look):
		data["mouth"][look].erase(key)
	_sync()

func mouth_edited(look: String, key: String) -> bool:
	return data.has("mouth") and data["mouth"].has(look) and data["mouth"][look].has(key) and not _eq(data["mouth"][look][key], mouth_default(look, key))

## "Guardar como nuevo aspecto": the current mouth numbers of `look` become a look called `new_name`; the old look returns to its built-in numbers.
func save_new_look(look: String, new_name: String, creature_name: String) -> bool:
	new_name = new_name.strip_edges().to_lower().replace(" ", "_")
	if new_name == "" or Looks.LOOKS.has(new_name) or Over.new_looks().has(new_name) or new_name.ends_with("_baboon"):
		return false
	var p := Looks.params(look)
	var full := {}
	for k in Looks.PARAMS:
		full[k] = p[k]
	if not data.has("new_looks"):
		data["new_looks"] = {}
	data["new_looks"][new_name] = full
	if not is_new_look(look) and data.has("mouth"):
		data["mouth"].erase(look)
	if not data.has("wears"):
		data["wears"] = {}
	data["wears"][creature_name] = new_name
	_sync()
	return true

func wears(creature_name: String, fallback: String) -> String:
	return Over.wears(creature_name, fallback)

func set_wears(creature_name: String, look: String, fallback: String) -> void:
	if not data.has("wears"):
		data["wears"] = {}
	if look == fallback:
		data["wears"].erase(creature_name)
	else:
		data["wears"][creature_name] = look
	_sync()

# ---------------------------------------------------------------- species multipliers
static func species_field(type: String, key: String) -> Array:
	for f in Schema.SPECIES_FIELDS:
		if f[0] == type and f[1] == key:
			return f
	return []

func species_default(cname: String, type: String, key: String) -> float:
	var f := species_field(type, key)
	return float(Ex.SPECIES_LOOK.get(cname, {}).get(type, {}).get(key, f[7] if not f.is_empty() else 1.0))

func species_value(cname: String, type: String, key: String) -> float:
	return Over.species(cname, type, key, species_default(cname, type, key))

func set_species(cname: String, type: String, key: String, v: float) -> void:
	if not data.has("species"):
		data["species"] = {}
	if not data["species"].has(cname):
		data["species"][cname] = {}
	if not data["species"][cname].has(type):
		data["species"][cname][type] = {}
	data["species"][cname][type][key] = v
	_sync()

func reset_species(cname: String, type: String, key: String) -> void:
	if data.has("species") and data["species"].has(cname) and data["species"][cname].has(type):
		data["species"][cname][type].erase(key)
	_sync()

func species_edited(cname: String, type: String, key: String) -> bool:
	return not is_equal_approx(species_value(cname, type, key), species_default(cname, type, key))

# ---------------------------------------------------------------- proportion rules
func prop_value(name: String):
	var d = Schema.prop_default(name)
	return Over.prop_range(name, d) if d is Vector2 else Over.prop(name, d)

func set_prop(name: String, v) -> void:
	if not data.has("proportions"):
		data["proportions"] = {}
	data["proportions"][name] = [snappedf(v.x, .0001), snappedf(v.y, .0001)] if v is Vector2 else snappedf(float(v), .0001)
	_sync()

func reset_prop(name: String) -> void:
	if data.has("proportions"):
		data["proportions"].erase(name)
	_sync()

func prop_edited(name: String) -> bool:
	var d = Schema.prop_default(name)
	var v = prop_value(name)
	return not (v.is_equal_approx(d) if d is Vector2 else is_equal_approx(v, d))

# ---------------------------------------------------------------- tidy
static func _eq(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) < 1e-6
	return a == b

## Drop every entry that equals the built-in value, and every empty dictionary: resetting everything leaves {}, which changes nothing.
func prune() -> void:
	if data.has("mouth"):
		for look in data["mouth"].keys():
			for k in data["mouth"][look].keys():
				if not Looks.PARAMS.has(k) or _eq(data["mouth"][look][k], Looks.builtin(look)[k]):
					data["mouth"][look].erase(k)
			if data["mouth"][look].is_empty():
				data["mouth"].erase(look)
	if data.has("species"):
		for who in data["species"].keys():
			for t in data["species"][who].keys():
				for k in data["species"][who][t].keys():
					if _eq(data["species"][who][t][k], species_default(who, t, k)):
						data["species"][who][t].erase(k)
				if data["species"][who][t].is_empty():
					data["species"][who].erase(t)
			if data["species"][who].is_empty():
				data["species"].erase(who)
	if data.has("proportions"):
		for name in data["proportions"].keys():
			var d = Schema.prop_default(name)
			var v = data["proportions"][name]
			var same: bool = (v is Array and d is Vector2 and _eq(v[0], d.x) and _eq(v[1], d.y)) or (not (v is Array) and not (d is Vector2) and _eq(v, d))
			if same:
				data["proportions"].erase(name)
	if data.has("wears"):
		for who in data["wears"].keys():
			if str(data["wears"][who]) == Schema.default_wear(who):
				data["wears"].erase(who)
	for k in ["mouth", "species", "proportions", "wears", "new_looks"]:
		if data.has(k) and data[k].is_empty():
			data.erase(k)
	data.erase("version")

# ---------------------------------------------------------------- the note
func note() -> String:
	prune()
	var out: PackedStringArray = ["Cambios de aspecto respecto a los valores de fábrica (Taller de aspecto)", ""]
	if data.is_empty():
		out.append("Sin cambios.")
		return "\n".join(out) + "\n"
	for look in data.get("mouth", {}):
		out.append("Boca «%s»:" % Schema.LOOK_ES.get(look, look))
		for k in data["mouth"][look]:
			out.append("  - %s: %s -> %s" % [k, _fmt(Looks.builtin(look)[k]), _fmt(data["mouth"][look][k])])
	for look in data.get("new_looks", {}):
		out.append("Aspecto nuevo «%s» (valores completos): %s" % [look, JSON.stringify(data["new_looks"][look])])
	for who in data.get("wears", {}):
		out.append("%s lleva la boca «%s» (antes «%s»)." % [who, data["wears"][who], Schema.default_wear(who)])
	for who in data.get("species", {}):
		for t in data["species"][who]:
			for k in data["species"][who][t]:
				out.append("%s, %s.%s: %s -> %s" % [who, t, k, _fmt(species_default(who, t, k)), _fmt(data["species"][who][t][k])])
	for name in data.get("proportions", {}):
		out.append("Regla de proporción %s (vale para TODAS las criaturas): %s -> %s" % [name, _fmt(Schema.prop_default(name)), _fmt(data["proportions"][name])])
	return "\n".join(out) + "\n"

static func _fmt(v) -> String:
	if v is Vector2:
		return "[%s, %s]" % [_fmt(v.x), _fmt(v.y)]
	if v is Array:
		return "[%s]" % ", ".join(v.map(func(x): return _fmt(x)))
	if v is float:
		return "%.4g" % v
	return str(v)
