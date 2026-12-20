extends "res://creature/exemplars.gd"
## Ankylosaur tail, -Z along the spine. Root diameter follows the actual mount.
func build(radius: float, s: float, limit := INF) -> Node3D:
	var root := Node3D.new()
	root.set_meta("mount_radius", radius)
	root.set_meta("part_scale", s)
	# From behind the club must not be wider than the animal: squeeze it sideways when it would be (thin bodies).
	var k := minf(1.0, limit / (.74 * s))
	var tail: Node3D = maker._group(root, "tail")
	root.set_meta("tail", tail)
	var form := seed % 3
	var reach: float = [.99, .87, 1.15][form]
	var width: float = [.35, .43, .29][form]
	var n := 8 if low else 16
	var h := 5 if low else 9
	var shaft := CreatureGeo.alloc_tube(6, n)
	var points := [Vector3(0,-radius,.16*s), Vector3(0,-radius*.94,0)]
	for i in range(1,5):
		points.append(Vector3(0, lerpf(-radius*.94, .08*s, smoothstep(.16, .86, i*.25)), -reach*s*i/4))
	shaft.fill_tube(points, [radius*.88, radius*1.03, radius*.94, .16*s, .11*s, .14*s], n, Vector3.RIGHT, false)
	piece(tail, "Handle", shaft, "skin")
	var club: Node3D = maker._group(tail, "Club")
	club.position = points.back()
	piece(club, "Core", ell(Vector3(.4*k,.23,.35)*s, Vector3.ZERO,n,h), "skin")
	for side in [-1,1]:
		# Flatten each impact face, leaving a chipped scallop on one rim.
		var plate := CreatureGeo.sphere(1, 10 if low else 24, 6 if low else 11)
		for i in plate.pos.size():
			var v := plate.pos[i]
			var edge: float = v.x * side
			var wear := .12 if (seed % 2 == 0) == (side > 0) else .035
			v.x *= 1.16 - .24*v.x*v.x - wear*exp(-35*pow(v.z-.38,2))
			v.y *= 1.0 - .2*v.y*v.y + .09*cos(11*v.z)
			v.z += .19*edge
			plate.pos[i] = v
			plate.uv.append(Vector2(.42+.57*edge, v.z))
		plate.compute_vertex_normals().scale(width*s*k,.32*s,.37*s).translate(side*.32*s*k,0,0)
		piece(club, "Left" if side < 0 else "Right", plate, "bone")
	var scutes := CreatureGeo.new()
	for i in 4:
		var scute := ell(Vector3(.19*k,.084,.164)*s, Vector3.ZERO, 7 if low else 14, 4 if low else 7)
		scutes.append(scute.rotate_x(.26).translate(0, (.115+.137*sin(i*.80))*s, (.49-i*.218)*s))
	piece(club, "DorsalScutes", scutes, "dark")
	return root
