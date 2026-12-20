extends "res://creature/exemplars.gd"
## A pleated display fan carried by curved iguana-like rays.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var sway: Node3D = maker._group(root, "sway")
	root.set_meta("sway", sway)
	var r := radius * pow(float(p.size), .72) * look_of("cresta", "scale")
	var turn := .55 if look_of("cresta", "straight", 0.0) == 0.0 else .24
	var form := seed % 3
	var count: int = [5, 4, 6][form]
	var height: float = [2.57, 2.92, 2.26][form]
	var spread: float = [.51, .38, .68][form]
	var rings := 8 if low else 17
	var sides := 6 if low else 9
	var amber := (mats.dark if look_of("cresta", "dark", 0.0) > 0.0 else mats.bone).duplicate() as ShaderMaterial
	if look_of("cresta", "dark", 0.0) == 0.0:
		amber.set_shader_parameter("root_col", Color("852a22"))
		amber.set_shader_parameter("tip_col", Color("ffce56"))
		amber.set_shader_parameter("gloss", .69)
	var pad := ell(Vector3(.45, 1.16, .55) * r, Vector3.BACK * (.015 - .24 * r), 10 if low else 18, 5 if low else 9)
	piece(root, "Collar", pad, "skin")
	var web := CreatureGeo.new()
	var previous := PackedVector3Array()
	for i in count:
		var u := 2. * i / (count - 1) - 1
		var length := (height - .79 * u * u - .24 * u) * r
		var ray := spiral(length, turn, .19 * r, rings, sides, 3, .7 + .09 * ((seed + i) % 8))
		ray.scale(.62, 1, 1).rotate_x(.13 + spread * u).translate(0, -.72 * r * u, .015)
		piece(sway, "Ray%d" % i, ray, amber)
		# Follow the actual ring centres so both LODs meet the web at the same seam.
		var path := PackedVector3Array()
		for row in (5 if low else 10):
			var center := Vector3.ZERO
			for j in sides:
				center += ray.pos[row * sides + j] / sides
			path.append(center)
		if i > 0 and look_of("cresta", "web") > 0.0:
			_panel(web, previous, path, r, i)
		previous = path
	if web.idx.is_empty():
		return root
	web.flip_winding()  # Face the right profile in the single-sided CPU proof. Runtime draws both sides.
	piece(sway, "Web", web.compute_vertex_normals().skinify(Vector3.ZERO, .42), mats.membrane)
	return root

func _panel(web: CreatureGeo, a: PackedVector3Array, b: PackedVector3Array, r: float, index: int) -> void:
	var cols := 4 if low else 5
	for row in a.size():
		var v := float(row) / (a.size() - 1)
		for j in cols:
			var u := float(j) / (cols - 1)
			var point := a[row].lerp(b[row], u)
			var fold := sin(PI * u) * r
			point.z -= .24 * v * v * fold
			point.x += (.1 if (seed + index) % 2 else -.1) * fold * sin(PI * v)
			var k := web.pos.size()
			web.pos.append(point)
			if row and j:
				web.idx.append_array([k-cols-1, k-1, k-cols, k-cols, k-1, k])
