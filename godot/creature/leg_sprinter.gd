extends "res://creature/exemplars.gd"
## Running leg (A246, PARTS-all redesign). The shank, calf relief and Achilles tendon stay on the shin; the foot is rebuilt as a
## digitigrade foot: a raised hock with a heel spur, a long slim cannon bone that slopes down to the knuckle, and a small toe set that
## carries the animal. Three forms from the biology seed:
##   0  ostrich (Struthio camelus): two toes, a big blunt-nailed medial toe and a short lateral one
##   1  pronghorn (Antilocapra americana): two small hooves side by side with dewclaws behind the fetlock
##   2  cheetah (Acinonyx jubatus): four compact toes with pads and short blunt non-retractile claws, a raised dewclaw
## Foot frame: +Z along the toes, +Y up, the sole at y = 0 (every sole is clamped to it).
const TENDON := "cbb88e"
## Owner 2026-12-21 (A250): the cheetah foot "looks bad" (edges need care). Off: a seed that would pick it (seed % 3 == 2) wears the ostrich foot instead.
## The code stays; `CHEETAH_ON = true` brings it back (tools: `ZancaLeg.form_override` is the zanca equivalent). Follow-up: polish its edges.
static var CHEETAH_ON := false

func build(shin: Node3D, foot: Node3D, w: float, length: float, off: Vector3) -> void:
	var form := seed % 3
	if form == 2 and not CHEETAH_ON:
		form = 0
	var n := 6 if low else 11
	var h := 4 if low else 6
	var cannon: float = [2.15, 2.0, 1.85][form]     # knuckle distance ahead of the hock, in widths
	var drop: float = [.38, .4, .34][form]         # knuckle height, in widths
	# Hock: the ankle joint, plus the heel spur (calcaneus) standing up and back, where the Achilles tendon ends.
	piece(foot, "Hock", ell(Vector3(.56, .56, .66) * w, Vector3(0, .78, 0) * w, n, h).skinify(off, .05), "skin")
	var spur := ell(Vector3(.27, .27, .62) * w, Vector3.ZERO, n, h).rotate_x(.62).translate(0, 1.0 * w, -.5 * w)
	piece(foot, "HeelSpur", spur.skinify(off, .05), "skin")
	# Cannon bone: long, slim, slightly bowed, sloping to the knuckle.
	var pts := []
	var rad := []
	var steps := 5 if low else 7
	for i in steps:
		var u := float(i) / (steps - 1)
		pts.append(Vector3(0, lerpf(.74, drop, u) + .07 * sin(PI * u), lerpf(.0, cannon, u)) * w)
		rad.append(lerpf(.37, .27, u) * w)
	var bone := CreatureGeo.alloc_tube(steps, n)
	bone.fill_tube(pts, rad, n, Vector3.RIGHT, false)
	piece(foot, "Cannon", bone.skinify(off, .05), "skin")
	# Extensor tendon along the front of the cannon, pale so the running mechanism reads.
	var tpts := []
	var trad := []
	for p in pts:
		tpts.append(p + Vector3(0, .25 * w, .05 * w))
		trad.append(.09 * w)
	var tend := CreatureGeo.alloc_tube(steps, 5 if low else 6)
	tend.fill_tube(tpts, trad, 5 if low else 6, Vector3.RIGHT, false)
	piece(foot, "Tendon", tend, CreatureMaterials.phys(TENDON, .55, 0))
	var knuckle := Vector3(0, drop, cannon) * w
	piece(foot, "Knuckle", ell(Vector3(.46, .3, .42) * w, knuckle + Vector3(0, .02 * w, 0), n, h).skinify(off, .05), "skin")
	match form:
		0:
			_ostrich(foot, w, knuckle, off, n, h)
		1:
			_pronghorn(foot, w, knuckle, off, n, h)
		_:
			_cheetah(foot, w, knuckle, off, n, h)
	# The calf and the Achilles tendon follow the shank material and its flex uniform.
	var calf := ell(Vector3(.74 * w, .285 * length, .65 * w), Vector3(0, -.31 * length, -.48 * w), n, h)
	piece(shin, "Calf", calf.skinify(off, .1), "skin")
	var tendon := CreatureGeo.alloc_tube(5, n)
	var line := [Vector3(0, -.33 * length, -.86 * w), Vector3(0, -.49 * length, -.91 * w),
		Vector3(0, -.65 * length, -.8 * w), Vector3(0, -.85 * length, -.66 * w), Vector3(0, -1.0 * length - .24 * w, -.52 * w)]
	tendon.fill_tube(line, [.24 * w, .2 * w, .15 * w, .17 * w, .2 * w], n, Vector3.RIGHT, false)
	piece(shin, "Achilles", tendon, CreatureMaterials.phys(TENDON, .55, 0))

## An ellipsoid whose underside is cut flat at `floor_y` (foot frame), so a sole rests on the ground and never sinks through it.
func flat(radii: Vector3, center: Vector3, sides: int, rings: int, floor_y := 0.0, off = null) -> CreatureGeo:
	var g := ell(Vector3(radii.x, radii.y * 1.12, radii.z), center, sides, rings)
	if off != null:
		g.skinify(off, .05)
	for i in g.pos.size():
		g.pos[i].y = maxf(g.pos[i].y, floor_y)
	g.compute_vertex_normals()
	return g

func _nail(parent: Node3D, label: String, w: float, at: Vector3, len: float, rad: float, turn: float, wear: float) -> void:
	var nail := spiral(len * w, turn, rad * w, 3 if low else 7, 4 if low else 6, 2, wear)
	nail.scale(1.1, .8, 1).rotate_x(-.1).translate(at.x * w, at.y * w, at.z * w)
	for i in nail.pos.size():
		nail.pos[i].y = maxf(nail.pos[i].y, 0.0)
	piece(parent, label, nail, "bone")

func _ostrich(foot: Node3D, w: float, knuckle: Vector3, off: Vector3, n: int, h: int) -> void:
	for i in 2:
		var toe: Node3D = maker._group(foot, "Propulsion" if i == 0 else "Balance")
		toe.position = knuckle + Vector3(-.12 if i == 0 else .34, 0, .05) * w
		toe.position.y = 0
		toe.rotation.y = -.05 if i == 0 else .62
		var reach := 1.5 if i == 0 else .95
		var width := .42 if i == 0 else .28
		piece(toe, "Digit", flat(Vector3(width, .36, reach * .5) * w, Vector3(0, .36, reach * .42 + .05) * w, n, h, 0.0, off), "skin")
		piece(toe, "Pad", flat(Vector3(width * .9, .13, reach * .46) * w, Vector3(0, .13, reach * .44 + .05) * w, n, h), "dark")
		if i == 0:
			var wear := .8 + .04 * (seed % 10)
			# A broad blunt nail, not a claw: it carries the load at push-off.
			_nail(toe, "Nail", w, Vector3(0, .3, reach * .8), .95, .32, .55, wear)

func _pronghorn(foot: Node3D, w: float, knuckle: Vector3, off: Vector3, n: int, h: int) -> void:
	for side in [-1, 1]:
		var toe: Node3D = maker._group(foot, "Hoof" + ("L" if side < 0 else "R"))
		toe.position = Vector3(knuckle.x + side * .3 * w, 0, knuckle.z + .1 * w)
		toe.rotation.y = side * .06
		# Pastern, then the hoof wall (dark horn), cut flat underneath with a worn toe.
		piece(toe, "Pastern", flat(Vector3(.27, .3, .5) * w, Vector3(0, .38, .12) * w, n, h, 0.0, off), "skin")
		var hoof := flat(Vector3(.3, .34, .62) * w, Vector3(0, .31, .5) * w, n, h, 0.0)
		for i in hoof.pos.size():
			var v := hoof.pos[i]
			# Slope the front face back and bevel the toe like a hoof wall.
			v.y -= maxf(v.z - .5 * w, 0.0) * .55 * (1.0 + .08 * (seed % 5))
			v.y = maxf(v.y, 0.0)
			hoof.pos[i] = v
		hoof.compute_vertex_normals()
		piece(toe, "HoofWall", hoof, "dark")
	for side in [-1, 1]:
		# Dewclaws behind the fetlock.
		var dew := ell(Vector3(.11, .13, .2) * w, Vector3(side * .34 * w, knuckle.y + .08 * w, knuckle.z - .5 * w), 6 if low else 8, 4 if low else 5)
		piece(foot, "Dewclaw" + ("L" if side < 0 else "R"), dew, "dark")

func _cheetah(foot: Node3D, w: float, knuckle: Vector3, off: Vector3, n: int, h: int) -> void:
	n = 5 if low else 7
	h = 3 if low else 4
	var pad_mat := CreatureMaterials.phys("2d1c1a", .8, 0)
	var xs := [-.84, -.28, .28, .84]
	for i in 4:
		var toe: Node3D = maker._group(foot, "Digit%d" % i)
		var inner := i == 1 or i == 2
		toe.position = Vector3(knuckle.x + xs[i] * w * .62, 0, knuckle.z + (.18 if inner else 0.0) * w)
		toe.rotation.y = (i - 1.5) * .14
		var reach := 1.0 if inner else .82
		piece(toe, "Digit", flat(Vector3(.27, .27, reach * .5) * w, Vector3(0, .28, reach * .42) * w, n, h, 0.0, off), "skin")
		if not low:   # the low tier keeps one shared pad under the toes
			piece(toe, "Pad", flat(Vector3(.25, .1, reach * .4) * w, Vector3(0, .1, reach * .46) * w, 8, 4), pad_mat)
		_nail(toe, "Claw", w, Vector3(0, .25, reach * .78), .56 + (.06 if inner else 0.0), .125, 1.1, .85 + float((seed + i * 5) % 9) / 40)
	piece(foot, "MetaPad", flat(Vector3(.74, .15, .55) * w, Vector3(0, .15 * w, knuckle.z - .1 * w), n, h), pad_mat)
	# The dewclaw: a raised first digit on the inner side, high on the cannon.
	var dew := ell(Vector3(.1, .12, .26) * w, Vector3(-.36 * w, knuckle.y + .26 * w, knuckle.z - .75 * w), 6 if low else 8, 4 if low else 5)
	piece(foot, "Dewclaw", dew, "bone")
