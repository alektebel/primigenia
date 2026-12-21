extends SceneTree
## Prints the old mouth's frame numbers in the Muzzle's own frame (units of the mouth's r): bounding boxes of the upper and lower pieces,
## the weld stations (first and last ring), the jaw pivot. Used to fit the real-skull heads (tools/skulls) to the same frame.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/skull_probe.gd -- starter,wolf,cat
const Fauces := preload("res://creature/fauces.gd")
const Exemplars := preload("res://creature/exemplars.gd")

func _initialize() -> void:
	run.call_deferred()

func box_of(node: Node3D, rel: Node3D, r: float) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var geo: CreatureGeo = mi.get_meta("geo")
		var xf: Transform3D = rel.global_transform.affine_inverse() * mi.global_transform
		for v in geo.pos:
			var w: Vector3 = xf * v / r
			box = AABB(w, Vector3.ZERO) if first else box.expand(w)
			first = false
	return box

func run() -> void:
	var names := OS.get_cmdline_user_args()[0].split(",")
	Exemplars.NEW_MOUTH = true
	for name in names:
		Fauces.look_override = name
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
		var animal := Creature.new()
		root.add_child(animal)
		animal.build(g)
		var node: Node3D
		for e in animal.parts:
			if e.type == "fauces":
				node = e.node
		var muzzle := node.find_child("Muzzle", true, false) as Node3D
		var jaw: Node3D = node.get_meta("jaw")
		var r := preload("res://creature/part_proportions.gd").mouth_r(animal.mount_radius(1.0), 1.0, 1.0)
		print("LOOK ", name, " muzzle.rot ", muzzle.rotation, " pos ", muzzle.position, " jaw.pos/r ", jaw.position, " mouth_r(mount_radius,size 1)=", r)
		# r actually used: the jaw pivot is pivot * r
		var rr := jaw.position.z / (-.08 + (.94 * 1.19 + .08) * -0.3604) if absf(jaw.position.z) > 1e-6 else 1.0
		print("   r_used ~ ", rr)
		var up := Node3D.new()
		for c in muzzle.get_children():
			if c != jaw:
				pass
		print("   upper box (muzzle frame / r): ", box_of(muzzle, muzzle, rr))
		print("   jaw box: ", box_of(jaw, muzzle, rr))
		animal.free()
	quit()
