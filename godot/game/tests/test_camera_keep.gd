extends "res://game/tests/test_hand.gd"
# creator package 2: the camera stays where the player left it, and the zoom goes to the pointer (docs/briefs/creator-hand-camera.md rows 4 and 5).
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_camera_keep.gd [-- case=<name,name>]

func pose() -> Array:
	return [ed._dist, ed._target, ed.camera.position]

func moved(a: Array, b: Array) -> float:
	return maxf(absf(a[0] / b[0] - 1.0), maxf((a[1] - b[1]).length(), (a[2] - b[2]).length()) / a[0])

## Row 4. Ten edits that stay in the picture, one of each kind.
func case_keep_ten() -> void:
	await fresh(400, 2)
	var i := await place("pua", .5, 0.0)
	check(i >= 0, "the first spike is on")
	await frames(90)
	var was := pose()
	var edits := {
		"two notches on the spike": func():
			to(part_pt(i))
			await frames(2)
			wheel(2),
		"a spike placed": func():
			var j := await place("pua", .35, .6)
			print("PLACED ", j, " hint ", body_at(.35, .6), " over hud ", ed._over_hud(body_at(.35, .6)), " parts ", types(), " drag ", ed._drag),
		"a part moved": func():
			await press_at(part_pt(i))
			await glide(body_at(.62, .3))
			button(MOUSE_BUTTON_LEFT, false),
		"a vertebra thicker": func(): ed.model.set_node_radius(3, .11),
		"a longer tail": func():
			to(body_at(.5, PI * .5))
			await frames(14)
			var a: Dictionary = ed.spine_arrows()
			var p: Vector2 = a.tail.pos + ed.stage.global_position
			await press_at(p)
			await glide(p + a.tail.dir * 60.0)
			button(MOUSE_BUTTON_LEFT, false),
		"undo": func(): await tap(KEY_Z, true),
		"redo": func(): await tap(KEY_Y, true),
		"longer legs": func(): ed.model.scale_part(types().find("pata"), 1.06),
		"paint": func(): ed.model.set_skin("pat", 1),
		"a part taken off": func():
			await press_at(part_pt(types().rfind("pua")))
			await glide(EMPTY)
			button(MOUSE_BUTTON_LEFT, false),
	}
	for k in edits:
		var text: String = ed.model.snapshot()
		await edits[k].call()
		await frames(70)
		check(ed.model.snapshot() != text, "%s: the body did change" % k)
		check(moved(pose(), was) < .001, "%s: the camera moves %.2f %%" % [k, moved(pose(), was) * 100.0])

## The body leaves the picture: the camera backs off until it is all in again. Zoomed in by the player: it does not.
func case_keep_leaves() -> void:
	await fresh(400, 2)
	ed.model.set_line({})                  # without A261's limits: inside them no body is thick enough to leave the picture
	await frames(60)
	var d: float = ed._dist
	for n in range(1, ed.model.doc.nodes.size() - 1):
		ed.model.set_node_radius(n, .5)
	await frames(120)
	check(ed._dist > d * 1.05 and ed._out_of_view(ed._body_points()) <= 8.0, "a body grown out of the picture: %.2f -> %.2f, %.0f px still out" % [d, ed._dist, ed._out_of_view(ed._body_points())])
	await fresh(400, 2)
	to(body_at(.9, PI * .5))
	ed.set_mode("paint")
	await frames(3)
	wheel(9)
	ed.set_mode("build")
	await frames(90)
	d = ed._dist
	check(ed._out_of_view(ed._seen) > 8.0, "nine notches in, part of the body is outside")
	ed.model.scale_part(types().find("pata"), 1.3)
	await frames(70)
	check(absf(ed._dist / d - 1.0) < .001, "an edit there leaves the player's own zoom (%.3f -> %.3f)" % [d, ed._dist])

## Row 5. The skin under the pointer stays under it, notch by notch, in and out, and half way through each.
func case_zoom_pointer() -> void:
	for at in [[.9, 1.2], [.1, 1.4], [.5, 1.0], [.5, 1.9]]:
		await fresh(400, 2)
		await click(ed.mode_buttons.paint.get_global_rect().get_center())      # there the wheel is only the zoom
		await frames(60)
		var p := body_at(at[0], at[1])
		if ed._hit_body(p - ed.stage.global_position).is_empty():
			p = body_at(at[0], -at[1])
		to(p)
		var hit: Dictionary = ed._hit_body(p - ed.stage.global_position)
		if not check(not hit.is_empty(), "t %.1f ang %.1f is on the skin" % at):
			continue
		var worst := 0.0
		for k in 16:
			wheel(1, k < 8)
			await frames(4)
			worst = maxf(worst, stage_pt(hit.point).distance_to(p))
			await frames(50)
			worst = maxf(worst, stage_pt(hit.point).distance_to(p))
		check(worst < 5.0, "t %.1f: 8 notches in and 8 out, the point leaves the pointer by %.1f px at most" % [at[0], worst])
	await fresh(400, 2)
	await frames(60)
	var was := pose()
	to(EMPTY)
	wheel(12)
	await frames(90)
	check(ed._dist < was[0] * .5 and ed._out_of_view(PackedVector3Array([ed._framed_bounds.get_center()])) < 200.0, "zooming over nothing keeps the body near (%.2f)" % ed._dist)
	to(EMPTY)
	button(MOUSE_BUTTON_LEFT, true)
	button(MOUSE_BUTTON_LEFT, false)
	button(MOUSE_BUTTON_LEFT, true, true)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(120)
	check(moved(pose(), was) < .02, "a double click on nothing shows the whole body again (%.1f %% off)" % (moved(pose(), was) * 100.0))

func mine(c: String) -> bool:
	return c in ["keep_ten", "keep_leaves", "zoom_pointer"]
