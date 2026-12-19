extends "res://creature/tools/part_proof.gd"
## Lot C. Check the moving assembly and each resolution on the actual starter.
func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	part = "fauces"
	root.add_child(camera)
	camera.near = .002
	await process_frame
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
			assert(triangles <= (800 if quality == "low" else 2500))
			print(quality, " ", form, " triangles ", triangles, " draws ", meshes.size())
			var upper: Node3D = jaw.get_parent().get_node("Tooth0")
			var lower: Node3D = jaw.get_node("Tooth0")
			var fixed := upper.global_position
			var moving := lower.global_position
			var hinge := jaw.global_position
			var center := hinge.lerp(fixed, .68) - Vector3.UP*.025
			camera.position = center + Vector3(.42, .06, .23)
			camera.look_at(center)
			camera.fov = 40
			for angle in [0.0, .42]:
				jaw.rotation.x = angle
				assert(jaw.global_position.is_equal_approx(hinge))
				assert(upper.global_position.is_equal_approx(fixed))
				assert(angle == 0 or lower.global_position.distance_to(moving) > .001)
				var fit := CreatureFit.measure(animal)
				assert(fit.summary.teeth_out == 0 and fit.summary.teeth == [12, 8, 16][form])
				var frame := preload("res://creature/tools/part_cpu.gd").new().render(animal, camera)
				frame.save_jpg(out.path_join("%s-%d-%s.jpg" % [quality, form, "rest" if angle == 0 else "open"]), .96)
			animal.free()
	quit()
