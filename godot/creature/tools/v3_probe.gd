extends SceneTree
## Mouth v3 probe: prints where the v3 jaw node, teeth and bone are (numbers only). Look only.
const Ex := preload("res://creature/exemplars.gd")
const ActionRig := preload("res://actions/action_rig.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Ex.NEW_MOUTH = true
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	var last := Creature.NC + Creature.NSP - 1
	var fr: Dictionary = c.frames[last]
	var O: Vector3 = c.body_mesh.global_transform * c.rest[last]
	var Hb := Basis(fr.s, fr.u, fr.t)
	var node: Node3D
	for e in c.parts:
		if e.type == "fauces":
			node = e.node
	var jaw: Node3D = node.get_meta("jaw")
	print("DBG jaw.pos ", jaw.position, " parent ", jaw.get_parent().name, " gT ", (jaw.get_parent() as Node3D).transform, " jaw.T ", jaw.transform)
	print("jaw node global ", jaw.global_transform.origin, " in H ", Hb.inverse() * (jaw.global_transform.origin - O), " rot ", jaw.rotation)
	print("jaw bone global rest ", c.skeleton.get_bone_global_rest(c.jaw_bone).origin, " bone idx ", c.jaw_bone)
	for mi in node.find_children("Tooth*", "MeshInstance3D", true, false):
		var gp: Vector3 = mi.global_transform.origin
		print(mi.name, " lower ", jaw.is_ancestor_of(mi), " origin H ", (Hb.inverse() * (gp - O)).snappedf(.001), " seat_h ", mi.get_meta("seat_h"))
	quit()
