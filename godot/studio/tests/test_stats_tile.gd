extends SceneTree
## The live stats tile (A115, docs/briefs/stats-tile.md):
##   godot --headless --path godot --script res://studio/tests/test_stats_tile.gd
## 1. Correctness: for 12 genomes the tile shows what the C world reports after spawning that creature, read here through a
##    second, independent world and different C calls (state(), grip_profile(), jump_height()).
## 2. Drift: a core parameter (walk_fr) is changed; the tile follows it. A copied formula would not.
## 3. Behaviour: deltas with a direction glyph, preview on hover, refresh rate, main-thread cost, key and button, remembered
##    open state, no cover of the creature at 1280x720 and 1920x1080, ES and EN.

const Studio := preload("../ui/studio.gd")
const Model := preload("../model.gd")
const StatsTile := preload("../ui/stats_tile.gd")
const Probe := preload("../stats_probe.gd")

var fails := 0
var checks := 0
var ui
var m

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)

func _frames(n := 3) -> void:
	for i in n:
		await process_frame

func key(code: int, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	ui._unhandled_key_input(e)

# ------------------------------------------------------------------ the second world
## Spawn `doc` in a fresh world with the C calls the game uses, and read it back with other calls than the probe uses.
func independent(doc: Dictionary, ops: Array = []) -> Dictionary:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(99)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	if w.reset(setup) != 0:
		return {"ok": false}
	for op in ops:
		w.debug(op)
	w.set_edit_anywhere(true)
	w.debug({"op": 8, "id": 0, "a": -1})
	for i in 32:
		w.quest_award(i, 1000)
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	var json := JSON.stringify(doc)
	if w.lineage_form(json, CporeWorld.default_profile(), counts, "t", false) != 0 or w.nest_edit(json) != 0:
		return {"ok": false}
	w.debug({"op": 3, "id": 1})
	var e: Dictionary = w.state().entities[0]
	var out := {"ok": true, "hp": float(e.hp_max), "stamina": float(e.stamina_max), "grip_deg": float(CporeWorld.grip_profile(json).grip_deg),
		"grip_state": float(e.grip_deg), "radius": (float(e.radius_cm) if int(e.radius_cm) > 0 else 60.0) * .01, "jump": w.jump_height()}
	var before := float(w.state().entities[0].stamina)
	w.jump()
	out["jump_cost"] = before - float(w.state().entities[0].stamina)
	for i in 40:
		w.step({})
	w.debug({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
	# The sustained run is counted while the body moves (the sprint bar only drains under way). The Merodeador sprints 19.5 m/s since the
	# game speed multiplier (CP_STAGE_VERSION 5, faceoff-1), 220 m in all: from the origin it hit the 200 m field edge and the bar never emptied
	# (30.0 s). Start 100 m back so the whole run has room.
	if w.debug({"op": 1, "id": 0, "x": 0.0, "z": -100.0}) != 0:
		return {"ok": false}
	w.command("heading 0")
	w.set_walk(true)
	for i in 60:
		w.step({})
	out["walk"] = float(w.state().entities[0].speed)
	w.set_walk(false)
	w.set_run(true)
	for i in 40:
		w.step({})
	out["run"] = float(w.state().entities[0].speed)
	var ticks := 40
	while bool(w.state().player.running) and ticks < 300:
		w.step({})
		ticks += 1
	out["run_s"] = ticks * .1
	var moves := {}
	for mv in JSON.parse_string(w.observe()).attack_moves:
		moves[str(mv.name)] = float(mv.stamina_cost)
	out["moves"] = moves
	return out

func genomes() -> Array:
	var db = ui.parts_db
	var out: Array = []
	for s in ["Hatchling", "Merodeador", "Zancuda", "Babosa", "Starter A", "Starter B", "Starter C", "Starter D"]:
		var mm := Model.new(db)
		mm.new_from_seed(s, false)
		out.append([s, mm.get_doc()])
	var edits := [["Starter B + fauces", "Starter B", "fauces"], ["Starter D + foot_hoof", "Starter D", "foot_hoof"],
		["Hatchling + cuerno", "Hatchling", "cuerno"], ["Starter C + pata", "Starter C", "pata"]]
	for e in edits:
		var mm := Model.new(db)
		mm.new_from_seed(e[1], false)
		mm.add_part(e[2])
		out.append([e[0], mm.get_doc()])
	return out

func same(a: float, b: float, tol := .0002) -> bool:
	return absf(a - b) <= tol

# ------------------------------------------------------------------ 1 correctness
func t_correct() -> void:
	var tile: PanelContainer = ui.stats_tile
	var list := genomes()
	ok(list.size() == 12, "twelve genomes")
	var seen_walk := {}
	var refused := []
	for g in list:
		var name: String = g[0]
		var doc: Dictionary = g[1]
		tile.request(doc)
		tile.flush()
		var cur: Dictionary = tile.current
		var ref := independent(doc)
		if not cur.get("ok", false) or not ref.get("ok", false):
			refused.append(name)
			ok(cur.get("ok", false) == ref.get("ok", false), "%s: the tile and the core agree on whether the genome is accepted" % name)
			continue
		seen_walk[snappedf(ref.walk, .001)] = true
		for k in ["hp", "stamina", "radius", "grip_deg", "jump", "jump_cost", "walk", "run", "run_s"]:
			ok(same(float(cur[k]), float(ref[k]), .002 if k in ["walk", "run"] else .0002), "%s: %s tile %.4f = core %.4f" % [name, k, float(cur[k]), float(ref[k])])
		ok(same(float(cur.grip_deg), float(ref.grip_state)), "%s: slope is the same through grip_profile() and the entity" % name)
		ok(cur.moves.size() == ref.moves.size(), "%s: same strike set (%d)" % [name, cur.moves.size()])
		for mv in cur.moves:
			ok(ref.moves.has(mv.name) and same(float(mv.stamina), float(ref.moves[mv.name])), "%s: strike %s cost %.2f" % [name, mv.name, float(mv.stamina)])
		# what is on screen is that number, formatted
		for id in ["walk", "run", "grip_deg", "jump", "hp", "radius"]:
			var def := _def(id)
			var shown: String = tile._rows[id].value.text
			var unit: String = def[3]
			if StatsTile.UNIT_WORDS.has(unit):
				unit = StatsTile.UNIT_WORDS[unit][0]
			# what is on screen is the tile's own number formatted. The numbers agree with the core above (tolerance .002 for the speeds, which settle
			# on a different tick than the reference), so formatting the reference here failed on a rounding edge (Starter C walk 1.9050 vs 1.9051).
			var want: String = tile.fmt(float(cur[id]), def[4]) + " " + unit
			ok(shown == want, "%s: label %s reads '%s' (want '%s')" % [name, id, shown, want])
	ok(seen_walk.size() >= 4, "the 12 genomes do not all walk alike (%d distinct walk speeds): the test can tell numbers apart" % seen_walk.size())
	print("refused by the core: ", refused)

func _def(id: String) -> Array:
	for g in StatsTile.GROUPS:
		for r in g[2]:
			if r[0] == id:
				return r
	return []

# ------------------------------------------------------------------ 2 drift
func t_drift() -> void:
	var tile: PanelContainer = ui.stats_tile
	var mm := Model.new(ui.parts_db)
	mm.new_from_seed("Starter B", false)
	var doc := mm.get_doc()
	var idx := -1
	for p in CporeWorld.params():
		if p.name == "walk_fr":
			idx = int(p.index)
	ok(idx >= 0, "walk_fr is a core parameter")
	tile.probe.extra_ops = []
	tile.request(doc)
	tile.flush()
	var base_walk := float(tile.current.walk)
	var radius := float(tile.current.radius)
	var copy := sqrt(.24 * 9.81 * .56 * radius) * 2.16     # what a copied formula would keep saying (the default jog_k, A164)
	var op := {"op": 7, "id": 0, "a": idx, "v": .5}
	tile.probe.extra_ops = [op]
	tile.request(doc)
	tile.flush()
	var moved := float(tile.current.walk)
	var ref := independent(doc, [op])
	print("walk speed: core default %.3f (copied formula %.3f), core with walk_fr .5: tile %.3f, second world %.3f" % [base_walk, copy, moved, float(ref.walk)])
	print("settled walk speed %.4f after %d ticks of heading (1 tick = 0.1 s)" % [base_walk, int(tile.current.walk_ticks)])
	ok(same(base_walk, copy, .01), "at the default the core and the textbook formula agree, so a copy would pass the test above")
	ok(moved > base_walk * 1.3, "a changed core parameter moves the tile (%.3f -> %.3f)" % [base_walk, moved])
	ok(same(moved, float(ref.walk), .002), "and it equals the second world with the same parameter")
	ok(absf(moved - copy) > .3, "a copied formula (%.3f) would now be wrong by %.2f m/s" % [copy, absf(moved - copy)])
	tile.probe.extra_ops = []

# ------------------------------------------------------------------ 3 behaviour
func t_deltas() -> void:
	var tile: PanelContainer = ui.stats_tile
	m.new_from_seed("Starter B")
	await _frames(2)
	tile.request(m.doc)
	tile.flush()
	tile.reference = tile.current.duplicate(true)
	tile._show()
	for id in tile._rows:
		ok(tile._rows[id].delta.text == "", "no delta before an edit (%s)" % id)
	tile._last_change = -100000
	var before := float(tile.current.walk)
	m.add_part("pata")
	tile.flush()
	var changed := 0
	for id in ["walk", "run", "grip_deg", "jump", "hp", "radius", "stamina", "run_s", "jump_cost"]:
		var d: String = tile._rows[id].delta.text
		if d != "":
			changed += 1
			ok(d.begins_with("▲") or d.begins_with("▼"), "delta of %s carries a direction glyph: %s" % [id, d])
	ok(changed >= 1, "adding a leg changes at least one number (%d)" % changed)
	var after := float(tile.current.walk)
	var wd: String = tile._rows.walk.delta.text
	ok((after > before and wd.begins_with("▲")) or (after < before and wd.begins_with("▼")) or wd == "", "walk delta direction matches %.3f -> %.3f: '%s'" % [before, after, wd])
	var ref_walk := float(tile.reference.walk)
	ok(same(ref_walk, before), "the delta is against the state when the edit began")
	# a second change within the session keeps the same reference
	m.add_part("ojo")
	tile.flush()
	ok(same(float(tile.reference.walk), before), "the reference holds during one session")
	# a pause starts a new session
	tile._last_change = Time.get_ticks_msec() - StatsTile.SESSION_GAP_MS - 10
	var cur_before := float(tile.current.walk)
	m.add_part("ojo")
	ok(same(float(tile.reference.walk), cur_before), "after a pause the next edit starts a new reference")
	tile.flush()
	# preview
	ui._stats_preview("fauces", true)
	tile.flush()
	ok(tile.preview_part == "fauces" and not tile.preview_result.is_empty(), "hovering a palette part computes a preview")
	ok(tile._preview_tag.text != "", "the tile says it is a preview")
	var any := false
	for id in tile._rows:
		if tile._rows[id].delta.text != "":
			any = true
	ok(any, "the preview shows what the part would change")
	ui._stats_preview("fauces", false)
	ok(tile.preview_part == "" and tile._preview_tag.text == "", "leaving the part ends the preview")

func t_rate() -> void:
	var tile: PanelContainer = ui.stats_tile
	m.new_from_seed("Starter B")
	await _frames(3)
	tile.flush()
	var c0: int = tile.computes
	var req_us := 0
	var t_start := Time.get_ticks_msec()
	var changes := 0
	while Time.get_ticks_msec() - t_start < 1500:
		var doc: Dictionary = m.doc
		m.set_param(1, "size", .2 + .001 * (changes % 50))
		var t0 := Time.get_ticks_usec()
		tile.note_change(doc)
		req_us = maxi(req_us, Time.get_ticks_usec() - t0)
		changes += 1
		await process_frame
	await _frames(12)
	var n: int = tile.computes - c0
	var secs := (Time.get_ticks_msec() - t_start) / 1000.0
	print("rate: %d changes in %.1f s -> %d probes (%.1f per s); worst main-thread change handler %d us; probe %.1f ms; label update %d us" % [changes, secs, n, n / secs, req_us, tile.last_ms, tile.apply_us])
	ok(n / secs <= 10.5, "at most one probe per 100 ms while dragging (%.1f per s)" % (n / secs))
	ok(n >= 3, "and it keeps up (%d probes)" % n)
	ok(tile.last_ms < 100.0, "one probe is under the 100 ms budget (%.1f ms)" % tile.last_ms)
	ok(req_us < 8000, "the edit handler never waits for the core (worst %d us)" % req_us)
	ok(tile.apply_us < 4000, "writing the labels is cheap (%d us)" % tile.apply_us)

func t_ui() -> void:
	ok(ui.stats_button != null and ui.stats_button.toggle_mode, "the stats button exists in the top bar")
	var tile: PanelContainer = ui.stats_tile
	var open0: bool = ui.stats_open
	key(KEY_I)
	await _frames(2)
	ok(ui.stats_open != open0 and tile.visible == ui.stats_open, "key I toggles the tile")
	ok(ui.stats_button.button_pressed == ui.stats_open, "and the button follows")
	key(KEY_I)
	await _frames(2)
	ok(ui.stats_open == open0 and tile.visible == open0, "key I again restores it")
	ui.stats_button.pressed.emit()
	await _frames(2)
	ok(ui.stats_open != open0, "the button toggles the tile")
	# remembered
	ui.set_stats_open(true)
	var ui2 = Studio.new()
	root.add_child(ui2)
	await _frames(4)
	ok(ui2.stats_open and ui2.stats_tile.visible, "a new creator opens with the tile open: it remembers")
	ui2.set_stats_open(false)
	ui2.queue_free()
	await _frames(2)
	var ui3 = Studio.new()
	root.add_child(ui3)
	await _frames(4)
	ok(not ui3.stats_open and not ui3.stats_tile.visible, "and closed when it was closed")
	ui3.queue_free()
	await _frames(2)
	# languages: every id has a label in both
	for lg in ["es", "en"]:
		ui.set_lang(lg)
		await _frames(3)
		ui.set_stats_open(true)
		ui.stats_tile.request(m.doc)
		ui.stats_tile.flush()
		var texts := []
		for id in ui.stats_tile._rows:
			var row: Node = ui.stats_tile._rows[id].value.get_parent()
			texts.append(String(row.get_child(0).text))
		ok(ui.stats_tile._rows.walk.value.text.contains(",") == (lg == "es") or not ui.stats_tile._rows.walk.value.text.contains("."), "%s: decimal sign follows the language" % lg)
		ok("Velocidad al paso" in texts if lg == "es" else "Walking speed" in texts, "%s: labels are in the right language (%s)" % [lg, str(texts.slice(0, 2))])
	ui.set_lang("es")
	await _frames(3)

## The tile must not sit on the creature: project the creature box to the screen and compare with the tile (and the drawer).
func t_layout(w: int, h: int) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(w, h)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var old = ui
	ui = Studio.new()
	sv.add_child(ui)
	await _frames(6)
	m = ui.model
	ui.set_stats_open(true)
	for details in [false, true]:
		ui.set_details_open(details)
		for pal in [false, true]:
			ui.set_palette_open(pal)
			m.new_from_seed("Merodeador")
			await _frames(4)
			ui.frame_creature()
			await _frames(40)
			var box: AABB = ui.creature_bounds()
			var lo := Vector2(1e9, 1e9)
			var hi := Vector2(-1e9, -1e9)
			for i in 8:
				var c: Vector3 = box.position + box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)
				var p: Vector2 = ui.camera.unproject_position(c)
				lo = lo.min(p)
				hi = hi.max(p)
			var body := Rect2(lo, hi - lo)
			var tile: Control = ui.stats_tile
			await _frames(3)
			var tr: Rect2 = tile.get_global_rect()
			ok(ui.size.x == w, "layout runs at %d wide (got %d)" % [w, ui.size.x])
			var hit := tr.intersects(body.grow(-4))
			print("layout %dx%d details=%s palette=%s: creature %s tile %s drawer %s" % [w, h, details, pal, body, tr, ui.right_card.get_global_rect() if details else "-"])
			ok(body.position.y >= 0.0 and body.end.y <= h and body.position.x >= 0.0, "%dx%d details=%s palette=%s: the whole creature box is on screen" % [w, h, details, pal])
			ok(not hit, "%dx%d details=%s palette=%s: the tile does not cover the creature" % [w, h, details, pal])
			ok(tr.position.x >= 0 and tr.end.x <= w and tr.end.y <= h, "%dx%d: the tile is on screen" % [w, h])
			if details:
				ok(not tr.intersects(ui.right_card.get_global_rect().grow(-1)), "%dx%d: the tile and the Details drawer do not overlap" % [w, h])
	sv.queue_free()
	ui = old
	m = ui.model

# ------------------------------------------------------------------ 4 threads
## A game world on the generated island: a GO order that plans a path, 200 ticks, and an "island entry" (a second world reset and
## nav-warmed on a worker thread, the stage paused) half way. Its hashes must not change when the probe loops on another thread.
func game_run(entry: Dictionary, probing: bool) -> Dictionary:
	var setup := CporeWorld.default_setup(1)
	setup.terrain = 2
	setup.nest = Vector2(0, 0)
	setup.wild = []
	var g := CporeWorld.new()
	g.set_field(entry)
	g.reset(setup)
	var g2 := CporeWorld.new()
	g2.set_field(entry)
	var stop := [false]
	var count := [0]
	var probe := Probe.new()
	var doc: Dictionary = Model.new(ui.parts_db).get_doc()
	var task := -1
	if probing:
		task = WorkerThreadPool.add_task(func() -> void:
			while not stop[0]:
				probe.measure(doc)
				count[0] += 1)
	var rc := -1
	for t in [[40, 30], [-35, 25], [30, -40], [20, 20]]:
		rc = g.command("go %d %d" % [t[0], t[1]])
		if rc == 0:
			break
	var hashes: Array = []
	var warm := [0]
	for i in 200:
		g.step({})
		if i % 25 == 0:
			hashes.append(g.hash())
		if probing:
			OS.delay_msec(4)
		if i == 100:
			# island entry: the stage is paused, a worker resets the new world and warms the navigation cache
			var job := WorkerThreadPool.add_task(func() -> void:
				g2.reset(setup)
				warm[0] = g2.nav_warm())
			WorkerThreadPool.wait_for_task_completion(job)
	hashes.append(g.hash())
	hashes.append(g2.hash())
	stop[0] = true
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
	return {"hashes": hashes, "rc": rc, "probes": count[0], "warm": warm[0], "x": float(g.state().entities[0].x), "z": float(g.state().entities[0].z)}

func t_threads() -> void:
	var p: Dictionary = CporeTerrain.defaults()
	p.n = 256
	p.seed = 1
	var entry: Dictionary = CporeTerrain.new().generate(p)
	var a := game_run(entry, false)
	var b := game_run(entry, true)
	print("threads: GO rc %d, nav_warm dim %d, player ends (%.2f, %.2f); %d probes ran during the second run" % [a.rc, a.warm, a.x, a.z, b.probes])
	ok(a.rc == 0, "the GO order is accepted (a path is planned on the island)")
	ok(a.warm > 0, "the island entry warms the navigation cache")
	ok(absf(a.x) + absf(a.z) > 5.0, "the player actually walked the planned path")
	ok(b.probes >= 5, "the probe looped while the game world ran (%d probes)" % b.probes)
	ok(a.hashes == b.hashes, "the game world hashes over 200 ticks (GO path and island entry) are identical with and without the probe thread")

func _init() -> void:
	root.size = Vector2i(1280, 720)
	ui = Studio.new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	ui.set_stats_open(true)
	await _frames(2)
	t_correct()
	t_drift()
	t_threads()
	await t_deltas()
	await t_rate()
	await t_ui()
	await t_layout(1280, 720)
	await t_layout(1920, 1080)
	print("stats tile tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
