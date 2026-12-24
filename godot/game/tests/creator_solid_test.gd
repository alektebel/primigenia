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

func px(v: Vector3, r: float) -> float:
	return stage_pt(v).distance_to(stage_pt(v + ed.camera.global_basis.x * r))

## Each price sits on its own tile.
func case_badge() -> void:
	await fresh()
	for c in ed.category_tabs:
		to(ed.category_tabs[c].get_global_rect().get_center())
		await frames(4)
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

## The green bead is drawn as big as the place that answers (14 px), at any zoom: a spike on the small starter was hidden under a ball 108 px wide.
func case_bead() -> void:
	await fresh()
	ed.model.add_part("pua", .5, 0.0)
	for z in [0, 8, -14]:
		to(Vector2(1000, 150))
		for k in absi(z):
			button(MOUSE_BUTTON_WHEEL_UP if z > 0 else MOUSE_BUTTON_WHEEL_DOWN, true)
			button(MOUSE_BUTTON_WHEEL_UP if z > 0 else MOUSE_BUTTON_WHEEL_DOWN, false)
		await frames(90)
		var b: MeshInstance3D = ed.view._rot_bead
		var r := px(b.global_position, .1 * b.global_basis.x.length())
		check(b.visible and r > 5.0 and r <= 15.0, "zoom %d: the bead is %.0f px in radius, 14 px answer" % [z, r])

## Delete while a handle or a part is in the hand touches that part only.
func case_delete_in_hand() -> void:
	await fresh()
	var i: int = ed.model.add_part("pua", .5, 0.0)
	ed.model.add_part("antena", .9, .5)
	ed.model.select(i)
	await frames(16)
	var last: Dictionary = ed.model.doc.parts[-1].duplicate(true)
	var bead: Vector2 = ed._handles().rot + ed.stage.global_position
	bead = ed._handles().tilt + ed.stage.global_position
	await press_at(bead)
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
	var b = await palette(.4)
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
	var b = await palette(.4)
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
	var times := 12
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
