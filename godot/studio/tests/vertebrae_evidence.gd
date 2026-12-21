extends SceneTree
## Use the same fixtures, side camera and fixed frame rate on both revisions.
const Studio := preload("../ui/studio.gd")
var ui
var out: String
var tag: String

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	tag = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	ui = Studio.new()
	root.add_child(ui)
	await frames(8)
	var m = ui.model
	for fixture in ["long", "thick", "bent", "starter"]:
		m.new_from_seed("Starter E" if fixture == "starter" else "Merodeador")
		var nodes: Array = m.doc.nodes
		if fixture == "long":
			for i in 6:
				nodes.append({"y": 2.75, "z": 3.6 + i * .9, "r": .49})
		elif fixture == "thick":
			for n in nodes:
				n.r = 1.5
		elif fixture == "bent":
			for j in nodes.size():
				nodes[j].y += .12 * pow(j - 3.5, 2)
		m.select(-1)
		ui._spine_hover = true
		ui._apply_model()
		await frames(3)
		ui._yaw = PI / 2
		ui._pitch = .09
		ui.frame_creature()
		ui._dist *= 1.09
		ui._dist_goal = ui._dist
		await frames(10)
		await shot(fixture + "-" + tag)
	if tag == "after":
		var v = ui.view
		var point: Vector3 = v.column.points[v.column.points.size() / 2]
		var press := InputEventMouseButton.new()
		press.position = ui.camera.unproject_position(point)
		ui._stage_press(press)
		assert(ui._drag.kind == "node")
		for i in 8:
			var motion := InputEventMouseMotion.new()
			motion.position = ui.camera.unproject_position(point + Vector3(0, .04, .016) * (i + 1))
			ui._stage_motion(motion)
			await frames(3)
			await shot("drag-%02d" % (i + 1))
		ui._stage_release(press)
	quit()

func frames(count: int) -> void:
	for i in count:
		ui._idle = 0.0
		await process_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		print(label, " fixture ready")
		return
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_jpg(out.path_join(label + ".jpg"), .94)
	assert(err == OK)
	print(label, " saved")
