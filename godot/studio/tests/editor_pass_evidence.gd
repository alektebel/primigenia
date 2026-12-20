extends SceneTree
## ALPHA-4 evidence: spine overlay, category bar, palette. Same camera before and after.
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://studio/tests/editor_pass_evidence.gd -- <out_dir> <tag>

const Studio := preload("../ui/studio.gd")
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
	ui = Studio.new()
	root.add_child(ui)
	await _frames(8)
	m = ui.model
	m.new_from_seed("Merodeador")
	m.select(-1)
	await _frames(10)
	var pts: PackedVector3Array = ui.view.spine_node_positions()
	var body: Vector2 = ui.camera.unproject_position(pts[4])
	_move(Vector2(30, 30))
	_move(body)
	await _frames(40)
	await _shot("spine-hover")
	# hover a node
	var n3: Vector2 = ui.camera.unproject_position(pts[2])
	_move(n3)
	await _frames(40)
	await _shot("spine-node-hot")
	_move(Vector2(700, 650))
	await _frames(30)
	await _shot("category-bar-closed")
	ui.select_category("weapons")
	ui.set_palette_open(true)
	await _frames(20)
	await _shot("category-bar-open")
	ui.select_category("wings")
	await _frames(10)
	await _shot("category-wings")
	# eyes dropped on the head top / side / front (item 2), through the real pick
	m.new_from_seed("Merodeador")
	m.select(-1)
	ui.set_palette_open(false)
	await _frames(10)
	var cr = ui.view.creature
	for pr in [[.8, .0], [.86, .5], [.93, 1.2], [.76, .45]]:
		var A: Dictionary = cr.anchor(pr[0], pr[1])
		var P: Vector3 = cr.transform * A["p"]
		var N: Vector3 = (cr.transform.basis * A["n"]).normalized()
		var h: Dictionary = ui.view.hit_body(P + N * .8, -N)
		if not h.is_empty():
			m.add_part("ojo", h["t"], h["ang"])
	m.select(-1)
	await _frames(20)
	await _shot("head-eyes")
	# A244: the starter the player hatches as, in the editor
	m.new_from_seed("Starter E")
	m.select(-1)
	ui.frame_creature()
	await _frames(30)
	await _shot("starter-hatchling")
	quit()

func _mm(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	return e

func _move(pos: Vector2) -> void:
	ui._stage_input(_mm(pos))

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := root.get_texture().get_image()
	var path := out.path_join("%s-%s.jpg" % [name, tag])
	img.save_jpg(path, 0.9)
	print("saved ", path, " ", img.get_size())
