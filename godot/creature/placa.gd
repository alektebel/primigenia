extends "res://creature/exemplars.gd"
## Imbricated scutes. Each section runs across the back, with the free edge toward −Y.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var form := seed % 3
	var r := radius * pow(float(p.size), .72)
	var count: int = [3, 2, 4][form]
	var width: float = [.83, .91, .73][form]
	var stride: float = [.59, .86, .48][form]
	var lift: float = [.57, .76, .46][form]
	var plate := mats.bone.duplicate() as ShaderMaterial
	plate.set_shader_parameter("root_col", Color("422732"))
	plate.set_shader_parameter("tip_col", Color("eab878"))
	plate.set_shader_parameter("gloss", .63)
	piece(root, "Collar", ell(Vector3(.89, 1.38, .63) * r, Vector3.BACK * (.015 - .405 * r), 10 if low else 18, 5 if low else 9), "skin")
	var rings := 9 if low else 16
	var sides := 10 if low else 18
	for i in count:
		var scute := CreatureGeo.alloc_tube(rings, sides)
		var offset := (i - .5 * (count - 1)) * stride
		for row in rings:
			var t := float(row) / (rings - 1)
			var envelope := pow(maxf(0, sin(PI * t)), .56) * (1.24 - .54 * t)
			var y := offset + stride * (.76 - 2.13 * t)
			for j in sides:
				var a := TAU * j / sides
				var x := sin(a) * envelope * width
				var crown := maxf(0, cos(a))
				var keel := .245 * pow(crown, 18) + .032 * cos(10 * a) * crown
				var z := -.075 + (lift + .115) * t - .29 * x * x + envelope * (.145 * cos(a) + keel)
				# A nick in one side of the trailing rim.
				if i == seed % count and j == (1 if seed % 2 else sides - 1):
					z -= .09 * smoothstep(.62, .91, t) * envelope
				var k := row * sides + j
				scute.pos[k] = Vector3(x, y, z) * r + Vector3.BACK * .015
				scute.uv.append(Vector2(t + .055 * sin(18 * t) + keel * .95, 0))
		piece(root, "Scute%d" % i, scute.compute_vertex_normals(), plate)
	return root
