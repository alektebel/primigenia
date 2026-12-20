extends SceneTree
## ED-2 evidence: pointer over an eye that sits over a vertebra handle: hover and the click, before / after. Also over a vertebra beside it.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://studio/tests/ed2_pick_evidence.gd -- <out_dir> <tag>
var ui
var m
var out := "/tmp"
var tag := "after"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		tag = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(8)
	m = ui.model
	m.new_from_seed("Merodeador")
	m.select(-1)
	ui.frame_creature()
	await _frames(20)
	var N: Array = m.doc.nodes
	var cr = ui.view.creature
	var bt := .7
	var ba := 0.0
	var bd := INF
	for ti in range(5, 10):
		for ai in range(-8, 9):
			var an: Dictionary = cr.anchor(float(ti) / 10.0, float(ai) * .2)
			var sp: Vector2 = ui.camera.unproject_position(cr.transform * an["p"])
			for i in N.size():
				var dd: float = ui.camera.unproject_position(ui.view.spine_node_positions()[i]).distance_to(sp)
				if dd < bd:
					bd = dd
					bt = float(ti) / 10.0
					ba = float(ai) * .2
	var eye: int = m.add_part("ojo", bt, ba)
	m.select(-1)
	await _frames(15)
	var nodes := []
	for e in ui.view.creature.parts:
		if e.index == eye:
			nodes.append(e.node)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for n in nodes:
		for mi in ui.view._meshes_under(n):
			var bb: AABB = (mi as MeshInstance3D).mesh.get_aabb()
			for k in 8:
				var w: Vector3 = (mi as MeshInstance3D).global_transform * (bb.position + Vector3(bb.size.x * (k & 1), bb.size.y * ((k >> 1) & 1), bb.size.z * ((k >> 2) & 1)))
				var s2: Vector2 = ui.camera.unproject_position(w)
				lo = Vector2(minf(lo.x, s2.x), minf(lo.y, s2.y))
				hi = Vector2(maxf(hi.x, s2.x), maxf(hi.y, s2.y))
	var P := Vector2(-1, -1)
	var y := lo.y
	while y <= hi.y and P.x < 0.0:
		var x := lo.x
		while x <= hi.x and P.x < 0.0:
			var q := Vector2(x, y)
			var r: Array = ui._stage_ray(q)
			if ui.view.hit_part(r[0], r[1]) == eye:
				for i in N.size():
					if ui.camera.unproject_position(ui.view.spine_node_positions()[i]).distance_to(q) < 12.0:
						P = q
			x += 2.0
		y += 2.0
	print("pointer ", P, " eye ", eye)
	_move(Vector2(30, 30))
	_move(P)
	await _frames(40)
	print("hover part ", ui.view._hover_part, " hover node ", ui._hover_node)
	await _shot("hover-eye-over-vertebra")
	_press(P, true)
	await _frames(4)
	print("press kind ", ui._drag.get("kind", ""))
	_press(P, false)
	await _frames(25)
	await _shot("click-eye-over-vertebra")
	# beside: a vertebra away from the eye
	m.select(-1)
	for i in N.size():
		var p: Vector2 = ui.camera.unproject_position(ui.view.spine_node_positions()[i])
		if i == 3 and p.distance_to(P) > 70.0:
			_move(p)
			await _frames(40)
			print("beside: node ", i, " at ", p, " " hover part ", ui.view._hover_part, " hover node ", ui._hover_node)
			await _shot("hover-vertebra-beside")
			break
	quit()

func _mm(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	return e

func _move(pos: Vector2) -> void:
	ui._stage_input(_mm(pos))

func _press(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	ui._stage_input(e)

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := root.get_texture().get_image()
	var path := out.path_join("pick-%s-%s.jpg" % [name, tag])
	img.save_jpg(path, 0.9)
	print("saved ", path)
