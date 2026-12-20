extends "res://creature/exemplars.gd"
## PART-2 C. Transverse lofts from two registered Papio hamadryas specimens.
const COLLAR_RADII := Vector3(.76, .64, .62)
const COLLAR_CENTER := Vector3(0, .15, -.29)
const Scan := preload("res://creature/assets/parts/papio_sections.gd")
const DETAIL := preload("res://creature/assets/parts/papio_normal.png")

# The oral lining uses a lateral projection. Supply its tangent frame without
# changing the vertex format of procedural parts that don't use normal maps.
class Lining extends CreatureGeo:
	func to_arrays(bones := PackedInt32Array(), weights := PackedFloat32Array()) -> Array:
		var arrays := super.to_arrays(bones, weights)
		var tangents := PackedFloat32Array()
		for n in nrm:
			var t := Vector3.BACK.slide(n).normalized()
			if t.is_zero_approx():
				t = Vector3.RIGHT
			tangents.append_array([t.x, t.y, t.z, -1.0 if n.x > 0 else 1.0])
		arrays[Mesh.ARRAY_TANGENT] = tangents
		return arrays

# The first two rings extend the cut back over the ramus. The cheek folds
# across the joint, while the chin rises behind the mandibular angle.
func loft(upper: bool, lining: bool, reach: float) -> CreatureGeo:
	var sections: Array = Scan.MAXILLA if upper else Scan.MANDIBLE
	var sides := (4 if low else 8) if lining else (8 if low else 16)
	var steps := 6 if low else 12
	var geo := CreatureGeo.new() if not lining else Lining.new()
	var sy := 1.0 if upper else -1.0
	var first := 0 if lining else -2
	for i in range(first, steps + 1):
		var station := maxi(i, 0) * (2 if low else 1)
		var row: Array = sections[station]
		var t := float(station) / 12
		var z := lerpf(-.08, reach, t)
		var width := (float(row[1]) - float(row[0])) * (.010 if upper else .011)
		var depth := float(row[2]) * (.018 if upper else .013)
		var asym := (float(row[0]) + float(row[1]) - (6 if upper else -3)) * .002
		var cheek := 1.0 - smoothstep(.0, .48, t)
		var nose := smoothstep(.75, 1, t)
		var edge := .026 + .107*smoothstep(.15, .73, t) - .025*nose
		if lining:
			width += .09 - .11*cheek
			depth = .165
			edge -= .041
			z -= .075*nose
		else:
			width += .135 + .13*cheek - .025*nose
			depth += .17 if upper else .09
			edge -= (.26 if upper else .12)*cheek
			if upper:
				depth += .11*cheek - .074*sin(PI*t) + .09*nose
				if i == 0:
					depth -= .052
			else:
				depth += .20*cheek + .036*sin(PI*t)
			if i < 0:
				z = -.43 if i == -1 else -.78
				width *= .89 if i == -1 else .46
				depth *= .90 if i == -1 else .48
				edge -= .08 if i == -1 else .055
		for j in sides:
			var a := TAU*j/sides
			var x := cos(a)
			var y := -sin(a)
			var h := .5 + .5*signf(y)*pow(absf(y), .72)
			var w := width*signf(x)*pow(absf(x), .76)
			var v := Vector3(w + asym, sy*(edge + depth*h), z)
			if not lining:
				# Full jowls narrow to a domed bridge and a rolled free edge.
				v.x *= 1.12 - .31*h
				v.y -= sy*.064*pow(1-h, 3)*absf(x)
				v.z -= .16*cheek*h if upper else -.17*cheek*h
				v.z += nose*(.049 - .045*x*x - .068*h)
			geo.pos.append(v)
			if lining:
				geo.uv.append(Vector2(t, (.46 - h*.21) if upper else (.54 + h*.22)))
			if i > first:
				var b := (i-first-1)*sides + j
				var c := (i-first-1)*sides + (j+1)%sides
				geo.idx.append_array([b, b+sides, c, c, b+sides, c+sides])
	var end := (steps-first)*sides
	for j in range(1, sides-1):
		geo.idx.append_array([0, j, j+1])
	var apex := geo.pos.size()
	var tip := (geo.pos[end] + geo.pos[end + (sides >> 1)]) * .5
	tip.z += .044 if lining else .091
	geo.pos.append(tip)
	if lining:
		geo.uv.append(Vector2(1, .355 if upper else .65))
	for j in sides:
		geo.idx.append_array([apex, end + (j+1)%sides, end+j])
	if not upper:
		geo.flip_winding()
	return geo.compute_vertex_normals()

# Trace both lip margins from the actual skin rings so the crease follows
# the changing muzzle width, including the short and long forms.
func margin(skin: CreatureGeo, upper: bool) -> CreatureGeo:
	var sides := 8 if low else 16
	var steps := 6 if low else 12
	var radial := 3 if low else 4
	var pts := []
	var widths := []
	var sy := 1.0 if upper else -1.0
	for k in range(-8, 9) if not low else range(-4, 5):
		var i := steps + 1 - absi(k)
		var j := (sides >> 3) * (1 if k < 0 else 3)
		var point := skin.pos[(mini(i, steps)+2)*sides + j]
		if k == 0:
			point.x = 0
			point.z += .047
		point.y -= sy*.013
		pts.append(point)
		widths.append(.029*smoothstep(.22, .55, float(i)/steps))
	var geo := CreatureGeo.alloc_tube(pts.size(), radial)
	geo.fill_tube(pts, widths, radial, Vector3.UP, false)
	return geo

func mouth(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var muzzle: Node3D = maker._group(root, "Muzzle")
	var form := seed % 3
	var r := .55 * float(p.size)
	if r > radius:
		r = radius * pow(r / radius, .22)
	muzzle.position.z = .3 * float(p.size)
	muzzle.rotation.x = .69
	var jaw: Node3D = maker._group(muzzle, "jaw")
	root.set_meta("jaw", jaw)
	var length: float = [1.42, 1.19, 1.66][form]
	var pivot := Vector3(0, Scan.CONDYLE.x * .012, -.08 + (.94*length + .08)*Scan.CONDYLE.y)
	jaw.position = pivot*r
	var gum := CreatureMaterials.phys("884842", .39, .23)
	gum.normal_enabled = true
	gum.normal_texture = DETAIL
	gum.normal_scale = .32
	var lip := CreatureMaterials.phys("613b36", .49, .2)
	var recess := CreatureMaterials.phys("371f24", .69, 0)
	# The rear lining overlaps the palate even when the jaw swings down.
	var throat := ell(Vector3(.42, .475, .39)*r, (Vector3(0, .115, .16)-pivot)*r, 6 if low else 10, 3 if low else 5)
	piece(jaw, "Pharynx", throat, recess)
	piece(muzzle, "Collar", ell(COLLAR_RADII*r, COLLAR_CENTER*r, 6 if low else 12, 4 if low else 6), mats.skin)
	# Keep the tongue on the floor of the moving jaw, behind the incisors.
	var tongue := ell(Vector3(.245, .119, length*.38)*r, (Vector3(0, -.078, length*.40)-pivot)*r, 5 if low else 8, 3 if low else 4)
	piece(jaw, "Tongue", tongue, CreatureMaterials.phys("73383a", .44, .24))
	var nares := CreatureGeo.new()
	for side in [-1, 1]:
		var nostril := ell(Vector3(.063, .044, .093)*r, Vector3.ZERO, 4 if low else 8, 2 if low else 4)
		nostril.rotate_x(.46).rotate_y(side*.27)
		nares.append(nostril.translate(side*.16*r, .471*r, length*.912*r))
	piece(muzzle, "Nares", nares, recess)
	for upper in [true, false]:
		var parent := muzzle if upper else jaw
		var offset := Vector3.ZERO if upper else pivot
		var reach := length if upper else length*.94
		var sy := 1.0 if upper else -1.0
		for lining in [false, true]:
			var geo := loft(upper, lining, reach)
			if not lining:
				# Share the collar's normal field over the overlapping cheek.
				for k in geo.pos.size():
					var v := geo.pos[k]
					var blend := 1.0 - smoothstep(-.25, .39, v.z)
					var normal := (v - COLLAR_CENTER) / (COLLAR_RADII * COLLAR_RADII)
					# Follow the neck instead of shading the inset as a rear cap.
					normal.z = maxf(normal.z, -.12)
					normal = normal.normalized()
					geo.nrm[k] = geo.nrm[k].lerp(normal, blend).normalized()
				var rim := margin(geo, upper)
				piece(parent, "Lip", rim.translate(-offset.x, -offset.y, -offset.z).scale_all(r), lip)
			geo.translate(-offset.x, -offset.y, -offset.z).scale_all(r)
			var label := "Maxilla" if upper else "Mandible"
			piece(parent, label + ("Gum" if lining else "Skin"), geo, gum if lining else mats.skin)
		var pairs: int = [3, 2, 4][form]
		for i in 2*pairs:
			var side := 1 if i%2 else -1
			var rank := i >> 1
			var canine := rank == 0
			var wear := .94 + .011 * ((seed + i*7) % 10)
			var size: float = [.415, .37, .455][form] if canine else .256
			if canine and not upper:
				size *= .80
			var tooth := spiral(size*r*wear, .36, (.095 if canine else .057)*r, 3 if low else 4, 3 if low else 5, 2, wear)
			tooth.rotate_x(-PI*.5).rotate_y(PI)
			var crown := piece(parent, "Tooth%d" % i, tooth, "tooth")
			crown.rotation.z = PI if upper else 0.0
			var x := ((.38 if low else .425) if upper else .273) if canine else (.115*rank-.0575)
			var t := (.715 if upper else .625) if canine else (.951 - .015*rank*rank)
			crown.position = (Vector3(side*x, sy*(.237 if canine else .204), reach*t)-offset)*r
	return root
