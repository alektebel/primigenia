extends RefCounted
## The rule-card deck of the loop lab (`-- --arena=rules`, brief docs/briefs/rule-cards.md, tracker DR-2a). One card per decision rule of
## docs/decisions/register.json, staged through the matrix / gallery / grid loaders the arena already has. The owner marks each card: Y holds, X does not hold,
## N a note. Marks go to user://rule_checks.json and one printed line `RULE_CHECK <rule> <mark>`; `python3 tools/decisions/check.py owner-marks <file>` imports them.
## Pure data and read-only probes: this file starts nothing and never writes to the world. The scene (arena_scene.gd) maps the keys.

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const STATES := ["live", "not_built", "differs"]
const MARKS_PATH := "user://rule_checks.json"

static var marks_path_override := ""
static var deck_path_override := ""
static var register_path_override := ""

var marks := {}                  # rule id -> {mark: "holds" | "no", date, build}
var probe := {}                  # what the current card's probe has seen (see observe)
var probe_name := ""

static func deck_path() -> String:
	return deck_path_override if deck_path_override != "" else MatrixData.repo_dir().path_join("data/rule-cards/cards.json")

static func register_path() -> String:
	return register_path_override if register_path_override != "" else MatrixData.repo_dir().path_join("docs/decisions/register.json")

static func file_path() -> String:
	return marks_path_override if marks_path_override != "" else MARKS_PATH

## {rule id: {text, area, status, decision}} from the register.
static func load_register() -> Dictionary:
	var out := {}
	var v = MatrixData._read_json(register_path())
	if typeof(v) != TYPE_ARRAY:
		return out
	for d in v:
		for r in d.rules:
			out[str(r.id)] = {"text": str(r.text), "area": str(r.area), "status": str(r.status), "decision": str(d.id)}
	return out

## The deck: the cards of data/rule-cards/cards.json that match `filter` ("" all, a decision id `A211`, a rule id `A211.14` or an area `combat`), each with the
## register's `area`. A card whose rule is missing or not active is dropped (the deck test makes that a failure).
static func load_deck(filter := "") -> Array:
	var v = MatrixData._read_json(deck_path())
	var reg := load_register()
	var out: Array = []
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for c in v.get("cards", []):
		var r: Dictionary = reg.get(str(c.rule), {})
		if r.is_empty() or str(r.status) != "active":
			continue
		if filter != "" and filter != str(c.rule) and filter != str(r.decision) and filter != str(r.area):
			continue
		var card: Dictionary = (c as Dictionary).duplicate(true)
		card["area"] = str(r.area)
		out.append(card)
	return out

## Where a card's stage is: {kind: "matrix" | "gallery" | "grid" | "", index, command} given the scene's lists (m_lists) and the grid data.
## `command` is what to run when the stage cannot be shown in the arena (island, fight, song, none).
static func locate(card: Dictionary, lists: Dictionary) -> Dictionary:
	var parts := str(card.get("stage", "none")).split(":")
	match parts[0]:
		"matrix":
			var i := _find(lists.get("matrix", []), parts[1] if parts.size() > 1 else "")
			return {"kind": "matrix" if i >= 0 else "", "index": i, "command": ""}
		"gallery":
			var i := _find(lists.get("gallery", []), "ag_%s" % (parts[1] if parts.size() > 1 else ""))
			return {"kind": "gallery" if i >= 0 else "", "index": i, "command": ""}
		"grid":
			var i := -1
			var g: Array = lists.get("grid", [])
			if parts.size() > 2:
				i = MatrixData.grid_index(g, parts[1], parts[2])
			return {"kind": "grid" if i >= 0 else "", "index": i, "command": ""}
		"fight", "song":
			return {"kind": "", "index": -1, "command": "godot --path godot -- --arena=%s" % parts[0]}
		"island":
			return {"kind": "", "index": -1, "command": "godot --path godot -- --%s" % (parts[1] if parts.size() > 1 else "fast")}
	return {"kind": "", "index": -1, "command": ""}

static func _find(list: Array, id: String) -> int:
	for i in list.size():
		if str(list[i].id) == id:
			return i
	return -1

# --- marks ------------------------------------------------------------------------------------------------------------------------------

func load_marks() -> void:
	marks = {}
	if FileAccess.file_exists(file_path()):
		var v = JSON.parse_string(FileAccess.get_file_as_string(file_path()))
		if typeof(v) == TYPE_DICTIONARY:
			marks = v

## Marks `rule` "holds" or "no". Returns "" or why not (a card whose game differs or is not built cannot hold). Writes the file and prints the line.
func mark(card: Dictionary, value: String) -> String:
	if value == "holds" and str(card.state) != "live":
		return "this card is %s: the game does not do this today, so it cannot hold" % str(card.state).replace("_", " ")
	var sha := MatrixData.build_sha()
	marks[str(card.rule)] = {"mark": value, "date": Time.get_date_string_from_system(), "build": "" if sha == "unknown" else sha}
	var f := FileAccess.open(file_path(), FileAccess.WRITE)
	if f == null:
		return "could not write %s" % file_path()
	f.store_string(JSON.stringify(marks, "\t") + "\n")
	f.close()
	print("RULE_CHECK %s %s" % [str(card.rule), value])
	return ""

func mark_of(card: Dictionary) -> String:
	return str(marks.get(str(card.rule), {}).get("mark", ""))

# --- probes (read-only, from the state dictionary the extension already gives every tick) ------------------------------------------------

func reset_probe(card: Dictionary) -> void:
	probe_name = str(card.get("probe", ""))
	probe = {"seen": {}, "max": 0.0, "walk": 0.0, "run": 0.0, "sprint": 0.0, "last": null, "value": null}

## Called with every tick's state. Nothing here writes anywhere.
func observe(st: Dictionary) -> void:
	match probe_name:
		"pack_size":
			probe["value"] = (st.get("pack", []) as Array).size()
		"loadout_slots":
			probe["value"] = (st.get("loadout", {}).get("slots", []) as Array).size()
		"fo_on":
			var me := _player_fighter(st)
			probe["value"] = ("yes" if bool(me.get("fo_on", false)) else "no") if not me.is_empty() else "no fight"
		"gait_speeds":
			_observe_speeds(st)
		"spit_gap_m":
			_observe_spit(st)

func _player_fighter(st: Dictionary) -> Dictionary:
	for f in st.get("combat", {}).get("fighters", []):
		if int(f.world_id) == 0:
			return f
	return {}

## Metres per second from the player's position between two consecutive ticks, the best seen per gait the C world reports.
func _observe_speeds(st: Dictionary) -> void:
	var ents: Array = st.get("entities", [])
	if ents.is_empty():
		return
	var tick := int(st.get("tick", 0))
	var p := Vector2(float(ents[0].x), float(ents[0].z))
	var last = probe.get("last", null)
	probe["last"] = {"tick": tick, "p": p}
	if last == null or tick != int(last.tick) + 1 or int(st.get("active", -1)) >= 0:
		return
	var v: float = p.distance_to(last.p) / 0.1
	var g := str(st.get("player", {}).get("gait", "run"))
	if probe.has(g):
		probe[g] = maxf(float(probe[g]), v)

## The surface gap (m) a player's lob was thrown from: the distance to the nearest foe at the aim point, less its radius, the largest seen.
func _observe_spit(st: Dictionary) -> void:
	var fighters: Array = st.get("combat", {}).get("fighters", [])
	var projs: Array = st.get("combat", {}).get("projectiles", [])
	var me := -1
	for i in fighters.size():
		if int(fighters[i].world_id) == 0:
			me = i
	if me < 0:
		return
	var seen: Dictionary = probe.seen
	for pr in projs:
		if int(pr.owner) != me or int(pr.kind) < 2:
			continue
		var key := "%d_%.2f_%.2f" % [int(pr.kind), float(pr.x), float(pr.z)]
		if seen.has(key):
			continue
		seen[key] = true
		var aim := Vector2(float(pr.x), float(pr.z))
		var best := -1
		var bd := 1e9
		for j in fighters.size():
			if j == me or int(fighters[j].world_id) < 1:
				continue
			var d := aim.distance_to(Vector2(float(fighters[j].x), float(fighters[j].z)))
			if d < bd:
				bd = d
				best = j
		if best < 0:
			continue
		var ents: Array = st.get("entities", [])
		var wid := int(fighters[best].world_id)
		var rad: float = float(ents[wid].radius_cm) * 0.01 if wid < ents.size() else 0.0
		var from := Vector2(float(fighters[me].x), float(fighters[me].z))
		var gap: float = from.distance_to(Vector2(float(fighters[best].x), float(fighters[best].z))) - rad
		probe["max"] = maxf(float(probe["max"]), gap)
		probe["value"] = float(probe["max"])

## "<what C says now> (expected <x>)" or "" when the card has no probe. `ok` in the second slot: true, false, or null while nothing was seen.
func probe_line(card: Dictionary) -> Array:
	var name := str(card.get("probe", ""))
	if name == "":
		return ["", null]
	var expv = card.get("expect", null)
	var v = probe.get("value", null)
	match name:
		"gait_speeds":
			var e: Array = expv if typeof(expv) == TYPE_ARRAY else [2, 6, 9]
			var w := float(probe.walk)
			var r := float(probe.run)
			var s := float(probe.sprint)
			var txt := "walk %s  run %s  sprint %s m/s   expected %s / %s / %s (hold the gait a second; shown when seen)" % [_f(w), _f(r), _f(s), str(e[0]), str(e[1]), str(e[2])]
			var seen_any := w > 0.0 or r > 0.0 or s > 0.0
			var ok = null
			if seen_any:
				ok = (w == 0.0 or absf(w - float(e[0])) < 0.3) and (r == 0.0 or absf(r - float(e[1])) < 0.4) and (s == 0.0 or absf(s - float(e[2])) < 0.5)
			return [txt, ok]
		"spit_gap_m":
			if v == null:
				return ["no lob thrown yet   expected up to %s m" % str(expv), null]
			return ["farthest lob so far: %s m (approximate)   the rule: up to %s m (walk back to test the limit)" % [_f(float(v)), str(expv)], float(v) <= float(expv) + 1.5]
		_:
			if v == null:
				return ["%s: waiting   expected %s" % [name, str(expv)], null]
			return ["%s: %s   expected %s" % [name, str(v), str(expv)], str(v) == str(expv)]

## Breaks a line at spaces so the panel stays on screen (the arena's font fits about 140 characters of a 1280 px window).
static func wrap_text(text: String, width := 115, indent := "") -> String:
	var lines := PackedStringArray()
	var cur := ""
	for w in text.split(" "):
		if cur != "" and cur.length() + 1 + w.length() > width:
			lines.append(cur)
			cur = indent + w
		else:
			cur = w if cur == "" else cur + " " + w
	lines.append(cur)
	return "\n".join(lines)

static func _f(x: float) -> String:
	return "--" if x <= 0.0 else "%.1f" % x

## The panel of one card: the rule, the state, what to look for, the probe, the mark.
func header(card: Dictionary, i: int, n: int, loc: Dictionary) -> String:
	var out := PackedStringArray()
	var st := str(card.state)
	var tag: String = {"live": "LIVE", "not_built": "NOT BUILT", "differs": "DIFFERS"}.get(st, st.to_upper())
	var m := mark_of(card)
	out.append("RULES %d/%d   %s   [%s]%s" % [i + 1, n, str(card.rule), tag, ("   your mark: %s" % ("HOLDS" if m == "holds" else "DOES NOT HOLD")) if m != "" else ""])
	out.append(wrap_text(str(card.text)))
	match st:
		"not_built":
			out.append(wrap_text("NOT BUILT: %s" % str(card.get("says", "the game does not have this yet")), 115, "    "))
		"differs":
			out.append(wrap_text("THE GAME TODAY: %s" % str(card.get("says", "something else")), 115, "    "))
	if str(card.get("look_for", "")) != "":
		out.append(wrap_text("look for: %s" % str(card.look_for), 115, "    "))
	if str(loc.get("kind", "")) == "" and str(loc.get("command", "")) != "":
		out.append(wrap_text("NOT IN THE ARENA. Open it with: %s   (the scene below is only the last card's)" % str(loc.command), 115, "    "))
	elif str(loc.get("kind", "")) == "" and st == "live":
		out.append("(no stage for this card)")
	var pl := probe_line(card)
	if str(pl[0]) != "":
		out.append(wrap_text("probe %s%s" % [str(pl[0]), "" if pl[1] == null else ("   OK" if pl[1] else "   NOT MATCHING")], 115, "    "))
	out.append("Tab next   Shift+Tab previous   Y holds%s   X does not hold   N note   G other lists   Esc back" % (" (not for this card)" if st != "live" else ""))
	return "\n".join(out)
