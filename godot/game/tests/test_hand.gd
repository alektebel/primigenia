extends "res://game/tests/editor_fuzz.gd"
# creator package 2: the hand (docs/briefs/creator-hand-camera.md). One case per row of the plan, with the mouse and the keys in the real valley, E at the nest.
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_hand.gd [-- case=<name,name>]
#   ... -- fuzz seeds=1-4 steps=80 noshrink      the fuzz bot with this package's hand: tabs by click, the arc instead of the bead and the tilt dot
const EMPTY := Vector2(1000, 150)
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

# ------------------------------------------------------------------ helpers
func fresh(dna := 400, parts := 2, size := Vector2i(1280, 720)) -> void:
	broke = ""
	check(await begin({"dna": dna, "parts": parts}), "the start is ready " + broke)
	if size != Vector2i(1280, 720):
		await resize(size)
	await open_editor()
	await frames(40)
	broke = ""

func types() -> Array:
	return ed.model.doc.parts.map(func(p): return p.type)

func body_at(t: float, ang: float) -> Vector2:
	return stage_pt(ed.view.part_anchor_at(t, ang))

func press_at(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	to(p)
	await frames(2)
	button(b, true)
	await frames(1)

func glide(b: Vector2, n := 6) -> void:
	var a := here
	for i in n:
		to(a.lerp(b, float(i + 1) / n))
		await frames(1)

func wheel(n: int, up := true) -> void:
	for k in n:
		button(MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, true)
		button(MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, false)

func hand_empty() -> bool:
	return ed.model._depth == 0 and ed.view._hidden_part < 0 and not ed._ghost.visible and ed._drag.is_empty() and ed._pending_type == ""

## Every sentence a player could read in the scene: the line at the bottom and nothing else.
func sentence() -> String:
	return ed.hint_label.text if ed.hint_label.visible else ""

# ------------------------------------------------------------------ row 3
## From every tab straight to every tile of it at 600 px/s (10 px a frame): the panel stays on that tab. And a hand that only passes opens nothing.
func case_tabs() -> void:
	await fresh(400, 2)
	to(EMPTY)
	await frames(2)
	if ed.palette_open:
		ed.set_palette_open(false)
	var tabs: Array = ed.category_tabs.values()
	to(tabs[0].get_global_rect().get_center())
	await frames(2)
	await glide(tabs[-1].get_global_rect().get_center(), 20)
	check(not ed.palette_open, "a hand passing over the tabs opens nothing")
	var ways := 0
	var bad := []
	for c in ed.category_tabs:
		if not ed.category_tabs[c].visible: continue                # the alpha has no legs on the shelf (A261.1)
		var from: Vector2 = ed.category_tabs[c].get_global_rect().get_center()
		await click(from)
		check(ed.palette_open and ed.current_category == c, "a click opens %s" % c)
		for id in ed.parts_db.ids_in(c):
			var b: Button = ed.palette_buttons[id]
			if not reachable(b):
				continue
			to(from)
			var at: Vector2 = b.get_global_rect().get_center()
			await glide(at, maxi(2, int(from.distance_to(at) / 10.0)))
			ways += 1
			if ed.current_category != c:
				bad.append("%s -> %s ends on %s" % [c, id, ed.current_category])
				await click(from)
	check(bad.is_empty() and ways > 10, "%d straight ways from a tab to a tile, none changes the tab %s" % [ways, bad])
	check(root.gui_get_focus_owner() == null, "a click leaves no key focus on the palette")
	await tap(KEY_ENTER)
	await frames(4)
	check(not is_open(), "so Enter is still Done")

# ------------------------------------------------------------------ rows 12 and 17
## The picture of a part over its own palette is plain; red is only for a wrong place in the scene.
func case_no_red_in_panel() -> void:
	await fresh()
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	var bad := 0
	for k in 12:
		to(b.get_global_rect().get_center() + Vector2(-60 + k * 8, 6 * (k % 3)))
		await frames(1)
		if ed._ghost.modulate != Color.WHITE:
			bad += 1
	check(bad == 0 and ed._ghost.visible, "12 places over the palette, red in %d" % bad)
	await tap(KEY_ESCAPE)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)

## A number floats up only when there is something to pay.
func case_no_zero() -> void:
	await fresh()
	var said := []
	ed.creator_event.connect(func(n: String, d: Dictionary): if n == "cost_popup_shown": said.append(int(d.cost)))
	await place("pua", .5, 0.0)
	await frames(40)
	check(said == [8], "the first spike says what it costs (%s)" % str(said))
	var i := types().rfind("pua")
	await press_at(part_pt(i))
	await glide(body_at(.62, .3))
	button(MOUSE_BUTTON_LEFT, false)
	await frames(40)
	check(said == [8], "moving it says nothing (%s)" % str(said))
	await place("pua", .4, .6)
	await frames(40)
	check(said == [8] and types().count("pua") == 2, "a second one is free at the nest and says nothing (%s)" % str(said))

func place(id: String, t: float, ang: float) -> int:
	var before := types().size()
	var b = await tile(id)
	if not check(b != null, "the tile of %s can be reached" % id):
		return -1
	await press_at(b.get_global_rect().get_center())
	await glide(body_at(t, ang))
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	return types().size() - 1 if types().size() > before else -1

# ------------------------------------------------------------------ row 8
func anchor_px(i: int) -> Vector2:
	var p: Dictionary = ed.model.doc.parts[i]
	var a := body_at(float(p.t), float(p.ang))
	var b := body_at(float(p.t), -float(p.ang))
	return a if a.distance_to(here) <= b.distance_to(here) else b

## A part taken anywhere on its surface stays under the hand: at the first step its base moves as the pointer does.
func case_grip() -> void:
	for at in [[.5, 0.0, "pua"], [.35, .9, "pua"], [.62, 1.3, "placa"], [.85, .5, "cuerno"], [.5, 2.6, "pua"]]:
		await fresh(400, 2)
		var i: int = ed.model.add_part(at[2], at[0], at[1])
		await frames(30)
		var r: Rect2 = _box(i)
		var from: Vector2 = r.get_center() + ed.stage.global_position + Vector2(0, -r.size.y * .3)
		if ed._pick(from - ed.stage.global_position).part != i:
			from = part_pt(i)
		if not check(ed._pick(from - ed.stage.global_position).part == i, "%s at t %.2f ang %.1f can be taken" % [at[2], at[0], at[1]]):
			continue
		await press_at(from)
		var was := anchor_px(i)
		to(from + Vector2(5, 0))               # past the 4 px that make a drag
		await frames(1)
		var jump := (anchor_px(i) - was - Vector2(5, 0)).length()
		# a base under another part or behind the curve of the body has no skin of its own to follow: there it may give a little more
		var hidden: bool = absf(ed._drag.grip.da) > .3
		check(jump < (6.0 if hidden else 2.0), "%s at t %.2f ang %.1f, taken %.0f px from its base%s, jumps %.1f px" % [at[2], at[0], at[1], from.distance_to(was), " (hidden)" if hidden else "", jump])
		button(MOUSE_BUTTON_LEFT, false)
		await frames(1)

func _box(i: int) -> Rect2:
	for e in ed.view.creature.parts:
		if e.index == i:
			return ed.view._screen_box(ed.camera, [e.node])
	return Rect2()

# ------------------------------------------------------------------ row 7
## The first place straight out of the body from `inside`, `px` away from the skin.
func beside(inside: Vector2, dir: Vector2, px: float) -> Vector2:
	var p := inside
	while not ed._hit_body(p - ed.stage.global_position).is_empty():
		p += dir
	return p + dir * px

func case_snap() -> void:
	await fresh()
	var n := types().size()
	for d in [Vector2.UP, Vector2.DOWN]:
		var b = await tile("pua")
		await press_at(b.get_global_rect().get_center())
		await glide(EMPTY)
		await glide(beside(body_at(.45, PI * .5), d, 40.0), 8)
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		n += 1
		check(types().size() == n and types()[-1] == "pua", "let go 40 px %s the body, the spike is on it (%d parts)" % ["over" if d == Vector2.UP else "under", types().size()])
	var b2 = await tile("pua")
	await press_at(b2.get_global_rect().get_center())
	await glide(EMPTY)
	await glide(beside(body_at(.45, PI * .5), Vector2.UP, 90.0), 8)
	check(types().size() == n, "90 px away it is still in the hand")
	# along the back, on the very edge and up to 12 px off it: on the body at every step
	var off := 0
	var steps := 0
	for k in 41:
		var t := .2 + .55 * k / 40.0
		to(beside(body_at(t, PI * .5), Vector2.UP, 6.0 + 6.0 * sin(k * 1.3)))
		await frames(1)
		steps += 1
		if k > 0 and types().size() != n + 1:
			off += 1
	check(off == 0, "%d steps along the back, off the body in %d" % [steps, off])
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(hand_empty(), "nothing is left in the hand")

func mine(_case: String) -> bool:
	return true

# ------------------------------------------------------------------ row 13
func case_palette_stays() -> void:
	await fresh()
	var n := types().size()
	var b = await tile("pua")
	for at in [[.35, 0.0], [.5, .5], [.65, 0.0]]:
		if not check(reachable(b) and ed.palette_open, "the tile is there without opening anything"):
			return
		await press_at(b.get_global_rect().get_center())
		await glide(body_at(at[0], at[1]))
		button(MOUSE_BUTTON_LEFT, false)
		await frames(50)
	check(types().size() == n + 3, "three parts from one opening (%d)" % (types().size() - n))
	to(EMPTY)
	await frames(90)
	check(ed.palette_open, "it stays while the hand only wanders")
	await press_at(part_pt(types().rfind("pua")))
	await glide(body_at(.7, .4), 40)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(6)
	check(not ed.palette_open, "half a second of work on the body puts it away")

# ------------------------------------------------------------------ row 6
## The real part comes out of the panel with the hand, red while letting go there means no, and no sentence is needed.
func case_carry() -> void:
	await fresh()
	var said := []
	for id in ["pua", "wing_glider", "cuerno", "fauces"]:
		var b = await tile(id)
		if b == null:
			check(false, "the tile of %s can be reached" % id)
			continue
		await press_at(b.get_global_rect().get_center())
		to(EMPTY - Vector2(20, 10))                  # one flick out of the panel
		var n := 0
		while n < 10 and not ed._hand.holding():
			await frames(1)
			n += 1
		check(ed._hand.holding() and n <= 2 and not ed._ghost.visible, "%s is in the hand %d frames after the drag starts" % [id, n])
		if not ed._hand.holding():
			button(MOUSE_BUTTON_LEFT, false)
			continue
		await glide(EMPTY, 3)
		var node: Node3D = ed._hand.shown_node()
		var at := stage_pt(node.global_position)
		check(at.distance_to(here) < 2.0 and ed._hand.red(), "...its base %.1f px from the pointer, red (it is on nothing)" % at.distance_to(here))
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		check(meshes.size() > 0 and meshes.any(func(m): return m.is_visible_in_tree() and m.mesh != null and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "...%d meshes of it, and it casts a shadow" % meshes.size())
		check(ed._hand._lamp.visible, "...the nearest flank is lit")
		said.append(sentence())
		var before := types().size()
		await glide(body_at(.55, .6))
		check(types().size() == before + 1 and not ed._hand.holding(), "...on the body the body wears it and the hand is empty")
		said.append(sentence())
		await glide(EMPTY)
		check(types().size() == before and ed._hand.holding(), "...off again it is in the hand")
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		check(hand_empty() and not ed._hand.holding(), "...let go on nothing: gone")
	# a placed part, pulled off
	var i := await place("pua", .5, 0.0)
	await press_at(part_pt(i))
	await glide(EMPTY)
	check(ed._hand.red() and not ed._ghost.visible, "a placed part pulled off is the real one in the hand, red")
	said.append(sentence())
	await glide(ed.palette_card.get_global_rect().get_center())
	check(ed._ghost.visible and ed._ghost.modulate == Color.WHITE and not ed._hand.holding(), "over the palette it is its picture, plain")
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(types().find("pua") < 0 and hand_empty(), "let go there it is off")
	check(said.all(func(s): return s == ""), "not a sentence on the way (%s)" % str(said))

## A click on a tile, then a click on the body: the part comes along without a button held, and Esc drops it.
func case_carry_click() -> void:
	await fresh()
	var b = await tile("pua")
	await click(b.get_global_rect().get_center())
	check(ed._pending_type == "pua" and sentence() == "", "a click on the tile arms it without a word")
	await glide(EMPTY)
	check(ed._hand.holding() and not ed._hand.red(), "the part follows the pointer")
	await glide(body_at(.5, .5))
	var n := types().size()
	check(ed._hand.holding(), "over the body it lies on the skin")
	await click(here)
	check(types().size() == n + 1 and not ed._hand.holding() and hand_empty(), "a second click places it")
	await click(b.get_global_rect().get_center())
	await glide(EMPTY)
	await tap(KEY_ESCAPE)
	check(is_open() and not ed._hand.holding() and hand_empty(), "Esc lets it go and the creator stays")

# ------------------------------------------------------------------ row 14
## From the side, from above and from behind: the wheel on each vertebra that can be seen changes that one (A141.1), whatever leg or part lies under the skin.
func case_rail() -> void:
	for look in [["side", 0.0, 0.0], ["above", 0.0, 1.0], ["three-quarter behind", 2.4, .35]]:
		await fresh(400, 2)
		ed._yaw += look[1]
		ed._pitch = clampf(ed._pitch + look[2], -.02, 1.2)
		await frames(60)
		var N: int = ed.model.doc.nodes.size()
		var tried := 0
		var wrong := []
		for n in N - 1 if ed.model.limited() else N:      # the head keeps its size in the alpha (A261)
			var v := -1
			for k in ed.view.column.points.size():
				if ed.view.control_for(k) == n and (v < 0 or absf(ed.view.column.addresses[k] - n) < absf(ed.view.column.addresses[v] - n)):
					v = k
			to(body_at(.45, PI * .5))
			await frames(14)                 # the rail lights up
			var at := stage_pt(ed.view.column.points[v])
			to(at)
			await frames(3)
			var pp: Dictionary = ed.view.pick_part(ed.camera, at - ed.stage.global_position)
			if not pp.is_empty() and pp.exact:
				var skin: Dictionary = ed._hit_body(at - ed.stage.global_position)
				if skin.is_empty() or ed.camera.global_position.distance_to(skin.point) >= pp.t - .01:
					continue                 # a part really lies in front of this one
			var r: float = ed.model.doc.nodes[n].r
			var parts := canon(ed.model.doc.parts)
			wheel(2)
			await frames(2)
			tried += 1
			if not (float(ed.model.doc.nodes[n].r) > r) or canon(ed.model.doc.parts) != parts:
				wrong.append(n)
			await frames(30)
			await tap(KEY_Z, true)
			await frames(4)
		check(tried >= N / 2 and wrong.is_empty(), "%s: %d of %d vertebrae show, the wheel misses %s" % [look[0], tried, N, wrong])

# ------------------------------------------------------------------ row 10
## Every part the core gives a move to carries that move's glyph beside its price; no other does; nothing is called cosmetic.
func case_move_icons() -> void:
	await fresh(3000, 2)
	var src := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../core/src/stage_parts.c"))
	var rows := RegEx.create_from_string("\\{\"(\\w+)\",\\d+,(\\d),(\\d),(\\d),(\\d),(\\d)\\}").search_all(src)
	var want := {}
	var ids := []
	for r in rows:
		ids.append(r.get_string(1))
		var c := [2, 3, 4, 5, 6].map(func(k): return int(r.get_string(k)))
		var g: String = "bite" if c[0] > 0 else ("charge" if c[1] > 0 else ("spit" if c[2] > 0 else ("tail" if c[3] > 0 else ("guard" if c[4] > 0 else ""))))
		if g != "":
			want[ids[-1]] = g
	var glyph := {"CLAW_SWIPE": "fang", "PECK": "bite", "POUNCE": "pounce", "QUILL_VOLLEY": "quill", "ROAR": "roar", "STOMP": "stomp", "SPINE_VOLLEY": "bone"}      # ui/glyphs.gd
	for r in RegEx.create_from_string("\\[(\\d+)\\]=1u<<CB_(\\w+)").search_all(src):
		var id: String = ids[int(r.get_string(1))]
		if not want.has(id):
			want[id] = glyph[r.get_string(2)]
	want["fire_gland"] = "flame"               # the comment of its row: the organ of the flamethrower, a task's reward
	check(ids.size() == 49 and want.size() > 20, "the core's tables: %d parts, %d with a move" % [ids.size(), want.size()])
	var bad := []
	for id in ed.palette_buttons:
		var ic = ed.palette_buttons[id].get_node_or_null("Move")
		var has: String = ic.texture.resource_path.get_file().get_basename() if ic != null else ""
		if has != want.get(id, ""):
			bad.append([id, has, want.get(id, "")])
	check(bad.is_empty(), "every tile shows the move the core gives, and no other: %s" % str(bad))
	var words := []
	for id in ed.palette_buttons:
		var b: Button = ed.palette_buttons[id]
		ed._palette_hover(id, true)
		if b.tooltip_text != "" and b.tooltip_text != ed.i18n.part_name(id):
			words.append(b.tooltip_text)
		ed._palette_hover(id, false)
	check(words.is_empty(), "a tile says its name and its price and nothing else (%s)" % str(words.slice(0, 2)))

# ------------------------------------------------------------------ row 19
func case_balance() -> void:
	await fresh(400, 2)
	var have := balance()
	check(ed.dna_label.text == str(have), "the card says %d" % have)
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	await glide(EMPTY)
	check(ed.dna_label.text == str(have), "in the air nothing is spent yet")
	to(body_at(.5, .4))
	await frames(1)
	check(ed._drag.get("over", false) and ed.dna_label.text == str(have - 8), "on the frame the spike touches the body it says %s" % ed.dna_label.text)
	await glide(EMPTY)
	check(ed.dna_label.text == str(have), "off again it is all there")
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)
	await place("pua", .5, 0.0)
	await frames(30)
	check(ed.dna_label.text == str(have - 8) and "8" in ed.done_button.text, "placed: %s, and the button says '%s'" % [ed.dna_label.text, ed.done_button.text])
	await press_at(part_pt(types().rfind("pua")))
	await glide(EMPTY)
	check(ed.dna_label.text == str(have) and not "8" in ed.done_button.text, "pulled off, still in the air: its DNA is back (%s, '%s')" % [ed.dna_label.text, ed.done_button.text])
	check(ed.palette_buttons["pua"].get_node("Cost").text == "8", "...and its tile asks for the price again (%s)" % ed.palette_buttons["pua"].get_node("Cost").text)
	await glide(body_at(.5, .4))
	check(ed.dna_label.text == str(have - 8), "back on the body it is spent again on the first touch")
	await glide(EMPTY)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(ed.dna_label.text == str(have) and types().find("pua") < 0, "let go off the body: gone, and the DNA stays")
	await place("pua", .5, 0.0)
	await tap(KEY_ESCAPE)
	await frames(4)
	check(not is_open() and balance() == have and canon(island._genome) == opened.genome, "Esc leaves without asking: same body, %d DNA" % balance())
	check(not stage.paused, "and the world runs again")

# ------------------------------------------------------------------ A260.6 and .7
## Every way of leaving without evolving drops the sketch in silence; behind the creator nothing ticks.
func case_leave_silent() -> void:
	for how in ["esc", "cancel", "back"]:
		await fresh(400, 2)
		var t: int = int(stage.world.state().tick)
		var h: Variant = stage.world.hash()
		var have := balance()
		await place("pua", .5, 0.0)
		await press_at(part_pt(types().find("pata")))
		button(MOUSE_BUTTON_LEFT, false)
		await tap(KEY_ESCAPE)                # the actuator ring, if it opened, or nothing
		if is_open():
			await frames(60)
			check(stage.paused and int(stage.world.state().tick) == t and stage.world.hash() == h, "%s: the world stands still (tick %d)" % [how, t])
			match how:
				"esc": await tap(KEY_ESCAPE)
				"cancel": await click(ed.cancel_button.get_global_rect().get_center())
				"back": await click(ed.top_bar.get_child(0).get_global_rect().get_center())
		await frames(5)
		check(not is_open() and balance() == have and canon(island._genome) == opened.genome, "%s: out at once, the same body and %d DNA" % [how, balance()])

# ------------------------------------------------------------------ row 15
func case_shiver() -> void:
	await fresh()
	var i := await place("pua", .5, 0.0)
	await frames(60)
	await press_at(part_pt(i))
	await glide(EMPTY)
	check(ed._handles().is_empty() or not ed._show_arc(), "no handle is left where the part was")
	button(MOUSE_BUTTON_LEFT, false)
	var most := 0.0
	var n := 0
	for k in 40:
		await frames(1)
		most = maxf(most, absf(ed.view.rotation.z))
		if ed.view.rotation.z != 0.0:
			n = k + 1
	check(most > .02 and n > 6 and n <= 19, "off: the body rolls up to %.1f degrees for %.2f s" % [rad_to_deg(most), n / 60.0])
	check(ed.view.rotation == Vector3.ZERO and ed.model.selected == -1, "...and stands exactly as before, with nothing chosen")
	check(not ed._spine_hover and ed.view.spine_alpha() < .05, "...and its spine is not lit, the pointer is far from it (%.2f)" % ed.view.spine_alpha())
	i = await place("pua", .5, 0.0)
	await frames(60)
	await tap(KEY_DELETE)
	most = 0.0
	for k in 10:
		await frames(1)
		most = maxf(most, absf(ed.view.rotation.z))
	check(types().find("pua") < 0 and most == 0.0, "the Delete key takes it off without a show")

# ------------------------------------------------------------------ row 16
## One thin arc turns the chosen part and the wheel sizes it. The part follows the pointer round its base, degree for degree, from wherever the arc is taken.
func case_arc() -> void:
	for at in [[.5, 0.0], [.45, .7], [.55, 2.5], [.6, PI * .5]]:
		await fresh()
		var i := await place("pua", at[0], at[1])
		if not check(i >= 0, "a spike at t %.2f ang %.1f" % at):
			continue
		await frames(60)
		ed.model.select(i)
		await frames(20)
		var hs: Dictionary = ed._handles()
		var where := "t %.2f ang %.1f" % at
		check(hs.has("rot") and not hs.has("tilt") and ed._show_arc() and ed._arc_a == 1.0, "%s: one arc, no second handle" % where)
		var old: Array = ed.view._rings + [ed.view._rot_bead, ed.view._ring_green]
		check(old.all(func(n): return n.layers == 0), "%s: the rings and the bead are not drawn" % where)
		var o: Vector2 = ed.stage.global_position
		var a0: float = hs.a + .4
		var rot0: float = ed.model.doc.parts[i].rot if ed.model.doc.parts[i].has("rot") else 0.0
		await press_at(hs.c + Vector2.from_angle(a0) * hs.r + o)
		if not check(ed._drag.get("kind", "") == "rot", "%s: the arc is taken at its side" % where):
			button(MOUSE_BUTTON_LEFT, false)
			continue
		var tip0 := _screen_turn(i, hs.c)
		for k in 20:
			to(hs.c + Vector2.from_angle(a0 + deg_to_rad(40.0) * (k + 1) / 20.0) * hs.r + o)
			await frames(1)
		var turned := absf(wrapf(ed.model.doc.parts[i].rot - rot0, -PI, PI))
		check(absf(rad_to_deg(turned) - 40.0) < 1.0, "%s: 40 degrees of pointer turn it %.1f" % [where, rad_to_deg(turned)])
		await frames(3)
		var seen := wrapf(_screen_turn(i, hs.c) - tip0, -PI, PI)
		check(seen > .1, "%s: on the screen it turns the way the hand goes (%.0f degrees)" % [where, rad_to_deg(seen)])
		button(MOUSE_BUTTON_LEFT, false)
		await frames(2)
		await tap(KEY_Z, true)
		check(absf(wrapf(ed.model.doc.parts[i].get("rot", 0.0) - rot0, -PI, PI)) < 1e-4, "%s: one undo takes the whole turn back" % where)

## Where the part's own "up" along the skin points on the screen, for the copy the arc is on.
func _screen_turn(i: int, c: Vector2) -> float:
	var p: Dictionary = ed.model.doc.parts[i]
	var best := 0.0
	var bd := INF
	for side in [1, -1]:
		var ax: Dictionary = ed.view.surface_axes(i, side)
		var s: Vector2 = ed.camera.unproject_position(ax.p)
		if s.distance_to(c) < bd:
			bd = s.distance_to(c)
			var a: float = float(p.get("rot", 0.0)) * side
			best = (ed.camera.unproject_position(ax.p + (ax.x * -sin(a) + ax.y * cos(a)) * .05) - s).angle()
	return best

func case_arc_wheel() -> void:
	await fresh()
	var i := await place("pua", .5, 0.0)
	await frames(60)
	ed.model.select(i)
	await frames(10)
	var hs: Dictionary = ed._handles()
	var dist: float = ed._dist_goal
	var size: float = ed.model.doc.parts[i].size
	to(hs.rot + ed.stage.global_position - (hs.rot - hs.c) * .1)
	await frames(2)
	if ed._pick(here - ed.stage.global_position).kind != "node":
		wheel(2)
		await frames(2)
		check(ed.model.doc.parts[i].size > size and ed._dist_goal == dist, "the wheel inside the arc makes the spike bigger (%.2f -> %.2f), the camera stays" % [size, ed.model.doc.parts[i].size])
	to(part_pt(i))
	wheel(60)
	await frames(2)
	check(ed._scale_fx.get("limit", false) and sentence() == "", "at its biggest the arc turns red, without a word")
	await frames(40)
	for k in ["node", "part"]:
		await press_at(body_at(.35, .2) if k == "node" else part_pt(i))
		await glide(here + Vector2(30, 0), 5)
		if ed._drag.get("kind", "") != "cam":
			check(not ed._show_arc(), "holding a %s the arc is gone" % ed._drag.kind)
		button(MOUSE_BUTTON_LEFT, false)
		await frames(3)

# ------------------------------------------------------------------ the owner's extras
## The earned spike can be seen on the starter without coming closer (A260.10): at least 70 px on its long side, at the opening camera, 1280x720 (53 px before the change).
func case_spike_seen() -> void:
	await fresh()
	var d: float = ed._dist
	var i := await place("pua", .5, .5)
	await frames(60)
	var r := _box(i)
	check(absf(ed._dist / d - 1.0) < .001 and maxf(r.size.x, r.size.y) >= 70.0, "the spike is %.0f x %.0f px at the opening camera (%.2f m), size %.2f len %.2f" % [r.size.x, r.size.y, ed._dist, ed.model.doc.parts[i].size, ed.model.doc.parts[i].get("len", 0.0)])

## The camera level with the chosen part, which then falls anywhere from the edge of the screen to millions of pixels away: no arc there, and no error (bot, seed 20).
func case_arc_far() -> void:
	await fresh()
	var i := await place("pua", .5, .5)
	await frames(10)
	ed.model.select(i)
	var cam: Camera3D = ed.camera
	var was: Transform3D = cam.global_transform
	var at: Vector3 = ed.view.surface_axes(i, 1).p
	var bad := []
	var none := 0
	for depth in [.5, 1e-2, 1e-4, 1e-5, 1e-6]:
		cam.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(.8, 0, depth))
		var hs: Dictionary = ed._handles()
		if hs.is_empty(): none += 1
		elif hs.c.length() > 1e4: bad.append([depth, hs.c])
	cam.global_transform = was
	check(bad.is_empty() and none >= 1, "no arc far off the screen (%d without, bad %s)" % [none, bad])
	check(ed._handles().has("rot"), "and it is back with the camera")

## A spike on the thin end of the tail is still a spike, not a speck (it was 8 to 12 px): at least 30 px at the opening camera. Starting value.
func case_tail_seen() -> void:
	await fresh()
	var back := await place("pua", .5, .5)
	await frames(60)
	var a := _box(back)
	for t in [.0, .12, .25]:
		var i := await place("pua", t, .5)
		await frames(60)
		var r := _box(i)
		check(maxf(r.size.x, r.size.y) >= 30.0, "at t %.2f the spike is %.0f x %.0f px (on the back %.0f x %.0f), size %.2f" % [t, r.size.x, r.size.y, a.size.x, a.size.y, ed.model.doc.parts[i].size])

## A part that costs too much stays there, shakes, its price red, and says nothing.
func case_too_dear() -> void:
	await fresh(3, 2)
	var said := []
	ed.creator_event.connect(func(n: String, d: Dictionary): if n == "add_refused": said.append(d.part))
	var b = await tile("pua")
	if not check(b != null, "the spike is still in the panel"):
		return
	var text: String = ed.model.snapshot()
	await press_at(b.get_global_rect().get_center())
	var most := 0.0
	var n := 0
	for k in 30:
		most = maxf(most, absf(b.rotation_degrees))
		if absf(b.rotation_degrees) > .01:
			n = k + 1
		await frames(1)
	await glide(body_at(.5, .4))
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(said == ["pua"] and most > 1.5 and n <= 15 and b.rotation == 0.0, "it shakes %.1f degrees for %.2f s and stands straight again" % [most, n / 60.0])
	var red: Color = b.get_node("Cost").get_theme_stylebox("normal").bg_color
	check(red.r > .7 and red.g < .5 and sentence() == "", "its price is red and there is no sentence")
	check(ed.model.snapshot() == text and hand_empty(), "nothing went to the hand or to the body")

## Take, place and remove each have a sound of their own.
func case_sounds() -> void:
	await fresh()
	var heard := []
	var last := [null]
	var listen := func():
		if ed._hand_sound.stream != last[0]:
			last[0] = ed._hand_sound.stream
			heard.append(last[0].resource_path.get_file().get_basename())
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	listen.call()
	await glide(body_at(.5, 0.0))
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)
	listen.call()
	await frames(40)
	await press_at(part_pt(types().rfind("pua")))
	await glide(EMPTY)
	listen.call()
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)
	listen.call()
	check(heard == ["creator-take", "creator-place", "creator-take", "creator-remove"], "take, place, take, remove: %s" % str(heard))

## A new part moving over the body is one change per mouse event, and the prices are worked out once a frame.
func case_one_change() -> void:
	await fresh()
	var b = await tile("pua")
	await press_at(b.get_global_rect().get_center())
	await glide(body_at(.45, .4))
	var n := [0]
	ed.model.changed.connect(func(_live): n[0] += 1)
	for k in 8:
		to(body_at(.45 + .01 * k, .4))
	check(n[0] == 8 and ed._dna_due, "8 mouse events in a frame: %d changes, the prices wait for the frame" % n[0])
	await frames(1)
	check(not ed._dna_due and ed.dna_label.text == str(balance() - 8), "...and are right on it")
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)

func finish_all() -> void:
	print("creator hand: %d checks, %d failures" % [checks, fails])
	OS.remove_logger(log)
	quit(1 if fails else 0)

func _run() -> void:
	if "fuzz" in OS.get_cmdline_user_args():
		await super._run()
		return
	if not await boot():
		check(false, "the valley opens")
		return finish_all()
	var want := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("case="):
			want = a.substr(5)
	for m in get_script().get_script_method_list():
		if String(m.name).begins_with("case_") and (m.name.substr(5) in want.split(",") if want != "" else mine(m.name.substr(5))):
			print("-- ", m.name.substr(5))
			log.lines.clear()
			await call(m.name)
			check(log.lines.is_empty(), "%s: a clean log %s" % [m.name.substr(5), str(log.lines.slice(0, 2))])
	finish_all()
