extends RefCounted
## The fight matrix data (docs/briefs/loop-lab-2-matrix.md, plan docs/plans/loop-lab.md 12): the scenarios (data/fight-matrix/scenarios.json), the stand-in
## roles (standins.json) and the C pre-pass report (docs/evidence/fight-matrix/prepass.json), the resolver that turns a scenario into the foes and the body
## the ring session builds (the same arithmetic as apps/fight_matrix.c), and the owner's labels (docs/evidence/fight-matrix/labels.json).
## Pure functions: no scene, so the tests drive them.

const LABELS_FORMAT := "primigenia.fight-matrix.labels/1"
const FELT := ["easy", "fair", "hard", "hopeless"]
const TIER_FELT := {"easy": "easy", "fair": "fair", "hard": "hard", "must_flee": "hopeless"}     # the felt word an intended tier should give
const TIER_NAME := {"easy": "Easy", "fair": "Fair", "hard": "Hard / techy", "must_flee": "Must flee"}

static var labels_path_override := ""       # tests
static var data_dir_override := ""

static func repo_dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

static func data_dir() -> String:
	return data_dir_override if data_dir_override != "" else repo_dir().path_join("data/fight-matrix")

static func prepass_path() -> String:
	return repo_dir().path_join("docs/evidence/fight-matrix/prepass.json")

static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## {ok, error, fight: [], social: [], standins, prepass: {id: row}}
static func load_all() -> Dictionary:
	var sc = _read_json(data_dir().path_join("scenarios.json"))
	var st = _read_json(data_dir().path_join("standins.json"))
	if typeof(sc) != TYPE_DICTIONARY or typeof(st) != TYPE_DICTIONARY:
		return {"ok": false, "error": "no data/fight-matrix/scenarios.json or standins.json (run make fight-matrix-cover)", "fight": [], "social": [], "standins": {}, "prepass": {}}
	var pre := {}
	var pp = _read_json(prepass_path())
	if typeof(pp) == TYPE_DICTIONARY:
		for row in pp.get("fight", []):
			pre[str(row.id)] = row
		for row in pp.get("social", []):
			pre[str(row.id)] = row
	return {"ok": true, "error": "", "fight": sc.fight, "social": sc.social, "standins": st, "prepass": pre}

## Why a scenario is not in the Tab cycle, or "". A scenario that needs C, one the pre-pass dropped, and a gift (no key in the arena yet) are listed, not played.
static func skip_reason(sc: Dictionary, pre: Dictionary) -> String:
	if str(sc.get("needs_c", "")) != "":
		return str(sc.needs_c)
	var row: Dictionary = pre.get(str(sc.id), {})
	if str(row.get("status", "")) == "dropped":
		return "dropped by the pre-pass: %s" % str(row.get("drop_reason", ""))
	if str(sc.get("kind", "")) == "social" and str(sc.axes.get("method", "")) == "gift":
		return "gift has no key in the arena yet: the C pre-pass runs it"
	return ""

## The scenarios the owner cycles through: the fights, then the social ones, in file order.
static func cycle(data: Dictionary) -> Array:
	var out: Array = []
	for kind in ["fight", "social"]:
		for sc in data[kind]:
			if skip_reason(sc, data.prepass) == "":
				out.append(sc)
	return out

static func all_scenarios(data: Dictionary) -> Array:
	var out: Array = []
	out.append_array(data.fight)
	out.append_array(data.social)
	return out

static func is_standin(sc: Dictionary) -> bool:
	return not (sc.get("standins", []) as Array).is_empty()

## "STAND-IN: giant, friend" for the card, or "".
static func standin_text(sc: Dictionary) -> String:
	return "STAND-IN: %s" % ", ".join(PackedStringArray(sc.standins)) if is_standin(sc) else ""

# --- the resolver (the same arithmetic as apps/fight_matrix.c) ------------------------------------------------------------------

static func _apply_parts(p: Dictionary, parts: Dictionary) -> void:
	for k in ["mouth", "charge", "spit", "tail", "guard", "fire"]:
		if parts.has(k):
			p[k] = int(parts[k])
	if parts.has("extra"):
		var ex: Array = (p.get("extra", [0, 0, 0, 0, 0, 0, 0, 0]) as Array).duplicate()
		while ex.size() < 8:
			ex.append(0)
		for idx in parts.extra:
			ex[int(idx) & 7] = int(parts.extra[idx])
		p["extra"] = ex

const BODIES := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"]
const VISUAL_SCALE := [0.8, 0.75, 0.65, 1.0, 0.8, 0.85, 0.6, 0.55]

## One foe of a scenario: {kind, matrix, species, bot, body, scale, profile, puppet, x, z}. `species` is CporeWorld.species().
## A foe names a stand-in role of standins.json (`role`), or carries its own row (`role_row`: the creatures of data/combat-grid/creatures.json).
static func resolve_foe(foe: Dictionary, standins: Dictionary, species: Array) -> Dictionary:
	var role: Dictionary = foe.role_row if foe.has("role_row") else standins.roles[str(foe.role)]
	var sp := int(role.species)
	var p: Dictionary = (species[sp].profile as Dictionary).duplicate(true)
	_apply_parts(p, role.get("parts", {}))
	var size_scale := float(foe.get("size_scale", 1.0))
	var rs := float(role.get("scale", 1.0)) * size_scale
	var e := float(standins.get("size_hp_exponent", 1.5))
	if role.has("hp"):
		p["hp"] = float(role.hp) * pow(size_scale, e)
	else:
		p["hp"] = float(p.hp) * float(role.get("hp_mult", 1.0)) * pow(size_scale, e)
	p["speed"] = float(p.speed) * float(role.get("speed_mult", 1.0))
	var base := int(p.get("radius_cm", 0))
	var r := int(floor(float(60 if base == 0 else base) * rs + 0.5))
	p["radius_cm"] = clampi(r, int(standins.get("radius_min_cm", 40)), int(standins.get("radius_max_cm", 400)))
	return {"kind": str(foe.get("label", role.get("label", role.get("name", "")))), "matrix": true, "role": str(foe.get("role", role.get("id", ""))), "species": sp, "bot": int(role.get("bot", -1)), "body": BODIES[sp],
		"scale": float(VISUAL_SCALE[sp]) * rs, "profile": p, "puppet": "", "x": float(foe.x), "z": float(foe.z), "standin": bool(foe.get("standin", false))}

## The player's body for an attack set: the standins player_body plus the sets up to it, as the profile keys the C world reads.
static func player_profile(standins: Dictionary, attack: String) -> Dictionary:
	var b: Dictionary = standins.player_body
	var p := {"mouth": int(b.mouth), "charge": int(b.charge), "spit": int(b.spit), "tail": int(b.tail), "guard": int(b.guard), "fire": int(b.get("fire", 0)),
		"hp": float(b.hp), "stamina": float(b.stamina), "speed": float(b.speed), "radius_cm": int(b.radius_cm), "extra": [0, 0, 0, 0, 0, 0, 0, 0]}
	_apply_parts(p, b)
	for name in standins.attack_order:
		_apply_parts(p, standins.attack_sets[name].get("add", {}))
		if str(name) == attack:
			break
	return p

## {foes, extra, seed} for ring_session.matrix_start. Social scenarios use the song arena's set-up (the nest, the family, the calm flag).
## A gallery card (CR-0) has two runs: `variant` 0 against the dummy, 1 against a real foe. A grid cell carries its attack row and its creature row.
static func start_of(sc: Dictionary, standins: Dictionary, species: Array, seed: int, variant := 0) -> Dictionary:
	if bool(sc.get("gallery", false)):
		var v: Dictionary = sc.variants[clampi(variant, 0, sc.variants.size() - 1)]
		var foe: Dictionary = {"label": str(v.name), "role_row": v.role_row, "x": 0.0, "z": 14.0, "standin": bool(v.get("standin", false))}
		return {"foes": [resolve_foe(foe, standins, species)], "extra": {"family": 0, "player_profile": attack_profile(sc.atk, standins)}, "seed": seed}
	if str(sc.kind) == "fight":
		var foes: Array = []
		for f in sc.foes:
			foes.append(resolve_foe(f, standins, species))
		var extra := {"family": int(sc.allies.siblings), "player_profile": attack_profile(sc.atk, standins) if sc.has("atk") else player_profile(standins, str(sc.player.attack))}
		if float(sc.player.get("hp_share", 1.0)) < 1.0:
			extra["hp_share"] = float(sc.player.hp_share)
		return {"foes": foes, "extra": extra, "seed": seed}
	var foe: Dictionary = sc.foe
	var f2 := {"kind": str(foe.label), "x": float(foe.x), "z": float(foe.z)}
	var extra2 := {"family": int(sc.family), "kin": int(sc.kin), "flags": 64, "player_profile": player_profile(standins, "starter")}
	var fl := (species as Array)
	var r := {"kind": str(foe.label), "matrix": true, "role": "", "species": int(foe.species), "bot": -1,
		"body": ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona"][int(foe.species)],
		"scale": [0.8, 0.75, 0.65, 1.0, 0.8, 0.85, 0.6, 0.55][int(foe.species)], "profile": (fl[int(foe.species)].profile as Dictionary).duplicate(true), "puppet": "", "x": f2.x, "z": f2.z}
	return {"foes": [r], "extra": extra2, "seed": seed}

# --- the labels ----------------------------------------------------------------------------------------------------------------------

## docs/evidence/fight-matrix/labels.json in a source checkout; user://fight-matrix/labels.json (with a warning) otherwise.
static func labels_path() -> String:
	if labels_path_override != "":
		return labels_path_override
	var repo := repo_dir().path_join("docs/evidence/fight-matrix")
	if OS.is_debug_build() and not OS.has_feature("template") and DirAccess.dir_exists_absolute(repo):
		return repo.path_join("labels.json")
	return ProjectSettings.globalize_path("user://fight-matrix/labels.json")

static func labels_in_repo() -> bool:
	return labels_path().begins_with(repo_dir())

static func read_labels() -> Array:
	var v = _read_json(labels_path())
	return (v.get("rows", []) as Array) if typeof(v) == TYPE_DICTIONARY else []

## Appends one row. Returns "" or an error sentence. The file is rewritten whole, one row per rating.
static func append_label(row: Dictionary) -> String:
	var path := labels_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var rows := read_labels()
	rows.append(row)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "could not write %s" % path
	f.store_string(JSON.stringify({"format": LABELS_FORMAT, "rows": rows}, "\t") + "\n")
	f.close()
	return ""

static func build_sha() -> String:
	var out: Array = []
	if OS.execute("git", PackedStringArray(["-C", repo_dir(), "rev-parse", "--short", "HEAD"]), out, false) == 0 and not out.is_empty():
		return str(out[0]).strip_edges()
	return "unknown"

## The intended vs felt table (MT7): rows are the intended tiers, columns what the owner felt, from `rows` and `tiers` (scenario id -> intended tier).
static func felt_table(rows: Array, tiers: Dictionary) -> String:
	var counts := {}
	for t in ["easy", "fair", "hard", "must_flee"]:
		counts[t] = [0, 0, 0, 0]
	var same := 0
	var total := 0
	for r in rows:
		var t: String = str(tiers.get(str(r.get("id", "")), ""))
		var felt := int(r.get("felt", 0))
		if not counts.has(t) or felt < 1 or felt > 4:
			continue
		counts[t][felt - 1] += 1
		total += 1
		if TIER_FELT[t] == FELT[felt - 1]:
			same += 1
	var out := PackedStringArray(["intended \\ felt   easy  fair  hard  hopeless"])
	for t in ["easy", "fair", "hard", "must_flee"]:
		var c: Array = counts[t]
		out.append("%-17s %4d  %4d  %4d  %8d" % [TIER_NAME[t], c[0], c[1], c[2], c[3]])
	out.append("felt = intended: %d of %d" % [same, total])
	return "\n".join(out)

# --- the attack gallery and the combat grid (CR-0, docs/briefs/cr0-gallery.md) ---------------------------------------------------------------
# data/combat-grid/attacks.json (the rows of the plan's attack table) and creatures.json (the 38 creatures of the weakness table, plus two helper bodies) feed
# both views. The C side (apps/fight_matrix.c --grid-column) builds the same bodies; docs/evidence/combat-grid/grid.json holds what the grid measured.

static var grid_dir_override := ""

static func grid_dir() -> String:
	return grid_dir_override if grid_dir_override != "" else repo_dir().path_join("data/combat-grid")

static func grid_results_path() -> String:
	return repo_dir().path_join("docs/evidence/combat-grid/grid.json")

## {ok, error, attacks, attack_by_id, creatures, creature_by_id, results: {"attack|creature": cell}}
static func load_grid() -> Dictionary:
	var a = _read_json(grid_dir().path_join("attacks.json"))
	var c = _read_json(grid_dir().path_join("creatures.json"))
	if typeof(a) != TYPE_DICTIONARY or typeof(c) != TYPE_DICTIONARY:
		return {"ok": false, "error": "no data/combat-grid/attacks.json or creatures.json", "attacks": [], "creatures": [], "attack_by_id": {}, "creature_by_id": {}, "results": {}}
	var by_a := {}
	for r in a.attacks:
		by_a[str(r.id)] = r
	var by_c := {}
	for r in c.creatures:
		by_c[str(r.id)] = r
	for r in c.get("helpers", []):
		by_c[str(r.id)] = r
	var res := {}
	var g = _read_json(grid_results_path())
	if typeof(g) == TYPE_DICTIONARY:
		for cell in g.get("cells", []):
			res["%s|%s" % [str(cell.attack), str(cell.creature)]] = cell
	return {"ok": true, "error": "", "attacks": a.attacks, "attack_by_id": by_a, "creatures": c.creatures, "creature_by_id": by_c, "results": res}

## The attacker body of an attack row: only that attack, plus dodge and guard (the same body as apps/fight_matrix.c grid_player). A row with no body (NOT BUILT) gets the starter's.
static func attack_profile(atk: Dictionary, standins: Dictionary) -> Dictionary:
	if atk.get("body", null) == null:
		return player_profile(standins, "starter")
	var p := {"mouth": 0, "charge": 0, "spit": 0, "tail": 0, "guard": 2, "fire": 0, "hp": 100.0, "stamina": 100.0, "speed": 4.0, "radius_cm": 64, "extra": [0, 0, 0, 0, 0, 0, 0, 0]}
	_apply_parts(p, atk.body)
	return p

## BUILT: a move row exists in C. STAND-IN: the plan says "part" and the card runs today's move. NOT BUILT: the card shows the planned tell, status and counter as text.
static func gallery_status(atk: Dictionary) -> String:
	if bool(atk.built):
		return "BUILT"
	return "STAND-IN" if atk.get("gallery_standin", null) != null else "NOT BUILT"

static func gallery_cycle(grid: Dictionary) -> Array:
	var out: Array = []
	for a in grid.attacks:
		if bool(a.gallery):
			out.append(gallery_scenario(a, grid))
	return out

## One card: run (a) the attack on a standing dummy, run (b) against the creature the card names (the weakness table's pick for the attack).
static func gallery_scenario(a: Dictionary, grid: Dictionary) -> Dictionary:
	var status := gallery_status(a)
	var dummy: Dictionary = grid.creature_by_id["_dummy"]
	var foe_b: Dictionary = grid.creature_by_id[str(a.foe_b)]
	var atk := a.duplicate(true)
	if status == "NOT BUILT":
		atk["body"] = null
	return {"id": "ag_%s" % str(a.id), "kind": "fight", "gallery": true, "attack": str(a.id), "atk": atk, "status": status,
		"title": "%s: %s" % [str(a.label), status], "tier": "", "needs_c": "", "situation": "face-off", "seeds": 40,
		"standins": [] if status == "BUILT" else ([str(a.gallery_standin)] if status == "STAND-IN" else ["NOT BUILT"]),
		"axes": {"attack": str(a.label), "role": str(a.role)}, "allies": {"siblings": 0}, "player": {"attack": "gallery", "hp_share": 1.0},
		"foes": [{"label": "standing dummy", "role": "_dummy", "standin": false}],
		"variants": [{"label": "a: on a standing dummy", "name": "dummy", "role_row": dummy, "standin": false},
			{"label": "b: against %s" % str(foe_b.name), "name": str(foe_b.name), "role_row": foe_b, "standin": not bool(foe_b.real)}]}

static func is_gallery_card(sc: Dictionary) -> bool:
	return bool(sc.get("gallery", false))

## The text of a card: what it is, the tell, the counter, the status and type, who has it.
static func gallery_lines(sc: Dictionary) -> PackedStringArray:
	var a: Dictionary = sc.atk
	var out := PackedStringArray()
	out.append("from: %s   role: %s   type: %s%s   status: %s" % [str(a["from"]), str(a.role), str(a.type), " (pierce)" if bool(a.pierce) else "", str(a.status)])
	out.append("tell: %s   counter: %s   brief: %s" % [str(a.tell), str(a.counter), str(a.brief)])
	match str(sc.status):
		"STAND-IN":
			out.append("STAND-IN: runs today's %s (the plan marks this one 'part'); it switches to the real move when its brief merges" % str(a.gallery_standin))
		"NOT BUILT":
			out.append("NOT BUILT: no move yet, nothing to play. The scene shows only the dummy; the tell, counter and status above are the plan's")
	if str(a.get("note", "")) != "":
		out.append(str(a.note))
	return out

## All the cells of the grid, in the heat map's order (attack rows, creature columns). `id` is the id of grid.json (si_ for a stand-in).
static func grid_cycle(grid: Dictionary) -> Array:
	var out: Array = []
	for a in grid.attacks:
		if bool(a.grid):
			for c in grid.creatures:
				out.append(grid_cell_scenario(a, c, grid))
	return out

static func grid_cell_scenario(a: Dictionary, c: Dictionary, grid: Dictionary) -> Dictionary:
	var si_a := not bool(a.built)
	var si_c := not bool(c.real)
	var standins: Array = []
	if si_a:
		standins.append("attack: %s on today's %s" % [str(a.label), str(a.grid_move)])
	if si_c:
		standins.append("creature: %s (planned values)" % str(c.name))
	var cell: Dictionary = grid.results.get("%s|%s" % [str(a.id), str(c.id)], {})
	return {"id": "%sgc_%s__%s" % ["si_" if (si_a or si_c) else "", str(a.id), str(c.id)], "kind": "fight", "grid_cell": true, "attack": str(a.id), "creature": str(c.id),
		"atk": a, "cr": c, "cell": cell, "title": "%s vs %s" % [str(a.label), str(c.name)], "tier": "", "needs_c": "", "situation": "face-off", "seeds": 20,
		"standins": standins, "axes": {"attack": str(a.label), "creature": str(c.name)}, "allies": {"siblings": 0}, "player": {"attack": "grid", "hp_share": 1.0},
		"foes": [{"label": str(c.name), "role_row": c, "x": 0.0, "z": 14.0, "standin": si_c}]}

## The numbers the grid measured for a cell, as lines for the header.
static func grid_cell_lines(sc: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var cell: Dictionary = sc.cell
	var c: Dictionary = sc.cr
	var mods := PackedStringArray()
	for k in c.mods:
		mods.append("%s %s" % [str(c.mods[k]), str(k)])
	for k in c.cond:
		mods.append(str(k))
	out.append("creature: %s   the table: %s" % [str(c.name), "; ".join(mods) if not mods.is_empty() else "neutral"])
	if cell.is_empty():
		out.append("no grid.json yet: run make combat-grid")
		return out
	out.append("grid: kill %s s   win %.0f%%   hits %d   damage x%s (the table says x%s)   statuses %s" % [
		(str(cell.ttk_kill_s) if cell.ttk_kill_s != null else ("~%s est." % str(cell.ttk_est_s) if cell.ttk_est_s != null else "-")),
		float(cell.win_pct), int(cell.hits), str(cell.dmg_mult) if cell.dmg_mult != null else "-", str(cell.expected_mult), str(cell.statuses).replace("\"", "")])
	if not (cell.flags as Array).is_empty():
		out.append("FLAGS: %s   %s" % [", ".join(PackedStringArray(cell.flags)), str(cell.flag_detail).left(150)])
	return out

static func grid_flagged(list: Array) -> Array:
	var out: Array = []
	for i in list.size():
		var cell: Dictionary = list[i].cell
		if not cell.is_empty() and ((cell.flags as Array).has("contradiction") or (cell.flags as Array).has("dead") or (cell.flags as Array).has("one_hit")):
			out.append(i)
	return out

## `grid:ATTACK:CREATURE` -> the index of that cell in the grid cycle, or -1.
static func grid_index(list: Array, attack: String, creature: String) -> int:
	for i in list.size():
		if str(list[i].attack) == attack and str(list[i].creature) == creature:
			return i
	return -1
