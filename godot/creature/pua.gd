extends "res://creature/exemplars.gd"
## Crested porcupine guard quills around a single load-bearing spine.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var form := seed % 3
	var length := minf(5.4 * radius, 1.18) * float(p.len)
	var w := minf(radius * .31 * pow(float(p.size), .72), length * .22)
	var pigment := mats.bone.duplicate() as ShaderMaterial
	pigment.set_shader_parameter("root_col", Color("352532"))
	pigment.set_shader_parameter("tip_col", Color("ffe6af"))
	pigment.set_shader_parameter("gloss", .74)
	var count: int = [3, 3, 1][form]
	var mid := bool(p.get("_mid", false))    # on the midline: two equal side quills, no seeded yaw, even ring counts (mirrorable)
	for i in count:
		var side := [0, -1, 1][i] as int
		var rings := (19 if low else 43) if i == 0 else (9 if low else 20)
		var sides := (9 + int(mid) if low else 14) if i == 0 else (6 if low else 9 + int(mid))
		var reach: float = [1., .52 if mid else .48, .52 if mid else .57][i] * [1., .87, 1.12][form]
		var turn: float = [.42, .83, .25][form]
		var shaft := spiral(length * reach, turn, w * (1. if i == 0 else .5), rings, sides, 4, .72 + .08 * (seed % 7))
		# Pale interrupted band, then a dark subterminal band and worn ivory point.
		for k in shaft.pos.size():
			var t := shaft.uv[k].x
			var edge := .38 + .02 * sin(TAU * k / sides + seed % 9)
			shaft.uv[k].x = maxf(smoothstep(.72, .96, t), .92 * smoothstep(edge - .08, edge, t) * (1 - smoothstep(.56, .64, t)))
		shaft.rotate_x(.18 + .16 * absf(side)).rotate_y(.36 * side + (0.0 if mid else .012 * (seed % 9 - 4)))
		shaft.translate(.87 * w * side, -.46 * absf(side) * w, .015 + .24 * w)
		piece(root, "Quill%d" % i, shaft, pigment)
	var n := 9 + int(mid) if low else 18
	var h := 5 if low else 9
	piece(root, "Follicle", ell(Vector3(1.58, 1.43, .86) * w, Vector3.BACK * (.015 + .21 * w), n, h), CreatureMaterials.phys("764739", .76, 0))
	piece(root, "Collar", ell(Vector3(2, 2.15, 1.16) * w, Vector3.BACK * (.015 - .36 * w), n, h), "skin")
	return root
