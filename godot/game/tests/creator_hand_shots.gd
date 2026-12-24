extends "res://game/tests/editor_fuzz.gd"
# creator package 2: the hand and the camera in pictures, the same steps before and after (docs/evidence/godot/creator-hand). Needs a display: xvfb-run -a, LIBGL_ALWAYS_SOFTWARE=1, opengl3.
#   ... --script res://game/tests/creator_hand_shots.gd -- out=<dir> tag=<antes|ahora>
var dir := ""
var tag := "ahora"
var size_tag := ""
var sizes := [Vector2i(1280, 720), Vector2i(1920, 1080)]

func shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s_%s.jpg" % [dir, what, size_tag, tag], .85)
	print("   shot ", what, " ", size_tag, " dist %.3f" % ed._dist)

func fresh(dna: int, parts: int, size: Vector2i) -> void:
	await begin({"dna": dna, "parts": parts})
	await resize(size)
	await open_editor()
	await frames(60)

func body_at(t: float, ang: float) -> Vector2:
	return stage_pt(ed.view.part_anchor_at(t, ang))

func take(id: String) -> void:
	await click(ed.category_tabs[ed.parts_db.by_id[id].category].get_global_rect().get_center())
	await frames(8)
	to(ed.palette_buttons[id].get_global_rect().get_center())
	await frames(4)
	button(MOUSE_BUTTON_LEFT, true)
	await frames(1)

func glide(b: Vector2, n := 10) -> void:
	var a := here
	for i in n:
		to(a.lerp(b, float(i + 1) / n))
		await frames(1)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): dir = a.substr(4)
		if a.begins_with("tag="): tag = a.substr(4)
		if a.begins_with("size="): sizes = sizes.filter(func(s): return str(s.y) == a.substr(5))
	DirAccess.make_dir_recursive_absolute(dir)
	if not await boot():
		quit(1)
		return
	for size in sizes:
		size_tag = str(size.y)
		if "dear" in OS.get_cmdline_user_args():
			await too_dear(size)
			continue
		await fresh(400, 1, size)
		await take("pua")
		await glide(Vector2(560, 170))
		await frames(3)
		await shot("1_en_la_mano")
		await glide(body_at(.55, 0.0) + Vector2(0, 4))
		await frames(3)
		await shot("2_en_el_cuerpo")
		button(MOUSE_BUTTON_LEFT, false)
		await frames(4)
		await shot("3_paleta_al_soltar")
		await frames(60)
		to(Vector2(1000, 160))
		await frames(30)
		await shot("4_elegida")
		await press(ed.model.doc.parts.size() - 1)
		await glide(Vector2(760, 150) if tag == "antes" else Vector2(1000, 150))      # 48 px from the skin a part now stays on the body
		await frames(3)
		await shot("5_al_quitar")
		await tap(KEY_ESCAPE)
		button(MOUSE_BUTTON_LEFT, false)
		await fresh(3000, 1, size)
		await shot("6_camara_1")
		ed.model.add_part("wing_glider", .7, 1.3)
		for k in 3:
			await tap(KEY_NONE)
		await frames(70)
		await shot("6_camara_2")
		await too_dear(size)
	quit()

func too_dear(size: Vector2i) -> void:
	await fresh(4, 1, size)
	await take("horn_crown")
	await frames(2)                       # in the middle of the shake
	await shot("7_no_llega")
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)

func press(i: int) -> void:
	to(part_pt(i))
	await frames(2)
	button(MOUSE_BUTTON_LEFT, true)
	await frames(1)
