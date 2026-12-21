extends "res://creature/exemplars.gd"
## Muskox forehead shield above a grazing lip. Keep the lower jaw free.
func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var face: Node3D = maker._group(root, "Forehead")
	face.position.z = .3 * float(p.size)
	face.rotation.x = .75
	# The boss is the head of a grazer, not a cap on it: its size is the geometric mean of what the mount radius allows and what the
	# old muzzle covered (.46 x size per side), capped at 1.5 times the mount-based size so a tiny head does not get a balloon.
	var base := radius * pow(float(p.size), .65) * look_of("romo", "scale")
	var r := minf(sqrt(base * .46 * float(p.size)), base * 1.5)
	var form := seed % 3
	var width: float = [.94, 1.09, .82][form]
	var depth: float = [.72, .57, .86][form]
	var n := 10 if low else 18
	var h := 6 if low else 10
	if p.has("_join"):
		# On a head tip the skin dome starts on the head's own last ring (see Exemplars.head_dome): no collar, no rim.
		var xf := Transform3D(Basis(Vector3.RIGHT, face.rotation.x), face.position) * Transform3D(Basis(), Vector3(0, .02, .04) * r)
		# CreatureParts.make shifts a mouth-category part .3 x size back (the "inner" wrapper): the head ring sits that much further on.
		var join: Dictionary = p["_join"].duplicate()
		var ring: PackedVector3Array = join["ring"].duplicate()
		for i in ring.size():
			ring[i] += Vector3(0, 0, .3 * float(p.size))
		join["ring"] = ring
		var dome := head_dome(xf, Vector3(.96, .88, 1.12) * r, 6 if low else 10, join)
		piece(root, "Mantle", dome, "skin").set_meta("smooth_skin", true)
	else:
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
	# A horny boss on the brow and nose bridge, not a helmet over the face: smaller, set up on the dome, so the nose and the mouth under it stay visible.
	boss.compute_vertex_normals().scale(width * r * .84, .5 * r, depth * r * .74).translate(0, .66 * r, .34 * r)
	# Horn, not ivory: the shield takes the dark root colour of the keratin and the animal's own skin colour, so it does not read as
	# a bone cap on a differently coloured head.
	var shield_mat := mats.bone.duplicate() as ShaderMaterial
	var root_col: Color = shield_mat.get_shader_parameter("root_col")
	var skin_col: Color = mats.skin.get_shader_parameter("cA")
	shield_mat.set_shader_parameter("flat_col", (shield_mat.get_shader_parameter("flat_col") as Color).lerp(skin_col.darkened(.25), .62))
	shield_mat.set_shader_parameter("tip_col", (shield_mat.get_shader_parameter("tip_col") as Color).lerp(skin_col.darkened(.12), .78))
	shield_mat.set_shader_parameter("root_col", root_col.lerp(skin_col.darkened(.4), .5))
	piece(face, "Shield", boss, shield_mat)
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
