extends "res://creature/exemplars.gd"
## PART-2 C. Transverse lofts from two registered Papio hamadryas specimens.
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

func loft(upper: bool, lining: bool, reach: float) -> CreatureGeo:
	var sections: Array = Scan.MAXILLA if upper else Scan.MANDIBLE
	var sides := (6 if low else 10) if lining else (8 if low else 16)
	var steps := 6 if low else 12
	var geo := CreatureGeo.new() if not lining else Lining.new()
	var sy := 1.0 if upper else -1.0
	for i in range(-1, steps + 1):
		var station := maxi(i, 0) * (2 if low else 1)
		var row: Array = sections[station]
		var t := float(station) / 12
		var z := lerpf(-.08, reach, t) if i >= 0 else -.63
		var width := (float(row[1]) - float(row[0])) * (.011 if upper else .012)
		if station > 0 and station < 12:
			var prev: Array = sections[station-1]
			var next: Array = sections[station+1]
			width = .5*width + .25*(prev[1]-prev[0]+next[1]-next[0])*(.011 if upper else .012)
		var depth := float(row[2]) * (.014 if upper else .012)
		var asym := (float(row[0]) + float(row[1]) - (6 if upper else -3)) * .002
		var edge := .005 + .111 * smoothstep(.1, .77, t) + .022 * sin(t * TAU)
		if lining:
			width += .057
			depth = .17
			edge -= .037
			z -= .105*smoothstep(.72, 1, t)
			if i < 0:
				z = -.31
				width *= .63
		else:
			width += .15
			depth += .22 if upper else .15
			if upper:
				depth -= .13*(1-t)
			width += .105*(1-smoothstep(.0, .45, t))
		if i < 0:
			width *= .72
			depth *= .58
		for j in sides:
			var a := TAU * j / sides
			var x := cos(a)
			var y := -sin(a)
			var h := (1 + signf(y) * pow(absf(y), .72)) * .5
			var w := width * signf(x) * pow(absf(x), .79) * (1.09 - .23*h)
			# Fold the lip over the gingiva and sweep the masseter back into the neck.
			var cheek := (1-smoothstep(.0, .5, t)) * h
			var hem := .0 if lining else .046 * pow(1-h, 3) * absf(x)
			var v := Vector3(w + asym, sy * (edge + depth*h - hem), z - .36*cheek)
			if i == steps:
				v.z += .035 * (1 - x*x) - .025 * h
			geo.pos.append(v)
			if lining:
				geo.uv.append(Vector2(t, (.46 - h*.21) if upper else (.54 + h*.22)))
			if i >= 0:
				var b := i*sides + j
				var c := i*sides + (j+1)%sides
				geo.idx.append_array([b, b+sides, c, c, b+sides, c+sides])
	var end := (steps+1)*sides
	for j in range(1, sides-1):
		geo.idx.append_array([0, j, j+1])
	# A central apex keeps the projecting lips convex in profile.
	var apex := geo.pos.size()
	var tip := (geo.pos[end] + geo.pos[end + (sides >> 1)]) * .5
	tip.z += .048 if lining else .115
	geo.pos.append(tip)
	if lining:
		geo.uv.append(Vector2(1, .355 if upper else .65))
	for j in sides:
		geo.idx.append_array([apex, end + (j+1)%sides, end+j])
	if not upper:
		geo.flip_winding()
	return geo.compute_vertex_normals()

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
	var recess := CreatureMaterials.phys("371f24", .69, 0)
	piece(muzzle, "Pharynx", ell(Vector3(.41, .18, length*.60)*r, Vector3.BACK*length*.31*r, 6 if low else 10, 4 if low else 6), recess)
	var nares := CreatureGeo.new()
	for side in [-1, 1]:
		var nostril := ell(Vector3(.068, .046, .105)*r, Vector3.ZERO, 4 if low else 8, 2 if low else 4)
		nostril.rotate_x(.46).rotate_y(side*.27)
		nares.append(nostril.translate(side*.16*r, .493*r, length*.915*r))
	piece(muzzle, "Nares", nares, recess)
	for upper in [true, false]:
		var parent := muzzle if upper else jaw
		var offset := Vector3.ZERO if upper else pivot
		var reach := length if upper else length*.94
		var sy := 1.0 if upper else -1.0
		for lining in [false, true]:
			var geo := loft(upper, lining, reach)
			geo.translate(-offset.x, -offset.y, -offset.z).scale_all(r)
			var label := "Maxilla" if upper else "Mandible"
			piece(parent, label + ("Gum" if lining else "Skin"), geo, gum if lining else mats.skin)
		var pairs: int = [3, 2, 4][form]
		for i in 2*pairs:
			var side := 1 if i%2 else -1
			var rank := i >> 1
			var canine := rank == 0
			var wear := .94 + .011 * ((seed + i*7) % 10)
			var size: float = [.334, .30, .375][form] if canine else .262
			var tooth := spiral(size*r*wear, .36, (.095 if canine else .071)*r, 3 if low else 5, 4 if low else 6, 2, wear)
			tooth.rotate_x(-PI*.5).rotate_y(PI)
			var crown := piece(parent, "Tooth%d" % i, tooth, "tooth")
			crown.rotation.z = PI if upper else 0.0
			var x := (.394 if upper else .291) if canine else (.115*rank-.0575)
			var t := (.71 if upper else .64) if canine else (.939 - .017*rank*rank)
			crown.position = (Vector3(side*x, sy*.223, reach*t)-offset)*r
	return root
