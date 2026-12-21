extends SceneTree
func _initialize() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/a_grazer.json"))
	g.parts = g.parts.filter(func(p): return p.type == "oreja")
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	for e in c.parts:
		var n: Node3D = e.node
		var b := n.transform.basis
		var info: Dictionary = n.get_meta("ear_info")
		print("side ", e.side, " fwd ", info.fwd, " x_world ", b.x, " y_world ", b.y, " z_world ", b.z, " tilt ", info.tilt)
	quit()
