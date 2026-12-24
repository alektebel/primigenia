extends RefCounted
## Mouth archetypes: one real skull (the CC0 Smithsonian baboon, see fauces.gd) turned into a
## family of animal mouths by anatomical warps. Look only: no sim number, part id or genome key.
##
## Every parameter is a smooth deformation applied to the skull's sections and tooth row before
## the mesh is built. Lengths are in head units (r). Defaults reproduce the neutral baboon-derived
## shape. Safe range in brackets; outside it the mesh is still valid but the joins start to show.
## Which look a named species wears when its `fauces` is the new mouth. Look only: the sim never reads it. A creature whose name is not here
## (anything the player builds in the nest) gets "starter" (decision A244). Rondo has a romo and Acechalunas a jaw_nipper, so they take no look.
const BY_NAME := {
	"Starter E: First loop": "starter",
	"Espinodo": "boar",      # armoured, low, tusked forager
	"Garfio": "wolf",        # the aggressive hunter: long strong muzzle, big canines
	"Merodeador": "cat",     # the player's stalker: short deep muzzle, big curved canines
}

const Over := preload("res://creature/look_overrides.gd")

static func for_name(creature_name: String) -> String:
	return Over.wears(creature_name, str(BY_NAME.get(creature_name, "")))

## The documented safe range of every numeric PARAMS key, the numbers in the brackets of the comments below (tools/look tuner sliders use exactly these;
## test: godot/devtools/look_tuner/tests/look_tuner_test.gd reads the comments and compares). Looks may sit outside it (cat length .5, boar nose 1.8).
const RANGES := {
	"length": [.6, 3.4], "width": [.45, 1.3], "taper": [-.2, .6], "bulb": [0.0, .5], "depth": [.4, 1.5], "jaw_depth": [.4, 1.5], "corner": [-.5, 1.0],
	"cheek": [.5, 1.6], "smile": [-.1, .12], "under": [.85, 1.08], "canine": [0.0, .9], "curve": [.2, .8], "canine_w": [.6, 1.6], "incisor": [0.0, .75],
	"incisors": [0, 3], "cheek_teeth": [0, 9], "cheek_size": [.08, .3], "cheek_from": [.3, .8], "tusk": [0.0, 1.0], "beak": [0.0, 1.0], "lip": [0.0, .95],
	"nose": [0.0, 1.2], "tilt": [-.2, .2], "scale": [.7, 1.3], "open": [.2, 1.0],
	"gape": [.2, .8], "mand_depth": [.14, .34], "mand_back": [-.9, -.58], "mand_chin": [.35, .95], "mand_cor": [0.0, .5], "mand_vee": [.4, 1.0], "mand_con": [0.0, .5],
}
const NOSE_KINDS := ["dog", "bear", "small", "cat", "disc", "flank", "bump"]

const PARAMS := {
	"length": 1.19,     # [.6 - 3.4] muzzle length. Only the stations ahead of the cheek teeth stretch; the hinge and the cheek stay put.
	"width": 1.0,       # [.45 - 1.3] muzzle width (whole muzzle, cheek excluded).
	"taper": 0.0,       # [-.2 - .6] front narrowing: 0 parallel, .5 the tip is half as wide as the back.
	"bulb": 0.0,        # [0 - .5] widening just behind the tip (crocodile nose bulb, horse muzzle).
	"depth": 1.0,       # [.4 - 1.5] muzzle depth: flat crocodile .4, horse 1.4.
	"jaw_depth": 1.0,   # [.4 - 1.5] depth of the lower jaw in front of the ramus.
	"corner": 0.0,      # [-.5 - 1] height of the jaw's back corner (angle of the mandible, masseter): 0 baboon, 1 big bear/cat.
	"cheek": 1.0,       # [.5 - 1.6] cheek width over the back teeth.
	"smile": 0.0,       # [-.1 - .12] curve of the tooth line: + the mouth corners rise (smile), - they droop.
	"under": .94,       # [.85 - 1.08] lower jaw length / upper jaw length: <1 normal, 1 edge to edge, >1 undershot (bulldog).
	"canine": .30,      # [0 - .9] canine length. 0 = none (horse, rodent).
	"curve": .36,       # [.2 - .8] how much the canines curve back (cat .65, wolf .4, boar tusk uses its own).
	"canine_w": 1.0,    # [.6 - 1.6] canine thickness.
	"incisor": .14,     # [0 - .75] incisor length. Rodent .6.
	"incisors": 2,      # [0 - 3] incisor pairs across the front of each jaw.
		"cheek_teeth": 3,   # [0 - 9] cheek teeth per side per jaw.
	"cheek_size": .17,  # [.08 - .3] cheek tooth height.
	"cheek_kind": 0,    # 0 cone, 1 shearing blade, 2 flat grinding block.
	"cheek_from": .55,  # [.3 - .8] where the cheek row starts, as a fraction along the jaw (a gap before it is the diastema).
	"tusk": 0.0,        # [0 - 1] canines turned outward and up past the lips.
	"beak": 0.0,        # [0 - 1] horny rim along the front of both jaws (replaces the front teeth; use with incisors 0, canine 0).
	"lip": 0.3,         # [0 - .95] lip coverage: how much the lips hide the teeth at rest.
	"nose": 0.5,        # [0 - 1.2] nose pad size (0 none).
	"gum": "884842",    # gum colour
	"tooth_col": "",    # "" shared enamel; a hex for rodent orange etc.
	"skull": "",         # "" baboon upper jaw, "dog" NIH dog cranium upper jaw (lower jaw stays the baboon mandible, width fitted)
	"nose_col": "2c2124", # nose pad colour
	"tilt": 0.0,        # [-.2 - .2] pitch of the muzzle against the head (horse nose down, boar snout up). Radians.
	"scale": 1.0,       # [.7 - 1.3] size of the whole mouth against the head (rodent small, horse and bear big).
	"gape": .45,        # [.2 - .8] largest jaw opening in radians above the closed pose (grazers small, cats and crocs large); read by ActionRig
	"nose_kind": "dog", # dog | bear | small | cat | disc | flank (horse) | bump (croc): the shape of the nose (fauces.gd build_nose)
	# Lower jaw (new mouth only; tools/eval/looks/jaw-measured.json). Ratios of the mandible's own length; the numbers come from the real
	# mandibles measured by tools/eval/measure_jaw.py (brown hyena, horse, T. rex; see jaw-measured.json).
	"mand_depth": .25,  # [.14 - .34] body depth at mid-length / mandible length. Hyena .29, horse .178, T. rex .227.
	"mand_back": -.78,  # [-.9 - -.58] z of the jaw's rear end (muzzle frame). Closer to the hinge (-.51) = the ramus stands upright, as the horse measures (ramus angle 88 deg; hyena 72).
	"mand_chin": .57,   # [.35 - .95] depth at the chin / depth at mid-length (the body deepens toward the molars). Hyena .62, horse .55, T. rex .87.
	"mand_cor": .40,    # [0 - .5] coronoid tip above the tooth row / mandible length. Hyena .41, horse .41, T. rex .17. Capped to what fits in the head.
	"mand_vee": .62,    # [.4 - 1] lower jaw width at the chin / at the back: the two halves diverge toward the hinge (V from below; measured V angle hyena 27 deg, horse 22, 10 T. rex).
	"mand_con": .30,    # [0 - .5] condyle (the hinge) above the tooth row / mandible length. Hyena .23, horse .47, T. rex .17. Capped to what fits in the head.
	"open": .5,         # [.2 - 1] rest of the family: a good open angle in radians for stills (not a warp; the range is a starting value).
}

## Look order. `starter` is first on purpose: it is everybody's first mouth (decision A244).
const ORDER := ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear", "beak"]

const LOOKS := {
	# Plainest, friendliest: a gentle dog/lemur-like muzzle, soft lips, small canines.
	"starter": {"mand_depth": .26, "mand_chin": .3, "mand_vee": .9, "mand_cor": .40, "mand_con": .30, "gape": .36, "nose_kind": "dog", "skull": "dog", "length": 1.1, "width": 1.0, "taper": 0.1, "depth": 0.95, "jaw_depth": 0.9, "corner": .1, "cheek": 1.0, "smile": .05,
		"under": .95, "canine": 0.4, "canine_w": .9, "incisor": .2, "incisors": 2, "cheek_teeth": 3, "cheek_size": .17,
		"cheek_kind": 2, "lip": 0.8, "nose": .5, "nose_col": "5b3a3c", "open": .5},
	# Grey wolf, Canis lupus: long narrow muzzle, big canines, carnassial blades behind.
	"wolf": {"mand_depth": .25, "mand_chin": .5, "mand_vee": .4, "mand_cor": .42, "mand_con": .30, "gape": .6, "nose_kind": "dog", "skull": "dog", "length": 2.1, "width": 0.85, "taper": 0.15, "depth": 0.8, "jaw_depth": 0.75, "corner": .0, "cheek": .85, "smile": .02,
		"under": .96, "canine": 0.5, "canine_w": .85, "incisor": .17, "incisors": 3, "cheek_teeth": 5, "cheek_size": .24,
		"cheek_kind": 1, "cheek_from": .56, "lip": 0.8, "nose": .8, "open": .5},
	# Lion / leopard, Panthera: short broad deep muzzle, huge canines, few shearing cheek teeth.
	"cat": {"mand_depth": .24, "mand_chin": .4, "mand_vee": 1.0, "mand_cor": .42, "mand_con": .36, "gape": .7, "nose_kind": "cat", "bulb": 0.35, "curve": 0.7, "tilt": -0.08, "scale": 0.95, "length": 0.5, "width": 1.05, "taper": .15, "depth": 1.25, "jaw_depth": 1.35, "corner": .8, "cheek": 1.5, "smile": .0,
		"under": 1.0, "canine": 0.85, "canine_w": 1.0, "incisor": .13, "incisors": 3, "cheek_teeth": 2, "cheek_size": .27,
		"cheek_kind": 1, "cheek_from": .62, "lip": 0.75, "nose": .55, "nose_col": "a8645f", "open": .62},
	# Nile crocodile, Crocodylus niloticus: very long flat jaws, many conical teeth, visible and interlocking at rest.
	"croc": {"mand_depth": .23, "mand_chin": .85, "mand_vee": .45, "mand_cor": .17, "mand_con": .17, "gape": .6, "nose_kind": "bump", "tilt": 0.06, "length": 3.1, "width": 1.35, "taper": .12, "bulb": .3, "depth": 1.0, "jaw_depth": 0.85, "corner": -.3, "cheek": .9,
		"smile": .06, "under": .985, "canine": 0.4, "canine_w": .8, "incisor": .3, "incisors": 2, "cheek_teeth": 7, "cheek_size": .27,
		"cheek_kind": 0, "cheek_from": .62, "lip": .0, "nose": .3, "open": .32, "gum": "a56a62"},
	# Horse / red deer, Equus, Cervus: long deep muzzle, no canines, flat grinding teeth, soft lips.
	"horse": {"mand_back": -.62, "mand_depth": .21, "mand_chin": .4, "mand_vee": .3, "mand_cor": .40, "mand_con": .42, "gape": .28, "nose_kind": "flank", "tilt": 0.16, "scale": 1.1, "length": 2.5, "width": 0.75, "taper": 0.08, "bulb": .22, "depth": 1.5, "jaw_depth": 1.2, "corner": .9, "cheek": 1.0,
		"smile": .0, "under": .97, "canine": 0.0, "incisor": .42, "incisors": 3, "cheek_teeth": 6, "cheek_size": .24,
		"cheek_kind": 2, "cheek_from": .46, "lip": .6, "nose": .3, "open": .5},
	# Wild boar, Sus scrofa: tapering wedge, tusks, rooting disc of a nose.
	"boar": {"mand_back": -.62, "mand_depth": .22, "mand_chin": .35, "mand_vee": .5, "mand_cor": .34, "mand_con": .30, "gape": .4, "nose_kind": "disc", "tilt": -0.2, "length": 1.5, "width": 0.85, "taper": 0.45, "depth": 0.95, "jaw_depth": .84, "corner": .2, "cheek": 1.15, "smile": -.02,
		"under": 1.0, "canine": 1.0, "canine_w": 1.25, "tusk": 1.0, "incisor": .18, "incisors": 3, "cheek_teeth": 4, "cheek_size": .2,
		"cheek_kind": 2, "cheek_from": .5, "lip": 0.7, "nose": 1.8, "open": .5},
	# Brown rat / beaver, Rattus, Castor: small tapered muzzle, two huge orange incisors, a gap, small cheek teeth.
	"rodent": {"mand_back": -.62, "mand_depth": .25, "mand_chin": .3, "mand_vee": 1.0, "mand_cor": .36, "mand_con": .36, "gape": .45, "nose_kind": "small", "tilt": 0.1, "scale": 0.8, "length": 0.85, "width": 0.5, "taper": 0.6, "depth": 0.7, "jaw_depth": 0.6, "corner": .2, "cheek": 1.2, "smile": .02,
		"under": 1.0, "canine": 0.0, "incisor": .5, "incisors": 1, "cheek_teeth": 3, "cheek_size": .14,
		"cheek_kind": 2, "cheek_from": .36, "lip": .85, "nose": .38, "tooth_col": "e0912c", "nose_col": "b06a63", "open": .5},
	# Brown bear, Ursus arctos: broad deep muzzle, blunt mixed teeth, big nose.
	"bear": {"mand_depth": .24, "mand_chin": .4, "mand_vee": .9, "mand_cor": .40, "mand_con": .30, "gape": .5, "nose_kind": "bear", "skull": "dog", "scale": 1.3, "length": 1.5, "width": 1.45, "taper": -0.05, "depth": 0.85, "jaw_depth": 1.35, "corner": 0.7, "cheek": 1.2, "smile": .0,
		"under": .95, "canine": 0.45, "canine_w": 1.15, "incisor": .18, "incisors": 3, "cheek_teeth": 4, "cheek_size": .2,
		"cheek_kind": 2, "cheek_from": .55, "lip": 1.0, "nose": 1.9, "open": .55},
	# Brown hyena (owner 2026-12-21, for Garfio's humped body). Numbers from the cranium and mandible of the Univ. of Dundee brown hyena scan
	# (tools/eval/looks/cranium-hyena.json, jaw-measured.json; measured only): zygomatic width .64 of cranium length, muzzle width .34 and muzzle depth .43 of it
	# (a short, deep, wide muzzle), mandible depth .29 of its length with a tall coronoid (.41); bone-cracking: biggest teeth are the conical premolars, canines stout.
	# Not modelled: the sagittal crest and the domed braincase belong to the head, not to the mouth part.
	"hyena": {"mand_depth": .29, "mand_chin": .62, "mand_vee": .7, "mand_cor": .42, "mand_con": .26, "gape": .55, "nose_kind": "bear", "skull": "dog", "length": 1.45, "width": 1.3, "taper": 0.08, "depth": 1.35, "jaw_depth": 1.4, "corner": .9, "cheek": 1.6, "smile": .0,
		"under": .98, "canine": 0.34, "curve": .3, "canine_w": 1.45, "incisor": .15, "incisors": 3, "cheek_teeth": 4, "cheek_size": .3,
		"cheek_kind": 0, "cheek_from": .5, "lip": 0.72, "nose": 1.15, "open": .5},
	# Variant 2: heavier jaw and a wider, deeper face (the pick for "more bone-cracker").
	"hyena_heavy": {"mand_depth": .33, "mand_chin": .66, "mand_vee": .75, "mand_cor": .5, "mand_con": .26, "gape": .5, "nose_kind": "bear", "skull": "dog", "length": 1.3, "width": 1.45, "taper": 0.05, "depth": 1.5, "jaw_depth": 1.5, "corner": 1.0, "cheek": 1.6, "smile": .0,
		"under": .98, "canine": 0.36, "curve": .28, "canine_w": 1.6, "incisor": .15, "incisors": 3, "cheek_teeth": 4, "cheek_size": .3,
		"cheek_kind": 0, "cheek_from": .5, "lip": 0.7, "nose": 1.25, "open": .5},
	# Variant 3: longer sabre-like canines on the hyena frame.
	"hyena_sabre": {"mand_depth": .29, "mand_chin": .62, "mand_vee": .7, "mand_cor": .42, "mand_con": .26, "gape": .7, "nose_kind": "bear", "skull": "dog", "length": 1.6, "width": 1.2, "taper": 0.1, "depth": 1.3, "jaw_depth": 1.3, "corner": .9, "cheek": 1.5, "smile": .0,
		"under": .96, "canine": 0.68, "curve": .45, "canine_w": 1.0, "incisor": .13, "incisors": 3, "cheek_teeth": 4, "cheek_size": .24,
		"cheek_kind": 0, "cheek_from": .52, "lip": 0.62, "nose": 1.1, "open": .5},
	# Omnivore (the owner's request for the starter, 2026-12-21): short-to-medium muzzle, small incisors, modest canines, the broad blunt molar row of the bear look
	# (the owner likes Rondo's teeth). Measured references: bear, badger and skunk crania in lowpoly_animal_skulls_-_1.glb, human dentition; numbers only.
	"omnivore": {"mand_depth": .26, "mand_chin": .35, "mand_vee": .9, "mand_cor": .38, "mand_con": .30, "gape": .42, "nose_kind": "bear", "skull": "dog", "length": 1.15, "width": 1.0, "taper": 0.08, "depth": 0.95, "jaw_depth": 0.9, "corner": .15, "cheek": 1.1, "smile": .03,
		"under": .95, "canine": 0.24, "canine_w": 1.0, "incisor": .14, "incisors": 2, "cheek_teeth": 4, "cheek_size": .2,
		"cheek_kind": 2, "cheek_from": .55, "lip": 0.8, "nose": .9, "nose_col": "4a3234", "open": .5},
	# Extra, not asked for: a horny rim instead of the front teeth (tortoise, parrot, ceratopsian).
	"beak": {"length": .98, "width": .6, "taper": .45, "depth": 1.05, "jaw_depth": .9, "corner": .1, "cheek": 1.0, "under": 1.0,
		"canine": 0.0, "incisor": 0.0, "incisors": 0, "cheek_teeth": 0, "beak": 1.0, "lip": .0, "nose": .0, "open": .5},
}

## `<look>_baboon` (starter, wolf, bear) is the same look warped from the baboon upper jaw instead of the dog's (for comparison).
const COMPARE := ["starter_baboon", "wolf_baboon", "bear_baboon"]

## Every look name: the built-in ORDER, then the owner's own (look tuner "Guardar como nuevo aspecto").
static func names() -> Array:
	var out: Array = ORDER.duplicate()
	for k in Over.new_looks():
		if not out.has(k):
			out.append(k)
	return out

static func has_look(look: String) -> bool:
	var base := look.trim_suffix("_baboon")
	return LOOKS.has(base) or Over.new_looks().has(base)

## The built-in values of a look (PARAMS under the look's own), with no owner override.
static func builtin(look: String) -> Dictionary:
	var d := PARAMS.duplicate()
	var base := look.trim_suffix("_baboon")
	d.merge(LOOKS.get(base, Over.new_looks().get(base, LOOKS.starter)), true)
	return d

static func params(look: String) -> Dictionary:
	var base := look.trim_suffix("_baboon")
	var d := builtin(look)
	# The owner's override (look tuner): same keys as PARAMS, values coerced to the type of the built-in one (JSON has no ints).
	for k in Over.mouth(base):
		if d.has(k):
			var v = Over.mouth(base)[k]
			d[k] = int(v) if d[k] is int else (float(v) if d[k] is float else str(v))
	if look.ends_with("_baboon"):
		d["skull"] = ""
		d.merge(BABOON.get(base, {}), true)
	d["name"] = look if has_look(look) else "starter"
	return d

## Values the baboon-warped versions need that differ from the dog-based ones.
const BABOON := {
	"starter": {"length": 1.0, "width": .8, "taper": .3, "depth": .86, "jaw_depth": .86},
	"wolf": {"length": 2.3, "width": .5, "taper": .38, "depth": .62, "jaw_depth": .55},
	"bear": {"length": 1.3, "width": 1.15, "depth": 1.3, "jaw_depth": 1.2},
}

## The look a creature wears when nothing names one: everybody's first mouth.
static func for_seed(seed: int, spread := false) -> String:
	return ORDER[seed % ORDER.size()] if spread else "starter"
