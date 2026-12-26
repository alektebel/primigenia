extends RefCounted
## Studio document model: every UI action goes through here, so headless tests drive the same code.
## History is a list of canonical JSON snapshots; an edit is a transaction (begin/end), so a drag is ONE undo step.

const Genome := preload("genome.gd")
const PartsDB := preload("parts_db.gd")
const Shape := preload("shape_limits.gd")

signal changed(live: bool)       # document changed (live=true while a transaction is open)
signal selection_changed
signal history_changed
signal message(text: String)

const MAX_HISTORY := 100
const MAX_NODES_EDIT := 14   # same cap as the web studio's end-of-spine growth
## A261: with a line set (the alpha's nest) every handle of the body stops where the creature would stop working, measured from the line's first body
## (shape_limits.gd). Legs are then fixed but for their length. Without one (the creator of the start screen) the handles are free.

var parts_db: RefCounted
var doc: Dictionary = {}
var selected := -1
var mode := "build"          # build | paint | test
var playing := false
var _hist: Array = []
var _fut: Array = []
var _depth := 0
var _tx_start := ""
var _pull_rest: Array = []
var dirty := false
## ED-2 budget: the studio sets this to a Callable(doc) -> bool, true when that body costs more DNA than there is. Every path that can add
## cost (add_part, add_vertebra, a spine end drag) asks it first and refuses; `last_refusal` says why in numbers for the UI line.
var budget_check: Callable = Callable()
var cost_fn: Callable = Callable()          # (doc) -> int, the cost of a whole body (shown in the refusal line)
var last_refusal := {}
var selected_region := -1             # index into doc.regions (UI state, not in the history)

const STARTER_SEEDS := {"e_first": "Starter E", "hatchling": "Hatchling", "a_grazer": "Starter A", "b_runner": "Starter B", "c_sprawler": "Starter C", "d_knuckle": "Starter D"}
const SEEDS := {
	"Hatchling": {"name": "Hatchling", "nodes": [{"y": 0.256, "z": -0.544, "r": 0.03}, {"y": 0.272, "z": -0.396, "r": 0.033}, {"y": 0.296, "z": -0.247, "r": 0.066}, {"y": 0.32, "z": -0.099, "r": 0.115}, {"y": 0.328, "z": 0.066, "r": 0.135}, {"y": 0.344, "z": 0.215, "r": 0.107}, {"y": 0.4, "z": 0.33, "r": 0.11}, {"y": 0.44, "z": 0.446, "r": 0.134}],
		"parts": [{"type": "pico", "t": 1, "ang": 0, "size": 0.3}, {"type": "ojo", "t": 0.9, "ang": 0.95, "size": 0.314}, {"type": "pata", "t": 0.44, "ang": 2.1, "w": 0.05, "k": [0.05, -0.091, 0.066], "f": [0.066, -0.223, -0.008]}, {"type": "pata", "t": 0.7, "ang": 2.1, "w": 0.05, "k": [0.041, -0.115, -0.05], "f": [0.058, -0.239, 0.008]}],
		"skin": {"pat": 1, "cA": "#b0553a", "cB": "#2a1414", "cC": "#e6cfa0", "wet": 0.4, "scale": 4}},
	"Merodeador": {"name": "Merodeador", "nodes": [{"y": 1.6, "z": -3.3, "r": .06}, {"y": 1.7, "z": -2.4, "r": .2}, {"y": 1.85, "z": -1.5, "r": .4}, {"y": 2.0, "z": -.6, "r": .7}, {"y": 2.05, "z": .4, "r": .78}, {"y": 2.15, "z": 1.3, "r": .62}, {"y": 2.5, "z": 2.0, "r": .46}, {"y": 2.75, "z": 2.7, "r": .56}],
		"parts": [{"type": "fauces", "t": 1, "ang": 0, "size": 1.15}, {"type": "ojo", "t": .9, "ang": .95, "size": 1}, {"type": "cuerno", "t": .87, "ang": .4, "size": 1, "len": .9, "curve": .6}, {"type": "pata", "t": .44, "ang": 2.1, "w": .23, "k": [.3, -.55, .4], "f": [.4, -1.35, -.05]}, {"type": "pata", "t": .7, "ang": 2.1, "w": .2, "k": [.25, -.7, -.3], "f": [.35, -1.45, .05]}, {"type": "pua", "t": .5, "ang": 0, "size": 1, "len": .5}, {"type": "pua", "t": .58, "ang": 0, "size": 1, "len": .6}, {"type": "pua", "t": .66, "ang": 0, "size": 1, "len": .5}],
		"skin": {"pat": 1, "cA": "#9a3b28", "cB": "#2a1414", "cC": "#e6cfa0", "wet": .3, "scale": 7}},
	"Zancuda": {"name": "Zancuda", "nodes": [{"y": 2.8, "z": -1.9, "r": .08}, {"y": 2.9, "z": -1.1, "r": .35}, {"y": 2.9, "z": -.2, "r": .72}, {"y": 3.0, "z": .6, "r": .6}, {"y": 3.6, "z": 1.1, "r": .3}, {"y": 4.4, "z": 1.25, "r": .24}, {"y": 5.1, "z": 1.5, "r": .26}, {"y": 5.35, "z": 2.0, "r": .36}],
		"parts": [{"type": "pico", "t": 1, "ang": 0, "size": 1}, {"type": "ojo", "t": .92, "ang": 1.1, "size": 1.25}, {"type": "zanca", "t": .4, "ang": 2.2, "w": .14, "k": [.1, -1.05, .45], "f": [.18, -2.2, .05]}, {"type": "aleta", "t": .42, "ang": 0, "size": 1.3}, {"type": "antena", "t": .9, "ang": .35, "size": 1, "len": .9}, {"type": "cresta", "t": .93, "ang": 0, "size": .9}],
		"skin": {"pat": 3, "cA": "#3d5fa8", "cB": "#8a4fb0", "cC": "#f0e6c8", "wet": .45, "scale": 9}},
	"Babosa": {"name": "Babosa", "nodes": [{"y": .5, "z": -2, "r": .15}, {"y": .6, "z": -1.1, "r": .5}, {"y": .7, "z": -.1, "r": .72}, {"y": .8, "z": .9, "r": .66}, {"y": 1.2, "z": 1.6, "r": .5}, {"y": 1.5, "z": 2.1, "r": .5}],
		"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 1.2}, {"type": "tallo", "t": .88, "ang": .5, "size": 1.2, "len": .8}, {"type": "maza", "t": 0, "ang": 0, "size": .9}, {"type": "placa", "t": .4, "ang": 0, "size": 1}, {"type": "placa", "t": .55, "ang": 0, "size": 1.1}],
		"skin": {"pat": 2, "cA": "#5d8a3a", "cB": "#203818", "cC": "#e9e2a8", "wet": .7, "scale": 11}},
	# starter candidates (docs/evidence/godot/starter), copied from game/data/starters/*.json (a test checks they match)
	"Starter A": {"name": "Starter A", "nodes": [{"y": 0.52, "z": -0.51, "r": 0.03}, {"y": 0.54, "z": -0.374, "r": 0.044}, {"y": 0.57, "z": -0.221, "r": 0.088}, {"y": 0.6, "z": -0.043, "r": 0.129}, {"y": 0.62, "z": 0.136, "r": 0.136}, {"y": 0.64, "z": 0.297, "r": 0.109}, {"y": 0.7, "z": 0.425, "r": 0.078}, {"y": 0.72, "z": 0.544, "r": 0.095}],
		"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 0.3}, {"type": "ojo", "t": 0.9, "ang": 0.95, "size": 0.3}, {"type": "oreja", "t": 0.86, "ang": 0.45, "size": 0.11}, {"type": "cuerno", "t": 0.92, "ang": 0.55, "size": 0.25, "len": 0.12, "curve": 0.5}, {"type": "pezuna", "t": 0.36, "ang": 2.1, "w": 0.07, "k": [0.07, -0.22, 0.119], "f": [0.09, -0.49, -0.009]}, {"type": "pezuna", "t": 0.68, "ang": 2.1, "w": 0.07, "k": [0.06, -0.27, -0.102], "f": [0.08, -0.55, 0.009]}, {"type": "cresta", "t": 0.78, "ang": 0, "size": 0.12}],
		"skin": {"pat": 1, "cA": "#7a5a3a", "cB": "#3a2a1e", "cC": "#d2bf98", "wet": 0.12, "scale": 6}},
	"Starter B": {"name": "Starter B", "nodes": [{"y": 0.58, "z": -0.7, "r": 0.03}, {"y": 0.6, "z": -0.52, "r": 0.046}, {"y": 0.63, "z": -0.32, "r": 0.092}, {"y": 0.66, "z": -0.1, "r": 0.12}, {"y": 0.68, "z": 0.12, "r": 0.115}, {"y": 0.72, "z": 0.3, "r": 0.087}, {"y": 0.88, "z": 0.44, "r": 0.06}, {"y": 0.98, "z": 0.58, "r": 0.087}],
		"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 0.2}, {"type": "ojo", "t": 0.9, "ang": 1.0, "size": 0.26}, {"type": "oreja", "t": 0.88, "ang": 0.5, "size": 0.14}, {"type": "pezuna", "t": 0.36, "ang": 2.1, "w": 0.05, "k": [0.05, -0.28, 0.14], "f": [0.07, -0.58, -0.02]}, {"type": "pezuna", "t": 0.62, "ang": 2.1, "w": 0.05, "k": [0.05, -0.3, -0.12], "f": [0.07, -0.62, 0.02]}, {"type": "cresta", "t": 0.8, "ang": 0, "size": 0.1}],
		"skin": {"pat": 2, "cA": "#b98f5a", "cB": "#5a4026", "cC": "#eadfc4", "wet": 0.08, "scale": 8}},
	"Starter C": {"name": "Starter C", "nodes": [{"y": 0.26, "z": -0.55, "r": 0.03}, {"y": 0.3, "z": -0.4, "r": 0.056}, {"y": 0.34, "z": -0.22, "r": 0.105}, {"y": 0.36, "z": -0.02, "r": 0.136}, {"y": 0.36, "z": 0.18, "r": 0.136}, {"y": 0.36, "z": 0.34, "r": 0.105}, {"y": 0.36, "z": 0.48, "r": 0.074}, {"y": 0.36, "z": 0.62, "r": 0.081}],
		"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 0.3}, {"type": "ojo", "t": 0.88, "ang": 1.0, "size": 0.28}, {"type": "pata", "t": 0.38, "ang": 2.1, "w": 0.06, "k": [0.1, -0.13, 0.1], "f": [0.17, -0.36, -0.02]}, {"type": "pata", "t": 0.7, "ang": 2.1, "w": 0.06, "k": [0.1, -0.13, -0.08], "f": [0.17, -0.36, 0.02]}, {"type": "placa", "t": 0.38, "ang": 0, "size": 0.17}, {"type": "placa", "t": 0.56, "ang": 0, "size": 0.17}, {"type": "pua", "t": 0.3, "ang": 0.5, "size": 0.2, "len": 0.1}],
		"skin": {"pat": 3, "cA": "#5f6650", "cB": "#2c3024", "cC": "#b9b08a", "wet": 0.2, "scale": 9}},
	"Starter D": {"name": "Starter D", "nodes": [{"y": 0.52, "z": -0.425, "r": 0.03}, {"y": 0.54, "z": -0.306, "r": 0.058}, {"y": 0.58, "z": -0.17, "r": 0.108}, {"y": 0.64, "z": -0.017, "r": 0.137}, {"y": 0.72, "z": 0.145, "r": 0.151}, {"y": 0.8, "z": 0.289, "r": 0.13}, {"y": 0.84, "z": 0.408, "r": 0.086}, {"y": 0.84, "z": 0.51, "r": 0.101}],
		"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 0.3}, {"type": "ojo", "t": 0.9, "ang": 0.95, "size": 0.3}, {"type": "pata", "t": 0.3, "ang": 2.1, "w": 0.065, "k": [0.07, -0.18, 0.119], "f": [0.09, -0.4, -0.017]}, {"type": "pata", "t": 0.66, "ang": 2.1, "w": 0.065, "k": [0.07, -0.3, -0.043], "f": [0.09, -0.63, 0.043]}, {"type": "arm_grasper", "t": 0.62, "ang": 1.15, "size": 0.4}, {"type": "cresta", "t": 0.86, "ang": 0, "size": 0.14}],
		"skin": {"pat": 0, "cA": "#453a31", "cB": "#2b241f", "cC": "#7d6a57", "wet": 0.1, "scale": 5}},
}
const PALETTES := [["#9a3b28", "#2a1414", "#e6cfa0"], ["#2f8a5a", "#12382c", "#e9e2a8"], ["#3d5fa8", "#8a4fb0", "#f0e6c8"], ["#c9892b", "#4a2a12", "#f3e3b8"], ["#6c7440", "#2f3320", "#d8cfa6"], ["#22313f", "#d9a441", "#c8d2d8"], ["#b84a6a", "#3a1830", "#f2d9c9"]]
const REGION_DEFAULTS := {"schema": "cpore.growth/1", "family": "horns", "seed": 17, "count": 7, "length": 1.0, "curve": .45, "branches": 1,
	"surface": "torso", "position": .6, "coverage": .4, "angle": .55, "mirror": true}
const MAX_REGIONS := 64
const PATTERNS := ["liso", "rayas", "manchas", "veteado"]

func _init(db: RefCounted = null) -> void:
	parts_db = db if db else PartsDB.new()
	new_from_seed("Merodeador", false)

static func seed_doc(seed_name: String) -> Dictionary:
	# FL1 keeps one source for the new genome (the other seeds predate it).
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json")) if seed_name == "Starter E" else SEEDS[seed_name].duplicate(true)
	d["schema"] = Genome.SCHEMA
	d["regions"] = []
	for part in d.parts:
		part["level"] = 1
		part["tier"] = 0
	return d

## Canonical text of a document (ints and floats are not distinguished, as in JSON itself).
static func snapshot_of(d: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(d)), "", true)

func snapshot() -> String:
	return snapshot_of(doc)

# ---------------------------------------------------------------- history
func begin() -> void:
	if _depth == 0:
		_tx_start = snapshot()
		_pull_rest = []
		_press = {}
	_depth += 1

func end() -> void:
	if _depth == 0:                        # the edit was cancelled or undone while the hand still held it
		return
	_depth -= 1
	if _depth > 0:
		return
	_depth = 0
	var now := snapshot()
	if now == _tx_start:
		return
	_hist.append(_tx_start)   # state before the edit
	if _hist.size() > MAX_HISTORY:
		_hist.pop_front()
	_fut.clear()
	dirty = true
	history_changed.emit()
	changed.emit(false)

## Abort an open transaction (Escape during a drag), restoring the starting state.
func cancel() -> void:
	if _depth == 0:
		return
	_depth = 0
	doc = JSON.parse_string(_tx_start)
	_clamp_selection()
	changed.emit(false)

# ---------------------------------------------------------------- the line's limits
var _shape: RefCounted = null
var _loose: RefCounted = null             # a body that is not the first one reshaped (dev tools, an old save): it is its own reference
var _read_key := ""
var _read := {}
var _press := {}                          # {what, doc, shape}: the body at the press, for the gestures that are computed from there
var max_nodes := MAX_NODES_EDIT
var chain_lo := CHAIN_LO
var hips := Callable()                    # () -> the vertebrae the legs hang from, when shape_limits.gd knows better than the parts' t, which is stale while the spine grows
var grown := [0, 0]                       # bend_end: vertebrae kept and generated (shape_limits.gd follows them)

func set_line(first_body: Dictionary) -> void:
	_shape = null if first_body.is_empty() else Shape.new(first_body, get_script().new(parts_db))
	_loose = null
	_read_key = ""

func limited() -> bool:
	return _shape != null

func _held() -> RefCounted:
	return _loose if _loose != null else _shape

## The controls of the body now (shape_limits.gd read). Nothing is ever clamped here: a body beyond the limits stays as it is until a handle moves.
func shape() -> Dictionary:
	var key := JSON.stringify([doc.nodes, doc.parts.filter(func(p): return parts_db.is_leg(p.type)).map(func(p): return p.f)])
	if key != _read_key:
		var s: Dictionary = _shape.read(doc)
		if not s.is_empty():
			_loose = null
		else:
			s = _loose.read(doc) if _loose != null else {}
			if s.is_empty():
				_loose = Shape.new(doc, _shape.rig)
				s = _loose.rest()
		_read_key = key
		_read = s
	return _read

func _reshape(from_doc: Dictionary, from: Dictionary, to: Dictionary) -> void:
	if from_doc != doc:
		doc = from_doc.duplicate(true)
	if to != from:
		_held().write(doc, from, to)
	_touch()

func _at_press(what: String) -> Dictionary:
	if _press.get("what", "") != what:
		_press = {"what": what, "doc": doc.duplicate(true), "shape": shape()}
	return _press

func _coord(address: float, s: Dictionary) -> float:
	return Shape._lerp_at(_held().spine(s).at, address)

## The legs' length: `dy` metres longer than the first body's, all of them together. The hips rise, the knees with them.
func set_leg_length(dy: float) -> void:
	if not limited():
		return
	begin()
	var s := shape()
	_reshape(doc, s, _held().leg_length(s, dy))
	end()

func _fixed_leg(i: int) -> bool:
	return limited() and i >= 0 and i < doc["parts"].size() and parts_db.walks(doc["parts"][i]["type"])

func can_undo() -> bool:
	return _hist.size() > 0

func can_redo() -> bool:
	return _fut.size() > 0

func undo() -> bool:
	cancel()
	if _hist.is_empty():
		return false
	_fut.append(snapshot())
	doc = JSON.parse_string(_hist.pop_back())
	_after_restore()
	return true

func redo() -> bool:
	cancel()
	if _fut.is_empty():
		return false
	_hist.append(snapshot())
	doc = JSON.parse_string(_fut.pop_back())
	_after_restore()
	return true

func _after_restore() -> void:
	dirty = true
	_clamp_selection()
	history_changed.emit()
	changed.emit(false)

func _clamp_selection() -> void:
	if selected >= doc["parts"].size():
		selected = -1
		selection_changed.emit()

func clear_history() -> void:
	_hist.clear()
	_fut.clear()
	history_changed.emit()

func _touch() -> void:
	changed.emit(_depth > 0)

# ---------------------------------------------------------------- document
func new_from_seed(seed_name: String, record := true) -> void:
	_replace(seed_doc(seed_name), record)

func _replace(d: Dictionary, record: bool) -> void:
	begin()
	doc = d
	selected = -1
	selected_region = 0 if d.get("regions", []).size() > 0 else -1
	selection_changed.emit()
	end()
	if not record:
		clear_history()
		dirty = false
		changed.emit(false)

## Import any /1../4 document through the validator. Returns {ok, error, warnings}.
func import_doc(input) -> Dictionary:
	var res := Genome.parse(input, parts_db.by_id)
	if res["ok"]:
		_replace(res["genome"], true)
	return res

func get_doc() -> Dictionary:
	return doc.duplicate(true)

func validate() -> Dictionary:
	return Genome.validate(doc, parts_db.by_id)

func to_json() -> String:
	return JSON.stringify(doc, " ", true)

## The display name. The species a creature belongs to stays in `species` (look only: which skull it wears), and goes away if the old name comes back.
## Only a name every reader of the genome takes is kept: with a "<" in it the view refused each later change of the body, and past 79 bytes the core refused the evolution.
const LEG_REACH := 20.0
const NAME_BYTES := 79               # core/src/stage_genome.c text(): CpLineageForm.name[80], measured on the JSON text
static func clean_name(n: String) -> String:
	var out := ""
	for c in n:
		if c != "<" and c != ">" and c.unicode_at(0) >= 32:
			out += c
	while JSON.stringify(out).to_utf8_buffer().size() - 2 > NAME_BYTES:
		out = out.left(-1)
	return out

func set_name_(n: String) -> void:
	begin()
	var kind := str(doc.get("species", doc.get("name", "")))
	doc["name"] = clean_name(n)
	if kind == "" or kind == doc["name"]:
		doc.erase("species")
	else:
		doc["species"] = kind
	end()

func select(i: int) -> void:
	if i == selected:
		return
	selected = i
	selection_changed.emit()

func set_mode(m: String) -> void:
	mode = m
	if m != "build":
		select(-1)
	if m != "test":
		playing = false
	changed.emit(false)

func set_playing(p: bool) -> void:
	playing = p and mode == "test"
	changed.emit(false)

# ---------------------------------------------------------------- parts
const LEG_MIN_SIN := .2
const MID_MIN_SIN := .14

## Web `place` rule: abs(ang), keep legs off the midline and mid parts snapped to it.
func _fit_ang(type: String, ang: float) -> float:
	var a := absf(ang)
	if parts_db.is_lateral(type):
		if absf(sin(a)) < LEG_MIN_SIN:
			a = .2 if a < 1.57 else PI - .2
	elif absf(sin(a)) < MID_MIN_SIN:
		a = 0.0 if cos(a) > 0 else PI
	return a

## Standalone body cost, the same sum as creature.gd stats: part costs plus 5 per vertebra beyond six.
func standalone_cost(d: Dictionary) -> int:
	var c := 0
	for p in d["parts"]:
		c += int(parts_db.by_id.get(p["type"], {}).get("dna_cost", 0))
	return c + maxi(0, d["nodes"].size() - 6) * 5

func over_budget(d: Dictionary) -> bool:
	return budget_check.is_valid() and bool(budget_check.call(d))

func _refuse(what: String, d: Dictionary) -> void:
	last_refusal = {"what": what, "cost": int(cost_fn.call(d)) if cost_fn.is_valid() else standalone_cost(d)}

func add_part(type: String, t := -1.0, ang := NAN, params := {}) -> int:
	if not parts_db.has(type) or doc["parts"].size() >= 256 or (limited() and parts_db.walks(type)):
		return -1
	if budget_check.is_valid():
		var cand: Dictionary = doc.duplicate(true)
		cand["parts"].append(parts_db.defaults(type))
		if over_budget(cand):
			_refuse(type, cand)
			return -1
	begin()
	var p: Dictionary = parts_db.defaults(type)
	if t >= 0.0:
		p["t"] = parts_db.eye_snap_t(type, clampf(t, 0.0, 1.0))
	if not is_nan(ang):
		p["ang"] = _fit_ang(type, ang)
	fit_default_size(p)                      # A73: the part starts in proportion to the creature
	for k in params:
		p[k] = params[k]
	doc["parts"].append(p)
	selected = doc["parts"].size() - 1
	selection_changed.emit()
	_touch()
	end()
	return selected

# ---- A73: default part size scales to the creature. A part's `size` 1.0 was drawn for a body whose local spine radius is
# about REF_RADIUS (the Merodeador's torso); the starters and the hatchling are 3 to 6 times thinner, so a fresh part came out huge.
# size = (local radius / REF_RADIUS) ^ SIZE_EXP * category factor, clamped to the genome limits (.1 .. 2.2 here).
# Starting values, checked against the starters' own hand-tuned part sizes (eye .26 at r .12) by tests/test_studio.gd.
const REF_RADIUS := .4
const SIZE_EXP := .85
const CATEGORY_SIZE := {"details": .7, "arms": .9, "fins": 1.0, "weapons": 2.0}      # weapons twice as big, to be seen on a small body (A260.10, amends A73.1); starting value (test_hand spike_seen)

## Local spine radius at t (0 = tail tip, 1 = head), interpolated along the node polyline by arc length.
func local_radius(t: float) -> float:
	var N: Array = doc.get("nodes", [])
	if N.is_empty():
		return REF_RADIUS
	if N.size() == 1:
		return float(N[0]["r"])
	var cum: Array = [0.0]
	for i in range(1, N.size()):
		cum.append(cum[i - 1] + Vector2(N[i]["y"] - N[i - 1]["y"], N[i]["z"] - N[i - 1]["z"]).length())
	var at: float = clampf(t, 0.0, 1.0) * float(cum[N.size() - 1])
	for i in range(1, N.size()):
		if at <= cum[i] or i == N.size() - 1:
			var seg: float = maxf(float(cum[i]) - float(cum[i - 1]), 1e-6)
			return lerpf(float(N[i - 1]["r"]), float(N[i]["r"]), clampf((at - float(cum[i - 1])) / seg, 0.0, 1.0))
	return REF_RADIUS

## Local spine height (editor y) at t, the same interpolation as local_radius.
func local_height(t: float) -> float:
	var N: Array = doc.get("nodes", [])
	if N.is_empty():
		return 1.0
	var f: float = clampf(t, 0.0, 1.0) * float(N.size() - 1)
	var i: int = mini(int(f), N.size() - 2) if N.size() > 1 else 0
	if N.size() == 1:
		return float(N[0]["y"])
	return lerpf(float(N[i]["y"]), float(N[i + 1]["y"]), f - i)

## On a thin place (the end of a tail) a part is drawn at least this share of what the thickest place of the body would give it: a spike there came out a speck,
## and a tail is a good place for spikes. Legs keep the thickness of the place. Starting value (test_hand tail_seen).
const THIN_LEAST := .5
const DRAWN_BY_GIRTH := ["pua", "cuerno", "placa", "cresta"]      # their builders (creature/pua.gd, exemplars.gd horn...) multiply by the thickness of the place once more

func default_scale_at(type: String, t: float) -> float:
	var at := maxf(local_radius(t), .01)
	var k := pow(at / REF_RADIUS, SIZE_EXP)
	if not parts_db.is_leg(type):
		var thick := at
		for n in doc.get("nodes", []):
			thick = maxf(thick, float(n["r"]))
		k = maxf(k, THIN_LEAST * pow(thick / REF_RADIUS, SIZE_EXP) * (thick / at if type in DRAWN_BY_GIRTH else 1.0))
	return clampf(k * float(CATEGORY_SIZE.get(parts_db.by_id[type]["category"], 1.0)), .1, PartsDB.RANGES["size"][1])

## Scale a default part dictionary `p` (from parts_db.defaults) to the creature at its attach point. Legs scale reach (the
## knee and foot vectors) to the hip height and thickness to the radius; every other part scales size (and len).
func fit_default_size(p: Dictionary) -> void:
	var type: String = p["type"]
	var t: float = float(p["t"])
	var k := default_scale_at(type, t)
	if parts_db.is_leg(type):
		var f: Array = p["f"]
		var kn: Array = p["k"]
		var drop: float = maxf(absf(float(f[1])), .1)
		var fac: float = clampf(local_height(t) * .8 / drop, .15, 3.0)
		p["k"] = [kn[0] * fac, kn[1] * fac, kn[2] * fac]
		p["f"] = [f[0] * fac, f[1] * fac, f[2] * fac]
		p["w"] = clampf(float(p["w"]) * k, PartsDB.RANGES["w"][0], PartsDB.RANGES["w"][1])
		return
	if p.has("size"):
		p["size"] = k
	if p.has("len"):
		p["len"] = clampf(float(p["len"]) * k, PartsDB.RANGES["len"][0], PartsDB.RANGES["len"][1])

## While a new part is dragged over the body its attach point changes: keep the proportion in step (inside the open drag transaction).
func refit_part(i: int) -> void:
	if i < 0 or i >= doc["parts"].size():
		return
	_fit_to_place(i)
	_touch()

func _fit_to_place(i: int) -> void:
	var p: Dictionary = parts_db.defaults(doc["parts"][i]["type"])
	p["t"] = doc["parts"][i]["t"]
	fit_default_size(p)
	for key in ["size", "len", "w", "k", "f"]:
		if p.has(key):
			doc["parts"][i][key] = p[key]

func remove_part(i: int) -> bool:
	if i < 0 or i >= doc["parts"].size() or _fixed_leg(i):
		return false
	begin()
	doc["parts"].remove_at(i)
	if selected == i:
		selected = -1
		selection_changed.emit()
	elif selected > i:
		selected -= 1
		selection_changed.emit()
	_touch()
	end()
	return true

## `refit`: a new part also takes the size that fits the place, in the same change (one change per mouse event).
func place_part(i: int, t: float, ang: float, refit := false) -> void:
	if i < 0 or i >= doc["parts"].size():
		return
	begin()
	var p: Dictionary = doc["parts"][i]
	p["t"] = parts_db.eye_snap_t(p["type"], clampf(t, 0.0, 1.0))
	p["ang"] = _fit_ang(p["type"], ang)
	if refit:
		_fit_to_place(i)
	_touch()
	end()

## Leg knee ("k") or foot ("f") position relative to the hip (web joint handles).
func set_leg_joint(i: int, key: String, value: Array) -> void:
	if key != "k" and key != "f" or _fixed_leg(i):
		return
	begin()
	for n in 3:                            # the genome's own limit (genome.gd parts.k/f): a pointer thrown far off the window made a leg no body accepts
		value[n] = clampf(value[n], -LEG_REACH, LEG_REACH) if is_finite(value[n]) else doc["parts"][i][key][n]
	doc["parts"][i][key] = value
	_touch()
	end()

func nudge_part(i: int, dt: float, dang: float) -> void:
	begin()
	var p: Dictionary = doc["parts"][i]
	p["t"] = clampf(p["t"] + dt, 0.0, 1.0)
	p["ang"] = clampf(p["ang"] + dang, 0.0, PI)
	_touch()
	end()

func set_param(i: int, key: String, value: float) -> void:
	if not PartsDB.RANGES.has(key) or _fixed_leg(i):
		return
	begin()
	var p: Dictionary = doc["parts"][i]
	var r: Array = PartsDB.RANGES[key]
	p[key] = clampf(value, r[0], r[1])
	_touch()
	end()

## Wheel scaling of one part (creator direct manipulation). `factor` multiplies the part's size; a leg scales its
## reach (knee and foot vectors) and thickness together. Clamped to the genome limits. The mirrored pair is one genome
## entry, so both sides follow. Returns {kind: "size"|"reach", value, at_limit, changed}.
const LEG_REACH_MIN := .15
const LEG_REACH_MAX := 6.0

func scale_part(i: int, factor: float) -> Dictionary:
	if i < 0 or i >= doc["parts"].size():
		return {}
	var p: Dictionary = doc["parts"][i]
	var out := {"kind": "size", "value": 0.0, "at_limit": false, "changed": false}
	if _fixed_leg(i):                      # the wheel over a leg is the legs' length and nothing else (A261.1)
		var was: float = shape().lift
		var long := absf(float(p["f"][1]))
		set_leg_length(was + long * (factor - 1.0))
		var now: float = shape().lift
		return {"kind": "reach", "value": long + now - was, "at_limit": false, "changed": absf(now - was) > 1e-6}
	begin()
	if parts_db.is_leg(p["type"]):
		var r: Array = PartsDB.RANGES["w"]
		var k: Array = p["k"]
		var f: Array = p["f"]
		var reach := Vector3(f[0], f[1], f[2]).length()
		var fac := clampf(reach * factor, LEG_REACH_MIN, LEG_REACH_MAX) / maxf(reach, 1e-6)
		var w := clampf(float(p.get("w", .2)) * fac, r[0], r[1])
		var changed: bool = absf(fac - 1.0) > 1e-6
		if changed:
			p["k"] = [k[0] * fac, k[1] * fac, k[2] * fac]
			p["f"] = [f[0] * fac, f[1] * fac, f[2] * fac]
			p["w"] = w
		out["kind"] = "reach"
		out["value"] = reach * fac
		out["at_limit"] = absf(fac - factor) > 1e-6
		out["changed"] = changed
	elif p.has("size"):
		var r2: Array = PartsDB.RANGES["size"]
		var want: float = float(p["size"]) * factor
		var v := clampf(want, r2[0], r2[1])
		out["changed"] = absf(v - float(p["size"])) > 1e-6
		out["at_limit"] = absf(v - want) > 1e-9
		p["size"] = v
		out["value"] = v
	_touch()
	end()
	return out

## Optional per-part genome keys of the realism round: act (limb actuation), single (-1 / 0 / 1: only that side),
## pupil (auto, round, slit, bar). Absent = default; "auto" / 0 remove the key so old genomes stay byte-identical.
func set_part_key(i: int, key: String, value) -> void:
	set_part_keys([i], key, value)

## Same, for several parts in one undo step (the creator groups identical limbs).
func set_part_keys(idx: Array, key: String, value) -> void:
	if not key in ["act", "single", "pupil"]:
		return
	begin()
	for i in idx:
		_set_part_key(int(i), key, value)
	_touch()
	end()

## The actuator ring of a limb (A24, creator direct manipulation). Four choices, each tied to the body skeleton the
## realism layer derives (`creature_bio.gd`): muscle on bone (endo), muscle in an exoskeleton (exo), hydraulic (exo),
## hydrostat (endo or hydro). `bio` is `creature.bio`. Returns [{id, act, skels, allowed, current}]; a choice is
## allowed when some skeleton the body can take (`skel_cands`, or the current one) carries it.
const RING := [["muscle", "muscle", ["endo"]], ["hydraulic", "hydraulic", ["exo"]], ["exo", "muscle", ["exo"]], ["hydrostat", "hydrostat", ["endo", "hydro"]]]

func actuation_options(bio: Dictionary, i: int) -> Array:
	var out := []
	if bio.is_empty() or not bio["limbs"].has(i):
		return out
	var L: Dictionary = bio["limbs"][i]
	var skel: String = bio["skeleton"]
	var cands: Array = bio["skel_cands"]
	for r in RING:
		var ok := false
		for s in r[2]:
			ok = ok or s == skel or s in cands
		var cur: bool = L["act"] == r[1] and skel in r[2]
		out.append({"id": r[0], "act": r[1], "skels": r[2], "allowed": ok, "current": cur})
	return out

## Apply a ring choice to limb `i` in one undo step. Switches the body skeleton only when the choice needs another one.
func set_limb_actuation(bio: Dictionary, i: int, id: String) -> bool:
	for o in actuation_options(bio, i):
		if o["id"] != id or not o["allowed"]:
			continue
		var skel: String = bio["skeleton"]
		var cands: Array = bio["skel_cands"]
		begin()
		if not skel in o["skels"]:
			for s in o["skels"]:
				if s in cands:
					set_skin("sk", s)
					break
		_set_part_key(i, "act", o["act"])
		_touch()
		end()
		return true
	return false

func _set_part_key(i: int, key: String, value) -> void:
	if i < 0 or i >= doc["parts"].size():
		return
	var p: Dictionary = doc["parts"][i]
	if value == null or (typeof(value) == TYPE_STRING and value == "auto") or (key == "single" and int(value) == 0):
		p.erase(key)
	else:
		p[key] = int(value) if key == "single" else str(value)

# ---------------------------------------------------------------- spine
## ED-2 chain invariant (numbers, enforced in `_close_chain`, called at the end of every spine edit):
##   every segment between neighbouring vertebra centres is CHAIN_LO .. CHAIN_HI times the body's own segment length `s`
##   (s = the median segment length of the chain), so no gap wider than 1.5 s, no doubled vertebrae closer than .5 s, at any length, thickness
##   and bend, and the chain never folds back on itself (no inverted segment: neighbouring segments turn less than CHAIN_TURN_COS).
## Editor starting values for ED-2. Positive longitudinal projection makes
## self intersection impossible even when many consecutive joints turn.
const Column := preload("vertebrae.gd")
const MAX_SLOPE := 76.0 * PI / 180.0
const MAX_BEND := 48.0 * PI / 180.0
const LEG_BEND := 30.0 * PI / 180.0
const PULL_WIDTH := 1.45
const LEG_WIDTH := 2.0
const CLEARANCE := .1
const CHAIN_LO := .5
const CHAIN_ABS_MIN := .06             # the validator refuses neighbours closer than .05
const CHAIN_HI := 1.5
const CHAIN_TURN_COS := cos(MAX_BEND)

static func point(n: Dictionary) -> Vector2:
	return Vector2(n.z, n.y)

func bend_limit(i: int, count: int) -> float:
	if hips.is_valid():
		return LEG_BEND if i in hips.call() else MAX_BEND
	for part in doc.parts:
		if parts_db.is_leg(part.type) and roundi(part.t * (count - 1)) == i:
			return LEG_BEND
	return MAX_BEND

static func chain_spacing(N: Array) -> float:
	# the body's segment length: the median segment (a property of the chain itself, so the invariant needs no memory of earlier edits)
	if N.size() < 2:
		return .8
	var L := []
	for k in N.size() - 1:
		L.append(Vector2(N[k + 1]["y"] - N[k]["y"], N[k + 1]["z"] - N[k]["z"]).length())
	L.sort()
	return maxf(float(L[L.size() / 2]), .05)

## Violations of the invariant for a node list and its segment length s (`chain_spacing`, the median): [] when the chain is contiguous.
static func chain_violations(N: Array, s: float) -> Array:
	var out := []
	for k in N.size() - 1:
		var v := Vector2(N[k + 1]["y"] - N[k]["y"], N[k + 1]["z"] - N[k]["z"])
		var d := v.length()
		if d < CHAIN_LO * s - 1e-4:
			out.append("segment %d too short (%.3f < %.3f)" % [k, d, CHAIN_LO * s])
		elif d > CHAIN_HI * s + 1e-4:
			out.append("segment %d too long (%.3f > %.3f)" % [k, d, CHAIN_HI * s])
		if k > 0 and d > 1e-6:
			var u := Vector2(N[k]["y"] - N[k - 1]["y"], N[k]["z"] - N[k - 1]["z"])
			if u.length() > 1e-6 and u.normalized().dot(v / d) < CHAIN_TURN_COS - 1e-4:
				out.append("segment %d folds back (turn cos %.2f)" % [k, u.normalized().dot(v / d)])
	return out

## Make the chain contiguous: a segment outside CHAIN_LO..CHAIN_HI of `s` is brought to the nearest bound by sliding everything behind it
## along the segment (a rigid shift: the tail keeps its shape, parts hang on the spine by t and follow).
func _close_chain(tail := false) -> void:
	for pass_i in 8:                 # the median moves a little when a segment is brought in: repeat until the chain meets the invariant
		_close_chain_pass(chain_spacing(doc["nodes"]), tail)
		if chain_violations(doc["nodes"], chain_spacing(doc["nodes"])).is_empty():
			return

func _close_chain_pass(s: float, tail: bool) -> void:
	var nodes: Array = doc.nodes
	var prev := point(nodes[-1 if tail else 0])
	var pos := prev
	var angle := 0.0
	for k in range(1, nodes.size()):
		var j := nodes.size() - 1 - k if tail else k
		var current := point(nodes[j])
		var link := prev - current if tail else current - prev
		var length := clampf(link.length(), maxf(chain_lo * s, CHAIN_ABS_MIN), CHAIN_HI * s)
		var limit := bend_limit(j + 1 if tail else j - 1, nodes.size()) if k > 1 else PI
		angle = clampf(clampf(link.angle(), -MAX_SLOPE, MAX_SLOPE), angle - limit, angle + limit)
		pos += Vector2.from_angle(angle) * (-length if tail else length)
		nodes[j].z = pos.x
		nodes[j].y = pos.y
		prev = current
	_fit_bounds(nodes)

## Translate the entire chain at the floor, never stretch an individual link.
func _fit_bounds(nodes: Array) -> void:
	var dy := 0.0
	var dz := clampf(0, -30 - nodes[0].z, 30 - nodes[-1].z)
	var ceiling := INF
	for n in nodes:
		dy = maxf(dy, n.r + CLEARANCE - n.y)
		ceiling = minf(ceiling, 20 - n.y)
	for n in nodes:
		n.y += minf(dy, ceiling)
		n.z += dz

func move_node(i: int, y: float, z: float) -> int:
	if i == 0 or i == doc.nodes.size() - 1:
		return bend_end(i, y, z)
	pull(i, Vector3(0, y, z))
	return i

## Position based follow, evaluated from the press so event frequency does
## not change the result. The fractional pivot weights both adjacent goals.
func pull(address: float, target: Vector3) -> void:
	begin()
	if limited():
		var press := _at_press("pull %.4f" % address)
		var s: Dictionary = press.shape
		if address > 0 and address < press.doc.nodes.size() - 1:
			_reshape(press.doc, s, _held().back_pull(s, _coord(address, s), target.y - Column.sample(press.doc.nodes, address).y))
		end()
		return
	if _pull_rest.is_empty():
		_pull_rest = doc.nodes.duplicate(true)
	var rest := _pull_rest
	if address <= 0 or address >= rest.size() - 1 or rest.size() != doc.nodes.size():
		end()
		return
	var origin := Column.sample(rest, address)
	var delta := Vector2(target.z - origin.z, target.y - origin.y)
	var pivot := roundi(address)
	var nodes: Array = rest.duplicate(true)
	var center := point(rest[pivot]) + delta
	nodes[pivot].z = center.x
	nodes[pivot].y = center.y
	var angle := 0.0
	var center_angle := 0.0
	for side: int in [1, -1]:
		var pos := center
		for j in range(pivot + side, rest.size() if side > 0 else -1, side):
			var prev: int = j - side
			var link := point(rest[j]) - point(rest[prev])
			var limit := bend_limit(prev, rest.size())
			var width := LEG_WIDTH if limit == LEG_BEND else PULL_WIDTH
			var weight := exp(-.5 * pow((j - address) / width, 2))
			var goal := point(rest[j]) + delta * weight
			var want := clampf(((goal - pos) * side).angle(), -MAX_SLOPE, MAX_SLOPE)
			if prev == pivot and (side == 1 or pivot == rest.size() - 1):
				angle = want
			else:
				angle = clampf(want, angle - limit, angle + limit)
			pos += Vector2.from_angle(angle) * link.length() * side
			nodes[j].z = pos.x
			nodes[j].y = pos.y
			if side == 1 and prev == pivot:
				center_angle = angle
		angle = center_angle
	# Correct the fractional constraint exactly without changing any lengths.
	var error := target - Column.sample(nodes, address)
	for n in nodes:
		n.y += error.y
		n.z += error.z
	_fit_bounds(nodes)
	doc.nodes = nodes
	_touch()
	end()

## Drag of a spine end (neck/head = last node, tail = node 0). A31: the vertebrae never spread. The spacing stays the body's own
## (`natural_spacing`, the mean segment length of the spine when the drag began) and the drag generates new vertebrae one by one at
## that spacing as the pointer goes further out (the last segment stays between 0.5 and 1.5 spacings), and takes them away again
## when it comes back, down to 4 and up to MAX_NODES_EDIT (`end_capped` tells the studio to say "límite"). Inside a drag
## (`begin()` open) every call is computed from the document as it was at the press, so going back and forth is exact; the sideways
## part of the move still leans the two vertebrae behind the end (50 %, 25 %). Returns the index of the end node afterwards.
var end_capped := false

func natural_spacing(N: Array) -> float:
	var sum := 0.0
	for k in N.size() - 1:
		sum += Vector2(N[k + 1]["y"] - N[k]["y"], N[k + 1]["z"] - N[k]["z"]).length()
	return clampf(sum / maxf(float(N.size() - 1), 1.0), .05, 1.2)     # ED-2: the body's own spacing (the .4 floor doubled the starter's)

func bend_end(i: int, y: float, z: float) -> int:
	if i != 0 and doc["nodes"].size() > 0 and i != doc["nodes"].size() - 1 and _depth == 0:
		return i
	var head: bool = i != 0
	if limited():
		begin()
		end_capped = false
		var press := _at_press("head" if head else "tail")
		var at: Dictionary = press.doc.nodes[-1 if head else 0]
		_reshape(press.doc, press.shape, _held().end_drag(press.shape, head, Vector2(z - at.z, y - at.y)))
		end()
		return doc["nodes"].size() - 1 if head else 0
	var was_open := _depth > 0
	begin()
	if was_open:
		doc = JSON.parse_string(_tx_start)       # recompute from the press: stateless in the pointer position
	var N: Array = doc["nodes"]
	var spacing := natural_spacing(N)
	if not head:
		N.reverse()                               # work on the head end; the tail is the same thing mirrored along the chain
	var n0: int = N.size()
	var e_old := Vector2(N[n0 - 1]["y"], N[n0 - 1]["z"])
	var rad: float = N[n0 - 1]["r"]
	var p := Vector2(clampf(y, rad + .1, 20.0), clampf(z, -30.0, 30.0))
	# the anchor: the last original vertebra the pointer is not on top of (pulled in far enough, vertebrae go away; four stay)
	var a: int = n0 - 2
	var axis := (e_old - Vector2(N[n0 - 2].y, N[n0 - 2].z)).normalized()
	while a > 2 and (p - Vector2(N[a].y, N[a].z)).dot(axis) < .5 * spacing:
		a -= 1
	var anchor := Vector2(N[a]["y"], N[a]["z"])
	# sideways lean of the two vertebrae behind the anchor (the bend); the axial part grows or shrinks the chain
	# Retraction stops at four controls instead of growing back through the body.
	var projection := (p - anchor).dot(axis)
	if projection < .5 * spacing:
		p += axis * (.5 * spacing - projection)
	var side := (p - e_old)
	side -= axis * side.dot(axis)
	for step in 2:
		var k: int = a - step
		if k >= 1 and k < n0 - 1 and k < a + 1:
			var w: float = .5 if step == 0 else .25
			var q := Vector2(N[k]["y"], N[k]["z"]) + side * w * (1.0 if k > 0 else 0.0)
			N[k]["y"] = maxf(q.x, float(N[k]["r"]) + .1)
			N[k]["z"] = q.y
	anchor = Vector2(N[a]["y"], N[a]["z"])
	var end_node: Dictionary = N[n0 - 1]
	var r_a: float = N[a]["r"]
	var keep: Array = N.slice(0, a + 1)
	var d := p.distance_to(anchor)
	var segs: int = maxi(1, int(round(d / spacing)))
	end_capped = false
	var room: int = maxi(0, max_nodes - (a + 1) - 1)          # generated vertebrae that still fit besides the end node
	if segs - 1 > room:
		segs = room + 1
		end_capped = true
	var dir := (p - anchor).normalized() if d > .0001 else axis
	var span: float = minf(d, (float(segs) - 1.0 + 1.5) * spacing)     # the last segment is at most 1.5 spacings
	var gen: Array = []
	for k in range(1, segs):
		var f := minf(1, spacing * k / maxf(span, .001))
		var pt := anchor + dir * (spacing * float(k))
		gen.append({"y": maxf(pt.x, 0.0), "z": pt.y, "r": lerpf(r_a, float(end_node["r"]), f)})
	var endp := anchor + dir * span
	end_node["y"] = maxf(endp.x, float(end_node["r"]) + .1)
	end_node["z"] = endp.y
	# ED-2: the vertebrae the drag generates cost DNA: drop them from the far end until the body fits (like the vertebra cap)
	if budget_check.is_valid() and not gen.is_empty():
		var test_doc: Dictionary = doc.duplicate(true)
		while not gen.is_empty():
			test_doc["nodes"] = keep + gen + [end_node]
			if not over_budget(test_doc):
				break
			gen.pop_back()
			end_capped = true
			_refuse("vertebra", test_doc)
	grown = [keep.size(), gen.size()]
	keep.append_array(gen)
	keep.append(end_node)
	if not head:
		keep.reverse()
	doc["nodes"] = keep
	_close_chain(not head)
	_touch()
	end()
	return keep.size() - 1 if head else 0

func set_node_radius(i: int, r: float) -> void:
	begin()
	if limited():
		var s := shape()
		if i < doc["nodes"].size() - 1:        # the head keeps its size
			_reshape(doc, s, _held().thicken(s, _coord(i, s), r / float(doc["nodes"][i]["r"])))
		end()
		return
	doc["nodes"][i]["r"] = clampf(r, .03, 1.7)
	_touch()
	end()

func can_add_vertebra() -> bool:
	return shape().mid < Shape.BOX.mid[1] if limited() else doc["nodes"].size() < 32

func can_remove_vertebra() -> bool:
	return shape().mid > Shape.BOX.mid[0] if limited() else doc["nodes"].size() > 4

## Insert a vertebra after node i (midpoint of segment i..i+1).
func add_vertebra(i: int) -> bool:
	var N: Array = doc["nodes"]
	if not can_add_vertebra() or i < 0 or i >= N.size() - 1:
		return false
	if limited():
		return _trunk(1)
	if budget_check.is_valid():
		var cand: Dictionary = doc.duplicate(true)
		cand["nodes"].append({"y": 0.0, "z": 0.0, "r": .1})
		if over_budget(cand):
			_refuse("vertebra", cand)
			return false
	begin()
	var a: Dictionary = N[i]; var b: Dictionary = N[i + 1]
	# ED-2: a new vertebra adds a segment of the body's own length (halving the segment would crowd the chain: ten adds in one place
	# made segments of a fifth of the body's length); the rest of the chain slides back along the segment to make room.
	var av := Vector2(a["y"], a["z"])
	var bv := Vector2(b["y"], b["z"])
	var seg := bv - av
	var L := seg.length()
	var s := chain_spacing(N)
	var half := maxf(L / 2.0, .8 * s)
	var dir := seg / L if L > 1e-6 else Vector2(1, 0)
	var np := av + dir * half
	var shift := dir * (2.0 * half - L)
	for j in range(i + 1, N.size()):
		N[j]["y"] += shift.x
		N[j]["z"] += shift.y
	N.insert(i + 1, {"y": np.x, "z": np.y, "r": (a["r"] + b["r"]) / 2})
	_close_chain()
	_touch()
	end()
	return true

## The trunk's own vertebra goes in and out at its middle, wherever the pointer was: that is the body that was measured.
func _trunk(by: int) -> bool:
	begin()
	var s := shape()
	_reshape(doc, s, _held().trunk(s, int(s.mid) + by))
	end()
	return true

func remove_vertebra(i: int) -> bool:
	var N: Array = doc["nodes"]
	if not can_remove_vertebra() or i < 0 or i >= N.size():
		return false
	if limited():
		return _trunk(-1)
	begin()
	N.remove_at(i)
	_close_chain()
	_touch()
	end()
	return true

# ---------------------------------------------------------------- paint
func set_skin(key: String, value) -> void:
	begin()
	var s: Dictionary = doc["skin"]
	match key:
		"pat": s[key] = clampi(int(value), 0, 3)
		"wet": s[key] = clampf(value, 0.0, 1.0)
		"scale": s[key] = clampf(value, 3.0, 14.0)
		"cA", "cB", "cC": s[key] = str(value).to_lower()
		"cs", "pc": s[key] = clampf(value, 0.0, 1.0)      # countershading, pattern contrast (realism pilot)
		"ps": s[key] = clampf(value, 0.5, 2.0)            # pattern scale
		"sk": s[key] = str(value) if str(value) in ["auto", "endo", "exo", "hydro"] else "auto"   # body skeleton choice
		"ros": s[key] = clampi(int(value), 0, 1)          # spots become rosettes
	_touch()
	end()

func apply_palette(i: int) -> void:
	begin()
	var p: Array = PALETTES[i]
	doc["skin"]["cA"] = p[0]; doc["skin"]["cB"] = p[1]; doc["skin"]["cC"] = p[2]
	_touch()
	end()

# ---------------------------------------------------------------- growth regions (web growthPanel)
func _next_region_id() -> String:
	var n := 1
	while doc["regions"].any(func(r): return r["id"] == "region-%d" % n):
		n += 1
	return "region-%d" % n

func add_region(duplicate := false) -> int:
	if doc["regions"].size() >= MAX_REGIONS:
		return -1
	begin()
	var r: Dictionary = (doc["regions"][selected_region] if duplicate and selected_region >= 0 else REGION_DEFAULTS).duplicate(true)
	r["id"] = _next_region_id()
	doc["regions"].append(r)
	selected_region = doc["regions"].size() - 1
	selected = -1
	selection_changed.emit()
	_touch()
	end()
	return selected_region

func delete_region() -> void:
	if selected_region < 0 or selected_region >= doc["regions"].size():
		return
	begin()
	doc["regions"].remove_at(selected_region)
	selected_region = mini(selected_region, doc["regions"].size() - 1)
	_touch()
	end()

func set_region(key: String, value) -> void:
	if selected_region < 0 or selected_region >= doc["regions"].size():
		return
	begin()
	var r: Dictionary = doc["regions"][selected_region]
	match key:
		"family", "surface": r[key] = str(value)
		"mirror": r[key] = bool(value)
		"count": r[key] = clampi(int(value), 1, 18)
		"branches": r[key] = clampi(int(value), 0, 3)
		"length": r[key] = clampf(value, .2, 2.4)
		"curve": r[key] = clampf(value, -1.0, 1.0)
		"position", "coverage": r[key] = clampf(value, 0.0, 1.0)
		"angle": r[key] = clampf(value, -PI, PI)
	_touch()
	end()

func vary_region() -> void:
	if selected_region >= 0 and selected_region < doc["regions"].size():
		begin()
		doc["regions"][selected_region]["seed"] = (int(doc["regions"][selected_region]["seed"]) + 1) % 4294967296
		_touch()
		end()

# ---------------------------------------------------------------- random creature (web randomCreature)
static func random_doc(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var names := SEEDS.keys()
	var d := seed_doc(names[seed_value % names.size()])
	d["name"] = "Creature %d" % seed_value
	for n in d["nodes"]:
		n["r"] = clampf(float(n["r"]) * (.8 + rng.randf() * .4), .05, 1.7)
		n["y"] = float(n["y"]) + rng.randf() * .15
	d["skin"]["pat"] = rng.randi() % 4
	return d

func new_random(seed_value := -1) -> void:
	if seed_value < 0:
		seed_value = randi()
	_replace(random_doc(seed_value), true)
