extends "res://creature/exemplars.gd"
## Muskox forehead shield above a grazing lip. Keep the lower jaw free.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var face: Node3D = maker._group(root, "Forehead")
	face.position.z = .3 * float(p.size)
	face.rotation.x = .75
	var r := radius * pow(float(p.size), .65)
	var form := seed % 3
	var width: float = [.94, 1.09, .82][form]
	var depth: float = [.72, .57, .86][form]
	var n := 10 if low else 18
	var h := 6 if low else 10
	piece(face, "Mantle", ell(Vector3(.96, .88, 1.12) * r, Vector3(0, .02, .04) * r, n, h), "skin")
	var boss := CreatureGeo.sphere(1, 16 if low else 36, 7 if low else 14)
	# Paired growth centres. The midline sinks between radiating flutes.
	for i in boss.pos.size():
		var v := boss.pos[i]
		var cleft := exp(-48 * v.x * v.x)
		var flute := cos(18 * v.x + v.y * v.x * 4)
		var wear := .06 * exp(-80 * pow(v.x - (.39 if seed % 2 else -.39), 2))
		v.z *= 1.0 - .18 * cleft + .055 * flute - wear
		v.y *= 1.0 - .16 * cleft + .04 * flute
		boss.pos[i] = v
		boss.uv.append(Vector2(.5 + .48 * v.z, v.x))
	boss.compute_vertex_normals().scale(width*r, .65*r, depth*r).translate(0, .38*r, .88*r)
	piece(face, "Shield", boss, "bone")
	var jaw: Node3D = maker._group(face, "jaw")
	root.set_meta("jaw", jaw)
	jaw.position.y = -.47 * r
	piece(jaw, "Chin", ell(Vector3(.68, .28, .77) * r, Vector3(0, -.09, .61) * r, n, h), "skin")
	piece(face, "Nose", ell(Vector3(.72, .31, .49) * r, Vector3(0, -.19, 1) * r, n, h), CreatureMaterials.phys("614338", .39, .24))
	var nares := CreatureGeo.new()
	for side in [-1, 1]:
		var slit := ell(Vector3(.15, .068, .075) * r, Vector3.ZERO, 6 if low else 12, 4 if low else 6)
		nares.append(slit.rotate_z(side*.38).translate(side*.35*r, -.23*r, 1.415*r))
	piece(face, "Nares", nares, CreatureMaterials.phys("27191d", .68, 0))
	return root
