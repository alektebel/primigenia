extends RefCounted
## Owner overrides of the creatures' LOOK, read from `godot/data/looks/overrides.json` and applied over the built-in numbers of
## `mouth_looks.gd`, `part_proportions.gd` and `exemplars.gd` (SPECIES_LOOK). The look tuner (devtools/look_tuner) writes the file; the game and every
## render tool read it, so what the owner saves is what the game shows. LOOK ONLY: the sim never reads this file.
## A missing, empty or `{}` file changes nothing: every accessor returns the caller's built-in value untouched.
##
## File format (all keys optional, only values that differ from the built-in ones are written):
##   {"version": 1,
##    "mouth":     {"<look>": {"<PARAMS key>": value}},          change a look's numbers (looks of mouth_looks.gd LOOKS)
##    "new_looks": {"<name>": {"<PARAMS key>": value}},          looks the owner made (a full set of values over PARAMS)
##    "wears":     {"<creature name>": "<look>"},               which look a creature's skull wears
##    "species":   {"<creature name>": {"<part type>": {"<key>": value}}},   Exemplars.SPECIES_LOOK multipliers
##    "proportions": {"<PartProportions name>": number | [min, max]}}       e.g. "EYE_FRAC": .3, "FIT.oreja.len": [.5, 2.4], "SIZE_CLAMP.cuerno": [.2, 1]
const PATH := "res://data/looks/overrides.json"

static var _data: Dictionary = {}
static var _loaded := false
## Tests and tools: read this file instead (an absolute path, or "none" for no overrides at all).
static var path_override := ""

static func _static_init() -> void:
	var env := OS.get_environment("CPORE_LOOK_OVERRIDES")
	if env != "":
		path_override = env

## Tools and tests: read this file from now on (an absolute path, or "none") and read it again. Call this, do not assign `path_override` from outside
## (a static variable assigned before the script's first function call is re-initialised by that call).
static func use_file(path: String) -> void:
	_loaded = false
	path_override = path
	reload()

static func file_path() -> String:
	return path_override if path_override != "" else PATH

static func data() -> Dictionary:
	if not _loaded:
		reload()
	return _data

static func reload() -> void:
	_loaded = true
	_data = {}
	var p := file_path()
	if p == "none" or not FileAccess.file_exists(p):
		return
	var j := JSON.new()   # not parse_string: a broken file must change nothing, quietly
	if j.parse(FileAccess.get_file_as_string(p)) == OK and j.data is Dictionary:
		_data = j.data

## The look tuner holds the working copy here while the owner drags a slider (nothing is written until "Guardar").
static func set_data(d: Dictionary) -> void:
	_loaded = true
	_data = d

static func mouth(look: String) -> Dictionary:
	var d: Dictionary = data().get("mouth", {})
	return d.get(look, {}) if d.get(look, {}) is Dictionary else {}

static func new_looks() -> Dictionary:
	var d = data().get("new_looks", {})
	return d if d is Dictionary else {}

static func wears(creature_name: String, default: String) -> String:
	var d = data().get("wears", {})
	return str(d.get(creature_name, default)) if d is Dictionary else default

## A species multiplier: override, else the caller's built-in value.
static func species(creature_name: String, type: String, key: String, default: float) -> float:
	var d = data().get("species", {})
	if d is Dictionary and d.has(creature_name) and d[creature_name] is Dictionary:
		var t = d[creature_name].get(type, null)
		if t is Dictionary and t.has(key):
			return float(t[key])
	return default

static func prop(name: String, default: float) -> float:
	var d = data().get("proportions", {})
	if d is Dictionary and d.has(name) and (d[name] is float or d[name] is int):
		return float(d[name])
	return default

static func prop_range(name: String, default: Vector2) -> Vector2:
	var d = data().get("proportions", {})
	if d is Dictionary and d.has(name) and d[name] is Array and d[name].size() == 2:
		return Vector2(float(d[name][0]), float(d[name][1]))
	return default
