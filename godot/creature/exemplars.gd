extends RefCounted
## Visual recipes only. Dimensions in metres, +Z along the surface normal.
## The game draws the OLD mouth until the owner approves the skull mouths (PART-2 C). Proof tools set it.
static var NEW_MOUTH := false
## Look-only: with NEW_MOUTH, a mouth at the head tip is welded into the body mesh (the head front cap is pulled in
## and the muzzle skin continues the head ring). Tools switch it off to compare.
static var WELD := true
var maker
var mats: CreatureMaterials
var low: bool
var seed: int
## Roll of the horn's sweep plane (radians, mirrored with the side): look only.
const HORN_SPLAY := .55
## More instances of one part than this on a creature and each is built at the low-detail level (cost, not design).
const CROWD_LOW := 3

static func low_detail() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var game := tree.root.get_node_or_null("Game") if tree else null
	return game != null and game.settings.get("quality", "auto") == "low"

func _init(builder) -> void:
	maker = builder
	mats = builder.mats
	low = low_detail() or int(builder.get("crowd")) > CROWD_LOW
	seed = int(mats.bio.get("seed", 0))

func piece(parent: Node3D, label: String, geo: CreatureGeo, material) -> MeshInstance3D:
	var mesh: MeshInstance3D = maker._mesh(geo, material, parent)
	mesh.name = label
	return mesh

func ell(radii: Vector3, center: Vector3, sides: int, rings: int) -> CreatureGeo:
	return CreatureGeo.sphere(1, sides, rings).scale(radii.x, radii.y, radii.z).translate(center.x, center.y, center.z)

func eye(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var eye_root: Node3D = maker._group(root, "eye")
	# Size follows the head it sits on, but never shrinks below 75 % of the old absolute eye (80 % of the head at most) nor grows past
	# 125 % of it: a thin head used to get an eye the size of a pea that nobody could find at game camera distance.
	var old := .2 * float(p.size)
	var r := clampf(radius * .61 * pow(float(p.size), .72), minf(.75 * old, .8 * radius), 1.25 * old)
	# Sunk .12 r (was .21 r): at .21 Rondo's eye sat entirely behind its muzzle and the thick body's lids wore a hard rim.
	eye_root.position.z = .015 - .12 * r
	var n := 10 if low else 20
	var h := 5 if low else 9
	var kind := str(p.get("pupil", "auto"))
	if kind == "auto":
		kind = str(mats.bio.get("pupil", "round"))
	var socket := ell(Vector3(1.37, 1.28, .8) * r, Vector3.FORWARD * .18 * r, n, h)
	piece(eye_root, "Socket", socket, "skin")
	var gaze: Node3D = maker._group(eye_root, "Gaze")
	piece(gaze, "Globe", CreatureGeo.sphere(r, n, h), mats.eye_white)
	piece(gaze, "Iris", ell(Vector3(.73, .73, .34) * r, Vector3.BACK * r * .76, n, h), mats.iris_for(kind))
	var cornea := piece(gaze, "Cornea", ell(Vector3(.76, .76, .47) * r, Vector3.BACK * r * .69, n, h), mats.cornea)
	cornea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gleam := CreatureMaterials.phys("fff9e4", .04, 1)
	gleam.emission_enabled = true
	gleam.emission = Color(.65, .73, .85)
	piece(gaze, "Catchlight", ell(Vector3(.115, .085, .045) * r, Vector3(-.25, .27, 1.075) * r, 8, 4), gleam)
	var lids: Node3D = maker._group(eye_root, "Lids")
	for upper in [true, false]:
		var edge := 1.0 if upper else 2.19
		var cap := CreatureGeo.sphere(r * 1.19, n, 5 if low else 8, 0, TAU, 0 if upper else edge, edge if upper else PI - edge)
		# Pinch the corners and roll the free margin outward.
		for i in cap.pos.size():
			var v := cap.pos[i] / r
			var hem := smoothstep(.47, .67, absf(v.y))
			v.y *= 1.0 - .68 * v.x * v.x
			v.z += (.10 * (1 - hem) + .025 * sin(v.x * 6 + seed % 11)) * maxf(v.z, 0)
			cap.pos[i] = v.normalized() * r * (1.25 + .035 * (1 - hem))
		var lid := piece(lids, "lid" if upper else "lid_low", cap, "skin")
		if upper:
			# ActionRig writes -0.3 at rest. Bake the inverse into the cap, preserving the gaze frame.
			cap.rotate_x(.3)
			lid.rotation.x = -.3
			root.set_meta("lid", lid)
	return root

## Take fewer complete cross sections of an existing 14-sided limb, retaining both joint planes.
static func resample(source: CreatureGeo, rings: int, sides: int) -> CreatureGeo:
	var result := CreatureGeo.alloc_tube(rings, sides)
	var last := source.pos.size() / 14 - 1
	for i in rings:
		var row := roundi(float(i) * last / (rings - 1))
		for j in sides:
			var k := row * 14 + j * 14 / sides
			var dest := i * sides + j
			result.pos[dest] = source.pos[k]
			result.nrm[dest] = source.nrm[k]
	if source.has_meta("hip_r"):
		result.set_meta("hip_r", source.get_meta("hip_r"))
	return result

## Integral of exp((-decay + i*turn)*t), normalised to unit arc length.
## The tangent turns uniformly as the distance to the spiral pole falls exponentially.
func spiral(length: float, turn: float, radius: float, rings: int, sides: int, bands: int, wear: float) -> CreatureGeo:
	var points := []
	var widths := []
	var decay := .48
	var scale := length * decay / ((1 - exp(-decay)) * (decay * decay + turn * turn))
	var geo := CreatureGeo.alloc_tube(rings, sides)
	for i in rings:
		var t := float(i) / (rings - 1)
		var a := turn * t
		var e := exp(-decay * t)
		var z := decay + e * (turn * sin(a) - decay * cos(a))
		var y := turn - e * (decay * sin(a) + turn * cos(a))
		points.append(Vector3(0, -y, z) * scale)
		var ridge := 1.0 + .115 * sin(TAU * bands * t) * maxf(0, 1 - t * 1.6)
		widths.append(radius * (pow(1 - t, .81) * ridge + .055 * wear))
		for j in sides:
			geo.uv.append(Vector2(t, 0))
	geo.fill_tube(points, widths, sides, Vector3.RIGHT, false)
	var end := (rings - 1) * sides
	for j in range(1, sides - 1):
		geo.idx.append_array([end, end + j + 1, end + j])
	return geo

func grip(foot: Node3D, w: float, off: Vector3, count := 3, spread := .52, reach := 1.6) -> void:
	var n := 5 if low else 9
	var h := 4 if low else 6
	var palm := ell(Vector3(1.04, .58, 1.27) * w, Vector3(0, .59, .56) * w, n, h)
	palm.append(ell(Vector3(.68, .76, .72) * w, Vector3(0, .79, 0) * w, n, h))
	piece(foot, "Palm", palm.skinify(off, .05), "skin")
	var pad := CreatureMaterials.phys("714137", .81, 0)
	pad.metallic_specular = .22
	for i in count:
		var angle := (i - (count - 1) * .5) * spread
		var toe: Node3D = maker._group(foot, "Digit%d" % i)
		toe.position = Vector3(sin(angle) * .85, 0, 1.03) * w
		toe.rotation.y = angle
		var length := reach * (1 - .18 * absf(angle))
		var flex := ell(Vector3(.36, .39, length * .58) * w, Vector3(0, .48, length * .45) * w, n, h)
		flex.append(ell(Vector3(.36, .34, .48) * w, Vector3(0, .49, length * .88) * w, n, h))
		piece(toe, "FlexorAndSheath", flex.skinify(off, .05), "skin")
		piece(toe, "Pad", ell(Vector3(.34, .18, .55) * w, Vector3(0, .18, length * .78) * w, n, h), pad)
		var wear := .8 + float((seed + i * 7) % 13) / 26
		var claw := spiral(w * (1.15 + .09 * wear), 1.58, w * .26, 5 if low else 12, 5 if low else 8, 3, wear)
		claw.rotate_x(-.24).translate(0, w * .56, w * length)
		piece(toe, "Hook", claw, "bone")

func mouth(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var muzzle: Node3D = maker._group(root, "Muzzle")
	var form := seed % 3
	var r := .55 * float(p.size)
	# Compress oversized editor defaults, retaining travel on the size slider.
	if r > radius:
		r = radius * pow(r / radius, .22)
	muzzle.position.z = .3 * float(p.size)
	muzzle.rotation.x = .55
	var jaw: Node3D = maker._group(muzzle, "jaw")
	root.set_meta("jaw", jaw)
	jaw.position.y = -.29 * r
	var width: float = [.80, .89, .73][form]
	var length: float = [1.01, .92, 1.14][form]
	var n := 8 if low else 16
	var h := 5 if low else 8
	var gum := CreatureMaterials.phys("803d37", .38, .35)
	gum.metallic_specular = .62
	var velvet := CreatureMaterials.phys("3c1e26", .73, 0)
	piece(muzzle, "Throat", ell(Vector3(width * .79, .28, length * .86) * r, Vector3(0, -.08, .46) * r, n, h), velvet)
	var folds := CreatureGeo.new()
	for side in [-1, 1]:
		folds.append(ell(Vector3(.24, .34, .54) * r, Vector3(side * width * .67, -.025, .18) * r, 6 if low else 10, 4 if low else 6))
	piece(muzzle, "HingeFold", folds, "skin")
	var nostrils := CreatureGeo.new()
	for side in [-1, 1]:
		nostrils.append(ell(Vector3(.083, .043, .12) * r, Vector3(side * .255, .464, .5 + length * .71) * r, 6 if low else 10, 3 if low else 5))
	piece(muzzle, "Nares", nostrils, velvet)
	for upper in [true, false]:
		var parent := muzzle if upper else jaw
		var sign_y := 1.0 if upper else -1.0
		var w := width if upper else width * .93
		var l := length if upper else length * .94
		var y := .24 if upper else -.105
		var depth := .44 if upper else .28
		piece(parent, "Cheeks" if upper else "Chin", ell(Vector3(w, depth, l) * r, Vector3(0, y, .5) * r, n, h), "skin")
		var points := []
		var widths := []
		var steps := 10 if low else 18
		for i in steps + 1:
			var a := lerpf(-1.86, 1.86, float(i) / steps)
			points.append(Vector3(.91 * w * sin(a), y - sign_y * depth * .46 + .09 * pow(absf(sin(a)), 6), .5 + .91 * l * cos(a)) * r)
			widths.append(r * (.019 + .047 * sin(PI * i / steps)))
		var lip := CreatureGeo.alloc_tube(steps + 1, 5 if low else 8)
		lip.fill_tube(points, widths, 5 if low else 8, Vector3.UP, false)
		piece(parent, "Gum", lip, gum)
		var count := 5 if upper else 4
		for i in count:
			var a := (i - (count - 1) * .5) * .51
			var wear := .78 + .032 * ((seed + 7 * i) % 12)
			var size := (.265 if upper else .205) * wear
			var tooth := spiral(size * r, .41, .082 * r, 4 if low else 7, 4 if low else 7, 2, wear)
			tooth.rotate_x(-PI * .5).rotate_y(PI)
			var incisor := piece(parent, "Tooth%d" % i, tooth, "tooth")
			incisor.rotation.z = PI if upper else 0.0
			incisor.position = Vector3(.84 * w * sin(a), y - sign_y * .42 * depth, .5 + .84 * l * cos(a)) * r
	return root

func horn(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var form := seed % 3
	var length := minf(radius * 4.45, 1.35) * float(p.len)
	var width := minf(.39 * radius * pow(float(p.size), .72), length * .24)
	var turn: float = float(p.curve)*[2.95, 1.94, 3.98][form]
	var rings := 23 if low else 69
	var shaft := spiral(length, turn, width, rings, 12, 8 + form, .8 + .04 * (seed % 10))
	# Three shallow longitudinal keels interrupt the growth bands. A worn bevel favours one edge.
	for i in rings:
		var t := float(i) / (rings - 1)
		var center := Vector3.ZERO
		for j in 12:
			center += shaft.pos[i * 12 + j] / 12
		for j in 12:
			var k := i * 12 + j
			var ridge := .065 * cos(j * PI * .5 + t * 2)
			if i >= rings - 2 and j == seed % 12:
				ridge -= .4
			shaft.pos[k] += (shaft.pos[k] - center) * ridge
			shaft.pos[k].x += width * t * t * (.38 if seed % 2 else -.38)
	# Splay: the sweep plane is rolled about the horn's own axis so the tip leans outward as well as back; from straight ahead the
	# two horns then diverge into a V instead of lining up behind the head.
	shaft.rotate_z(HORN_SPLAY)
	var horn_mat := mats.bone.duplicate() as ShaderMaterial
	horn_mat.set_shader_parameter("gloss", .88)
	horn_mat.set_shader_parameter("ridge_freq", 58.0)
	var horn_mesh := piece(root, "Sheath", shaft, horn_mat)
	horn_mesh.position.z = .015 + width * .39
	var n := 8 if low else 18
	var h := 5 if low else 9
	var bone := CreatureMaterials.phys("8e7456", .87, 0)
	bone.metallic_specular = .19
	piece(root, "Burr", ell(Vector3(1.23, 1.19, .8) * width, Vector3.BACK * (.015 + .31 * width), n, h), bone)
	piece(root, "Collar", ell(Vector3(1.68, 1.62, 1.01) * width, Vector3.BACK * (.015 - .27 * width), n, h), "skin")
	return root
