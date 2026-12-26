extends "res://game/tests/editor_fuzz.gd"
# creator-solid: the breaks the fuzz bot found, one small case each, played with the mouse and the keys in the real valley (docs/briefs/creator-solid-result.md).
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/creator_solid_test.gd [-- case=<name>]
var checks := 0
var fails := 0

func check(ok: bool, what: String) -> bool:
	checks += 1
	if ok:
		print("  ok ", what)
	else:
		fails += 1
		printerr("FAIL: ", what)
	return ok

## The creator of every other world, where legs come, go and bend: the alpha's nest holds them (A261).
func free_legs() -> void:
	ed.model.set_line({})
	ed.view.fixed_legs = false

func fresh(dna := 400, parts := 2) -> void:
	broke = ""
	check(await begin({"dna": dna, "parts": parts}), "the start is ready " + broke)
	await open_editor()
	broke = ""

func closed_edit() -> bool:
	return ed.model._depth == 0 and ed.view._hidden_part < 0 and not ed._ghost.visible and ed._drag.is_empty()

func types() -> Array:
	return ed.model.doc.parts.map(func(p): return p.type)

func first(type: String) -> int:
	return types().find(type)

func press_at(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	to(p)
	await frames(2)
	button(b, true)
	await frames(1)

func glide(a: Vector2, b: Vector2, n := 5) -> void:
	for i in n:
		to(a.lerp(b, float(i + 1) / n))
		await frames(1)

func body_at(t: float, ang: float) -> Vector2:
	return stage_pt(ed.view.part_anchor_at(t, ang))

## A right or middle click while the left button holds a part, a vertebra or an arrow; and the left button pressed while the right one turns the camera.
func case_second_button() -> void:
	for b in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		await fresh()
		var i: int = ed.model.add_part("pua", .5, 0.0)
		await frames(3)
		var from := part_pt(i)
		await press_at(from)
		await glide(from, body_at(.6, .3))
		button(b, true)
		await frames(1)
		button(b, false)
		await frames(1)
		await glide(here, body_at(.4, .3))
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		check(closed_edit(), "button %d in the middle of dragging a part leaves no edit open (depth %d)" % [b, ed.model._depth])
		check(absf(float(ed.model.doc.parts[i].t) - .4) < .1, "...and the part goes where the left button left it (t %.2f)" % ed.model.doc.parts[i].t)
	await fresh()
	var at := body_at(.5, 0.0)
	await press_at(Vector2(1000, 150), MOUSE_BUTTON_RIGHT)
	var leg: int = first("pata")
	await press_at(part_pt(leg))
	await glide(here, body_at(.5, 2.0))
	button(MOUSE_BUTTON_RIGHT, false)
	await frames(1)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(closed_edit(), "letting go of the camera button while a part is held leaves no edit open (depth %d)" % ed.model._depth)

## Keys and clicks belong to the editor: nothing behind it opens, arms or waits.
func case_keys_behind() -> void:
	await fresh()
	for k in [KEY_E, KEY_J, KEY_T, KEY_TAB, KEY_1, KEY_2, KEY_3, KEY_4, KEY_B, KEY_U, KEY_Q, KEY_G, KEY_R, KEY_F, KEY_SPACE, KEY_X, KEY_C, KEY_V, KEY_H, KEY_O]:
		await tap(k)
		check_step()
		if not check(broke == "", "key %s stays in the editor %s" % [OS.get_keycode_string(k), broke]):
			await fresh()
	await tap(KEY_ESCAPE)
	await frames(4)
	check(not is_open() and not stage.paused and not ui.paused, "Esc leaves and the world runs, with no menu open")

func name_field() -> void:
	if not ed.details_open:
		await click(ed.details_button.get_global_rect().get_center())
		await frames(16)
	await click(ed.name_edit.get_global_rect().get_center())

func write(t: String) -> void:
	await tap(KEY_A, true)
	for i in t.length():
		await tap(0, false, false, t.unicode_at(i))

## The name field: Esc stops writing, the next Esc leaves; nothing opens behind.
func case_name_escape() -> void:
	await fresh()
	await name_field()
	await write("Rex")
	await tap(KEY_ESCAPE)
	check(is_open() and not ui.paused, "Esc in the name field stays in the editor")
	var n := 0
	while is_open() and n < 4:
		await tap(KEY_ESCAPE)
		await frames(3)
		n += 1
	check(not is_open() and not ui.paused and n <= 3, "then Esc leaves (%d more), no menu behind" % n)

## Any name can be typed; the body goes on answering and the core takes the text.
func case_name_text() -> void:
	for t in ["<b>x</b>", "a\"b\\c", "ñandú ü 龍", "ñ".repeat(60), "x".repeat(90), "   ", "🦎🦎🦎"]:
		await fresh()
		await name_field()
		await write(t)
		await tap(KEY_ENTER)
		await frames(2)
		var n: int = ed.view.creature.parts.size()
		ed.model.add_part("pua", .5, 0.0)
		await frames(2)
		check_step()
		check(broke == "" and ed.view.creature.parts.size() == n + 1, "named '%s' (now '%s') the body still answers %s" % [t.left(12), str(ed.model.doc.name).left(12), broke])
		ed.model.undo()
		var res: int = ed._nest_apply()
		check(res == 0, "...and the core takes it (%d)" % res)

## Every word a control of the creator can show: labels, buttons, fields, tooltips, menus.
func words(n: Node = null) -> Array:
	var out := []
	if n == null: n = ed
	for c in n.find_children("*", "", true, false) + [n]:
		if c is PopupMenu or c is Control and not c.is_visible_in_tree(): continue      # a menu is read through its button
		for k in ["text", "tooltip_text", "placeholder_text"]:
			if k in c and str(c.get(k)) != "": out.append(str(c.get(k)))
		if c is MenuButton: c = c.get_popup()
		if c is PopupMenu:
			for i in c.item_count: out.append(c.get_item_text(i))
	return out

func open_as(dev: bool) -> void:
	broke = ""
	check(await begin({"dna": 400, "parts": 2}), "the start is ready " + broke)
	var was: bool = root.get_node("Dev").enabled
	root.get_node("Dev").enabled = dev
	await open_editor()
	root.get_node("Dev").enabled = was
	await frames(10)

## A player's build has none of our own tools in the creator (whole other bodies, a random one, the genome to the clipboard, files); ours keeps them.
func case_no_dev_tools() -> void:
	var tools := ["Al azar", "Copiar genoma", "Importar JSON", "Exportar JSON", "Guardar", "Cargar", "Nueva", "Archivo", "Ctrl+S"] + ed_seeds()
	for dev in [false, true]:
		await open_as(dev)
		ed.set_lang("es")
		var seen := []
		for m in ["build", "paint", "test"]:
			ed.set_mode(m)
			ed.set_details_open(true)
			await frames(4)
			if m == "build":
				ed.model.add_region(false)
				await frames(4)
			for w in words():
				for t in tools + ["Semilla"]:
					if (w.contains(t) if t in ["Ctrl+S", "Semilla", "Guardar"] else w == t) and not seen.has(t): seen.append(t)
		if dev:
			check(seen.has("Al azar") and seen.has("Copiar genoma") and seen.has("Archivo"), "our build keeps them: %s" % [seen])
			continue
		check(seen.is_empty(), "a player's creator shows none of our tools: %s" % [seen])
		var doc: String = ed.model.snapshot()
		var files: int = DirAccess.get_files_at(ed.storage.dir).size() if "dir" in ed.storage else 0
		await tap(KEY_S, true)
		await tap(KEY_O, true)
		await frames(4)
		check(ed._file_dialog == null and ed.model.snapshot() == doc and (DirAccess.get_files_at(ed.storage.dir).size() if "dir" in ed.storage else 0) == files, "Ctrl+S and Ctrl+O do nothing there")

func ed_seeds() -> Array:
	return load("res://studio/model.gd").SEEDS.keys()

## While the pictures of the parts are being taken a tile shows the sign of its kind, faint, never a ball of colour; a picture that arrives is shown whole.
func case_no_balls() -> void:
	await fresh(400, 2)
	var bad := []
	for id in ed.part_thumbs:
		var t: TextureRect = ed.part_thumbs[id]
		if t.texture == null or not t.texture.resource_path.begins_with("res://ui/glyphs/") or t.self_modulate.a > .4: bad.append(id)
	check(ed.part_thumbs.size() >= 49 and bad.is_empty(), "no ball among %d tiles waiting for a picture: %s" % [ed.part_thumbs.size(), bad])
	var pic := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	ed.baker.textures["pua"] = pic
	ed._on_thumb_baked("pua")
	check(ed.part_thumbs["pua"].texture == pic and ed.part_thumbs["pua"].self_modulate.a == 1.0, "the picture takes its place whole")

## In Spanish no English, no price with a decimal, and a starter's file name is not the creature's name.
func case_words() -> void:
	await fresh(400, 2)
	ed.set_lang("es")
	ed.set_details_open(true)
	await frames(6)
	var all := []
	for c in ed.category_tabs:
		ed.select_category(c)
		ed.set_palette_open(true)
		await frames(2)
		for id in ed.palette_buttons:
			ed._palette_hover(id, true)
		all += words()
	var decimal := RegEx.create_from_string("\\d[.,]\\d+ ?(ADN|DNA)")
	check(all.all(func(w): return decimal.search(w) == null), "DNA is a whole number everywhere (%d texts)" % all.size())
	check(all.all(func(w): return not w.contains("Starter")), "no file name is shown")
	check(all.any(func(w): return w.begins_with("Agarre: ")) and all.all(func(w): return not w.contains("Grip")), "the grip is said in Spanish")
	check(ed.name_edit.text == "", "a creature nobody named has an empty name field ('%s')" % ed.name_edit.text)
	var was: String = ed.model.doc.name
	await name_field()
	await tap(KEY_ENTER)
	check(ed.model.doc.name == was and not ed.model.can_undo(), "visiting the field changes nothing")
	await name_field()
	await write("Rex")
	await tap(KEY_ENTER)
	check(ed.model.doc.name == "Rex" and ed.name_edit.text == "Rex", "a name given is kept and shown")

## Undo in an editor just opened: nothing to undo, also when the body is not the starter's (it brought the starter's body back).
func case_undo_at_open() -> void:
	await fresh(400, 2)
	ed.model.add_part("pua", .5, 0.0)
	await frames(2)
	await click(ed.done_button.get_global_rect().get_center())
	await frames(4)
	await until(func(): return not is_open() and not stage.paused, 5000)
	check(island._genome.parts.any(func(p): return p.type == "pua") and balance() == int(opened.balance) - 8, "a spine costs its 8 DNA and is on the body in the world")
	await open_editor()
	broke = ""
	check(not ed.model.can_undo() and ed.undo_btn.disabled, "nothing to undo in an editor just opened")
	var was: String = ed.model.snapshot()
	await tap(KEY_Z, true)
	await tap(KEY_Z, true)
	check(ed.model.snapshot() == was and not ed.has_changes(), "Ctrl+Z there changes nothing")

## The drawer never covers Done and Cancel, in any mode, with every fold open.
func case_drawer() -> void:
	for size in SIZES:
		await fresh()
		await resize(size)
		for m in ["paint", "test", "build"]:
			await click(ed.mode_buttons[m].get_global_rect().get_center())
			await frames(20)
			if m == "paint":
				await click(ed.panel_box.find_child("PaintMore", true, false).get_global_rect().get_center())
				await frames(6)
			var r: Rect2 = ed.right_card.get_global_rect()
			check(not ed.right_card.visible or r.end.y <= ed.done_button.get_global_rect().position.y, "%s at %s: the drawer ends at %.0f, Done starts at %.0f" % [m, size, r.end.y, ed.done_button.get_global_rect().position.y])

## The open drawer is whole on the screen, not cut by its right edge.
func case_drawer_side() -> void:
	await fresh(3000)
	for m in ["build", "paint", "test"]:
		await click(ed.mode_buttons[m].get_global_rect().get_center())
		if not ed.details_open:
			await click(ed.details_button.get_global_rect().get_center())
		await frames(30)
		var r: Rect2 = ed.right_card.get_global_rect()
		check(r.end.x <= root.get_visible_rect().end.x, "%s: the drawer ends at %.0f of %.0f (width %.0f, content asks %.0f)" % [m, r.end.x, root.get_visible_rect().end.x, r.size.x, ed.drawer_content.get_combined_minimum_size().x])
		if ed.stats_tile != null:
			ed.set_stats_open(true)
			await frames(20)
			check(not ed.stats_tile.get_global_rect().intersects(ed.right_card.get_global_rect()), "%s: the numbers and the drawer side by side (%s / %s)" % [m, ed.stats_tile.get_global_rect(), ed.right_card.get_global_rect()])
			ed.set_stats_open(false)
			await frames(20)

func px(v: Vector3, r: float) -> float:
	return stage_pt(v).distance_to(stage_pt(v + ed.camera.global_basis.x * r))

## Each price sits on its own tile.
func case_badge() -> void:
	await fresh()
	for id in ed.palette_buttons:
		if ed.palette_buttons[id].visible: check(await tile(id) != null, "the tile of %s can be reached" % id)
	for c in ed.category_tabs:
		if not ed.category_tabs[c].visible: continue                # the alpha has no legs on the shelf
		await click(ed.category_tabs[c].get_global_rect().get_center())
		await frames(4)
		check(ed.palette_open and ed.current_category == c, "a click opens %s" % c)
		var wrong := []
		for id in ed.parts_db.ids_in(c):
			var b: Button = ed.palette_buttons[id]
			if b.is_visible_in_tree() and not b.get_global_rect().grow(1).encloses(b.get_node("Cost").get_global_rect()):
				wrong.append(id)
		check(wrong.is_empty(), "%s: prices off their own tile: %s" % [c, wrong])

## The zoom the player chose stays when a part moves, when paint changes while the creature flexes, and after a drop.
func case_zoom_kept() -> void:
	await fresh()
	var i: int = ed.model.add_part("pua", .5, 0.0)
	await frames(260)
	var fit: float = ed._dist_goal
	to(Vector2(1000, 150))
	for k in 6:
		button(MOUSE_BUTTON_WHEEL_UP, true)
		button(MOUSE_BUTTON_WHEEL_UP, false)
	await frames(90)
	var want: float = ed._dist_goal
	check(want < fit * .7, "six notches bring the camera nearer (%.2f -> %.2f)" % [fit, want])
	var from := part_pt(i)
	await press_at(from)
	await glide(from, body_at(.78, .3))
	button(MOUSE_BUTTON_LEFT, false)
	await frames(60)
	check(absf(float(ed.model.doc.parts[i].t) - .5) > .2, "the part did move (t %.2f)" % ed.model.doc.parts[i].t)
	check(absf(ed._dist_goal / want - 1.0) < .06, "zoomed in, a part moved: the distance goes %.2f -> %.2f" % [want, ed._dist_goal])
	await frames(240)
	await click(ed.undo_btn.get_global_rect().get_center())
	await frames(240)
	want = ed._dist_goal
	ed.view.look_at_part(i)
	await frames(30)
	ed.model.set_skin("pat", 2)
	await frames(30)
	check(absf(ed._dist_goal / want - 1.0) < .001, "paint while it flexes does not move the camera (%.4f -> %.4f)" % [want, ed._dist_goal])

## The closest zoom on a body grown big stays outside it, from any side.
func case_zoom_inside() -> void:
	await fresh()
	for i in ed.model.doc.nodes.size():
		ed.model.set_node_radius(i, 1.0)
	await frames(60)
	for side in 4:
		await press_at(Vector2(1000, 150), MOUSE_BUTTON_RIGHT)
		await glide(here, here + Vector2(-240, 40 * side - 60))
		button(MOUSE_BUTTON_RIGHT, false)
		to(Vector2(1000, 150))
		for k in 40:
			button(MOUSE_BUTTON_WHEEL_UP, true)
			button(MOUSE_BUTTON_WHEEL_UP, false)
		await frames(90)
		broke = ""
		_camera_rule()
		check(broke == "", "side %d, all the way in: %s (%.2f m, clear %.2f, camera %s, floor %.2f, body %s)" % [side, broke, ed._dist, ed._clear_dist(), ed.camera.position, ed.view.floor_y(), ed.creature_bounds()])

## Nothing covers the part just placed, at any zoom: a spike on the small starter was hidden under a green ball 108 px wide. The ball is gone (A260.9);
## what is left, one arc, runs outside the drawing of the part, or as far out as it goes when the part fills the picture.
func case_bead() -> void:
	await fresh()
	var i: int = ed.model.add_part("pua", .5, 0.0)
	ed.model.select(i)
	for z in [0, 8, -14]:
		to(Vector2(1000, 150))
		for k in absi(z):
			button(MOUSE_BUTTON_WHEEL_UP if z > 0 else MOUSE_BUTTON_WHEEL_DOWN, true)
			button(MOUSE_BUTTON_WHEEL_UP if z > 0 else MOUSE_BUTTON_WHEEL_DOWN, false)
		await frames(90)
		check((ed.view._rings + [ed.view._rot_bead, ed.view._ring_green]).all(func(n): return n.layers == 0), "zoom %d: no ball and no ring is drawn" % z)
		var hs: Dictionary = ed._handles()
		var far := 0.0
		for e in ed.view.creature.parts:
			if e.index == i:
				var r: Rect2 = ed.view._screen_box(ed.camera, [e.node])
				for q in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
					far = maxf(far, hs.c.distance_to(q))
		check(hs.has("r") and (hs.r > far or hs.r == ed.ARC_MAX_PX), "zoom %d: the arc runs %.0f px from the base, the part reaches %.0f" % [z, hs.get("r", 0.0), far])

## Delete while the arc (the one handle of a part, A260.9), a part or a knee is in the hand touches that part only.
func case_delete_in_hand() -> void:
	await fresh()
	var i: int = ed.model.add_part("pua", .5, 0.0)
	ed.model.add_part("antena", .9, .5)
	ed.model.select(i)
	await frames(16)
	var last: Dictionary = ed.model.doc.parts[-1].duplicate(true)
	var bead: Vector2 = ed._handles().rot + ed.stage.global_position
	await press_at(bead)
	check(ed._drag.get("kind", "") == "rot", "the arc of the chosen part is in the hand (%s)" % ed._drag.get("kind", "-"))
	await glide(bead, bead + Vector2(0, 10), 3)
	await tap(KEY_DELETE)
	await glide(here, bead + Vector2(-60, 30), 4)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(canon(ed.model.doc.parts[-1]) == canon(last), "Delete while turning a part does not turn another (%s)" % canon(ed.model.doc.parts[-1]))
	check(first("pua") < 0 and closed_edit(), "...the part is gone and the edit closed")
	await fresh()
	i = ed.model.add_part("pua", .5, 0.0)
	ed.model.add_part("antena", .9, .5)
	await frames(3)
	var n := types().size()
	await press_at(part_pt(i))
	await glide(here, Vector2(1000, 150))
	await tap(KEY_DELETE)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(types().size() == n - 1 and closed_edit(), "Delete and then letting go off the body removes one part, not two (%d -> %d)" % [n, types().size()])
	await fresh()
	free_legs()
	var legs := types().count("pata")
	i = first("pata")
	ed.model.select(i)
	await frames(16)
	var j: Vector2 = ed._joint_handles()[0].screen + ed.stage.global_position
	await press_at(j)
	await glide(j, j + Vector2(20, 10), 2)
	await tap(KEY_DELETE)
	await glide(here, j + Vector2(-60, 30), 4)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(types().count("pata") == legs - 1 and closed_edit() and log.lines.is_empty(), "Delete with a knee in the hand removes that leg only %s" % str(log.lines.slice(0, 1)))

## A palette part led over the body, off it and back is one edit, closed on release and undone in one step.
func case_on_off_on() -> void:
	await fresh()
	var was: String = ed.model.snapshot()
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	for at in [body_at(.5, .3), Vector2(1000, 150), body_at(.6, .3), Vector2(1000, 150), body_at(.5, .3)]:
		await glide(here, at, 4)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(3)
	check(closed_edit(), "on, off, on again, off, on: the edit is closed (depth %d)" % ed.model._depth)
	check(types().size() == JSON.parse_string(was).parts.size() + 1, "...with one part more")
	await tap(KEY_Z, true)
	check(ed.model.snapshot() == was and not ed.model.can_undo(), "...and one Ctrl+Z takes it back")

## A knee or a foot thrown far outside the window still gives a leg the body accepts.
func case_leg_thrown() -> void:
	for h in 2:
		await fresh()
		free_legs()
		var i := first("pata")
		ed.model.select(i)
		await frames(16)
		var j: Vector2 = ed._joint_handles()[h].screen + ed.stage.global_position
		await press_at(j)
		for far in [Vector2(4000, -200), Vector2(-9000, 5000), Vector2(30000, 30000), Vector2(620, -20000)]:
			await glide(here, far, 3)
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		var res: Dictionary = ed.model.validate()
		check(res.ok and closed_edit() and drawn(ed.view.genome.parts) == drawn(ed.model.doc.parts), "handle %d thrown away: the leg is valid and drawn (%s) %s" % [h, res.error, ed.model.doc.parts[i].k])

	ed.model.set_leg_joint(first("pata"), "k", [60.0, -.2, .1])
	await frames(1)
	check(ed.model.validate().ok, "a knee 60 m away is brought back inside the genome's limit")

## Leaving with the pointer on the palette card.
func case_leave_from_palette() -> void:
	await fresh()
	to(ed.palette_card.get_global_rect().get_center())
	await frames(4)
	await tap(KEY_ESCAPE)
	await frames(6)
	check(not is_open(), "Esc with the pointer on the palette leaves")

## "Subir nivel" is undone and redone like any edit, price included.
func case_level_undo() -> void:
	await fresh(3000)
	var was: String = ed.model.snapshot()
	if not ed.details_open:
		await click(ed.details_button.get_global_rect().get_center())
		await frames(20)
	ed.nest_choice.select(0)
	var price: int = ed.nest_pending_cost()
	for k in 2:
		await click(ed.nest_actions[0].get_global_rect().get_center())
	var up: int = ed.nest_pending_cost()
	check(up > price, "two levels more cost DNA (%d -> %d)" % [price, up])
	await tap(KEY_Z, true)
	await tap(KEY_Z, true)
	check(ed.model.snapshot() == was and ed.nest_pending_cost() == price and not ed.has_changes(), "two undos take both back, and the price (%d)" % ed.nest_pending_cost())
	await tap(KEY_Y, true)
	await tap(KEY_Y, true)
	check(ed.nest_pending_cost() == up, "two redos bring them again (%d)" % ed.nest_pending_cost())

## A second press whose release never came, over a panel: the panel takes the mouse, and nothing stays in the hand.
func case_pressed_twice() -> void:
	await fresh()
	for q in [Vector2(80, 300), Vector2(1200, 40), Vector2(1000, 150)]:
		to(body_at(.5, 0.0))
		await frames(12)
		var p: Vector2 = ed.spine_arrows().head.pos + ed.stage.global_position
		await press_at(p)
		await glide(p, q, 3)
		button(MOUSE_BUTTON_LEFT, true)
		await frames(1)
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		check(closed_edit(), "pressed again at %s: the hand is empty (%s, depth %d)" % [q, ed._drag.get("kind", "-"), ed.model._depth])

const FITTED := ["leg_sprinter", "leg_sucker", "foot_spring", "foot_hoof", "foot_gecko"]

## Legs that fit themselves to the body have no joints to pull: pressing where the ball is does not throw errors nor write a pose nobody reads.
func case_fitted_legs() -> void:
	for id in FITTED:
		await fresh()
		var i: int = ed.model.add_part(id, .6, 2.1)
		ed.model.select(i)
		await frames(16)
		for h in ed.view.leg_handles(i).slice(0, 2):
			var p := stage_pt(h.pos)
			await press_at(p)
			await glide(p, p + Vector2(60, 40), 4)
			button(MOUSE_BUTTON_LEFT, false)
			await frames(2)
		var none: bool = ed.model.doc.parts.all(func(p): return p.type != id or not (p.has("k") or p.has("f")))      # (pulled off the body it is a part like any other)
		check(none and closed_edit() and log.lines.is_empty(), "%s: nothing to pull %s" % [id, log.lines.slice(0, 1)])

## ...and no ball is drawn on them.
func case_fitted_balls() -> void:
	for id in FITTED:
		await fresh()
		free_legs()
		ed.model.select(ed.model.add_part(id, .6, 2.1))
		await frames(16)
		check(ed.view._leg_group.get_child_count() == 0, "%s: no ball on a leg without joints (%d drawn)" % [id, ed.view._leg_group.get_child_count()])

## The ring of actuators opens around the leg, half-way down it, whatever the kind of leg: on those five it had slipped up to the hip.
func case_ring_on_leg() -> void:
	for id in ["pata"] + FITTED:
		await fresh()
		free_legs()
		var i: int = ed.model.add_part(id, .6, 2.1) if id != "pata" else first("pata")
		await frames(16)
		check(ed._open_ring(i, false), "%s: a leg opens the ring" % id)
		await frames(2)
		if ed._ring == null:
			continue
		var box := Rect2()
		for l in ed.view.creature.legs:
			if l.part_index == i and l.side == 1:
				box = ed.view._screen_box(ed.camera, [l.upper, l.lower, l.foot])
		var c: Vector2 = ed._ring.center - ed.stage.global_position
		var hip: Vector2 = ed.camera.unproject_position(ed.view.part_anchor(i).pos)
		check(box.grow(8).has_point(c) and c.y > hip.y + box.size.y * .25, "%s: the ring's middle %s is on the leg %s, below the hip %s" % [id, c, box, hip])
		ed._close_ring()

## A knee ball is as big as the place that answers (14 px), not a ball over the knee.
func case_joint_balls() -> void:
	await fresh()
	free_legs()
	ed.model.select(first("pata"))
	await frames(16)
	check(ed.view._leg_group.get_child_count() > 0, "the chosen leg shows its balls (%d)" % ed.view._leg_group.get_child_count())
	for b in kids(ed.view._leg_group, func(n): return n is MeshInstance3D and n.mesh is SphereMesh, []):
		var r := px(b.global_position, b.mesh.radius * b.global_basis.x.length())
		check(r > 5.0 and r <= 15.0, "%s is %.0f px in radius, 14 px answer" % [b.name, r])

## Undo while a slider or a handle is held: the hand lets go, one history.
func case_undo_in_hand() -> void:
	await fresh()
	var was: String = ed.model.snapshot()
	var i: int = ed.model.add_part("pua", .5, 0.0)
	await click(ed.details_button.get_global_rect().get_center())
	await frames(20)
	var sl: HSlider = kids(ed.right_card, func(n): return n is HSlider, [])[0]
	(ed.drawer_content.get_parent() as ScrollContainer).ensure_control_visible(sl)
	await frames(3)
	var r := sl.get_global_rect()
	await press_at(r.get_center())
	await glide(r.get_center(), r.get_center() + Vector2(50, 0), 3)
	await tap(KEY_Z, true)
	await glide(here, r.get_center() + Vector2(80, 0), 2)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(3)
	check(closed_edit() and not ed._slider_tx, "undo with a slider held leaves no edit open")
	while ed.model.can_undo():
		ed.model.undo()
	check(ed.model.snapshot() == was, "...and undo still ends at the first body")

## The window loses the focus while a part comes from the palette: nothing stays glued to the pointer.
func case_focus_lost() -> void:
	await fresh()
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	await glide(here, Vector2(1000, 200))
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	held = 0                               # the release happened in another window
	await frames(2)
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	to(Vector2(900, 300))
	await frames(2)
	check(closed_edit(), "back in the window the hand is empty (%s, ghost %s)" % [ed._drag.get("kind", "-"), ed._ghost.visible])

func size_of(i: int) -> Vector3:
	for e in ed.view.creature.parts:
		if e.index == i: return (e.node as Node3D).scale
	return Vector3.ZERO

## A part keeps its size after the little pop of a drop, whatever scale it was built with.
func case_drop_size() -> void:
	await fresh()
	for id in ["maza", "cresta", "oreja", "antena"]:
		var i: int = ed.model.add_part(id, .7, .6)
		await frames(3)
		var was := size_of(i)
		ed.view.pulse_part(i)
		await frames(12)
		check(size_of(i).length() > was.length() * 1.05, "%s pops when it lands" % id)
		await frames(40)
		check(size_of(i).is_equal_approx(was), "%s ends at its own size (%.2f -> %.2f)" % [id, was.x, size_of(i).x])

## What the drawer lets the player change, the core takes.
func case_wing() -> void:
	await fresh()
	ed.model.add_part("wing_glider", .7, 1.3)
	await frames(3)
	preload("res://studio/ui/wing_panel.gd")._put(ed.model, first("wing_glider"), "span", 1.2)
	await frames(2)
	_core_rule(ed.model.doc)
	check(broke == "", "a wing with another span can be evolved: %s" % broke)

	ed.model.select(first("wing_glider"))
	await frames(4)
	var fam: OptionButton = ed.panel_box.find_child("WingFamily", true, false)
	check(not fam.is_item_disabled(0) and fam.is_item_disabled(3), "only wings already found can be chosen in the drawer")

func case_apply_then_leave() -> void:
	await fresh()
	ed.model.set_skin("pat", 2)
	ed._nest_apply()
	await frames(2)
	await tap(KEY_ESCAPE)
	await frames(6)
	check(not is_open(), "applied for free and nothing changed since: Esc leaves without asking")
	check(int(island._genome.skin.pat) == 2, "...with the new paint on")

## Open, touch something, leave without keeping it, again and again: nothing is left behind and the world does not move by a tick. `opens=200` for the long one.
func case_open_close() -> void:
	var times := 40                       # one table of the engine that doubles is 1 MB: over 7 openings it looked like a leak, over 80 there is none (.026 MB each)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opens="): times = int(a.substr(6))
	await fresh()
	var marks := []
	var ms := []
	var ms0 := 0
	for k in times:
		if not is_open():
			ms0 = Time.get_ticks_msec()
			await open_editor()
			ms.append(Time.get_ticks_msec() - ms0)
		var tabs: Array = ed.category_tabs.values()
		await click((tabs[k % tabs.size()] as Control).get_global_rect().get_center())
		ed.model.add_part("pua", .3 + .04 * (k % 10), .4 * (k % 5))
		await frames(3)
		await tap(KEY_ESCAPE)
		await frames(3)
		if is_open() and ed.confirm_open():
			await tap(KEY_ESCAPE)          # Esc, Esc always gets out
		await until(func(): return not is_open() and not stage.paused, 8000)
		if not check(not is_open() and not stage.paused, "closing %d goes back to the valley" % k):
			return
		check(canon(island._genome) == opened.genome and balance() == int(opened.balance), "...with the same body and DNA")
		await frames(8)
		if k == mini(4, times / 2) or k == times / 2 or k == times - 1:
			marks.append({"k": k, "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "mb": OS.get_static_memory_usage() / 1048576.0})
	for m in marks: print("   ", m)
	print("    ms to open, first and last: ", ms.slice(0, 3), ms.slice(-3))
	var a: Dictionary = marks[0]
	var z: Dictionary = marks[-1]
	var n: float = maxf(z.k - a.k, 1.0)
	check(absf(z.nodes - a.nodes) / n < 1.0 and (z.orphans - a.orphans) / n < 1.0, "no node is left behind per opening (%.2f nodes, %.2f loose)" % [(z.nodes - a.nodes) / n, (z.orphans - a.orphans) / n])
	check((z.mb - a.mb) / n < .1, "memory does not climb: %.3f MB per opening" % ((z.mb - a.mb) / n))

func mark(k: int) -> Dictionary:
	return {"k": k, "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "objects": Performance.get_monitor(Performance.OBJECT_COUNT), "mb": OS.get_static_memory_usage() / 1048576.0}

## Every evolve loads the world again with another body: 30 of them in a row leave nothing behind. `reloads=N`; `same`: the same body each time.
func case_reloads() -> void:
	var times := 30
	for a in OS.get_cmdline_user_args():
		if a.begins_with("reloads="): times = int(a.substr(8))
	var bodies := []
	for i in 6:                              # the six bodies come round again: what the game keeps per body on purpose is full after the first round
		var g: Dictionary = base.json.genome.duplicate(true)
		if i > 0 and not "same" in OS.get_cmdline_user_args():
			g.parts.append({"type": "pua", "t": .3 + .08 * i, "ang": .4, "size": .5, "len": .3, "level": 1, "tier": 0})
		bodies.append(g)
	var marks := []
	for k in times + 1:
		var j: Dictionary = base.json.duplicate(true)
		j.genome = bodies[k % 6].duplicate(true)
		var err: String = island.load_scenario({"dict": j, "state": base.state, "recipe": ""})
		if err != "" and not check(false, "reload %d: %s" % [k, err]): return
		stage.paused = false
		await frames(30)
		if k % 6 == 0:
			marks.append(mark(k))
			print("   ", marks[-1])
	var a: Dictionary = marks[1]
	var z: Dictionary = marks[-1]
	var n: float = maxf(z.k - a.k, 1.0)
	check(absf(z.nodes - a.nodes) / n < 1.0 and (z.orphans - a.orphans) / n < 1.0 and (z.objects - a.objects) / n < 4.0, "nothing is left behind per reload (%.2f nodes, %.2f loose, %.1f objects)" % [(z.nodes - a.nodes) / n, (z.orphans - a.orphans) / n, (z.objects - a.objects) / n])
	check((z.mb - a.mb) / n < .1, "memory does not climb: %.3f MB per reload" % ((z.mb - a.mb) / n))      # it was 6.8

# ------------------------------------------------------------------ the moments nobody had tried
const EggTask := preload("res://game/stage/egg_task.gd")
func home() -> Dictionary:
	return stage.world.get_setup().nest if stage.world.get_setup().nest is Dictionary else {"x": stage.world.get_setup().nest.x, "z": stage.world.get_setup().nest.y}

## What must hold with the creator open at any moment: the valley stands still, a part can be put on, and leaving gives back the same world.
func opens_and_leaves(what: String) -> void:
	var tick := int(stage.cur.tick)
	var hash_: String = str(stage.world.hash())
	if not check(is_open() and stage.paused, "%s: the creator is open and the valley stands still" % what): return
	await frames(40)
	ed.model.add_part("pua", .5, .4)
	await frames(6)
	check(int(stage.cur.tick) == tick and str(stage.world.hash()) == hash_, "%s: not one tick passes" % what)
	for k in 4:
		if is_open():
			await tap(KEY_ESCAPE)
			await frames(4)
	check(not is_open() and not ui.paused, "%s: Esc leaves, no menu behind" % what)
	await until(func(): return not stage.paused, 8000)
	await frames(10)
	check(int(stage.cur.tick) > tick, "%s: the valley goes on" % what)

## In a fight at the nest E is the dodge: the creator does not open, by the key or by the button of the pause menu's road.
func case_in_a_fight() -> void:
	broke = ""
	check(await begin({"dna": 400, "parts": 2}), "the start is ready " + broke)
	var h := home()
	stage.debug_now({"op": 2, "a": 0, "x": float(h.x) + 3.0, "z": float(h.z)})
	stage.cur = stage.world.state()
	await frames(10)
	var foe: int = stage.cur.entities.size() - 1
	for k in 40:
		if int(stage.cur.active) >= 0: break
		stage.queue_order({"verb": 5, "target": foe})
		await frames(15)
	if not check(int(stage.cur.active) >= 0, "a fight at the nest has begun"): return
	await tap(KEY_E)
	await frames(10)
	check(not is_open() and not ui.paused, "E in a fight opens nothing")
	sui.open_nest_editor()
	await frames(4)
	check(not is_open() and not stage.paused, "nor does any other road to the creator")

## Dead: nothing opens until the creature is back; then it opens as always.
func case_after_dying() -> void:
	broke = ""
	check(await begin({"dna": 400, "parts": 2}), "the start is ready " + broke)
	var h := home()
	stage.debug_now({"op": 2, "a": 3, "x": float(h.x) + 3.0, "z": float(h.z)})
	stage.cur = stage.world.state()
	await frames(10)
	var foe: int = stage.cur.entities.size() - 1
	for k in 600:
		if int(stage.cur.respawn_ticks) > 0: break
		if int(stage.cur.active) < 0: stage.queue_order({"verb": 5, "target": foe})
		else: stage.debug_now({"op": 4, "id": 0, "x": 1.0, "z": 1.0})
		await frames(15)
	if not check(int(stage.cur.respawn_ticks) > 0, "the creature died"): return
	await tap(KEY_E)
	await frames(4)
	check(not is_open(), "E while dead opens nothing")
	await until(func(): return int(stage.cur.respawn_ticks) == 0 and bool(stage.cur.parts.can_edit) and not stage.paused, 60000)
	await frames(60)
	await tap(KEY_E)
	await frames(6)
	await opens_and_leaves("after dying")

## The scout walks away with the egg: the creator opens, and the theft waits.
func case_in_a_theft() -> void:
	broke = ""
	var err: String = island.load_scenario({"dict": base.json.duplicate(true), "state": base.state, "recipe": ""})
	check(err == "", "the start is ready " + err)
	stage.paused = false
	var was: float = stage.timescale
	stage.timescale = 8.0
	await until(func(): return EggTask.phase(stage.cur) == "scout", 120000)
	stage.timescale = was
	if not check(EggTask.phase(stage.cur) == "scout", "the scout has the egg ('%s', tick %d)" % [EggTask.phase(stage.cur), stage.cur.tick]): return
	if not bool(stage.cur.parts.can_edit):
		var h := home()
		stage.debug_now({"op": 1, "id": 0, "x": float(h.x), "z": float(h.z) + 1.5})
		await frames(10)
	var id: int = EggTask.carrier(stage.cur, EggTask.mound(stage.cur))
	var at := Vector2(stage.cur.entities[id].x, stage.cur.entities[id].z)
	await tap(KEY_E)
	await frames(6)
	await opens_and_leaves("in a theft")
	check(EggTask.phase(stage.cur) == "scout" and Vector2(stage.cur.entities[id].x, stage.cur.entities[id].z).distance_to(at) < 6.0, "the scout is where it was, with the egg")

## With the first steps on, the creator opens and answers.
func case_in_the_tutorial() -> void:
	broke = ""
	check(await begin({"dna": 400, "parts": 2}), "the start is ready " + broke)
	game.settings["first_steps_in_tests"] = true
	island.first_steps.replay()
	await frames(60)
	await tap(KEY_E)
	await frames(60)
	var there: bool = is_instance_valid(island.first_steps.editor_strip)
	check(there == island.first_steps._can_grow(stage.cur), "opened before its task the creator teaches nothing yet (strip %s); at its task: the pictures of creator_int_hand steps" % there)
	await opens_and_leaves("in the tutorial")
	game.settings["first_steps_in_tests"] = false

## Esc, P and the window losing the focus with a part in the hand: the part goes back, the menu never opens on top.
func case_pause_mid_drag() -> void:
	for how in ["esc", "p", "focus"]:
		await fresh(400, 2)
		ed.select_category("weapons"); ed.set_palette_open(true)
		await frames(10)
		var text: String = ed.model.snapshot()
		await press_at(ed.palette_buttons["pua"].get_global_rect().get_center())
		await glide(ed.palette_buttons["pua"].get_global_rect().get_center(), body_at(.5, .4))
		check(not ed._drag.is_empty(), "a part is in the hand")
		match how:
			"esc": await tap(KEY_ESCAPE)
			"p": await tap(KEY_P)
			"focus": ed.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		await frames(6)
		check(is_open() and not ui.paused, "%s mid-drag: still in the creator, no menu" % how)
		button(MOUSE_BUTTON_LEFT, false)
		await frames(6)
		check(ed._drag.is_empty() and ed.model._depth == 0, "%s mid-drag: the hand is empty after letting go" % how)
		if how != "p": check(ed.model.snapshot() == text, "%s mid-drag: the body is as before" % how)

## A263.6: "Hecho" with another shape changes the player and not the siblings (their paint follows); a save keeps that; evolving changes them all.
func case_siblings_shape() -> void:
	await fresh(400, 2)
	var look := func() -> Array:                 # [player's thickness, siblings' thickness, player's paint, siblings' paint]
		var r := [0.0, [], "", []]
		for i in stage.cur.entities.size():
			if i > 0 and not bool(stage.cur.entities[i].get("family", false)): continue
			var g: Dictionary = island.hosts[i].driver.body.genome
			if i == 0: r[0] = snappedf(g.nodes[3].r, .001); r[2] = str(g.skin.cA)
			else: r[1].append(snappedf(g.nodes[3].r, .001)); r[3].append(str(g.skin.cA))
		return r
	var same := func(l: Array, v) -> bool: return not l.is_empty() and l.all(func(x): return x == v)
	var a: Array = look.call()
	check(same.call(a[1], a[0]), "at the start all have one shape %s" % [a])
	ed.model.set_node_radius(3, float(ed.model.doc.nodes[3].r) * 1.3)
	ed.model.set_skin("cA", "#3366aa")
	await frames(4)
	await click(ed.done_button.get_global_rect().get_center())
	await until(func(): return not is_open() and not stage.paused, 8000)
	await frames(10)
	var b: Array = look.call()
	check(b[0] > a[0] * 1.2 and same.call(b[1], a[0]), "Done: the player is thicker, the siblings are not %s" % [b])
	check(b[2] == "#3366aa" and same.call(b[3], "#3366aa"), "...and all wear the new paint")
	var sc = load("res://devtools/scenario.gd").build(stage, island.scenario_ctx(), "save", "family", "", false)
	check(island.load_scenario({"dict": JSON.parse_string(JSON.stringify(sc.json)), "state": sc.state, "recipe": ""}) == "" and look.call() == b, "a save keeps it %s" % [look.call()])
	stage.paused = false
	await open_editor()
	ed.model.add_part("pua", .5, .4)
	await frames(4)
	await click(ed.done_button.get_global_rect().get_center())
	await until(func(): return not is_open() and not stage.paused, 20000)
	await frames(10)
	var c: Array = look.call()
	check(int(stage.world.state().ancestry.count) >= 2 and c[0] == b[0] and same.call(c[1], b[0]), "evolving: the siblings take the shape %s" % [c])

## A261 in the real valley: what the shape changes (looks) and what it does not (the C body, the nest), over a visit, a save and an evolution; and a save from before
## the limits, with a body beyond them, comes in as it is. `old=<save.json>`: also a real save of an older build.
func case_shape_line() -> void:
	const Shape := preload("res://studio/shape_limits.gd")
	await fresh(400, 2)
	var first := JSON.stringify(island._genome)
	var body := func() -> Array:
		var e: Dictionary = stage.world.state().entities[0]
		return [int(e.radius_cm), island.props.nest_scale]
	var was: Array = body.call()
	check(ed.model.limited() and JSON.stringify(island._line_genome) == first, "the editor measures from the first body")
	check(not ed.category_tabs["legs"].visible and ed.view.leg_handles(2).is_empty(), "no legs on the shelf, no joints to pull")
	var leg := Vector2.ZERO
	for l in ed.view.creature.legs:
		var at: Vector2 = ed.view._screen_box(ed.camera, [l.lower]).get_center()
		var pk: Dictionary = ed._pick(at)
		if pk.kind == "part" and ed.parts_db.is_leg(ed.model.doc.parts[pk.part].type): leg = at + ed.stage.global_position
	var zoom: float = ed._zoom
	to(leg)
	await notches(true, 40)
	check(leg != Vector2.ZERO and is_equal_approx(ed.model.shape().lift, .2) and ed._zoom == zoom, "forty notches over a leg: twenty centimetres and no zoom %s %s" % [ed.model.shape().lift, ed._zoom - zoom])
	await notches(false, 60)
	check(ed.model.shape().lift == 0.0 and ed._zoom == zoom, "and back down %s" % [ed.model.shape().lift])
	ed.model.begin()
	for i in 7: ed.model.set_node_radius(i, float(ed.model.doc.nodes[i].r) * 3.0)
	ed.model.end()
	ed.model.bend_end(0, ed.model.doc.nodes[0].y, ed.model.doc.nodes[0].z - 3.0)
	await frames(4)
	var s: Dictionary = ed.model.shape()
	check(is_equal_approx(s.fat, 1.5) and is_equal_approx(s.tail, .4), "thickness and tail stop %s" % [s])
	await click(ed.done_button.get_global_rect().get_center())
	await until(func(): return not is_open() and not stage.paused, 8000)
	await frames(10)
	check(body.call() == was, "a long thick body keeps the circle and the nest %s %s" % [was, body.call()])
	check(JSON.stringify(island._line_genome) == first, "the reference is still the first body")
	await open_editor()
	ed.model.add_part("pua", .5, .4)
	await frames(4)
	await click(ed.done_button.get_global_rect().get_center())
	await until(func(): return not is_open() and not stage.paused, 20000)
	await frames(10)
	check(int(stage.world.state().ancestry.count) >= 2 and body.call() == was and JSON.stringify(island._line_genome) == first, "evolving keeps them too %s" % [body.call()])
	# a save of before: no first body in it, and a shape no handle makes today
	var sc = load("res://devtools/scenario.gd").build(stage, island.scenario_ctx(), "save", "old", "", false)
	var text: Dictionary = JSON.parse_string(JSON.stringify(sc.json))
	check(not text.line_genome.is_empty(), "a save says which was the first body")
	text.erase("line_genome")
	for n in text.genome.nodes:
		n.r = float(n.r) * 1.7
	text.genome.nodes[0].z = float(text.genome.nodes[0].z) - 1.2
	var want := canon(text.genome)
	check(island.load_scenario({"dict": text, "state": sc.state, "recipe": ""}) == "" and canon(island._genome) == want and canon(island._line_genome) == want, "an old save with an extreme body loads as it is")
	stage.paused = false
	await open_editor()
	check(canon(ed.model.doc.nodes) == canon(JSON.parse_string(want).nodes), "and the editor opens it as it is")
	await frames(4)
	ed._on_exit()
	await frames(6)
	check(canon(island._genome) == want, "and leaves it as it was")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("old="):
			var file := a.substr(4)
			var parsed: Dictionary = load("res://devtools/scenario.gd").read(file)
			check(parsed.get("ok", false) and not parsed.dict.has("line_genome"), "%s is an old save %s" % [file, parsed.get("error", "")])
			var g := canon(parsed.dict.genome)
			check(island.load_scenario(parsed) == "" and canon(island._genome) == g, "it loads and its body is the same")
			stage.paused = false
			await frames(30)
			check(await open_and_see(g), "and its editor opens")

func open_and_see(want: String) -> bool:
	await open_editor()
	return is_open() and canon(ed.model.doc.nodes) == canon(JSON.parse_string(want).nodes)

func finish_all() -> void:
	print("creator solid: %d checks, %d failures" % [checks, fails])
	OS.remove_logger(log)
	quit(1 if fails else 0)

func _run() -> void:
	t_boot = Time.get_ticks_msec()
	if not await boot():
		check(false, "the valley opens")
		return finish_all()
	var want := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("case="):
			want = a.substr(5)
	for m in get_script().get_script_method_list():
		if String(m.name).begins_with("case_") and (want == "" or m.name.substr(5) in want.split(",")):
			print("-- ", m.name.substr(5))
			log.lines.clear()
			await call(m.name)
			check(log.lines.is_empty(), "%s: a clean log %s" % [m.name.substr(5), str(log.lines.slice(0, 2))])
	finish_all()
