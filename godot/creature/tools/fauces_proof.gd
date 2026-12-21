extends "res://creature/tools/part_proof.gd"
## Lot C. Check the moving assembly and each resolution on the actual starter.
func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	part = "fauces"
	root.add_child(camera)
	camera.near = .002
	await process_frame
	var layout := []
	for quality in ["low", "medium", "high"]:
		root.get_node("Game").settings.quality = quality
		for form in 3:
			var animal := Creature.new()
			root.add_child(animal)
			animal.build(specimen(0, form))
			animal.pose_legs_rest()
			var mouth_node: Node3D = animal.parts[0].node
			var jaw: Node3D = mouth_node.get_meta("jaw")
			var meshes := mouth_node.find_children("*", "MeshInstance3D", true, false)
			var triangles := 0
			for mesh in meshes:
				triangles += mesh.get_meta("geo").idx.size() / 3
				if mesh.name.ends_with("Gum"):
					var arrays: Array = mesh.mesh.surface_get_arrays(0)
					assert(arrays[Mesh.ARRAY_TANGENT].size() == arrays[Mesh.ARRAY_VERTEX].size()*4)
					assert(mesh.material_override.normal_texture.get_width() == 256)
			var collar := jaw.get_parent().get_node("Collar") as MeshInstance3D
			assert(collar.material_override == animal.materials.skin_body)
			assert(collar.get_meta("geo").uv.size() == collar.get_meta("geo").pos.size())
			assert(triangles <= (800 if quality == "low" else 2500))
			print(quality, " ", form, " triangles ", triangles, " draws ", meshes.size())
			var upper: Node3D = jaw.get_parent().get_node("Tooth0")
			var lower: Node3D = jaw.get_node("Tooth0")
			var fixed := upper.global_position
			var moving := lower.global_position
			var hinge := jaw.global_position
			if quality == "high":
				var item := export_part(form)
				for part_data in item.pieces:
					var mesh: MeshInstance3D = mouth_node.get_node(part_data.name)
					var xf := mouth_node.global_basis.inverse() * mesh.global_basis
					var normals := []
					for n in mesh.get_meta("geo").nrm:
						var normal: Vector3 = xf * n
						normals.append([normal.x, normal.y, normal.z])
					part_data["normals"] = normals
				var pivot := mouth_node.to_local(hinge)
				item["pivot"] = [pivot.x, pivot.y, pivot.z]
				layout.append(item)
			var center := hinge.lerp(fixed, .68) - Vector3.UP*.025
			camera.position = center + Vector3(.42, .06, .23)
			camera.look_at(center)
			# Authoring zero, PART-1 comparison angle, and ActionRig at idle and
			# peak wind-up (jaw.open from actions/data/bite.json).
			for pose in ["rest", "open", "idle", "bite", "studio"]:
				if pose in ["idle", "bite"]:
					preload("res://actions/action_rig.gd").apply_parts(animal, {"parts": {
						"jaw": 1.3 if pose == "bite" else 0.0, "time": 0.0, "tremble": 0.0, "inflate": 0.0}})
				else:
					jaw.rotation.x = {"rest": 0.0, "open": .42, "studio": .6}[pose]
				var angle := jaw.rotation.x
				assert(is_equal_approx(angle, {"rest": 0.0, "open": .42, "idle": .06, "bite": .645, "studio": .6}[pose]))
				assert(jaw.global_position.is_equal_approx(hinge))
				assert(upper.global_position.is_equal_approx(fixed))
				assert(angle == 0 or lower.global_position.distance_to(moving) > .001)
				var fit := CreatureFit.measure(animal)
				assert(fit.summary.teeth_out == 0 and fit.summary.teeth == [12, 8, 16][form])
				camera.fov = 44 if pose in ["bite", "studio"] else 40
				var frame := preload("res://creature/tools/part_cpu.gd").new().render(animal, camera)
				frame.save_jpg(out.path_join("%s-%d-%s.jpg" % [quality, form, pose]), .96)
			animal.free()
	var file := FileAccess.open(out.path_join("fauces-board.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(layout))
	file.close()
	quit()
