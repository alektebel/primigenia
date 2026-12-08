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
var errors: Array = []

func load_all() -> void:
	moves.clear(); move_order.clear(); counters.clear(); kits.clear(); kit_order.clear(); tunables.clear(); tunable_order.clear(); errors.clear()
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
