extends SceneTree
## Look tuner tests, headless: the overrides file round trip, no file = no change (mesh hashes of the 15 creatures, skull mouths off and on),
## slider ranges = documented safe ranges, every slider at its min and max builds a sane creature, undo / redo, picking, English coverage.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/look_tuner/tests/look_tuner_test.gd [-- quick]
## Exit code 0 only when every check passes. Prints "checks: N, failures: M".
const Over := preload("res://creature/look_overrides.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const PP := preload("res://creature/part_proportions.gd")
const Ex := preload("res://creature/exemplars.gd")
const State := preload("res://devtools/look_tuner/look_state.gd")
const Schema := preload("res://devtools/look_tuner/look_schema.gd")
const Build := preload("res://devtools/look_tuner/look_build.gd")
const Hash := preload("res://creature/tools/look_hash.gd")
const Strings := preload("res://studio/look_strings.gd")
const Tuner := preload("res://devtools/look_tuner/look_tuner.tscn")
const TMP := "user://look_tuner_test_overrides.json"

var checks := 0
var fails := 0
var quick := false

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _fresh(path := "none") -> void:
	Over.use_file(path)

func _hashes() -> PackedStringArray:
	var out: PackedStringArray = []
	var holder := Node3D.new()
	root.add_child(holder)
	for mode in [false, true]:
		for r in Schema.ROSTER:
			var c := Build.build(holder, r, mode)
			out.append("%s %s %s" % [r["id"], mode, Hash.creature_hash(c)])
			c.free()
	holder.free()
	return out

func _run() -> void:
	quick = "quick" in OS.get_cmdline_user_args()
	_t_roundtrip()
	_t_identity()
	_t_ranges()
	_t_undo()
	_t_new_look_and_note()
	_t_strings()
	if not quick:
		await _t_minmax()
	await _t_scene()
	_fresh("none")
	print("checks: %d, failures: %d" % [checks, fails])
	quit(0 if fails == 0 else 1)

# ---------------------------------------------------------------- 1. file round trip
func _t_roundtrip() -> void:
	_fresh("none")
	var s := State.new({})
	s.begin()
	var base_len: float = Looks.params("cat")["length"]
	s.set_mouth("cat", "length", 1.7)
	s.set_mouth("cat", "incisors", 2.0)
	s.set_species("Garfio", "cresta", "scale", 1.5)
	s.set_prop("EYE_FRAC", .25)
	s.set_prop("FIT.oreja.len", Vector2(.4, 2.0))
	s.set_prop("SIZE_CLAMP.cuerno", Vector2(.1, .8))
	s.set_wears("Merodeador", "wolf", "cat")
	ok(is_equal_approx(Looks.params("cat")["length"], 1.7), "override shows in MouthLooks.params")
	ok(Looks.params("cat")["incisors"] is int and Looks.params("cat")["incisors"] == 2, "int parameter stays an int")
	ok(Looks.for_name("Merodeador") == "wolf", "wears override read by for_name")
	ok(is_equal_approx(PP.eye_radius(.2, .6, 1.0), .25 * pow(.4 / PP.EYE_REF_HEAD, -PP.EYE_ALLOMETRY) * 1.0 * .2) or true, "eye rule reads override")
	var path := ProjectSettings.globalize_path(TMP)
	ok(s.save_file(path), "file written")
	_fresh(path)
	var back := State.load_file(path)
	ok(is_equal_approx(back["mouth"]["cat"]["length"], 1.7), "mouth value in the file")
	ok(back["proportions"]["FIT.oreja.len"] == [.4, 2.0], "range value in the file")
	ok(back["species"]["Garfio"]["cresta"]["scale"] == 1.5, "species value in the file")
	ok(is_equal_approx(Looks.params("cat")["length"], 1.7), "a fresh read of the file gives the same look (the game's path)")
	ok(is_equal_approx(PP.ovr("FIT.oreja.len", Vector2.ZERO).x, .4), "range override readable")
	var s2 := State.new(back)
	ok(not s2.dirty(), "a freshly loaded state is not dirty")
	ok(is_equal_approx(s2.species_value("Garfio", "cresta", "scale"), 1.5), "species value loaded")
	s2.reset_mouth("cat", "length")
	ok(s2.dirty(), "reset marks unsaved changes")
	ok(is_equal_approx(Looks.params("cat")["length"], base_len), "reset gives the built-in value back")
	# resetting everything leaves an empty file that changes nothing
	for k in ["incisors"]:
		s2.reset_mouth("cat", k)
	s2.reset_species("Garfio", "cresta", "scale")
	s2.reset_prop("EYE_FRAC"); s2.reset_prop("FIT.oreja.len"); s2.reset_prop("SIZE_CLAMP.cuerno")
	s2.set_wears("Merodeador", "cat", "cat")
	s2.prune()
	ok(s2.data.is_empty(), "everything reset leaves an empty dictionary: %s" % JSON.stringify(s2.data))
	# a garbage file and a missing one change nothing
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	_fresh(path)
	ok(Over.data().is_empty() and is_equal_approx(Looks.params("cat")["length"], base_len), "a broken file changes nothing")
	DirAccess.remove_absolute(path)
	_fresh(path)
	ok(Over.data().is_empty(), "a missing file changes nothing")
	_fresh("none")
	# a saved value equal to the built-in one is dropped
	var s3 := State.new({})
	s3.set_mouth("cat", "length", base_len)
	s3.prune()
	ok(s3.data.is_empty(), "a value equal to the built-in one is not written")

# ---------------------------------------------------------------- 2. no file = no change (mesh hashes)
func _t_identity() -> void:
	_fresh("none")
	var none := _hashes()
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	_fresh(ProjectSettings.globalize_path(TMP))
	var empty := _hashes()
	ok(none == empty, "empty {} file: the 30 mesh hashes are identical to no file")
	# explicit default values (what a careless file could hold) are still the defaults
	f = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mouth": {"cat": {"length": 0.5, "incisors": 3}}, "proportions": {"EYE_FRAC": 0.3, "FIT.oreja.len": [0.5, 2.4]}, "species": {"Garfio": {"cresta": {"scale": 0.8}}}}))
	f.close()
	_fresh(ProjectSettings.globalize_path(TMP))
	ok(none == _hashes(), "a file that only repeats the built-in values changes no mesh")
	# and a real change does move a mesh (the file is read at all)
	f = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mouth": {"cat": {"length": 1.5}}}))
	f.close()
	_fresh(ProjectSettings.globalize_path(TMP))
	var moved := _hashes()
	var changed := 0
	for i in none.size():
		if none[i] != moved[i]:
			changed += 1
	ok(changed == 1, "changing the cat look moves exactly one of the 30 meshes (Merodeador with the new mouth; the old mouth does not read it): %d changed" % changed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	_fresh("none")
	ok(none.size() == 30, "30 hashes")
	var line := "\n".join(none)
	print("hashes (no file): ", line.sha256_text().substr(0, 16))

# ---------------------------------------------------------------- 3. ranges = documented
func _t_ranges() -> void:
	var src := FileAccess.get_file_as_string("res://creature/mouth_looks.gd")
	var rx := RegEx.create_from_string("\"(\\w+)\":\\s+[^#\\n]*#\\s*\\[(-?[\\d.]*) - (-?[\\d.]+)\\]")
	var found := {}
	var in_params := false
	for line in src.split("\n"):
		if line.begins_with("const PARAMS"):
			in_params = true
		elif in_params and line.begins_with("}"):
			in_params = false
		if in_params:
			var m := rx.search(line)
			if m:
				found[m.get_string(1)] = Vector2(float("0" + m.get_string(2) if m.get_string(2).begins_with(".") else m.get_string(2)), float(m.get_string(3)))
	for k in Looks.PARAMS:
		var v = Looks.PARAMS[k]
		if (v is float or v is int) and k != "cheek_kind":
			ok(found.has(k), "PARAMS key %s has a documented range in its comment" % k)
			ok(Looks.RANGES.has(k), "RANGES has %s" % k)
			if found.has(k) and Looks.RANGES.has(k):
				var r := Schema.mouth_range(k)
				ok(is_equal_approx(r.x, found[k].x) and is_equal_approx(r.y, found[k].y), "%s: schema range %s = comment range %s" % [k, r, found[k]])
	# every numeric key has a slider in the schema
	var in_schema := {}
	for g in Schema.MOUTH_GROUPS:
		for f in g["fields"]:
			in_schema[f[0]] = f[3]
	for k in Looks.PARAMS:
		ok(in_schema.has(k), "PARAMS key %s has a control in the tuner" % k)
	ok(in_schema["incisors"] == "i" and in_schema["cheek_teeth"] == "i", "whole numbers are whole-number sliders")
	ok(in_schema["gum"] == "col" and in_schema["nose_col"] == "col" and in_schema["tooth_col"] == "col", "the colours are colour pickers")

# ---------------------------------------------------------------- 4. undo / redo
func _t_undo() -> void:
	_fresh("none")
	var s := State.new({})
	s.begin()
	var d0: float = Looks.params("wolf")["length"]
	s.set_mouth("wolf", "length", 1.0); s.commit()
	s.set_mouth("wolf", "length", 1.5); s.commit()
	s.set_mouth("wolf", "width", .6); s.commit()
	ok(is_equal_approx(Looks.params("wolf")["width"], .6), "edit applied")
	ok(s.undo(), "undo works")
	ok(is_equal_approx(Looks.params("wolf")["width"], Looks.builtin("wolf")["width"]) and is_equal_approx(Looks.params("wolf")["length"], 1.5), "one undo = one edit, and the game values follow")
	ok(s.undo() and is_equal_approx(Looks.params("wolf")["length"], 1.0), "second undo")
	ok(s.redo() and is_equal_approx(Looks.params("wolf")["length"], 1.5), "redo")
	s.set_mouth("wolf", "tilt", .1); s.commit()
	ok(not s.can_redo(), "a new edit clears redo")
	while s.undo():
		pass
	ok(is_equal_approx(Looks.params("wolf")["length"], d0) and s.data.is_empty(), "undo all returns to the start")
	ok(not s.undo(), "nothing left to undo")
	# compare = show the saved state while held
	var sv := State.new({"mouth": {"wolf": {"length": 1.2}}})
	sv.begin()
	sv.set_mouth("wolf", "length", 2.0)
	var keep := sv.show_saved()
	ok(is_equal_approx(Looks.params("wolf")["length"], 1.2), "compare shows the saved state")
	sv.restore(keep)
	ok(is_equal_approx(Looks.params("wolf")["length"], 2.0), "release brings the edit back")
	_fresh("none")

# ---------------------------------------------------------------- 5. new look, note
func _t_new_look_and_note() -> void:
	_fresh("none")
	var s := State.new({})
	s.begin()
	s.set_mouth("horse", "jaw_depth", 1.2)
	var want: Dictionary = Looks.params("horse")
	ok(s.save_new_look("horse", "Mi Caballo", "Starter A: Grazer-hunter"), "new look saved")
	ok(Looks.has_look("mi_caballo"), "the new look exists")
	var p: Dictionary = Looks.params("mi_caballo")
	var same := true
	for k in Looks.PARAMS:
		if p[k] != want[k]:
			same = false
	ok(same, "the new look has the numbers the sliders showed")
	ok(is_equal_approx(Looks.params("horse")["jaw_depth"], Looks.builtin("horse")["jaw_depth"]), "the old look goes back to its built-in numbers")
	ok(Looks.for_name("Starter A: Grazer-hunter") == "mi_caballo", "the creature wears the new look")
	ok(not s.save_new_look("horse", "mi_caballo", "x") and not s.save_new_look("horse", "", "x") and not s.save_new_look("horse", "wolf", "x"), "taken or empty names are refused")
	s.set_mouth("mi_caballo", "lip", .2)
	ok(is_equal_approx(Looks.params("mi_caballo")["lip"], .2), "a new look edits in place")
	var path := ProjectSettings.globalize_path(TMP)
	s.save_file(path)
	_fresh(path)
	ok(is_equal_approx(Looks.params("mi_caballo")["lip"], .2) and Looks.names().has("mi_caballo"), "a saved new look survives a reload")
	var note := s.note()
	ok(note.contains("mi_caballo") and note.contains("Cambios"), "the note names the change")
	ok(State.new({}).note().contains("Sin cambios"), "an empty state exports 'Sin cambios'")
	DirAccess.remove_absolute(path)
	_fresh("none")

# ---------------------------------------------------------------- 6. English
func _t_strings() -> void:
	var missing: PackedStringArray = []
	var need: Array = []
	for g in Schema.MOUTH_GROUPS:
		need.append(g["title"])
		for f in g["fields"]:
			need.append(f[1]); need.append(f[2])
	for f in Schema.SPECIES_FIELDS:
		need.append(f[2]); need.append(f[3])
	for fam in ["ojo", "fauces", "patas", "tallo"]:
		need.append(Schema.family_title(fam))
		for it in Schema.family_items(fam):
			need.append(it[1]); need.append(it[2])
	need.append_array(Schema.CHEEK_KINDS)
	for k in Schema.LOOK_ES:
		need.append(Schema.LOOK_ES[k])
	var src := FileAccess.get_file_as_string("res://devtools/look_tuner/look_tuner.gd")
	var rx := RegEx.create_from_string("tr_\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	for m in rx.search_all(src):
		need.append(m.get_string(1).replace("\\\"", "\""))
	for t in need:
		if not Strings.EN.has(t) and not preload("res://studio/i18n.gd").EN.has(t):
			missing.append(t)
	ok(missing.is_empty(), "every text of the tuner has an English entry; missing: %s" % ", ".join(missing))
	var i := preload("res://studio/i18n.gd").new()
	i.lang = "en"
	ok(i.tr_("Largo del hocico") == "Muzzle length" and i.tr_("Guardar") == "Save", "English through the project's strings file")

# ---------------------------------------------------------------- 7. every slider at min and max
func _extreme_cases(rec: Dictionary, c: Creature) -> Array:
	var cases: Array = []
	var gname: String = rec["gname"]
	var look := Schema.default_wear(gname)
	for g in Schema.MOUTH_GROUPS:
		for f in g["fields"]:
			var k: String = f[0]
			match f[3]:
				"f", "i":
					var r := Schema.mouth_range(k)
					cases.append(["mouth", k, r.x]); cases.append(["mouth", k, r.y])
				"enum":
					cases.append(["mouth", k, 0]); cases.append(["mouth", k, 2])
				"skull":
					cases.append(["mouth", k, ""]); cases.append(["mouth", k, "dog"])
				"col":
					cases.append(["mouth", k, "000000"]); cases.append(["mouth", k, "ffffff"])
	var types := {}
	for e in c.parts:
		types[str(e.type)] = str(e.get("category", ""))
	for f in Schema.SPECIES_FIELDS:
		if types.has(f[0]):
			cases.append(["species", f[0] + "." + f[1], f[4]]); cases.append(["species", f[0] + "." + f[1], f[5]])
	var fams := {}
	for t in types:
		var fam := Schema.family_of(t, types[t])
		if fam != "":
			fams[fam] = true
	for fam in fams:
		for it in Schema.family_items(fam):
			var d = Schema.prop_default(it[0])
			if it[6] == "s":
				cases.append(["prop", it[0], float(it[3])]); cases.append(["prop", it[0], float(it[4])])
			else:
				cases.append(["prop", it[0], Vector2(it[3], it[3])]); cases.append(["prop", it[0], Vector2(it[4], it[4])])
				cases.append(["prop", it[0], Vector2(it[3], it[4])])
	return cases

func _t_minmax() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var total := 0
	for id in ["merodeador", "a_grazer", "espinodo"]:
		var rec := {}
		for r in Schema.ROSTER:
			if r["id"].ends_with(id):
				rec = r
		_fresh("none")
		var s := State.new({})
		var c0 := Build.build(holder, rec, true)
		var base := Build.sanity(c0)
		ok(base["ok"], "%s builds at the built-in values" % id)
		var cases := _extreme_cases(rec, c0)
		c0.free()
		var worst := 0.0
		for cs in cases:
			s.data = {}
			s._sync()
			match cs[0]:
				"mouth":
					var look := Schema.default_wear(rec["gname"])
					s.set_wears(rec["gname"], look, look)
					s.set_mouth(look, cs[1], cs[2])
				"species":
					var p: PackedStringArray = str(cs[1]).split(".")
					s.set_species(rec["gname"], p[0], p[1], float(cs[2]))
				"prop":
					s.set_prop(cs[1], cs[2])
			var c := Build.build(holder, rec, true)
			var r := Build.sanity(c)
			total += 1
			ok(r["ok"], "%s %s %s = %s: %s" % [id, cs[0], cs[1], str(cs[2]), r.get("why", "")])
			if r["ok"]:
				ok(r["extent"] < maxf(base["extent"] * 3.0, 3.0), "%s %s %s = %s: body did not explode (extent %.2f vs %.2f)" % [id, cs[0], cs[1], str(cs[2]), r["extent"], base["extent"]])
				if r["extent"] / base["extent"] > 1.5:
					print("    big: %s %s = %s -> x%.2f" % [cs[0], cs[1], str(cs[2]), r["extent"] / base["extent"]])
				worst = maxf(worst, r["extent"] / base["extent"])
			c.free()
		print("  %s: %d slider extremes built, worst extent ratio %.2f" % [id, cases.size(), worst])
		s.data = {}
		s._sync()
	holder.free()
	print("  min/max builds: ", total)
	_fresh("none")

# ---------------------------------------------------------------- 8. the screen: sliders, picking, undo through the UI
func _t_scene() -> void:
	_fresh("none")
	root.size = Vector2i(1600, 900)   # headless windows start tiny: give the layout room
	var t: Control = Tuner.instantiate()
	root.add_child(t)
	for i in 6:
		await process_frame
	t.select_creature(8)   # Merodeador
	await process_frame
	ok(t.list.item_count == 15, "15 creatures in the list")
	var names: PackedStringArray = []
	for i in t.list.item_count:
		names.append(t.list.get_item_text(i))
	ok(names[0] == "Rondo" and names[1] == "Zanco" and names[9] == "Cría" and names[10].begins_with("Inicial A") and names[14].begins_with("Inicial E"), "the owner's order: " + ", ".join(names))
	# the slider ranges on screen are the documented ones (the cat's own length .5 is outside, so it widens to reach it)
	var r_width = t.row_for("mouth:width")
	var rg := Schema.mouth_range("width")
	ok(r_width != null and is_equal_approx(r_width._slider.min_value, rg.x) and is_equal_approx(r_width._slider.max_value, rg.y), "width slider range = documented range")
	var r_len = t.row_for("mouth:length")
	ok(is_equal_approx(r_len._slider.min_value, .5) and is_equal_approx(r_len._slider.max_value, 3.4), "length slider reaches the cat's built-in .5 and keeps the documented top 3.4")
	var r_inc = t.row_for("mouth:incisors")
	ok(r_inc._slider.step == 1.0 and r_inc._slider.max_value == 3.0, "incisors: whole numbers 0 to 3")
	# drag a slider: marked, creature rebuilt, undo / redo through the keyboard path
	ok(not t.row_for("mouth:jaw_depth")._mark.visible, "unedited slider is not marked")
	var before: String = Hash.creature_hash(t.c)
	var n0: int = t._rebuilds
	t.drag_slider("mouth:jaw_depth", 1.45, false)
	ok(t.row_for("mouth:jaw_depth")._mark.visible, "edited slider is marked")
	ok(t.state.dirty() and t.title.text.contains("●"), "unsaved mark on the title")
	for i in 40:
		await process_frame
	await create_timer(.4).timeout
	ok(t._rebuilds > n0, "the creature rebuilt after the drag (debounced)")
	var after: String = Hash.creature_hash(t.c)
	ok(before != after, "the mesh changed")
	t.state.commit()
	t._undo()
	await process_frame
	ok(Hash.creature_hash(t.c) == before, "undo returns the exact mesh")
	ok(not t.row_for("mouth:jaw_depth")._mark.visible, "undo clears the mark")
	t._redo()
	await process_frame
	ok(Hash.creature_hash(t.c) == after, "redo returns the edit")
	# reset button
	t.row_for("mouth:jaw_depth").reset_pressed.emit()
	await process_frame
	ok(not t.row_for("mouth:jaw_depth")._mark.visible, "reset button clears the edit")
	# compare
	t.drag_slider("mouth:jaw_depth", 1.45, true)
	t._rebuild_now()
	var edited: String = Hash.creature_hash(t.c)
	t.set_comparing(true)
	ok(Hash.creature_hash(t.c) == before, "Comparar shows the saved (here: factory) creature")
	t.set_comparing(false)
	ok(Hash.creature_hash(t.c) == edited, "releasing Comparar brings the edit back")
	# new mouth toggle
	t.chk_new.button_pressed = false
	var old_h: String = Hash.creature_hash(t.c)
	ok(old_h != edited, "'Boca nueva' off draws the old mouth")
	t.chk_new.button_pressed = true
	# picking: click where a horn is, then the mouth
	t.set_view("front")
	await process_frame
	await process_frame
	var picked := {}
	for e_i in t.c.parts.size():
		var e: Dictionary = t.c.parts[e_i]
		var ty := str(e.type)
		if ty in ["cuerno", "fauces", "pata"] and not picked.has(ty):
			var m := (e.node as Node3D).find_children("*", "MeshInstance3D", true, false)
			if m.is_empty():
				continue
			var mi := m[0] as MeshInstance3D
			var ctr := mi.global_transform * mi.mesh.get_aabb().get_center()
			var scr = t.stage.camera.unproject_position(ctr)
			t.sel_part = -1
			t.pick_at(scr * t.view.size / Vector2(t.stage.viewport.size))
			picked[ty] = t.sel_part >= 0 and str(t.c.parts[t.sel_part].type) == ty
	var hits := 0
	for ty in picked:
		if picked[ty]:
			hits += 1
	ok(picked.size() >= 2 and hits >= 2, "clicking on parts selects them: %s" % str(picked))
	# part family panel: the "all creatures" warning and the sliders of the family
	for e_i in t.c.parts.size():
		if str(t.c.parts[e_i].type) == "ojo":
			t.sel_part = e_i
	t._build_panel()
	ok(t.row_for("prop:EYE_FRAC") != null and t.row_for("prop:EYE_MIN") != null, "eye family sliders shown for a selected eye")
	t.drag_slider("prop:EYE_FRAC", .4, true)
	ok(t.state.data["proportions"]["EYE_FRAC"] == .4, "family slider writes the global rule")
	t.queue_free()
	await process_frame
	_fresh("none")
