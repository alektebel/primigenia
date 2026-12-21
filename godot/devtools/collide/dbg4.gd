extends SceneTree
const H := preload("res://actions/test/harness.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Exemplars.NEW_MOUTH = true
	var bg := Probe.body_genome(OS.get_cmdline_user_args()[0])
	var h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(root, "x", H.load_raw())
	for mi in h.c.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("tooth"):
			print(mi.name, " kind=", mi.get_meta("kind", ""), " aabb ", mi.mesh.get_aabb().size)
	quit()
