extends SceneTree
## ALPHA-4 editor pass checks (spine tube, head drops, category bar, strings):
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_editor_pass.gd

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

func _init() -> void:
	await process_frame
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	await t_spine_tube()
	await t_category_bar()
	await t_head_drop()
	t_starter_blank()
	print("editor pass checks: %d, failures: %d" % [checks, fails])
	quit(1 if fails > 0 else 0)

func _tube_passes(view) -> void:
	var curve: PackedVector3Array = view.spine_curve()
	var pts: PackedVector3Array = view.spine_node_positions()
	ok(curve.size() == (pts.size() - 1) * view.TUBE_STEPS + 1, "curve has TUBE_STEPS samples per segment")
	for i in pts.size():
		ok(curve[i * view.TUBE_STEPS].distance_to(pts[i]) < 1e-5, "curve passes exactly through node %d" % i)
	var mesh: ArrayMesh = view.spine_tube_mesh()
	ok(mesh.get_surface_count() == 1, "one tube surface")
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		# the ring of vertices at the node is centred on the node
		var c := Vector3.ZERO
		var base: int = i * int(view.TUBE_STEPS) * int(view.TUBE_SIDES)
		for s in view.TUBE_SIDES:
			c += v[base + s]
		c /= view.TUBE_SIDES
		ok(c.distance_to(pts[i]) < 1e-4, "tube ring %d is centred on node %d" % [i, i])

func t_spine_tube() -> void:
	m.new_from_seed("Merodeador")
	await _frames(4)
	var view = ui.view
	ok(view.get_script() != null and view.has_method("spine_curve"), "real view has the spine curve")
	_tube_passes(view)
	# moving a node (what a drag does to the genome) keeps the tube exact after the rebuild
	view.genome.nodes[2].z = float(view.genome.nodes[2].z) + .21
	view.genome.nodes[2].y = float(view.genome.nodes[2].y) + .13
	view._build_handles()
	_tube_passes(view)
	# no ball larger than the tube: pips are small
	ok(view.SPHERE_PX <= 7.0, "node pips are small (<= 7 px radius)")

func t_category_bar() -> void:
	for lg in ["es", "en"]:
		ui.set_lang(lg)
		await _frames(4)
		for c in ui.parts_db.categories:
			var tb: Button = ui.category_tabs[c]
			ok(tb.text == ui.i18n.category(c) and tb.text != c, "category %s has a name in %s (%s)" % [c, lg, tb.text])
			ok(tb.icon != null, "category %s has a glyph" % c)
			ok(tb.get_theme_constant("icon_max_width") >= 20, "category %s glyph is drawn at 20 px or more" % c)
			ok(tb.get_theme_font_size("font_size") >= 14, "category %s name is 14 px or more" % c)
			var info: String = ui.category_info_text(c)
			ok(info != "" and not info.contains("%"), "category %s says how many parts (%s)" % [c, lg])
	ui.set_lang("es")
	await _frames(3)
	var cats: Array = ui.parts_db.categories
	ok(ui.category_tabs[cats[0]].text == "Bocas", "Spanish name is Bocas")
	ui.set_lang("en")
	await _frames(3)
	ok(ui.category_tabs[cats[0]].text == "Mouths", "English name is Mouths")
	# one-part and empty categories explain themselves (ES first, then EN)
	var cat: String = "weapons"
	for lg in ["es", "en"]:
		ui.set_lang(lg)
		await _frames(3)
		var es: bool = lg == "es"
		for id in ui.parts_db.ids_in(cat):
			ui.palette_buttons[id].visible = false
		ok(ui.category_info_text(cat).contains("Aún no" if es else "no part"), "empty category says so (%s)" % lg)
		ok(ui.category_info_text(cat).contains("descubrir" if es else "discover"), "empty category says what unlocks the parts (%s)" % lg)
		ui.palette_buttons[ui.parts_db.ids_in(cat)[0]].visible = true
		ok(ui.category_info_text(cat).begins_with("1 pieza." if es else "1 part."), "one-part category says 1 part (%s)" % lg)
		ok(ui.category_info_text(cat).contains("descubrir" if es else "discover"), "and what unlocks the rest (%s)" % lg)
		ui.update_category_info()
		ui.select_category(cat)
		ok(ui.cat_info.text == ui.category_info_text(cat), "the palette shows the line (%s)" % lg)
	ui.set_lang("es")

## Item 2: an eye dropped anywhere on the head surface keeps its point (what the pick gave), survives save and reload.
func t_head_drop() -> void:
	ui.set_lang("es")
	for seed_name in ["Merodeador", "Hatchling"]:
		m.new_from_seed(seed_name)
		ui.frame_creature()
		m.select(-1)
		await _frames(4)
		var view = ui.view
		var cr = view.creature
		var worst_pick := 0.0
		var worst_keep := 0.0
		var tested := 0
		var tops := 0
		for t in [.74, .8, .86, .92, .97]:
			for ang in [0.0, .35, .7, 1.0, 1.4]:
				var A: Dictionary = cr.anchor(t, ang)
				var P: Vector3 = cr.transform * A["p"]
				var N: Vector3 = (cr.transform.basis * A["n"]).normalized()
				var h: Dictionary = view.hit_body(P + N * .8, -N)
				if h.is_empty():
					continue
				tested += 1
				var picked: Vector3 = cr.transform * cr.anchor(h["t"], absf(h["ang"]))["p"]
				worst_pick = maxf(worst_pick, picked.distance_to(P))
				var before: int = m.doc["parts"].size()
				var i: int = m.add_part("ojo", h["t"], h["ang"])
				ok(i >= 0 and m.doc["parts"].size() == before + 1, "eye added at t %.2f ang %.2f" % [t, ang])
				var part: Dictionary = m.doc["parts"][i]
				var kept: Vector3 = cr.transform * cr.anchor(part["t"], part["ang"])["p"]
				var keep_err := kept.distance_to(picked)
				worst_keep = maxf(worst_keep, keep_err)
				ok(keep_err < .05, "eye keeps its picked point (t %.2f ang %.2f, moved %.3f m)" % [t, ang, keep_err])
				if absf(sin(float(part["ang"]))) < .14:
					tops += 1
				# the same through a drag: place_part moves it to another point and back
				m.place_part(i, .3, 1.0)
				m.place_part(i, h["t"], h["ang"])
				var again: Vector3 = cr.transform * cr.anchor(m.doc["parts"][i]["t"], m.doc["parts"][i]["ang"])["p"]
				ok(again.distance_to(kept) < 1e-4, "dragging an eye away and back lands on the same point")
		ok(tested >= 12, "%s: the head was hit at %d probe points" % [seed_name, tested])
		ok(worst_pick < .12, "%s: the pick maps back to the clicked head point (worst %.3f m)" % [seed_name, worst_pick])
		print(seed_name, " head drops: tested ", tested, " worst pick error ", snappedf(worst_pick, .001), " worst kept error ", snappedf(worst_keep, .001), " midline ", tops)
		# save and reload keeps every part position exactly
		var text := JSON.stringify(m.get_doc())
		var back = JSON.parse_string(text)
		var before_parts: Array = m.doc["parts"].duplicate(true)
		ok(m.import_doc(back)["ok"], "the edited genome imports again")
		var same: bool = m.doc["parts"].size() == before_parts.size()
		for k in mini(before_parts.size(), m.doc["parts"].size()):
			same = same and is_equal_approx(float(m.doc["parts"][k]["t"]), float(before_parts[k]["t"])) and is_equal_approx(float(m.doc["parts"][k]["ang"]), float(before_parts[k]["ang"]))
		ok(same, "%s: head parts keep t and ang through save and reload" % seed_name)

## A244: the creature the player hatches as (Starter E, the first-loop starter) is a body, one mouth and one pair of legs: no eyes, no spike, no tail weapon.
func t_starter_blank() -> void:
	m.new_from_seed("Starter E")
	var kinds: Array = []
	for p in m.doc["parts"]:
		kinds.append(p["type"])
	kinds.sort()
	ok(kinds == ["fauces", "pata", "pata"], "the starter carries a mouth and two legs only (%s)" % str(kinds))
	ok(not kinds.has("ojo"), "the starter has no eye part")
