extends "res://game/tests/creator_hand_shots.gd"
# creator-int: what is left for the owner to decide, one picture each, and the ring of actuators on every kind of leg. Needs a display, like creator_hand_shots.gd.
#   ... --script res://game/tests/creator_int_list.gd -- out=<dir> [bocas]
func shot(what: String) -> void:               # only the pictures are drawn: every frame on software GL is half a second
	RenderingServer.render_loop_enabled = true
	await frames(2)
	await super.shot(what)
	RenderingServer.render_loop_enabled = false

func ring_on(i: int, what: String) -> void:
	ed._open_ring(i, false)
	await frames(3)
	if ed._ring == null:
		print("no ring: ", what)
		return
	var r = ed._ring
	for j in r.options.size():
		if not r.options[j].allowed:
			to(r.button_center(j) + r.global_position)
			break
	await frames(6)
	await shot(what)
	ed._close_ring()
	await frames(3)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(dir)
	if not await boot():
		quit(1)
		return
	RenderingServer.render_loop_enabled = false
	tag = "x"
	size_tag = "720"
	if "bocas" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled = true      # the pictures of the tiles are baked while the game draws
		await fresh(400, 1, sizes[0])
		await click(ed.category_tabs.mouths.get_global_rect().get_center())
		await frames(120)
		await shot("bocas")
		quit()
		return
	await fresh(400, 1, sizes[0])
	to(Vector2(1000, 150))
	await frames(60)
	await shot("giro_0s")
	for k in 2:
		await frames(360)
		await shot("giro_%ds" % (6 * (k + 1)))
	await fresh(400, 1, sizes[0])
	await ring_on(range(ed.model.doc.parts.size()).filter(func(i): return ed.model.doc.parts[i].type == "pata")[0], "anillo_pata")
	for id in ["leg_sprinter", "leg_sucker", "foot_spring", "foot_hoof", "foot_gecko"]:
		await fresh(3000, 2, sizes[0])
		var i: int = ed.model.add_part(id, .6, 2.1)
		await frames(40)
		await ring_on(i, "anillo_" + id)
	await fresh(400, 0, sizes[0])
	for c in ed.category_tabs:
		if int(ed.category_parts(c).have) == 0:
			await click(ed.category_tabs[c].get_global_rect().get_center())
			await frames(20)
			await shot("vacia_" + c)
			break
	to(ed.dna_label.get_global_rect().get_center())
	print("DNA tooltip: '", ed.dna_label.tooltip_text, "'")
	await create_timer(1.2, true, false, true).timeout
	await frames(20)
	await shot("adn")
	await too_dear(sizes[0])
	quit()
