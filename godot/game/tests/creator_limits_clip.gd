extends "res://game/tests/editor_fuzz.gd"
## Pictures of the handles at their stops (A261), made by a pointer in the real editor at the nest. Software GL under xvfb only:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 12 --path godot --script res://game/tests/creator_limits_clip.gd -- out=<dir>
## -> <dir>/f_0001.jpg ... (12 a second: the clip) and one still per handle at its stop, plus the ones of the evidence: <dir>/head.jpg, tail, back, thick, vertebra, legs, legs_0, spike_0, spike_1.
var n_frame := 0
var film := false
var cursor: Polygon2D

func shoot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], .9)

## n twelfths of a second.
func roll(n: int) -> void:
	for i in n:
		cursor.position = here
		ed._idle = 0.0                       # the stage turns by itself after a while
		await process_frame
		if film:
			n_frame += 1
			await shoot("f_%04d" % n_frame)

func pull_to(a: Vector2, b: Vector2, n := 13) -> void:
	to(a)
	await roll(3)
	button(MOUSE_BUTTON_LEFT, true)
	for i in n:
		to(a.lerp(b, smoothstep(0.0, 1.0, float(i + 1) / n)))
		await roll(1)
	await roll(8)                            # the hand is past the stop: the body waits there
	button(MOUSE_BUTTON_LEFT, false)
	await roll(2)

func undone() -> void:
	while ed.model.can_undo():
		ed.model.undo()
	await roll(4)

func arrow(k: String) -> Vector2:
	to(stage_pt(ed.view.part_anchor_at(.5, 0.0)))
	await roll(3)
	return ed.spine_arrows()[k].pos + ed.stage.global_position

## On the screen, along the body: outwards at the head, and as much up.
func ahead(px: float, up: float) -> Vector2:
	return Vector2(signf(stage_pt(ed.view.part_anchor_at(1.0, 0.0)).x - stage_pt(ed.view.part_anchor_at(0.0, 0.0)).x) * px, -up)

## The near leg itself: the middle of its shin (part_pt aims between the two of a pair).
func leg_pt() -> Vector2:
	for l in ed.view.creature.legs:
		for n in [l.lower, l.upper]:
			var p: Vector2 = ed.view._screen_box(ed.camera, [n]).get_center()
			var pk: Dictionary = ed._pick(p)
			if pk.kind == "part" and ed.parts_db.is_leg(ed.model.doc.parts[pk.part].type):
				return p + ed.stage.global_position
	print("no leg under the pointer")
	return here

func say(k: String) -> void:
	var s: Dictionary = ed.model.shape()
	print(k, " ", {"head": s.head, "head_up": s.head_up, "tail": s.tail, "tail_up": s.tail_up, "arch": s.arch, "fat": s.fat, "mid": s.mid, "lift": s.lift})

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	if not await boot() or not await begin({"dna": 400, "parts": 2}) or not await open_editor():
		print("no start ", broke); quit(1); return
	var top := CanvasLayer.new()
	top.layer = 100
	root.add_child(top)
	cursor = Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 19), Vector2(5, 15), Vector2(8, 22), Vector2(11, 21), Vector2(8, 14), Vector2(14, 14)])
	top.add_child(cursor)
	await frames(20)
	ed._yaw = ed._theta + 1.25
	ed.frame_creature()
	for i in 20:
		ed._idle = 0.0
		await frames(1)
	film = true
	await roll(6)
	var p: Vector2 = await arrow("head")
	await pull_to(p, p + ahead(260, 60))
	say("head")
	await shoot("head")
	await undone()
	p = await arrow("tail")
	await pull_to(p, p + ahead(-330, 160))
	say("tail")
	await shoot("tail")
	await undone()
	var pts: PackedVector3Array = ed.view.column.points
	p = stage_pt(pts[pts.size() / 2])
	await pull_to(p, p + Vector2(0, -300))
	say("back")
	await shoot("back")
	await undone()
	for i in ed.model.doc.nodes.size() - 1:       # the wheel over each vertebra
		pts = ed.view.column.points
		to(stage_pt(pts[clampi(roundi(pts.size() * (i + .5) / (ed.model.doc.nodes.size() - 1)), 0, pts.size() - 1)]))
		await roll(1)
		for q in 9:
			button(MOUSE_BUTTON_WHEEL_UP, true)
			button(MOUSE_BUTTON_WHEEL_UP, false)
		await roll(1)
	await roll(8)
	say("thick")
	await shoot("thick")
	await undone()
	ed.model.add_vertebra(3)
	await roll(12)
	say("vertebra")
	await shoot("vertebra")
	await undone()
	to(leg_pt())
	await roll(5)
	await shoot("legs_0")
	for q in 16:
		button(MOUSE_BUTTON_WHEEL_UP, true)
		button(MOUSE_BUTTON_WHEEL_UP, false)
		await roll(1)
	await roll(8)
	say("legs")
	await shoot("legs")
	await undone()
	film = false
	ed.model.add_part("pua", .5, 0.0)
	ed.model.select(-1)
	await frames(15)
	await shoot("spike_0")
	p = await arrow("tail")
	await pull_to(p, p + ahead(-330, 160))
	ed.model.select(-1)
	await frames(15)
	say("spike")
	await shoot("spike_1")
	print("frames ", n_frame)
	quit()
