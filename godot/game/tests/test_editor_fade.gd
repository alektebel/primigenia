extends "res://game/tests/editor_fuzz.gd"
# creator package 3 (docs/briefs/creator-fade-reward.md): the fade in and out of the creature creator, and the reward seen after Evolve. The real valley, window events.
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_editor_fade.gd [-- case=enter,leave,spam,reward,skip] [big=2] [sizes=1280]
## A260: at most 0.2 s each way = 12 frames at 60; the part at least 40 screen px wide for 1 s.
const FADE_FRAMES := 12
const WIDE_PX := 40.0
const HOLD_S := 1.0
## what is evolved: [part, t, ang]
const EARNED := [["pua", .5, 0.0], ["pua", .5, 1.6], ["pua", .2, 0.0], ["cuerno", .9, .5]]

var checks := 0
var fails := 0
var big := 1.0                       # big=2: stands in for package 2's weapons twice as big on small bodies
var sizes: Array = [Vector2i(1280, 720), Vector2i(1920, 1080)]

func check(ok: bool, what: String) -> bool:
	checks += 1
	if ok:
		print("  ok ", what)
	else:
		fails += 1
		printerr("FAIL: ", what)
	return ok

func fade() -> Node:
	var n: Node = island.get_node_or_null("EditorFade")
	return n if n != null and not n.is_queued_for_deletion() else null

func key(code: int) -> void:          # down and up with no frame in between: the caller counts the frames
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		send(e)

func ready_world() -> void:
	broke = ""
	check(await begin({"dna": 400, "parts": 2}), "the start is ready " + broke)
	for k in 60:
		if bool(stage.cur.parts.get("can_edit", false)) and not stage.paused:
			break
		await frames(3)
	await frames(20)

## Frames the veil stays on the screen from now, and whether it only ever got thinner.
func watch_fade() -> Array:
	var n := 0
	var thinner := true
	var last := 2.0
	while fade() != null and n < 60:
		var a: float = fade().alpha()
		thinner = thinner and a <= last + .0001
		last = a
		await process_frame
		n += 1
	return [n, thinner]

func case_enter() -> void:
	await ready_world()
	key(KEY_E)
	check(is_open() and fade() != null and fade().alpha() > .9, "E opens the editor at once, under a veil")
	var w := await watch_fade()
	check(w[0] <= FADE_FRAMES and w[0] >= 6 and w[1], "entering fades in %d frames (%.0f ms), only thinner" % [w[0], w[0] * 1000.0 / 60.0])
	key(KEY_ESCAPE)
	await frames(20)
	key(KEY_E)
	await frames(2)                    # frame 3: a real click acts while the veil is still there
	check(is_open() and fade() != null, "the veil is still up on frame 3")
	to(ed.cancel_button.get_global_rect().get_center())
	button(MOUSE_BUTTON_LEFT, true)
	button(MOUSE_BUTTON_LEFT, false)
	print("     cancel at ", ed.cancel_button.get_global_rect() if is_instance_valid(ed) else "gone", " hovered ", root.gui_get_hovered_control(), " open ", is_open())
	await frames(1)
	check(not is_open(), "a click on Cancel on frame 3 leaves: input is alive")
	await frames(20)
	check(not stage.paused and fade() == null, "and the valley runs, with no veil left")

func case_leave() -> void:
	await ready_world()
	await open_editor()
	await frames(20)
	key(KEY_ESCAPE)
	check(fade() != null and fade().alpha() > .9, "Esc leaves at once, under a veil")
	var w := await watch_fade()
	check(w[0] <= FADE_FRAMES and w[0] >= 6 and w[1], "leaving fades in %d frames (%.0f ms), only thinner" % [w[0], w[0] * 1000.0 / 60.0])
	await open_editor()
	await frames(20)
	key(KEY_ESCAPE)
	await frames(2)
	check(fade() != null, "the veil is still up on frame 3")
	key(KEY_E)
	check(is_open(), "E on frame 3 of leaving opens again: input is alive")
	await frames(2)
	key(KEY_ESCAPE)
	await frames(20)
	check(not is_open() and not stage.paused and fade() == null, "and out again, clean")

func case_spam() -> void:
	await ready_world()
	var opened_n := 0
	var tick0: int = stage.cur.tick
	for k in 50:
		for i in 40:
			if not stage.paused and bool(stage.cur.parts.get("can_edit", false)):
				break
			await process_frame
		key(KEY_E)
		if is_open():
			opened_n += 1
		await frames(k % 4)            # 0..3 frames: closed in the same frame, or half way through the fade
		if is_open():                  # with nothing open Esc is the pause menu's
			key(KEY_ESCAPE)
		await frames((k / 4) % 3)
	await frames(30)
	check(opened_n >= 45, "%d of 50 fast openings opened" % opened_n)
	check(not is_open() and not stage.paused and not island.editor_open and not ui.paused, "left in the valley, not paused (open %s, confirm %s, paused %s, editor_open %s, menu %s)" % [is_open(), is_open() and ed.confirm_open(), stage.paused, island.editor_open, ui.paused])
	check(fade() == null and island.find_children("EditorFade", "CanvasLayer", false, false).is_empty(), "no veil left on the screen")
	await frames(30)
	check(stage.cur.tick > tick0, "the world runs")
	await open_editor()
	check(is_open(), "and E still opens the editor")
	key(KEY_ESCAPE)
	await frames(20)
	check(not is_open() and not stage.paused, "and Esc still leaves it")

# ------------------------------------------------------------------ the reward

func meshes(n: Node, list: Array) -> Array:
	if n is MeshInstance3D and n.mesh != null and n.is_visible_in_tree():
		list.append(n)
	for c in n.get_children():
		meshes(c, list)
	return list

## Screen width (window px) of the widest instance of the part `type` that is in the picture and not behind the body.
func width_of(type: String) -> float:
	var host = island.hosts[0]
	var body = host.body
	var cam: Camera3D = island.camera
	if not host.visible:
		return 0.0
	var scale: float = root.get_final_transform().x.x
	var screen := root.get_visible_rect()
	var wall: TriangleMesh = body.body_mesh.mesh.generate_triangle_mesh()
	var inv: Transform3D = body.body_mesh.global_transform.affine_inverse()
	var best := 0.0
	for e in body.parts:
		if String(e.type) != type:
			continue
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var pts: Array = []
		for mi: MeshInstance3D in meshes(e.node, []):
			var faces: PackedVector3Array = mi.mesh.get_faces()
			for i in faces.size():
				var p: Vector3 = mi.global_transform * faces[i]
				if cam.is_position_behind(p):
					continue
				var s := cam.unproject_position(p)
				lo = lo.min(s)
				hi = hi.max(s)
				if i % maxi(1, faces.size() / 40) == 0:
					pts.append(p)
		if pts.is_empty():
			continue
		var seen := 0
		for p in pts:
			var from: Vector3 = inv * cam.global_position
			var to_p: Vector3 = inv * p
			if wall.intersect_segment(from, from.lerp(to_p, .97)).is_empty():
				seen += 1
		var box := Rect2(lo, hi - lo).intersection(screen)
		if float(seen) / pts.size() >= .3:
			best = maxf(best, box.size.x * scale)
	return best

## Evolves a new part at the nest and returns the hatch, playing (headless runs skip it unless forced).
func evolve(part: Array) -> Node:
	await ready_world()
	await open_editor()
	if "hatch_force" in sui:
		sui.hatch_force = true
	var i: int = ed.model.add_part(part[0], part[1], part[2])
	if big != 1.0:
		ed.model.doc.parts[i]["size"] = minf(float(ed.model.doc.parts[i]["size"]) * big, 2.2)
		ed.model._touch()
	await frames(20)
	check(not ed.nest_evolve_button.disabled, "%s can be evolved" % str(part))
	var cost: int = ed.nest_pending_cost()
	var gens: int = stage.world.state().ancestry.count
	await click(ed.done_button.get_global_rect().get_center())
	check(not is_open() and int(stage.world.state().ancestry.count) == gens + 1, "evolved (%d DNA)" % cost)
	if not "hatch_force" in sui:        # the code before package 3: play the same hatch by hand
		await frames(3)
		sui.play_hatch(true)
	return sui.hatch

func case_reward() -> void:
	for size: Vector2i in sizes:
		for part in EARNED:
			root.size = size
			var h = await evolve(part)
			if not check(h != null, "the hatch plays"):
				continue
			root.size = size
			var run := 0
			var best_run := 0
			var peak := 0.0
			var n := 0
			var widths: Array = []
			while is_instance_valid(h) and not h.done and n < 400:
				await process_frame
				n += 1
				if not is_instance_valid(h) or h.done:
					break
				var w := width_of(part[0])
				peak = maxf(peak, w)
				if w >= WIDE_PX:
					run += 1
					widths.append(w)
					best_run = maxi(best_run, run)
				else:
					run = 0
			widths.sort()
			print("     %s at %s, %dx%d: widest %.0f px, >= 40 px for %.2f s (median %.0f px), hatch %.2f s" % [part[0], str(part.slice(1)), size.x, size.y,
				peak, best_run / 60.0, widths[widths.size() / 2] if not widths.is_empty() else 0.0, (n + 1) / 60.0])
			check(best_run / 60.0 >= HOLD_S, "%s %s is >= 40 px wide for %.2f s" % [part[0], str(part.slice(1)), best_run / 60.0])
			check(absf(n / 60.0 - 3.6) < .1, "the hatch still lasts 3.6 s (%.2f)" % (n / 60.0))
			await frames(20)
			check(not stage.paused and island.chase_enabled and fade() == null, "control is back, no veil")
	root.size = Vector2i(1280, 720)

func case_skip() -> void:
	for at in [1, 100, 150, 200]:
		var h = await evolve(EARNED[0])
		if not check(h != null, "the hatch plays"):
			continue
		await frames(at)
		var cam_from: Transform3D = h._cam_from
		key(KEY_SPACE)
		check(h.done, "a key at frame %d skips" % at)
		await frames(1)
		check(not stage.paused and island.chase_enabled and ui.visible, "...and control is back at once")
		check(island.camera.global_position.distance_to(cam_from.origin) < 1.0, "...with the play camera")
		await frames(20)
		check(fade() == null, "...and no veil stays")

# ------------------------------------------------------------------ pictures (evidence; needs a screen: xvfb, software GL)

func keep(dir: String, name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, name_], .88)

## case=shots shots=<dir>: frames 0 (before the key), 1, 3, 6, 9, 14 of entering and leaving, then the hatch and the moment after it.
func case_shots() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(dir)
	await ready_world()
	for way in [["enter", KEY_E], ["leave", KEY_ESCAPE]]:
		await frames(30)
		await keep(dir, "%s-00" % way[0])
		key(way[1])
		for n in range(1, 15):
			await process_frame
			if n in [1, 3, 6, 9, 14]:
				await keep(dir, "%s-%02d" % [way[0], n])
	var h = await evolve(EARNED[0])
	var n := 0
	while is_instance_valid(h) and not h.done and n < 300:
		await process_frame
		n += 1
		if n in [90, 140, 160, 180, 200, 214]:
			await keep(dir, "reward-%03d" % n)
	for k in range(1, 21):
		await process_frame
		if k in [3, 20]:
			await keep(dir, "reward-after-%02d" % k)

func _run() -> void:
	t_boot = Time.get_ticks_msec()
	var want := "enter,leave,spam,reward,skip"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("case="):
			want = a.substr(5)
		elif a.begins_with("big="):
			big = float(a.substr(4))
		elif a.begins_with("sizes=1280"):
			sizes = [Vector2i(1280, 720)]
	if not await boot():
		check(false, "the valley opens")
	else:
		for c in want.split(","):
			print("-- ", c)
			log.lines.clear()
			await call("case_" + c)
			check(log.lines.is_empty(), "%s: a clean log %s" % [c, str(log.lines.slice(0, 3))])
	print("editor fade: %d checks, %d failures" % [checks, fails])
	OS.remove_logger(log)
	quit(1 if fails else 0)
