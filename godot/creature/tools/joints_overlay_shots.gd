extends SceneTree

## args: genome.json level out_prefix
func _initialize() -> void:
	_run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	CreatureJoints.set_level_name(a[1])
	var stage := CreaturePreview.new(self, Vector2i(1000, 700))
	var v = load("res://studio/creature_view_real.gd").new()
	stage.world_root.add_child(v)
	var doc = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	v.set_genome(doc)
	var li := -1
	for i in doc["parts"].size():
		if doc["parts"][i]["type"] == "pezuna":
			li = i
			break
	v.set_hover_leg(li)
	for k in 30:
		await process_frame
	var tgt: Vector3 = Vector3(0, 0.75, -0.05)
	stage.orbit(tgt, 0.9, 0.2, 1.9, 42)
	var img: Image = await stage.capture(self, 20)
	img.save_jpg("%s_a.jpg" % a[2], .85)
	stage.orbit(tgt, 1.57, 0.1, 1.7, 42)
	img = await stage.capture(self, 5)
	img.save_jpg("%s_b.jpg" % a[2], .85)
	quit()
