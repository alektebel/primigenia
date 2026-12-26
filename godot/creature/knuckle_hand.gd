extends RefCounted
## A knuckle-walking HAND as a form of the `pata` foot, for the FRONT pair (A254 follow-up, owner 2026-12-22: "hands that fold into
## knuckles"). Look only: the leg chain, the joint positions, the sole height and the contact point are the leg's own; only the meshes
## of the foot group differ. A gorilla's hand: the back of the hand slopes down from the wrist to a knuckle ridge, the four fingers fold
## back under the palm and the weight rests on the backs of their middle joints, a short thumb on the inner side, small flat nails.
## Kept out of the leg builder's shared shapes on purpose (art/legs-standard owns those). Selected by creature name, like `foot_form`
## for the zanca (the C genome check rejects unknown part keys, so the genome cannot carry it).
## Foot frame: +Z forward, +Y up, sole at y = 0, the ankle of the leg chain at (0, .6 w, 0). Sizes are in w (the leg's width).

const WEARS := ["Starter D: Knuckle-walker", "Starter D"]

static var off := false   ## tools: the old paw (the "before")

static func wears(creature_name: String, part: Dictionary) -> bool:
	return not off and creature_name in WEARS and part.get("type", "") == "pata" and float(part.get("t", 0.0)) > .5

## `side` = +1 / -1: which side of the spine; the thumb points to the middle.
static func build(maker, ft: Node3D, w: float, o: Vector3, side: int) -> void:
	var hand: Node3D = maker._group(ft, "Hand")
	var inner := -float(side)
	var add := func(geo: CreatureGeo, region := "skin"):
		return maker._tissue(geo.skinify(o, -.1) if region == "skin" else geo, region, hand)
	var callus := CreatureMaterials.phys("6e5648", .82, 0)
	var tube := func(pts: Array, rad: Array):
		var g := CreatureGeo.alloc_tube(pts.size(), 10)
		var p := []
		for v in pts:
			p.append((v as Vector3) * w)
		var r := []
		for v in rad:
			r.append(float(v) * w)
		g.fill_tube(p, r, 10, Vector3.RIGHT, false)
		return g
	# wrist and the back of the hand: flat and broad, from the lower leg down and forward to the knuckle ridge
	var back: CreatureGeo = tube.call([Vector3(0, 2.3, -.12), Vector3(0, 1.68, .08), Vector3(0, 1.16, .5), Vector3(0, .84, .95)], [.34, .55, .56, .42])
	add.call(back.scale(1.45, 1.0, 1.0))
	add.call(CreatureGeo.ell(.66 * w, .42 * w, .6 * w, 0, .66 * w, .06 * w))              # heel of the hand, clear of the ground
	for i in 4:
		var x := (i - 1.5) * .6
		var z := 1.24 - absf(i - 1.5) * .14
		# knuckle, then the middle joint lying back on the ground (it carries the weight), then the tip tucked under the palm
		add.call(CreatureGeo.ell(.29 * w, .31 * w, .34 * w, x * w, .68 * w, z * w))
		add.call(tube.call([Vector3(x * .72, .95, z - .5), Vector3(x, .72, z - .02), Vector3(x, .34, z + .08), Vector3(x * 1.04, .23, z - .3),
			Vector3(x * 1.02, .24, z - .68), Vector3(x * .95, .44, z - .9)], [.2, .25, .25, .235, .2, .15]))
		# the bare callus on the back of the middle joint, a shade lighter than the hand so the folded fingers read
		var pad := CreatureGeo.ell(.2 * w, .12 * w, .3 * w, x * 1.03 * w, .14 * w, (z - .3) * w)
		maker._mesh(pad, callus, hand)
		var nail := CreatureGeo.ell(.13 * w, .07 * w, .19 * w, x * .93 * w, .54 * w, (z - .95) * w)
		maker._tissue(nail, "keratin", hand)
	# thumb: short, from the inner side of the heel, forward and down, not bearing weight much
	add.call(tube.call([Vector3(inner * .55, 1.15, .12), Vector3(inner * 1.3, .86, .42), Vector3(inner * 1.62, .46, .76), Vector3(inner * 1.6, .28, 1.02)],
		[.34, .27, .22, .15]))
	maker._tissue(CreatureGeo.ell(.12 * w, .06 * w, .17 * w, inner * 1.6 * w, .43 * w, 1.05 * w), "keratin", hand)
