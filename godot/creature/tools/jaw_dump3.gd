extends SceneTree
## Mouth v3: dumps the BONE mandible (construction geometry of craneo.gd, never drawn) plus the lower teeth, jaw-local (hinge at the origin, +z toward the chin, +y up),
## in the format tools/eval/measure_jaw.py `ours` reads. Used by eval_jaw.py --v3.
const Ex := preload("res://creature/exemplars.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var out_path: String = OS.get_cmdline_user_args()[0]
	Ex.NEW_MOUTH = true
	var gid := OS.get_environment("V3_ID") if OS.get_environment("V3_ID") != "" else "merodeador"
	if OS.get_environment("V3_LOOK") != "":
		preload("res://creature/fauces.gd").look_override = OS.get_environment("V3_LOOK")
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % gid))
	var items := []
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		var animal := Creature.new()
		root.add_child(animal)
		animal.load_genome(g)
		var node: Node3D = null
		for p in animal.parts:
			if (p.type == "fauces" or (p.node as Node3D).has_meta("v3")) and int(p.side) == 1:
				node = p.node
		var cr = node.get_meta("v3_craneo")
		var jaw: Node3D = node.get_meta("jaw")
		var bone: CreatureGeo = cr.bone_mandible(64)
		var verts := []
		for v in bone.pos:
			var w: Vector3 = v - cr.hinge
			verts.append([snappedf(w.x, .0001), snappedf(w.y, .0001), snappedf(w.z, .0001)])
		var faces := []
		for k in range(0, bone.idx.size(), 3):
			faces.append([bone.idx[k], bone.idx[k + 1], bone.idx[k + 2]])
		var inv: Basis = (cr.Hb as Basis).inverse()
		var teeth := []
		for mi in jaw.find_children("Tooth*", "MeshInstance3D", true, false):
			var geo: CreatureGeo = mi.get_meta("geo")
			for t in mi.get_meta("teeth", []):
				var rp: Vector3 = mi.global_transform * (t.root as Vector3)
				var tip := rp
				for vi in range(int(t.v0), int(t.v1)):
					var w: Vector3 = mi.global_transform * geo.pos[vi]
					if w.distance_to(rp) > tip.distance_to(rp):
						tip = w
				var hp: Vector3 = (cr.Hf as Basis).inverse() * (rp - cr.Of) - cr.hinge
				var ht: Vector3 = (cr.Hf as Basis).inverse() * (tip - cr.Of) - cr.hinge
				teeth.append({"root": [hp.x, hp.y, hp.z], "tip": [ht.x, ht.y, ht.z], "kind": str(t.kind)})
		items.append({"key": "%s_natural_%s" % [cr.look, tier], "look": cr.look, "cfg": "natural", "tier": tier, "verts": verts, "faces": faces, "teeth": teeth, "tris": faces.size()})
		animal.free()
		await process_frame
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	quit()
