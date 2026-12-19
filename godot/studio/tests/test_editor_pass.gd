extends SceneTree
## ALPHA-4 editor pass checks (spine tube, head drops, category bar, strings):
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_editor_pass.gd

var fails := 0
var checks := 0
var ui
var m

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)

func _frames(n := 3) -> void:
	for i in n:
		await process_frame

func _init() -> void:
	await process_frame
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	await t_spine_tube()
	print("editor pass checks: %d, failures: %d" % [checks, fails])
	quit(1 if fails > 0 else 0)

func _tube_passes(view) -> void:
	var curve: PackedVector3Array = view.spine_curve()
	var pts: PackedVector3Array = view.spine_node_positions()
	ok(curve.size() == (pts.size() - 1) * view.TUBE_STEPS + 1, "curve has TUBE_STEPS samples per segment")
	for i in pts.size():
		ok(curve[i * view.TUBE_STEPS].distance_to(pts[i]) < 1e-5, "curve passes exactly through node %d" % i)
	var mesh: ArrayMesh = view.spine_tube_mesh()
	ok(mesh.get_surface_count() == 1, "one tube surface")
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		# the ring of vertices at the node is centred on the node
		var c := Vector3.ZERO
		var base: int = i * int(view.TUBE_STEPS) * int(view.TUBE_SIDES)
		for s in view.TUBE_SIDES:
			c += v[base + s]
		c /= view.TUBE_SIDES
		ok(c.distance_to(pts[i]) < 1e-4, "tube ring %d is centred on node %d" % [i, i])

func t_spine_tube() -> void:
	m.new_from_seed("Merodeador")
	await _frames(4)
	var view = ui.view
	ok(view.get_script() != null and view.has_method("spine_curve"), "real view has the spine curve")
	_tube_passes(view)
	# moving a node (what a drag does to the genome) keeps the tube exact after the rebuild
	view.genome.nodes[2].z = float(view.genome.nodes[2].z) + .21
	view.genome.nodes[2].y = float(view.genome.nodes[2].y) + .13
	view._build_handles()
	_tube_passes(view)
	# no ball larger than the tube: pips are small
	ok(view.SPHERE_PX <= 7.0, "node pips are small (<= 7 px radius)")
