extends "res://creature/exemplars.gd"
## PART-2 C. Transverse lofts from two registered Papio hamadryas specimens, warped into a
## family of animal mouths (look variants, see mouth_looks.gd for the named warps).
const COLLAR_RADII := Vector3(.76, .64, .62)
const COLLAR_CENTER := Vector3(0, .15, -.29)
const Scan := preload("res://creature/assets/parts/papio_sections.gd")
const DETAIL := preload("res://creature/assets/parts/papio_normal.png")
const Looks := preload("res://creature/mouth_looks.gd")
const Dog := preload("res://creature/assets/parts/dog_sections.gd")
const SIDE := .70711
const WELD_TUCK := .62   ## the welded head covers the cheek: the mandible's rear rings tuck further inside it

## Tools only: force one look for every mouth built (the game picks from the creature's biology).
static var look_override := ""
var L: Dictionary
var contrast := OS.get_environment("MOUTH_PLAINTEETH") == ""  ## game-distance read: dark mouth line, pale enamel band, bigger canines
var weld := false  ## the maxilla skin is welded into the body mesh by Creature (see Creature._weld_mouth)
var cut := 0       ## detail steps taken off to fit the triangle budget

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

func fl(key: String) -> float:
	return float(L[key])

func look_name(p: Dictionary) -> String:
	var n := look_override
	if n == "":
		n = str(p.get("look", ""))
	if n == "":
		n = str(mats.bio.get("mouth", "starter"))
	return n if Looks.LOOKS.has(n.trim_suffix("_baboon")) else "starter"

func reach_of(upper: bool) -> float:
	return fl("length") * (1.0 if upper else fl("under"))

## Millimetres [left, right, depth] at fraction t along the jaw, between the 13 scan stations.
func scan_row(upper: bool, t: float) -> Array:
	var dog := str(L.get("skull", "")) == "dog"
	var rows: Array = Dog.MAXILLA if (dog and upper) else (Scan.MAXILLA if upper else Scan.MANDIBLE)
	var f := clampf(t, 0.0, 1.0) * 12.0
	var i := mini(int(f), 11)
	var k := f - i
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var row := [lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k)]
	if dog and not upper:
		# The baboon mandible is paired with the dog's upper jaw: its width follows the dog's outline.
		var bab: Array = Scan.MAXILLA
		var ba: Array = bab[i]
		var bb: Array = bab[i + 1]
		var bw := lerpf(float(ba[1]) - float(ba[0]), float(bb[1]) - float(bb[0]), k)
		var dw := float(row[1]) - float(row[0])
		var dgw := (float(Dog.MAXILLA[i][1]) - float(Dog.MAXILLA[i][0])) * (1.0 - k) + (float(Dog.MAXILLA[i + 1][1]) - float(Dog.MAXILLA[i + 1][0])) * k
		var f2 := dgw / maxf(bw, 1.0)
		var mw := lerpf(float(Scan.MANDIBLE[i][1]) - float(Scan.MANDIBLE[i][0]), float(Scan.MANDIBLE[i + 1][1]) - float(Scan.MANDIBLE[i + 1][0]), k)
		var mc := lerpf(float(Scan.MANDIBLE[i][1]) + float(Scan.MANDIBLE[i][0]), float(Scan.MANDIBLE[i + 1][1]) + float(Scan.MANDIBLE[i + 1][0]), k) * .5
		var src: Array = Scan.MANDIBLE[i]
		row = [mc - mw * f2 * .5, mc + mw * f2 * .5, lerpf(float(src[2]), float(Scan.MANDIBLE[i + 1][2]), k)]
	return row

## One transverse section of a jaw. `back` is -1 or -2 for the two rings that carry the cut
## back over the ramus. `bone` skips the lip so teeth can be seated on the same section.
func ring_t(upper: bool, lining: bool, t: float, back := 0, bone := false) -> Dictionary:
	var total := reach_of(upper) + .08
	var lc := minf(.61, .5 * total)
	# Only the stations ahead of the cheek teeth stretch; the cheek and hinge keep their size.
	var z := -.08 + (lc * t / .48 if t < .48 else lc + (t - .48) / .52 * (total - lc))
	var row := scan_row(upper, t)
	var width: float = (row[1] - row[0]) * (.010 if upper else .011)
	var depth: float = row[2] * (.018 if upper else .013)
	var asym: float = (row[0] + row[1] - (6.0 if upper else -3.0)) * .002
	var cheek := 1.0 - smoothstep(0.0, .48, t)
	var nose := smoothstep(.75, 1.0, t)
	var edge := .026 + .107 * smoothstep(.15, .73, t) - .025 * nose
	var zone := smoothstep(.05, .45, t)
	var wf := fl("width") * (1.0 - fl("taper") * smoothstep(.2, 1.0, t))
	wf *= 1.0 + fl("bulb") * smoothstep(.7, .93, t) * (1.0 - .6 * smoothstep(.93, 1.0, t))
	var smile := fl("smile") * cheek * (1.0 if upper else -1.0)
	var sdepth := depth
	var sedge := edge
	var swidth := width
	# skin
	swidth = (width + .135 - .025 * nose) * wf + .13 * cheek * fl("cheek")
	sdepth += .17 if upper else .09
	sedge -= (.26 if upper else .12) * cheek
	if upper:
		sdepth += .11 * cheek - .074 * sin(PI * t) + .09 * nose
		if t == 0.0 and back == 0:
			sdepth -= .052
	else:
		sdepth += .20 * cheek * (1.0 + 1.3 * fl("corner")) + .036 * sin(PI * t)
	sdepth *= lerpf(1.0, fl("depth") if upper else fl("jaw_depth"), zone)
	var tuck := lerpf(float(OS.get_environment("MOUTH_TUCK")) if OS.get_environment("MOUTH_TUCK") != "" else .88, 1.0, smoothstep(0.0, .5, t))
	swidth *= tuck
	if weld and not upper:
		swidth *= lerpf(.7, 1.0, smoothstep(0.0, .55, t))   # keep the jaw inside the welded head at the cheek
	sdepth *= tuck
	if back < 0:
		z = -.43 if back == -1 else -.78
		swidth *= (.89 if back == -1 else .46) * (WELD_TUCK if (weld and not upper) else 1.0)
		sdepth *= (.90 if back == -1 else .48) * (WELD_TUCK if (weld and not upper) else 1.0)
		sedge -= .08 if back == -1 else .055
	sedge += smile
	var lip := 0.0 if bone else fl("lip")
	var drop := 0.0
	if lip > 0.0 and back == 0:
		drop = lip * maxf(sedge + sdepth * .11 - .02 - .012, 0.0) * smoothstep(.0, .3, t)
	var rg := {"z": z, "asym": asym, "cheek": cheek, "nose": nose, "t": t}
	if lining:
		var ld := minf(.165, .78 * sdepth)
		rg["width"] = (width + .09) * wf - .11 * cheek
		rg["depth"] = ld
		rg["edge"] = edge + smile - .041 - drop + lip * .06
		rg["z"] = z - .075 * nose
	else:
		rg["width"] = swidth
		rg["depth"] = sdepth + drop
		rg["edge"] = sedge - drop
	return rg

## A vertex of a section at unit-circle coordinates (x, y): y = +1 is the top of the section for
## the upper jaw, the underside for the lower one.
func vert(rg: Dictionary, upper: bool, lining: bool, x: float, y: float) -> Vector3:
	var sy := 1.0 if upper else -1.0
	var h := .5 + .5 * signf(y) * pow(absf(y), .72)
	var w: float = float(rg.width) * signf(x) * pow(absf(x), .76)
	var v := Vector3(w + float(rg.asym), sy * (float(rg.edge) + float(rg.depth) * h), float(rg.z))
	if not lining:
		var cheek: float = rg.cheek
		v.x *= 1.12 - .31 * h
		v.y -= sy * .064 * pow(1 - h, 3) * absf(x)
		v.z -= .16 * cheek * h if upper else -.17 * cheek * h
		v.z += float(rg.nose) * (.049 - .045 * x * x - .068 * h)
	return v

## Vertices of the closed section that form the outer (top and sides) skin, as [psi, j] sorted by psi,
## psi = 0 at the top centre, negative toward +x. Down to just below the lip line.
func top_arc(sides: int) -> Array:
	var res := []
	for j in sides:
		var a := TAU * j / sides
		if sin(a) <= .8:
			res.append([wrapf(1.5 * PI - a, -PI, PI), j])
	res.sort_custom(func(x, y): return x[0] < y[0])
	return res

func in_top(j: int, sides: int) -> bool:
	return sin(TAU * j / sides) <= .8

func steps_for() -> int:
	var s := 6 if low else 12
	if fl("length") > 1.8:
		s += 1 if low else 2
	if fl("length") > 2.7 and not low:
		s += 2
	return s

func skin_sides() -> int:
	return maxi(8 - cut, 5) if low else maxi(14 - 2 * cut, 8)

func lining_sides() -> int:
	return maxi(4 - maxi(cut - 2, 0), 3) if low else (8 if cut == 0 else (6 if cut < 3 else 5))

# The first two rings extend the cut back over the ramus. The cheek folds
# across the joint, while the chin rises behind the mandibular angle.
func loft(upper: bool, lining: bool) -> CreatureGeo:
	var sides := lining_sides() if lining else skin_sides()
	var steps := steps_for()
	var geo := CreatureGeo.new() if not lining else Lining.new()
	var sy := 1.0 if upper else -1.0
	var first := 0 if lining else -2
	for i in range(first, steps + 1):
		var t := float(maxi(i, 0)) / steps
		var rg := ring_t(upper, lining, t, mini(i, 0))
		for j in sides:
			var a := TAU * j / sides
			var x := cos(a)
			var y := -sin(a)
			var v := vert(rg, upper, lining, x, y)
			geo.pos.append(v)
			if lining:
				var h := .5 + .5 * signf(y) * pow(absf(y), .72)
				geo.uv.append(Vector2(t, (.46 - h * .21) if upper else (.54 + h * .22)))
			if i > first:
				var b := (i - first - 1) * sides + j
				var c := (i - first - 1) * sides + (j + 1) % sides
				if weld and upper and not lining and in_top(j, sides) and in_top((j + 1) % sides, sides):
					continue   # this part of the skin is the welded strip
				geo.idx.append_array([b, b + sides, c, c, b + sides, c + sides])
	var end := (steps - first) * sides
	for j in range(1, sides - 1):
		geo.idx.append_array([0, j, j + 1])
	var apex := geo.pos.size()
	var tip := (geo.pos[end] + geo.pos[end + (sides >> 1)]) * .5
	tip.z += .044 if lining else .091
	geo.pos.append(tip)
	if lining:
		geo.uv.append(Vector2(1, .355 if upper else .65))
	for j in sides:
		geo.idx.append_array([apex, end + (j + 1) % sides, end + j])
	if not upper:
		geo.flip_winding()
	return geo.compute_vertex_normals()

## The lip margin of the skin at fraction t, side +1 / -1 (the same rule the lofts use).
func margin_at(upper: bool, t: float, side: float, bone := false) -> Vector3:
	return vert(ring_t(upper, false, t, 0, bone), upper, false, side * SIDE, -SIDE)

## Across the front of the muzzle, u in [-1, 1].
func front_at(upper: bool, u: float, bone := false) -> Vector3:
	var r := margin_at(upper, 1.0, 1.0, bone)
	var zf := .047 + .15 * r.x
	return Vector3(u * r.x, r.y, r.z + zf * (1.0 - u * u))

## The lip line, from one cheek over the nose to the other, following the actual skin.
func margin_line(upper: bool, count: int, t0 := .3) -> Array:
	var pts := []
	for k in count:
		pts.append(margin_at(upper, lerpf(t0, 1.0, float(k) / (count - 1)), 1.0))
	for k in 5 if not low else 3:
		var u := 1.0 - 2.0 * (k + 1) / ((6 if not low else 4))
		pts.append(front_at(upper, u))
	for k in count:
		pts.append(margin_at(upper, lerpf(1.0, t0, float(k) / (count - 1)), -1.0))
	return pts

func rim(upper: bool, radial: int) -> CreatureGeo:
	var count := 4 if low else 7
	var pts := margin_line(upper, count)
	var sy := 1.0 if upper else -1.0
	var widths := []
	for k in pts.size():
		pts[k].y -= sy * .013
		var t := 1.0
		if k < count:
			t = lerpf(.3, 1.0, float(k) / (count - 1))
		elif k >= pts.size() - count:
			t = lerpf(1.0, .3, float(k - (pts.size() - count)) / (count - 1))
		widths.append((.042 if contrast else .021) * smoothstep(.22, .55, t))
	var geo := CreatureGeo.alloc_tube(pts.size(), radial)
	geo.fill_tube(pts, widths, radial, Vector3.UP, false)
	return geo

## A pale enamel band along the lip margin, just inside the dark lip line. At the low tier it is ridged and stands in for
## the cheek teeth (one draw, one strip).
func band(upper: bool, ridged: bool) -> CreatureGeo:
	var count := (6 if low else 9) if ridged else (4 if low else 7)
	var pts := margin_line(upper, count, .2)
	var sy := 1.0 if upper else -1.0
	var widths := []
	for k in pts.size():
		pts[k].y -= sy * .05
		var t := 1.0
		if k < count:
			t = lerpf(.2, 1.0, float(k) / (count - 1))
		elif k >= pts.size() - count:
			t = lerpf(1.0, .2, float(k - (pts.size() - count)) / (count - 1))
		var w := .04 * smoothstep(.1, .4, t)
		if ridged and t < .85:
			w *= 1.0 if k % 2 == 0 else .45
		widths.append(w)
	var geo := CreatureGeo.alloc_tube(pts.size(), 3 if low else 4)
	geo.fill_tube(pts, widths, 3 if low else 4, Vector3.UP, false)
	return geo

## Squat grinding tooth: a flat-topped block, wider along the row.
func block(height: float, rad: float, wear: float) -> CreatureGeo:
	var rings := 3
	var sides := 5 if (low or cut > 1) else 6
	var geo := CreatureGeo.alloc_tube(rings, sides)
	var pts := []
	var widths := []
	for i in rings:
		var t := float(i) / (rings - 1)
		pts.append(Vector3(0, 0, t * height))
		widths.append(rad * [.8, 1.0, .88][i] * (1.0 - .04 * wear))
		for j in sides:
			geo.uv.append(Vector2(t, 0))
	geo.fill_tube(pts, widths, sides, Vector3.RIGHT, false)
	var end := (rings - 1) * sides
	for j in range(1, sides - 1):
		geo.idx.append_array([end, end + j + 1, end + j])
	return geo

## Tooth geometry along +Y from its root, curving toward -Z, built in head units.
func tooth_geo(kind: String, size: float, rad: float, wear: float) -> CreatureGeo:
	var rings := 3 if (low or cut > 0) else 4
	var sides := 3 if low else (4 if cut > 0 else 5)
	var g: CreatureGeo
	match kind:
		"fang":
			g = spiral(size, float(L.get("curve", .36)), rad, rings, sides, 2, wear)
		"tusk":
			g = spiral(size, .95, rad, rings, sides, 2, wear)
		"cone", "blade":
			rings = 2 if low else 3
			sides = 3 if low else 4
			g = spiral(size, .22 if kind == "cone" else .16, rad, rings, sides, 1, wear)
		"chisel":
			rings = 2 if low else 3
			sides = 4 if low else 5
			g = spiral(size, .12, rad, rings, sides, 1, wear)
		"rodent":
			rings = 3 if low else 4
			sides = 4 if low else 5
			g = spiral(size, 1.05, rad, rings, sides, 1, wear)
		_:
			rings = 3
			sides = 5 if (low or cut > 1) else 6
			g = block(size, rad, wear)
	g.rotate_x(-PI * .5).rotate_y(PI)
	# Curve toward -Z whatever the spiral's handedness.
	var tipc := Vector3.ZERO
	var rootc := Vector3.ZERO
	for k in sides:
		rootc += g.pos[k]
		tipc += g.pos[g.pos.size() - 1 - k]
	if tipc.z - rootc.z > 0.0:
		g.scale(1, 1, -1)
		g.flip_winding()
	match kind:
		"blade":
			g.scale(.5, 1.0, 1.9)
		"chisel":
			g.scale(1.7, 1.0, .65)
		"rodent":
			g.scale(1.15, 1.0, .75)
		"block":
			g.scale(.82, 1.0, 1.3)
	return g.compute_vertex_normals()

func place_tooth(parent: Node3D, label: String, geo: CreatureGeo, mat, root: Vector3, axis: Vector3, back: Vector3, r: float) -> MeshInstance3D:
	var y := axis.normalized()
	var z := (-back).slide(y).normalized()
	var x := y.cross(z)
	geo.scale_all(r)
	var tooth := piece(parent, label, geo, mat)
	tooth.set_meta("tooth", true)
	tooth.transform = Transform3D(Basis(x, y, z), (root - y * .05) * r)
	return tooth

func mouth(p: Dictionary, radius: float) -> Node3D:
	L = Looks.params(look_name(p))
	var budget := 800 if low else 2500
	var root: Node3D
	for step in 8:
		cut = step
		if OS.get_environment("MOUTH_CUT") != "":
			cut = int(OS.get_environment("MOUTH_CUT"))
		root = build(p, radius)
		var tris := 0
		if weld:
			# The welded strip lives in the body mesh: (rings appended after the cap) x (13 columns - 1) x 2 triangles.
			var st := steps_for()
			tris += maxi(st - int(roundf(st * .4)), 0) * 24
		for mesh in root.find_children("*", "MeshInstance3D", true, false):
			tris += mesh.get_meta("geo").idx.size() / 3
		if tris <= budget or step == 7:
			root.set_meta("tris", tris)
			break
		root.free()
	return root

func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	weld = WELD and float(p.get("t", 0.0)) >= .95 and absf(sin(float(p.get("ang", 0.0)))) < .14
	var muzzle: Node3D = maker._group(root, "Muzzle")
	# The skull fills the head end (part_proportions.gd): replaces .55 x size with a soft cap that left big heads with a small snout.
	var r := preload("res://creature/part_proportions.gd").mouth_r(radius, float(p.size), 1.0 / maxf(fl("scale"), .01))
	muzzle.position.z = .3 * float(p.size)
	muzzle.rotation.x = .69 + fl("tilt")
	var jaw: Node3D = maker._group(muzzle, "jaw")
	root.set_meta("jaw", jaw)
	root.set_meta("look", str(L.get("name", "")))
	root.set_meta("open", fl("open"))
	var length := fl("length")
	var pivot := Vector3(0, Scan.CONDYLE.x * .012, -.08 + (.94 * 1.19 + .08) * Scan.CONDYLE.y)
	jaw.position = pivot * r
	var gum := CreatureMaterials.phys(str(L.gum), .39, .23)
	gum.normal_enabled = true
	gum.normal_texture = DETAIL
	gum.normal_scale = .32
	var lip := CreatureMaterials.phys("3a1d20" if contrast else "613b36", .55, .1)
	var recess := CreatureMaterials.phys("371f24", .69, 0)
	# Enamel is its own material: the shared keratin shader bands along the tooth, which at this size reads as dirt.
	var tooth_mat := CreatureMaterials.phys("f3ecd8", .34, .4)
	tooth_mat.clearcoat_roughness = .25
	tooth_mat.metallic_specular = .6
	if str(L.tooth_col) != "":
		tooth_mat.albedo_color = Color(str(L.tooth_col))
		tooth_mat.roughness = .3
	var tooth_ref = tooth_mat
	# The rear lining overlaps the palate even when the jaw swings down.
	var squeeze := Vector3(clampf(.15 + .85 * fl("width") * (.8 + .2 * fl("cheek")), .5, 1.0), clampf(.3 + .7 * minf(fl("depth"), fl("jaw_depth")), .5, 1.0), 1.0)
	var throat := ell(Vector3(.42, .475, .39) * squeeze * r, (Vector3(0, .115, .16) - pivot) * r, 6 if low else 8, 3 if low else 4)
	piece(jaw, "Pharynx", throat, recess)
	var collar_r := COLLAR_RADII * Vector3(.8 + .2 * fl("cheek") * fl("width"), 1, 1)
	if not weld:
		piece(muzzle, "Collar", ell(collar_r * r, COLLAR_CENTER * r, 6 if low else 10, 4 if low else 5), mats.skin).set_meta("smooth_skin", OS.get_environment("MOUTH_OLDSKIN") == "")
	var tl := minf(length, 1.9)
	var tongue := ell(Vector3(.245, .119, tl * .38) * r, (Vector3(0, -.078, tl * .40) - pivot) * r, 5 if low else 8, 3 if low else 4)
	if cut < 5:
		piece(jaw, "Tongue", tongue, CreatureMaterials.phys("73383a", .44, .24))
	# Nostrils: small slits on the front of the nose pad; on top of the muzzle when there is no pad.
	var rg := ring_t(true, false, .94)
	var nares := CreatureGeo.new()
	var tip0 := front_at(true, 0.0)
	var rt0 := ring_t(true, false, 1.0)
	for side in [-1, 1]:
		var nostril := ell(Vector3(.03, .028, .03) * r, Vector3.ZERO, 4 if low else 6, 2 if low else 3)
		if fl("nose") > 0.0:
			var half0 := margin_at(true, 1.0, 1.0).x
			var nw0 := maxf(half0 * 1.25, .08) * (.7 + .45 * fl("nose"))
			var cy := float(rt0.edge) + float(rt0.depth) * .5
			nares.append(nostril.translate(side * nw0 * .42 * r, (cy + .01) * r, (tip0.z + .018) * r))
		else:
			nostril.scale(1.4, 1.0, 2.0)
			var at := vert(rg, true, false, side * .5, .8)
			nares.append(nostril.translate(at.x * r, at.y * r, (at.z + .02) * r))
	if cut < 4:
		piece(muzzle, "Nares", nares, recess)
	var tip := front_at(true, 0.0)
	if fl("nose") > 0.0:
		var rt := ring_t(true, false, 1.0)
		var cap_y := float(rt.edge) + float(rt.depth) * .5
		var half := margin_at(true, 1.0, 1.0).x
		var nw := maxf(half * 1.25, .08) * (.7 + .45 * fl("nose"))
		var nh := minf(float(rt.depth) * .42, .06 + .07 * fl("nose"))
		var pad := ell(Vector3(nw, nh, .05 + .018 * fl("nose")) * r, Vector3(0, cap_y, tip.z - .016) * r, 6 if low else 10, 4 if low else 5)
		pad.rotate_x(-.0)
		piece(muzzle, "NosePad", pad, CreatureMaterials.phys(str(L.get("nose_col", "2c2124")), .36, .35))
	for upper in [true, false]:
		var parent := muzzle if upper else jaw
		var offset := Vector3.ZERO if upper else pivot
		var sy := 1.0 if upper else -1.0
		for lining in [false, true]:
			var geo := loft(upper, lining)
			if not lining:
				# Share the collar's normal field over the overlapping cheek.
				for k in geo.pos.size():
					var v := geo.pos[k]
					var blend := 1.0 - smoothstep(-.25, .39, v.z)
					var normal := (v - COLLAR_CENTER) / (collar_r * collar_r)
					# Follow the neck instead of shading the inset as a rear cap.
					normal.z = maxf(normal.z, -.12)
					normal = normal.normalized()
					geo.nrm[k] = geo.nrm[k].lerp(normal, blend).normalized()
				var line := rim(upper, 3)
				piece(parent, "Lip", line.translate(-offset.x, -offset.y, -offset.z).scale_all(r), lip)
			geo.translate(-offset.x, -offset.y, -offset.z).scale_all(r)
			if weld and upper and not lining:
				var sides := skin_sides()
				var arc := top_arc(sides)
				var psi := PackedFloat32Array()
				for e in arc:
					psi.append(e[0])
				var stations := []
				for k in range(steps_for() + 1):
					var ring := PackedVector3Array()
					for e in arc:
						ring.append(geo.pos[(k + 2) * sides + int(e[1])])
					stations.append(ring)
				root.set_meta("weld", {"rings": stations, "psi": psi, "xf": muzzle.transform})
			var label := "Maxilla" if upper else "Mandible"
			piece(parent, label + ("Gum" if lining else "Skin"), geo, gum if lining else mats.skin)
		if fl("beak") > 0.0:
			var line := margin_line(upper, 4 if low else 7, .34)
			var bw := []
			for k in line.size():
				line[k] = line[k] - Vector3(0, sy * .02, 0) - offset
				bw.append(.055 * fl("beak"))
			var beak := CreatureGeo.alloc_tube(line.size(), 4 if low else 6)
			beak.fill_tube(line, bw, 4 if low else 6, Vector3.UP, false)
			piece(parent, "BeakRim", beak.scale_all(r), mats.beak)
			if upper:
				var hook := spiral(.3, 1.0, .08, 3 if low else 5, 4 if low else 6, 1, 1.0)
				hook.rotate_x(-PI * .5).rotate_y(PI)
				hook.scale_all(r)
				var h := piece(parent, "BeakHook", hook, mats.beak)
				h.rotation.z = PI
				h.position = (front_at(true, 0.0) + Vector3(0, .03, -.04)) * r
		if contrast:
			var bnd := band(upper, low)
			piece(parent, "EnamelBand", bnd.translate(-offset.x, -offset.y, -offset.z).scale_all(r), tooth_ref).set_meta("tooth", true)
		build_teeth(parent, upper, offset, r, tooth_ref)
	return root

func build_teeth(parent: Node3D, upper: bool, offset: Vector3, r: float, mat) -> void:
	var sy := 1.0 if upper else -1.0
	var stride := 1 + (1 if (low or cut >= 2) else 0) + (1 if cut >= 3 else 0) + (1 if cut >= 6 else 0)
	var index := 0
	var wear_of := func(i: int) -> float:
		return .94 + .011 * ((seed + i * 7) % 10)
	var down := Vector3(0, -sy, 0)
	# Incisors across the front.
	var pairs := int(L.incisors)
	if low or cut >= 6:
		pairs = mini(pairs, 1)
	if pairs > 0 and fl("incisor") > 0.0:
		var len := fl("incisor")
		var rad := .045 + .05 * len
		var kind := "rodent" if len > .4 else ("chisel" if fl("cheek_kind") == 2 else "cone")
		var r0 := margin_at(upper, 1.0, 1.0).x
		var du := clampf(rad * 2.1 / maxf(r0, .02), .12, .5)
		for k in pairs:
			for s in [-1, 1]:
				var u: float = s * (k + .5) * du
				var wear: float = wear_of.call(index)
				var at := front_at(upper, u, true)
				at.z -= .012
				var lean := (.3 if upper else .12) if kind == "rodent" else (.28 if kind == "chisel" else .18)
				if kind == "rodent" and not upper:
					at.z -= .05
				var axis := Vector3(0, -sy, lean + (-.12 * absf(u)))
				var geo := tooth_geo(kind, len * wear, rad, wear)
				var inc := place_tooth(parent, "Tooth%d" % index, geo, mat, at - offset, axis, Vector3(0, 0, -1), r)
				inc.set_meta("kind", "incisor")
				index += 1
	# Canines.
	var cl := fl("canine")
	if cl > 0.0 and not low or (cl > 0.0 and low):
		var tc := .76 if upper else .69
		if fl("tusk") > 0.0:
			tc = .6 if upper else .9   # boar: small upper pair behind, the big lower tusks out at the snout corners
		for s in [-1, 1]:
			var wear: float = wear_of.call(index)
			var size := cl * (1.0 if upper else .84) * wear
			var rad := .105 * fl("canine_w") * (.8 + .6 * cl)
			var at := margin_at(upper, tc, s, true)
			var tusk := fl("tusk")
			at.x *= (.97 if upper else .92) if tusk == 0.0 else (1.0 if upper else 1.12)
			at.x -= s * .045
			var axis := Vector3(s * (-.05 + tusk * (.75 if not upper else .55)), -sy, -.1)
			if tusk > 0.0 and upper:
				size *= .4   # boar: the lower tusks are the big ones, the upper pair stays small
			if not upper and tusk > 0.0:
				# Babirusa/boar: the lower tusk comes up outside the snout and curves up and back, never crossing the upper one.
				axis = Vector3(s * .3 * tusk, 1.0, -.1)
				at.x *= 1.14
			var geo := tooth_geo("tusk" if tusk > 0.0 else "fang", size, rad, wear)
			var can := place_tooth(parent, "Tooth%d" % index, geo, mat, at - offset, axis, Vector3(0, 0, -1), r)
			can.set_meta("kind", "canine")
			index += 1
	# Cheek teeth.
	var n := int(L.cheek_teeth)
	if low and contrast:
		n = 0   # the ridged enamel band stands in for the cheek teeth
	if n > 0:
		var kinds := ["cone", "blade", "block"]
		var kind: String = kinds[int(L.cheek_kind)]
		var size := fl("cheek_size")
		var t0 := fl("cheek_from")
		var t1 := .16
		var seq := range(n)
		for k in seq:
			if k % stride != 0 and not (low and k == n - 1):
				continue
			var t := lerpf(t0, t1, 0.0 if n == 1 else float(k) / (n - 1))
			if not upper:
				t -= .5 * (t0 - t1) / maxf(n - 1, 1)
			# teeth grow toward the back for grinding rows, are even for a conical row
			var gain := 1.0 + (.0 if kind == "cone" else .35 * float(k) / maxf(n - 1, 1))
			for s in [-1, 1]:
				var wear: float = wear_of.call(index)
				var h := size * gain * wear * (.82 + .36 * float((seed * 3 + index * 11) % 9) / 8.0)
				var rad := size * (.6 if kind == "cone" else (.55 if kind == "block" else .42)) * (.85 + .3 * float((seed + index * 5) % 7) / 6.0)
				var at := margin_at(upper, t, s, true)
				at.x *= .97 if upper else .9
				at.x -= s * .04
				var axis := Vector3(s * -.04, -sy, 0.0)
				var geo := tooth_geo(kind, h, rad, wear)
				var ct := place_tooth(parent, "Tooth%d" % index, geo, mat, at - offset, axis, Vector3(0, 0, -1), r)
				ct.set_meta("kind", "cheek")
				index += 1
