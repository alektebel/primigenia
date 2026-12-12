extends RefCounted
## The lab's tables, read from data/: moves (15 from the game + any moves/<id>.json), counters, kits, tunable defaults.
## Pure data; the live numbers are in tuning.gd.

const Registry := preload("res://lab/blobs/core/registry.gd")
const ROOT := "res://lab/blobs/"
const SLOTS := 4

var moves := {}      # id -> row (as in moves.json)
var move_order: Array = []
var counters: Array = []
var kits := {}       # id -> [4 move ids]
var kit_order: Array = []
var tunables := {}   # key -> {v, min, max, step, note}
var tunable_order: Array = []
var experiences := {}   # id -> preset (experiences/<id>.json and the user's saved ones)
var experience_order: Array = []
var scenario_order: Array = []   # the scenario ids (the picker and the next / previous keys): a preset with a "scenario" field, in the order of SCENARIOS
var scenario_exp := {}           # scenario id -> experience id (the default pointer fight is the scenario "pair", its preset is "pair" too; "pointer" is the older one)
var errors: Array = []

func load_all() -> void:
	moves.clear(); move_order.clear(); counters.clear(); kits.clear(); kit_order.clear(); tunables.clear(); tunable_order.clear(); experiences.clear(); experience_order.clear(); scenario_order.clear(); scenario_exp.clear(); errors.clear()
	var m = Registry.read_json(ROOT + "data/moves.json")
	if m == null:
		errors.append("data/moves.json does not parse")
	else:
		for row in m.moves:
			_add_move(row)
	for id in Registry.file_ids(ROOT + "moves", "json"):
		var row = Registry.read_json("%smoves/%s.json" % [ROOT, id])
		if row == null or not row is Dictionary:
			errors.append("moves/%s.json does not parse" % id)
			continue
		row["id"] = id
		_add_move(row)
	load_experiences()
	var c = Registry.read_json(ROOT + "data/counters.json")
	if c != null:
		counters = c.counters
	var k = Registry.read_json(ROOT + "data/kits.json")
	if k != null:
		for id in k.kits:
			_add_kit(id, k.kits[id])
	for id in Registry.file_ids(ROOT + "kits", "json"):
		var arr = Registry.read_json("%skits/%s.json" % [ROOT, id])
		if arr is Array:
			_add_kit(id, arr)
		else:
			errors.append("kits/%s.json is not an array of four move ids" % id)
	for id in Registry.file_ids(ROOT + "data/tunables", "json"):
		var t = Registry.read_json("%sdata/tunables/%s.json" % [ROOT, id])
		if not t is Dictionary:
			errors.append("data/tunables/%s.json does not parse" % id)
			continue
		for key in t:
			if key.begins_with("_"):
				continue
			tunables[key] = t[key]
			tunable_order.append(key)

func _add_move(row: Dictionary) -> void:
	if not moves.has(row.id):
		move_order.append(row.id)
	moves[row.id] = row

func _add_kit(id: String, arr: Array) -> void:
	var slots: Array = []
	for i in SLOTS:
		slots.append(str(arr[i]) if i < arr.size() else "")
	if id not in kit_order:
		kit_order.append(id)
	kits[id] = slots

const SCENARIOS := ["loop", "duel", "pair", "swarm", "pack", "nest", "hunt", "ambush", "titan", "titan_pack", "titan_flee", "titan_angry"]      # the scenario picker order
const EXP_ORDER := ["duelist", "brawler", "hunter", "pack_leader", "jaws", "pointer"]      # F6 F7 F8 F10 F11 F12, then any other file, then the user's saved ones

## Reads experiences/<id>.json (shipped) and, when `user_dir` is given, the owner's saved ones there. A file starting with "_" is skipped.
func load_experiences(user_dir := "") -> void:
	experiences.clear()
	experience_order.clear()
	var ids: Array = Registry.file_ids(ROOT + "experiences", "json")
	var first: Array = []
	for id in EXP_ORDER:
		if id in ids:
			first.append(id)
	for id in ids:
		if id not in first:
			first.append(id)
	for id in first:
		_add_exp(id, Registry.read_json("%sexperiences/%s.json" % [ROOT, id]), "experiences/%s.json" % id)
	if user_dir != "":
		for id in Registry.file_ids(user_dir, "json"):
			_add_exp(id, Registry.read_json("%s/%s.json" % [user_dir, id]), "user %s.json" % id)
	scenario_order.clear()
	scenario_exp.clear()
	for id in experience_order:
		var sc := str(experiences[id].get("scenario", ""))
		if sc != "" and not experiences[id].has("variant"):        # a variant (titan_angry with friends) shares its scenario id and is not the picker's entry
			scenario_exp[sc] = id
	for sc in SCENARIOS:
		if scenario_exp.has(sc):
			scenario_order.append(sc)

## The experience id behind `id` (an experience id as it is, or a scenario id).
func exp_for(id: String) -> String:
	if experiences.has(id):
		return id
	return str(scenario_exp.get(id, id))

func _add_exp(id: String, e, where: String) -> void:
	if not e is Dictionary or not e.has("style"):
		errors.append("%s does not parse as an experience" % where)
		return
	e["id"] = id
	experiences[id] = e
	if id not in experience_order:
		experience_order.append(id)
	var k = e.get("kit", "")
	if k is Array:                                     # a kit written inside the preset: not in the K cycle
		var slots: Array = []
		for i in SLOTS:
			slots.append(str(k[i]) if i < k.size() else "")
		kits["exp:" + id] = slots
