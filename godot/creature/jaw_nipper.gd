extends "res://creature/exemplars.gd"
## Stag beetle mandibles. Each pivot carries a flattened, inward-turning blade.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var face: Node3D = maker._group(root, "Clypeus")
	face.rotation.x = .62
	var r := radius * pow(float(p.size), .68) * look_of("jaw_nipper", "scale")
	var form := seed % 3
	var reach: float = [1.71, 1.46, 1.95][form]
	var bend: float = [1.61, 1.86, 1.42][form]
	var n := 10 if low else 18
	var h := 6 if low else 10
	if p.has("_join"):
		var xf := Transform3D(Basis(Vector3.RIGHT, face.rotation.x), face.position) * Transform3D(Basis(), Vector3(0, 0, .12) * r)
		var dome := head_dome(xf, Vector3(1, .74, .94) * r, 6 if low else 10, p["_join"])
		if OS.get_environment("NO_DOME") == "":
			piece(root, "Adductors", dome, "skin").set_meta("smooth_skin", true)
	else:
		piece(face, "Adductors", ell(Vector3(1, .74, .94)*r, Vector3(0, 0, .12)*r, n, h), "skin")
	piece(face, "Labrum", ell(Vector3(.56, .28, .34)*r, Vector3(0, -.09, .89)*r, n, h), "dark")
	var pinch := []
	for side in [-1.0, 1.0]:
		var pivot: Node3D = maker._group(face, "Left" if side < 0 else "Right")
		pivot.position = Vector3(side*.62, 0, .55)*r
		pivot.set_meta("sx", -side)
		pinch.append(pivot)
		var rings := 11 if low else 28
		var sides := 6 if low else 10
		var wear := .78 + .04 * ((seed + int(side)*3) % 11)
		var blade := spiral(reach*r, bend, .32*r, rings, sides, 4, wear)
		piece(pivot, "Condyle", ell(Vector3(.36, .34, .41)*r, Vector3.ZERO, 7 if low else 12, 4 if low else 7), "dark")
		blade.rotate_z(-side*PI/2).rotate_y(side*.54).scale(1, .68, 1)
		# Seat the teeth on the blade centreline so they follow changes in arc.
		for i in 2:
			var start := roundi((.33 + .24*i)*(rings - 1))*sides
			var anchor := Vector3.ZERO
			for j in sides:
				anchor += blade.pos[start+j]/sides
			var tooth := spiral((.44-.14*i)*r, .48, .12*r, 4 if low else 7, 5 if low else 7, 2, wear)
			tooth.rotate_y(-side*1.25).translate(anchor.x, anchor.y, anchor.z)
			blade.append(tooth)
		piece(pivot, "Sickle", blade, "bone")
	root.set_meta("pinch", pinch)
	return root
