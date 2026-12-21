extends SceneTree
## ED-2 evidence: the spine chain on the starter and on a long, a thick and a bent body (and after remove / drag).
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot --script res://studio/tests/ed2_spine_evidence.gd -- <out_dir> <tag>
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
	await _case("starter", func(): m.new_from_seed("Starter E"))
	await _case("starter-extend-tail", func():
		m.new_from_seed("Starter E")
		m.bend_end(0, m.doc.nodes[0].y - .5, m.doc.nodes[0].z - 1.6))
	await _case("starter-extend-head", func():
		m.new_from_seed("Starter E")
		var N: Array = m.doc.nodes
		m.bend_end(N.size() - 1, N[N.size() - 1].y + .2, N[N.size() - 1].z + 1.4))
	await _case("starter-drag-interior", func():
		m.new_from_seed("Starter E")
		m.move_node(3, m.doc.nodes[3].y + .3, m.doc.nodes[3].z))
	await _case("long", func():
		m.new_from_seed("Merodeador")
		for k in 6:
			var N: Array = m.doc.nodes
			m.bend_end(N.size() - 1, N[N.size() - 1].y, N[N.size() - 1].z + 1.8))
	await _case("thick", func():
		m.new_from_seed("Merodeador")
		for i in m.doc.nodes.size():
			m.set_node_radius(i, 1.5))
	await _case("bent", func():
		m.new_from_seed("Merodeador")
		var N: Array = m.doc.nodes
		m.bend_end(N.size() - 1, N[N.size() - 1].y + 2.5, N[N.size() - 1].z - .5)
		m.bend_end(0, m.doc.nodes[0].y + 1.8, m.doc.nodes[0].z + .5))
	await _case("removed", func():
		m.new_from_seed("Merodeador")
		for k in 2:
			m.add_vertebra(3)
		m.remove_vertebra(2)
		m.remove_vertebra(2)
		m.remove_vertebra(2)
		m.remove_vertebra(3))
	quit()

func _case(name: String, f: Callable) -> void:
	f.call()
	m.select(-1)
	ui._spine_hover = true
	ui._apply_model()
	await _frames(4)
	ui.frame_creature()
	await _frames(40)
	var N: Array = m.doc.nodes
	var segs := []
	for k in N.size() - 1:
		segs.append(snappedf(Vector2(N[k + 1].y - N[k].y, N[k + 1].z - N[k].z).length(), .01))
	print(name, " n=", N.size(), " segs=", segs, " r=", N.map(func(n): return snappedf(n.r, .01)))
	await _shot(name)

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := root.get_texture().get_image()
	var path := out.path_join("spine-%s-%s.jpg" % [name, tag])
	img.save_jpg(path, 0.9)
	print("saved ", path)
