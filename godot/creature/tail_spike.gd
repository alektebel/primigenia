extends "res://creature/exemplars.gd"
## In creator units, before body-minimum scaling. The whole lever follows the tail hook.
func build(r: float) -> Node3D:
	var root := Node3D.new()
	var tail: Node3D = maker._group(root, "tail")
	root.set_meta("tail", tail)
	var form := seed % 3
	var n := 8 if low else 16
	var h := 5 if low else 9
	var base := minf(.2, r * .8)
	piece(tail, "Collar", ell(Vector3(1.22, 1.15, 1.6) * base, Vector3(0, -.55 * base, 0), n, h), "skin")
	# Narrow waist between the caudal muscle and the terminal osteoderm.
	var stem := CreatureGeo.alloc_tube(8, n)
	stem.fill_tube([Vector3(0, -.46 * base, .04), Vector3(0, -.03, -.09),
		Vector3(0, -.03, -.21), Vector3(0, -.018, -.36), Vector3(0, .01, -.5),
		Vector3(0, .05, -.62), Vector3(0, .08, -.73), Vector3(0, .1, -.86)],
		[base * .78, .115, .127, .11, .081, .115, .15, .12], n, Vector3.RIGHT, false)
	piece(tail, "Flexor", stem, "skin")
	var bone := CreatureMaterials.phys("956849", .83, 0)
	bone.metallic_specular = .21
	var boss := ell(Vector3(.245, .184, .32), Vector3(0, .1, -.85), n, h)
	for i in boss.pos.size():
		var v := boss.pos[i]
		boss.pos[i].y += .049 * maxf(0, 1 - absf(v.x) * 7) * smoothstep(.1, .24, v.y)
	piece(tail, "Keel", boss.compute_vertex_normals(), bone)
	var spread: float = [.94, 1.29, .69][form]
	var count: int = [3, 2, 3][form]
	for i in count:
		var side: int = [-1, 1, 0][i]
		var reach: float = [.82, .7, .94][form] * (1 if side else .73)
		var barb := spiral(reach, .41 if side else .64, .117 if side else .095,
			10 if low else 22, 7 if low else 12, 4, .75 + .08 * ((seed + i) % 8))
		barb.rotate_x(PI + (.26 if side else .05)).rotate_y(-side * spread)
		barb.translate(side * .129, .13, -.83 if side else -1.02)
		piece(tail, "Barb%d" % i, barb, mats.bone)
	return root
