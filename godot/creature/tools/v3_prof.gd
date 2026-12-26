extends SceneTree
const Ex := preload("res://creature/exemplars.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Ex.NEW_MOUTH = true
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	var cr = null
	for e in c.parts:
		if e.type == "fauces":
			cr = e.node.get_meta("v3_craneo")
	print("PROF zn ", cr.zn, " canine_z ", cr.canine_z, " x7 ", cr.x7, " L ", cr.L)
	for i in 11:
		var z: float = cr.zn * float(i) / 10.0 * .97
		print("PROF z %.3f w_up %.3f w_lo %.3f xa_up %.3f xa_lo %.3f yl %.3f" % [z, cr.w_up(z), cr.w_lo(z), cr.x_alv_up(z), cr.x_alv_lo(z), cr.yl(z)])
	quit()
