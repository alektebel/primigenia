extends RefCounted
## The lantern lure on a FOREHEAD (A254 follow-up, owner 2026-12-22: "yes move it to the forehead. smaller"). A slender stalk rises from the
## brow, arches forward and hangs a glowing bulb in front of the face, above the mouth. Look only (`lure_lantern` is cosmetic, c_type null).
## Selected by creature name (the genome has no key for it: the C genome check rejects unknown part keys). Others keep the catalogue GLB.
## The geometry is written in BODY axes (+Z forward, +Y up) from the anchor on the skin; `hold` cancels the part frame's rotation, so the
## action layer's sway (hook "sway": rotation.x) pitches the whole stalk about the creature's lateral axis at its root.

## Bulb diameter of the catalogue GLB on Acechalunas before this change (measured: glow mesh .19 x .26 x .26 m, mean .235).
const BULB_TODAY := .235
## path: end of the stalk relative to the root, as Bezier control points (metres, body axes). bulb: share of BULB_TODAY.
const LOOK := {"Acechalunas": {"c1": Vector3(0, .27, .0), "c2": Vector3(0, .47, .22), "end": Vector3(0, .29, .43), "r0": .022, "r1": .008, "bulb": .65}}

static var bulb_override := 0.0    ## tools: the options 0.5 / 0.65 / 0.8
static var off := false            ## tools: the catalogue GLB (the "before")

static func wears(creature_name: String) -> bool:
	return not off and LOOK.has(creature_name)

## `maker` is the CreatureParts instance, `o` the skin anchor in body space, `frame` the part's basis.
static func build(maker, creature_name: String, o: Vector3, frame: Basis) -> Node3D:
	var k: Dictionary = LOOK[creature_name]
	var share: float = bulb_override if bulb_override > 0.0 else float(k.bulb)
	var br := BULB_TODAY * share * .5
	var g := Node3D.new()
	var hold: Node3D = maker._group(g, "hold")
	hold.transform.basis = frame.orthonormalized().inverse()
	var sw: Node3D = maker._group(hold, "sway")
	g.set_meta("sway", sw)
	var c1: Vector3 = k.c1
	var c2: Vector3 = k.c2
	var end: Vector3 = k.end
	var pts := []
	var rad := []
	var n := 18
	for i in n:
		var u := float(i) / (n - 1)
		var v := 1.0 - u
		pts.append(Vector3(0, -.02, 0) * v * v * v + c1 * 3.0 * v * v * u + c2 * 3.0 * v * u * u + end * u * u * u)
		rad.append(lerpf(float(k.r0), float(k.r1), sqrt(u)))
	var stalk := CreatureGeo.alloc_tube(n, 10)
	stalk.fill_tube(pts, rad, 10, Vector3.RIGHT, false)
	maker._tissue(stalk.skinify(o, .3), "skin", sw)
	# a swelling where the stalk leaves the skull
	maker._tissue(CreatureGeo.ell(float(k.r0) * 1.9, float(k.r0) * 1.2, float(k.r0) * 2.3, 0, 0, 0).skinify(o, .4), "skin", sw)
	# the lantern hangs straight down from the stalk's end: a small cap, then the bulb
	var top: Vector3 = end
	maker._tissue(CreatureGeo.ell(br * .52, br * .34, br * .52, top.x, top.y - br * .2, top.z).skinify(o, .2), "skin", sw)
	maker._tissue(CreatureGeo.ell(br, br * 1.08, br, top.x, top.y - br * 1.15, top.z), "glow", sw)
	maker._tissue(CreatureGeo.ell(br * .2, br * .28, br * .2, top.x, top.y - br * 2.3, top.z).skinify(o, .1), "skin", sw)
	return g
