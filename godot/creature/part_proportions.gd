extends RefCounted
## ONE place for how big head parts are drawn against the head they sit on (owner 2026-12-20: "ojos demasiado grandes y craneos demasiado pequeños").
## LOOK ONLY: the sim never reads these numbers (the first-quest hash does not move). Every number is a STARTING VALUE, to be judged by eye
## on tools/proportions.gd (ratio table) and the "Proporciones" sheets; nothing here is measured from the game's own data.
## Head parts scale from the HEAD's own girth (the local ring radius at the attach point, `radius`), never from an absolute size or the body's length.
## Sources for the shape of the rule: real animals' eyes are a smaller share of the head on bigger animals (eye size grows slower than body size,
## Kiltie 1982 / Howland et al. 2004, eye-axis ~ mass^0.2-0.25), and cartoon creatures stay readable with a bigger share than real ones.

## Every constant below is the BUILT-IN value. The owner's overrides (godot/data/looks/overrides.json, "proportions", made with the look tuner) are read
## through `ov` / `ovr` at the point of use; with no file they return the built-in value untouched. Names: the constant's own ("EYE_FRAC"), or
## "SIZE_CLAMP.<type>", "FIT.<type>.len" / "FIT.<type>.wid" for a table entry.
const Over := preload("res://creature/look_overrides.gd")
static func ov(name: String, default: float) -> float:
	return Over.prop(name, default)
static func ovr(name: String, default: Vector2) -> Vector2:
	return Over.prop_range(name, default)

## Eye globe diameter as a share of the head diameter (2 x ring radius), at the reference head. Starting value.
const EYE_FRAC := 0.30
const EYE_REF_HEAD := 0.40        ## head diameter (game units) where EYE_FRAC applies. Starting value.
const EYE_ALLOMETRY := 0.25       ## exponent: share falls as head_d^-0.25 (hatchlings and thin heads keep bigger eyes). Starting value.
const EYE_MIN := 0.17             ## clamp of the final share, never smaller (a pea nobody can find)... Starting value.
const EYE_MAX := 0.34             ## ...never bigger (a bug eye) unless a species look asks for more through its multiplier. Starting value.
const EYE_SIZE_REF := 0.6         ## gene "size" that gives the plain share; the player's size multiplies within +-25 %. Starting value.
const EYE_SIZE_EXP := 0.35
const EYE_SIZE_CLAMP := Vector2(0.9, 1.2)

## The skull/mouth fills the head end. Muzzle width as a share of the head diameter at the join, then the look's own length per width.
const MOUTH_WIDTH_FRAC := 0.90    ## starting value (owner brief: 85-100 %).
const MOUTH_WIDTH_RANGE := Vector2(0.75, 0.92)
const MOUTH_UNIT_WIDTH := 1.38    ## muzzle width in units of the mouth's own r, measured on the starter look with tools/proportions.gd
const MOUTH_SIZE_REF := 0.5
const MOUTH_SIZE_EXP := 0.25

## Horns, crests, bosses, nippers: the gene size is clamped so the drawn height stays a share of the head. Starting values.
const SIZE_CLAMP := {
	"cuerno": Vector2(0.2, 1.0), "asta": Vector2(0.2, 1.0), "cresta": Vector2(0.1, 0.7),
	"romo": Vector2(0.3, 0.9), "jaw_nipper": Vector2(0.35, 0.6), "pico": Vector2(0.15, 0.7),
}

## Eye globe radius for a head of ring radius `radius`, gene size `size`, species multiplier `look` (Exemplars.look_of).
static func eye_radius(radius: float, size: float, look := 1.0) -> float:
	var head_d := 2.0 * radius
	var share := ov("EYE_FRAC", EYE_FRAC) * pow(head_d / ov("EYE_REF_HEAD", EYE_REF_HEAD), -ov("EYE_ALLOMETRY", EYE_ALLOMETRY))
	var sc := ovr("EYE_SIZE_CLAMP", EYE_SIZE_CLAMP)
	share *= clampf(pow(maxf(size, .05) / EYE_SIZE_REF, EYE_SIZE_EXP), sc.x, sc.y)
	share = clampf(share, ov("EYE_MIN", EYE_MIN), ov("EYE_MAX", EYE_MAX)) * look
	return share * radius   # globe diameter = share x head diameter, so globe radius = share x head radius

## Mouth r (the unit the whole skull is built in) so the muzzle is MOUTH_WIDTH_FRAC of the head, the player's size moving it inside the range.
static func mouth_r(radius: float, size: float, look_scale := 1.0) -> float:
	var f := ov("MOUTH_WIDTH_FRAC", MOUTH_WIDTH_FRAC) * clampf(pow(maxf(size, .05) / MOUTH_SIZE_REF, MOUTH_SIZE_EXP), .85, 1.12)
	var wr := ovr("MOUTH_WIDTH_RANGE", MOUTH_WIDTH_RANGE)
	f = clampf(f, wr.x, wr.y)
	return f * 2.0 * radius / MOUTH_UNIT_WIDTH / look_scale

static func clamp_size(type: String, size: float) -> float:
	if SIZE_CLAMP.has(type):
		var c := ovr("SIZE_CLAMP." + type, SIZE_CLAMP[type])
		return clampf(size, c.x, c.y)
	return size


# ================================================================ round 3: every other family (owner 2026-12-21: "apply size heuristics to each body part")
## Same method as the head parts: the DRAWN extent of a part (measured on its built meshes, in its own frame: z out of the skin / along the tail,
## x and y across) is kept inside a share of the girth it sits on. D = 2 x the ring radius at the attach point, B = the body's widest diameter,
## L = the body length. `len` is the z extent, `wid` the larger of x and y. A part inside its range is untouched; outside it, it is scaled
## uniformly about its mount point (so the look of the species' own multiplier, `Exemplars.SPECIES_LOOK`, stays a multiplier INSIDE the range).
## Look only: the sim reads none of it. EVERY number is a STARTING VALUE; the animal each one comes from is in the comment.
const FIT := {
	# ears: a bat-eared fox or rabbit's ear is about 2 head widths long; a cow or horse's is under 1 (Vulpes zerda, Oryctolagus: ear 12-15 cm on a 6-7 cm head)
	"oreja": {"ref": "D", "len": Vector2(.5, 2.4)},
	# eye stalks: a snail's optic tentacle is 1.5-2.5 head widths, a fiddler crab's about 1
	"tallo": {"ref": "D", "len": Vector2(.6, 2.5)},
	"eye_stalk": {"ref": "D", "len": Vector2(.6, 2.5), "wid": Vector2(.2, .55)},
	"antena": {"ref": "D", "len": Vector2(.8, 2.6)},
	# tail fin: a fish's tail fan is about as tall as its body is deep (tuna, mackerel .8-1.2)
	"aleta": {"ref": "B", "len": Vector2(.15, 1.0)},
	# dorsal crest / spines / plates: height as a share of the body depth. Iguana crest .1-.25, stegosaur plates .3-.5, Spinosaurus sail up to ~1.
	"cresta": {"ref": "B", "len": Vector2(.08, .85)},
	"pua": {"ref": "B", "len": Vector2(.1, .7), "pack": true},
	"placa": {"ref": "B", "len": Vector2(.08, .6), "pack": true},
	"espinas_dorsales": {"ref": "B", "len": Vector2(.08, .6), "pack": true},
	# tails: the piece at the end is a few tail widths across (ankylosaur club about 3 x the tail beside it; scorpion telson, stegosaur thagomizer ~1-2)
	"tail_spike": {"ref": "D", "len": Vector2(1.0, 3.0), "wid": Vector2(.8, 2.4)},
	"tail_hammer": {"ref": "D", "len": Vector2(2.0, 4.0), "wid": Vector2(1.5, 3.2)},
	"tail_paddle": {"ref": "D", "len": Vector2(1.0, 5.0)},
	# arms, lure, glands: share of the body depth (a mantis or theropod arm .3-.6, an anglerfish lure up to ~1 head)
	"arm_grasper": {"ref": "B", "len": Vector2(.25, .8)},
	"arm_smasher": {"ref": "B", "len": Vector2(.25, .8)},
	"lure_lantern": {"ref": "B", "len": Vector2(.2, .9)},
	"sac_spitter": {"ref": "B", "len": Vector2(.15, .6)},
	"fire_gland": {"ref": "B", "len": Vector2(.15, .6)},
	"aguijon": {"ref": "B", "len": Vector2(.2, .8)},
	"excavadora": {"ref": "B", "len": Vector2(.2, .8)},
	"maza": {"ref": "B", "len": Vector2(.2, .6)},
	# wings, sails: span (the larger across extent) over the body length. Birds 1.2-2.5 x body length (swift 2, albatross 2.5), insects ~.8-1.2.
	"wing_glider": {"ref": "L", "wid": Vector2(.6, 2.6)}, "wing_insect": {"ref": "L", "wid": Vector2(.5, 1.6)},
	"wing_vane": {"ref": "L", "wid": Vector2(.6, 2.6)}, "wing_flap": {"ref": "L", "wid": Vector2(.6, 2.6)},
	"frill_fan": {"ref": "D", "wid": Vector2(1.0, 4.0)},
}
## Spiny parts must not pile into each other: the across-extent (x, y) is limited to PACK x the distance to the nearest part of the same type
## (the rows of a hedgehog or an armadillo's plates touch at the base and fan out; 1.25 lets the roots meet without the bodies crossing). The height stays.
## Tools switch it off to measure the 'before' table. Look only.
static var ROUND3 := true
const PACK := 1.25
const PACK_MIN := .55             ## never thinner than this share of the drawn width, whatever the crowd
## Legs: the leg's thickness against the torso it hangs from (an elephant's leg is ~.25 of its trunk's depth, a dog's ~.15-.2; thinner than .12 is a stick).
const LEG_W_OVER_TORSO := Vector2(.12, .30)
## The foot follows the leg's thickness and the body it carries: foot scale = (S / (FOOT_K x w))^FOOT_EXP, S = cube root of the body volume per leg
## (more mass per foot, bigger foot; foot area is the load's price: ground pressure = weight / area). Clamped. Starting values.
const FOOT_K := 6.0
const FOOT_EXP := .3
const FOOT_CLAMP := Vector2(.9, 1.25)

## Extent of a built, still unplaced part in its own frame: x, y, z size of the box round every mesh.
static func extents(root: Node3D) -> Vector3:
	if root.has_meta("fit_extents"):
		return root.get_meta("fit_extents")
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and ((n as MeshInstance3D).mesh != null or n.has_meta("geo")):
			# the meshes are baked later (CreatureParts.finalize): until then the CreatureGeo kept in the node's meta holds the points
			var b: AABB = (n as MeshInstance3D).mesh.get_aabb() if (n as MeshInstance3D).mesh != null else (n.get_meta("geo") as CreatureGeo).aabb()
			for k in 8:
				var q: Vector3 = xf * b.get_endpoint(k)
				lo = lo.min(q)
				hi = hi.max(q)
		for c in n.get_children():
			stack.append([c, xf])
	return (hi - lo) if lo.x < INF else Vector3.ZERO

## The scale (in the part's own frame) that brings a built part inside its family's range. `dims` = {"D", "B", "L", "spacing"} in metres.
static func fit(type: String, root: Node3D, dims: Dictionary) -> Vector3:
	if not ROUND3 or not FIT.has(type):
		return Vector3.ONE
	var rule: Dictionary = FIT[type]
	var ref := float(dims[rule["ref"]])
	var e := extents(root)
	if ref <= 1e-4 or e == Vector3.ZERO:
		return Vector3.ONE
	var len_r := e.z / ref
	var wid_r := maxf(e.x, e.y) / ref
	var u := 1.0
	for k in [["len", len_r], ["wid", wid_r]]:
		if rule.has(k[0]) and k[1] > 1e-4:
			var rg: Vector2 = ovr("FIT.%s.%s" % [type, k[0]], rule[k[0]])
			if k[1] > rg.y:
				u = minf(u, rg.y / k[1])
	if u == 1.0:   # nothing too big: lift what is too small (the smallest lift that satisfies every limit)
		for k in [["len", len_r], ["wid", wid_r]]:
			if rule.has(k[0]) and k[1] > 1e-4:
				var rg: Vector2 = ovr("FIT.%s.%s" % [type, k[0]], rule[k[0]])
				if k[1] < rg.x:
					u = maxf(u, rg.x / k[1])
	var s := Vector3(u, u, u)
	if rule.get("pack", false) and float(dims.get("spacing", INF)) < INF:
		var wide := maxf(e.x, e.y) * u
		if wide > 1e-4:
			var b := clampf(PACK * float(dims["spacing"]) / wide, PACK_MIN, 1.0)
			s.x *= b
			s.y *= b
	return s

## Leg thickness `w` kept inside LEG_W_OVER_TORSO of the torso diameter `torso_d` at the hip.
static func leg_width(w: float, torso_d: float) -> float:
	if not ROUND3 or torso_d <= 1e-4:
		return w
	var lw := ovr("LEG_W_OVER_TORSO", LEG_W_OVER_TORSO)
	return clampf(w, lw.x * torso_d, lw.y * torso_d)

## Foot scale from the leg width `w` and the body volume per leg `s_load` (cube root, metres).
static func foot_scale(w: float, s_load: float) -> float:
	if not ROUND3 or w <= 1e-4 or s_load <= 1e-4:
		return 1.0
	var fc := ovr("FOOT_CLAMP", FOOT_CLAMP)
	return clampf(pow(s_load / (ov("FOOT_K", FOOT_K) * w), ov("FOOT_EXP", FOOT_EXP)), fc.x, fc.y)

## Stalk eyes (Zanco's `tallo`): the ball is the same share of the head as any eye times this (a snail or a crab's eye on its stalk is bigger than a
## sunk eye of the same head, but never the size of the head). Starting value.
const STALK_EYE_MULT := 2.4
static func stalk_eye_radius(radius: float, size: float) -> float:
	if not ROUND3:
		return .2 * size
	return eye_radius(radius, size, ov("STALK_EYE_MULT", STALK_EYE_MULT))

## A beak (`pico`) fitted to its head, for species whose look asks for it (`SPECIES_LOOK[..]["pico"]["fit"]`; default off, so creatures drawn before keep their meshes).
## Owner 2026-12-21: "the beak makes sense with the size of the head (internal borders should stay inside the body not out)".
## The beak's base half-height is .58 x hr and its length 1.5 hr past the attach point. Rule: base half-height <= BEAK_BASE_FRAC x the head's ring radius
## (so the rim of the base lies inside the skin), length <= BEAK_LEN_FRAC x the head diameter (a bill about as long as the head, not a cone twice as long).
## Starting values, judged by eye on the Zanco close-ups.
const BEAK_BASE_FRAC := 0.8
const BEAK_LEN_FRAC := 1.25
static func beak_hr(hr_gene: float, head_radius: float) -> float:
	var by_base := BEAK_BASE_FRAC * head_radius / .58
	var by_len := BEAK_LEN_FRAC * 2.0 * head_radius / 1.5
	return minf(hr_gene, minf(by_base, by_len))
