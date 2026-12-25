extends "res://game/tests/creator_solid_test.gd"
# creator-solid: the by-hand pass with pictures (docs/evidence/creator-solid). Needs a display: xvfb-run -a, LIBGL_ALWAYS_SOFTWARE=1, --rendering-driver opengl3.
#   ... --script res://game/tests/creator_solid_shots.gd -- out=<dir> [hand=tabs,parts,modes,handles]
var dir := ""
var shot_n := 0

func shot(what: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	shot_n += 1
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, what], .85)
	print("   shot ", what)

func settle(n := 45) -> void:
	await frames(n)

func hand_tabs() -> void:
	await fresh(3000, 2)
	await settle()
	await shot("abrir")
	for c in ed.category_tabs:
		await click(ed.category_tabs[c].get_global_rect().get_center())
		await frames(6)
		await shot("pestana-" + c)

func place(id: String, t: float, ang: float) -> int:
	var before := types().size()
	await click(ed.category_tabs[ed.parts_db.by_id[id].category].get_global_rect().get_center())
	await frames(3)
	var b: Button = ed.palette_buttons[id]
	var sc: ScrollContainer = b.get_parent().get_parent().get_parent()
	sc.ensure_control_visible(b)
	await frames(3)
	await press_at(b.get_global_rect().get_center())
	await glide(here, body_at(t, ang), 6)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	return types().size() - 1 if types().size() > before else -1

## Every part the game gives, at a sensible place and at a silly one.
func hand_parts() -> void:
	for id in ["pua", "excavadora", "asta", "cresta", "wing_vane", "fire_gland", "espinas_dorsales", "zanca", "arm_grasper", "eye_stalk", "pico", "tail_hammer", "shell_plate", "aleta", "oreja", "tongue_spring"]:
		for silly in [false, true]:
			await fresh(3000, 2)
			await settle(20)
			var good := {"excavadora": [.75, 1.6], "asta": [.92, .5], "wing_vane": [.65, 1.0], "zanca": [.6, 2.0], "arm_grasper": [.7, 1.6], "eye_stalk": [.9, .7], "pico": [1.0, 0.0], "tail_hammer": [.03, 0.0], "tongue_spring": [1.0, 0.0], "fire_gland": [.85, 2.8], "oreja": [.88, .5]}
			var at: Array = [.12, 2.6] if silly else good.get(id, [.5, .3])
			var i := await place(id, at[0], at[1])
			await settle(30)
			await shot("pieza-%s-%s%s" % [id, "raro" if silly else "bien", "" if i >= 0 else "-NO"])

func hand_modes() -> void:
	await fresh(3000, 2)
	await place("pua", .5, 0.0)
	for m in ["paint", "test", "build"]:
		await click(ed.mode_buttons[m].get_global_rect().get_center())
		await settle(30)
		await shot("modo-" + m)
	await click(ed.details_button.get_global_rect().get_center())
	await settle(30)
	await shot("detalles")
	await click(ed.details_button.get_global_rect().get_center())
	await tap(KEY_I)
	await settle(30)
	await shot("numeros")
	await tap(KEY_I)
	await settle(20)
	await tap(KEY_ESCAPE)
	await settle(10)
	await shot("salir-pregunta")

func hand_handles() -> void:
	await fresh(3000, 2)
	var i := await place("pua", .5, 0.0)
	await settle(60)
	await shot("pua-puesta")
	await press_at(part_pt(i))
	await glide(here, body_at(.65, .3))
	await shot("pua-en-la-mano")
	await glide(here, Vector2(1000, 150))
	await shot("pua-fuera")
	button(MOUSE_BUTTON_LEFT, false)
	await settle(10)
	var leg := first("pata")
	to(part_pt(leg))
	await settle(20)
	await shot("pata-encima")
	to(body_at(.5, 0.0))
	await settle(20)
	await shot("columna-encima")
	var arr: Dictionary = ed.spine_arrows()
	if arr.has("tail"):
		var p: Vector2 = arr.tail.pos + ed.stage.global_position
		await press_at(p)
		await glide(p, p + Vector2(-120, -60), 8)
		await shot("cola-estirada")
		button(MOUSE_BUTTON_LEFT, false)
		await settle(60)
		await shot("cola-suelta")
	await settle(420)
	await shot("quieto-7s")

## The four bugs one can see, for a before / after (run once with the old studio files, once with the new ones).
func hand_pair() -> void:
	await fresh(3000, 2)
	await click(ed.category_tabs.weapons.get_global_rect().get_center())
	await settle(6)
	await shot("precio")
	await place("pua", .5, 0.0)
	await settle(30)
	await shot("bola")
	await fresh(3000, 2)
	await place("maza", .6, .8)
	await settle(4)
	await shot("maza-cae")
	await settle(40)
	await shot("maza-queda")
	await fresh(3000, 2)
	await click(ed.mode_buttons.paint.get_global_rect().get_center())
	await settle(20)
	await click(ed.panel_box.find_child("PaintMore", true, false).get_global_rect().get_center())
	await settle(20)
	await shot("cajon")

func _run() -> void:
	t_boot = Time.get_ticks_msec()
	var want := "tabs,parts,modes,handles"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): dir = a.substr(4)
		if a.begins_with("hand="): want = a.substr(5)
	DirAccess.make_dir_recursive_absolute(dir)
	if not check(await boot(), "the valley opens"):
		return finish_all()
	for h in want.split(","):
		await call("hand_" + h)
	check(log.lines.is_empty(), "a clean log %s" % str(log.lines.slice(0, 3)))
	finish_all()
