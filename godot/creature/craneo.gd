extends "res://creature/exemplars.gd"
## MOUTH V3 (skull first). Stage 0 built the cat on Merodeador; stage 1 makes it good-looking and generalises it to the omnivore (the starter),
## the hyena (Garfio, a proposal) and the grazer (Pastor, horse). Look only: the sim reads none of it.
## Plan of record: docs/plans/mouth-rebuild.md. Briefs and results: docs/briefs/mouth-v3-stage0*.md, docs/briefs/mouth-v3-stage1-result.md.
## ON by default for the species in DEFAULT_ON. MOUTH_V3=0 gives every creature its old mouth back.
##
##  * BONE is construction geometry, never drawn: a cranium and a mandible described by landmark tables (fractions of the skull length L; the
##    mandible numbers come from tools/eval/looks/jaw-measured.json). Every drawn surface is an OFFSET of that bone: flesh outside, gum inside.
##  * TEETH are rooted on the bone's alveolar ridge and sized from the bone, never on the skin margin. All teeth of a jaw are ONE mesh
##    ("Tooth_up" on the part root, "Tooth_lo" on the jaw); each tooth keeps its id, kind and vertex/triangle range in the mesh's "teeth" meta.
##  * ONE continuous strip: each jaw is a loft of closed sections (outer skin -> lip margin -> rolled lip -> gum -> palate / floor). The outer skin
##    is APPENDED TO THE BODY MESH (same material and pattern: no second head); the inside is a skinned lining mesh sharing the margin positions.
##    The cavity is real: palate above, floor below, and behind the mouth corner a throat that tapers into the head.
##  * The head GROWS to the skull (owner A251.1, up to about a fifth): jowls, a deeper jaw, a longer muzzle. Growth per axis is reported.
##  * The JAW is a bone of the creature's Skeleton3D under the head bone (hinge at the condyle). Lower-jaw, cheek and throat vertices are
##    weighted to it, blended from the mouth corner back, so the cheek stretches when the mouth opens.
const Ex := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const RN := 22
const LIP_H := .7      ## height of one lip bead / lip thickness
const LIP_OUT := .25   ## how far the bead stands out of the skin / lip thickness
const CHIN_BACK := .02
const LIP_IN := .006   ## the lower lip stands this far inside the upper one (x k): any more and the underside of the upper lip reads as a dark line
const SINK := .045   ## tooth root depth inside the gum (x k)

## The species the game draws with a v3 mouth, by species name (see `species`). Take a name out and that creature has its old mouth again. Only names that have
## their own skull in V3_BY_NAME belong here.
const DEFAULT_ON := ["Starter E: First loop", "Merodeador", "Garfio", "Rondo", "Coloso"]   ## the alpha's valley (owner 2026-12-22) and its giant

## The species name of a genome or a bio: the optional `species` key (studio/model.gd writes it when the player renames a creature, so the display
## name never decides the mouth), else the name. A nest sibling (game/island/family.gd, "NAME (sibling 2)") is the same species and wears its mouth.
static func species(bio: Dictionary) -> String:
	return str(bio.get("species", bio.get("name", ""))).get_slice(" (sibling ", 0)

static func default_on(bio: Dictionary) -> bool:
	return species(bio) in DEFAULT_ON and OS.get_environment("MOUTH_V3") != "0"

## Does this creature go through the new-mouth path (weld, projection, jaw bone)? The global switch, or a species that has it by default.
static func new_mouth(bio: Dictionary) -> bool:
	return Ex.NEW_MOUTH or default_on(bio)

## Both switches: every look, also Fauces.look_override (review tools). Debug builds only.
static func enabled() -> bool:
	return Ex.NEW_MOUTH and OS.is_debug_build() and OS.get_environment("MOUTH_V3") == "1"

## One skull per creature (owner 2026-12-22: "everyone is getting the same cranium"): v3 is worn ONLY by the creatures named here, each with its own
## measured skull (tools/eval/looks/skull-measured.json, written into LOOKS by tools/eval/skull_tables.py). A creature that is not in this table keeps
## the mouth it has today; never point two names at one look, never add a default (tools/eval/eval_distinct.py fails on a shared skull).
const V3_BY_NAME := {"Merodeador": "cat", "Garfio": "hyena", "Starter E: First loop": "omnivore", "Rondo": "hippo", "Starter A: Grazer-hunter": "horse",
	"Starter C: Armoured sprawler": "lizard", "Starter D: Knuckle-walker": "ape", "Atalaya": "browser", "Coloso": "coloso", "Espinodo jabalí": "boar"}
## Review tools only (Fauces.look_override): a mouth_looks.gd look or a v3 look put on any body.
const V3_OF := {"starter": "omnivore", "bear": "omnivore", "wolf": "hyena", "hyena_heavy": "hyena"}

static func v3_look(bio: Dictionary) -> String:
	if Fauces.look_override != "":
		var n := Fauces.look_override.trim_suffix("_baboon")
		return str(V3_OF.get(n, n))
	return str(V3_BY_NAME.get(species(bio), ""))

static func applies(bio: Dictionary) -> bool:
	return (enabled() or default_on(bio)) and LOOKS.has(v3_look(bio))

## A `romo` mouth is taken over only for a species named in V3_BY_NAME (Pastor, Rondo, Reptante, Nudillos, Atalaya).
static func takes_romo(bio: Dictionary) -> bool:
	return applies(bio) and V3_BY_NAME.get(species(bio), "") in ["horse", "hippo", "lizard", "ape", "browser", "coloso"]

static func tab(t: Array, x: float) -> float:
	if x <= float(t[0][0]):
		return float(t[0][1])
	for i in range(1, t.size()):
		if x <= float(t[i][0]):
			var k := (x - float(t[i - 1][0])) / (float(t[i][0]) - float(t[i - 1][0]))
			return lerpf(float(t[i - 1][1]), float(t[i][1]), k)
	return float(t[t.size() - 1][1])

# ================================================================ the looks (landmark tables: fractions of the skull length L unless noted)
## u = distance from the nose tip toward the occiput over L; u_m = distance from the chin over the mandible length Lm.
## BW  upper bone half-width at the roots (alveolar bulge, rostrum, zygomatic arch).   HT  top of rostrum / braincase above the occlusal plane.
## PP  palate above the occlusal plane.   LHU upper gum ridge above the occlusal plane (lip height).   MW  mandible outer half-width by u_m.
## MD  mandible body depth below the occlusal plane by u_m (over Lm).
## zn  muzzle length ahead of the head's last ring (x R).   drop  the lip line falls this much toward the nose (x R).
## jowl / deep  growth of the head's last rings: lower-lateral width and lower depth (fractions; owner A251.1 allows about .20).
## pad  whisker-pad / muzzle side bulge (x R).   flew  how far the upper lip hangs over the lower lip (x R).   chin  chin rounding length (x R).
## Mandible bone (x Lm): cor coronoid tip above the row, con condyle above the row, plus construction shape numbers (sweep with V3_* env).
## Per diet (owner 2026-12-22: "they should be a bit more distinctive depending on the food they eat"): each look has its own skull numbers, its
## own hinge height and mandible (J ranges per diet in tools/eval/looks/jaw.json), its own tooth formula (`form`), gape and lips.
## form: per jaw (`up`, `lo`) incisors from the midline out [len, rad] (x L), the canine [len, rad, dz] ([] = none; dz = seat ahead of
## canine_z, x L), cheek teeth front to back [kind, len, rad, dz behind canine_z]. `low` = cheek kinds kept on the low tier (one per side each).
## window: the tooth kinds allowed outside the closed lips (L1). Lengths of teeth are starting values judged on the stills; the bone numbers cite
## jaw-measured.json (CC0 and CC BY specimens only).
const LOOKS := {
	# Cat-type hunter (Merodeador). Felid by eye (lion and cougar sheets): a short deep muzzle (muzzle width at the canine .31 L, zygomatic .70 L),
	# few teeth (I3 C1 P2 M1 shown as I3 C1 P1 + carnassial), long conical canines, blade cheek teeth, a wide gape, a wide cheek arch. Mandible: the
	# carnivore range; the hinge is the lowest that range allows (felid condyle about level with the tooth row; hyena .234 is the lowest measured).
	"cat": {
		"zn": 1.05, "L": 2.95, "skull": "lion", "Lm": .70, "drop": .12, "gape": .75, "zyg": .06,
		"BW": [[0, 0.102], [0.04, 0.157], [0.08, 0.164], [0.14, 0.172], [0.22, 0.187], [0.32, 0.226], [0.42, 0.272], [0.5, 0.31], [0.58, 0.33], [0.7, 0.283], [1, 0.297]],
		"HT": [[0, 0.187], [0.04, 0.196], [0.08, 0.205], [0.14, 0.219], [0.22, 0.248], [0.32, 0.245], [0.42, 0.255], [0.5, 0.255], [0.58, 0.248], [0.7, 0.205], [1, 0.255]],
		"PP": [[0, 0.118], [0.1, 0.13], [0.14, 0.13], [0.3, 0.128], [0.5, 0.124]],
		"LHU": [[0.0, .045], [.14, .055], [.5, .055]], "LHL": .05,
		"MW": [[0, 0.0884], [0.1, 0.0842], [0.165, 0.0886], [0.3, 0.116], [0.5, 0.154], [0.7, 0.157], [0.9, 0.134], [1, 0.133]],
		"MD": [[0.0, .145], [.25, .21], [.5, .27], [.7, .285], [1.0, .29]], "chin_flesh": .03,
		"jowl": .13, "deep": .10, "pad": .10, "flew": .045, "chin": .30, "nose": "cat", "corner": .24, "tuck": .07, "philtrum": .015, "lip_t": 1.0,
		"cor": .44, "con": .215, "sig": .078, "dep": .489, "ext": .179, "flr": .551, "gon": .061, "gon_back": .0, "fall": .5,
		"teeth": "cat", "window": ["canine"], "diet": "carnivore (cat)",
		"form": {
			"up": {"inc": [[.022, .0085], [.025, .009], [.034, .012]], "can": [.135, .034, 0.0],
				"cheek": [["premolar", .028, .012, .07], ["carnassial", .05, .026, .135]]},
			"lo": {"inc": [[.017, .0072], [.021, .008], [.026, .0092]], "can": [.098, .029, .05],
				"cheek": [["premolar", .024, .011, .045], ["premolar", .03, .0125, .08], ["carnassial", .045, .024, .118]]},
			"low": ["carnassial"]}},
	# Bone-cracker (Garfio, the hyena the owner chose): the heaviest jaw (hyena mandible depth .29 of its length, chin .62 of mid
	# depth), a low hinge (hyena condyle .234 above the row), a tall sagittal crest, wide cheekbones (cranium-hyena.json: zygomatic .64 of cranium
	# length), very stout conical premolars (P3 the biggest tooth), canines shorter than the cat's.
	"hyena": {
		"zn": 1.25, "L": 3.05, "skull": "hyena", "Lm": .70, "drop": .08, "gape": .8, "zyg": .12, "crest": .17,
		"BW": [[0, 0.0883], [0.04, 0.121], [0.08, 0.128], [0.14, 0.126], [0.22, 0.156], [0.32, 0.178], [0.42, 0.249], [0.5, 0.304], [0.58, 0.325], [0.7, 0.283], [1, 0.293]],
		"HT": [[0, 0.176], [0.04, 0.185], [0.08, 0.198], [0.14, 0.224], [0.22, 0.234], [0.32, 0.259], [0.42, 0.292], [0.5, 0.306], [0.58, 0.312], [0.7, 0.3], [1, 0.312]],
		"PP": [[0, 0.0824], [0.1, 0.0903], [0.14, 0.0903], [0.3, 0.0972], [0.5, 0.122]],
		"LHU": [[0.0, .045], [.14, .055], [.5, .055]], "LHL": .05,
		"MW": [[0, 0.0665], [0.1, 0.0648], [0.165, 0.0705], [0.3, 0.0979], [0.5, 0.134], [0.7, 0.166], [0.9, 0.198], [1, 0.198]],
		"MD": [[0.0, .17], [.25, .24], [.5, .295], [.7, .31], [1.0, .31]], "chin_flesh": .045,
		"jowl": .12, "deep": .17, "pad": .07, "flew": .04, "dip": .16, "chin": .26, "nose": "cat", "corner": .24, "tuck": .07, "philtrum": .015, "lip_t": 1.1,
		"cor": .44, "con": .24, "sig": .078, "dep": .489, "ext": .179, "flr": .551, "gon": .061, "gon_back": .0, "fall": .5,
		"teeth": "hyena", "window": ["canine"], "diet": "carnivore (bone-cracker)",
		"form": {
			"up": {"inc": [[.022, .009], [.026, .0098], [.036, .0125]], "can": [.10, .036, 0.0],
				"cheek": [["premolar", .03, .017, .06], ["premolar", .046, .028, .105], ["carnassial", .046, .026, .165]]},
			"lo": {"inc": [[.018, .0078], [.022, .0085], [.027, .0095]], "can": [.08, .031, .05],
				"cheek": [["premolar", .028, .016, .035], ["premolar", .05, .028, .085], ["premolar", .052, .028, .135], ["carnassial", .04, .023, .185]]},
			"low": ["premolar", "carnassial"]}},
	# Omnivore (the starter, owner A250), bear and pig by eye: a longer, broad, blunt muzzle, front nippers, modest canines the soft lips cover,
	# broad flat bumpy (bunodont) cheek teeth like Rondo's (owner: "herbivores or omnivores should have these teeth"), a moderate gape, the hinge
	# a little above the tooth row. Lower jaw INTERIM (2026-12-23): `MD` is the body depth of Norgeot's CC BY brown bear (jaw-measured.json
	# brown_bear_body: .183 at .1, .214 at .25, .236 at mid-length; behind .65 it is ours), `con` lies between baboon .143 and babirusa .362.
	# Re-measure from a CC BY brown bear mandible (University of Wyoming Libraries, UWYMV:Mamm:6631) when it is in the library.
	"omnivore": {
		"zn": 1.5, "L": 3.3, "skull": "bear", "Lm": .70, "drop": .04, "gape": .55,
		"BW": [[0, 0.0873], [0.04, 0.117], [0.08, 0.118], [0.14, 0.12], [0.22, 0.115], [0.32, 0.156], [0.42, 0.23], [0.5, 0.266], [0.58, 0.29], [0.7, 0.273], [1, 0.261]],
		"HT": [[0, 0.123], [0.04, 0.129], [0.08, 0.135], [0.14, 0.145], [0.22, 0.197], [0.32, 0.226], [0.42, 0.27], [0.5, 0.281], [0.58, 0.286], [0.7, 0.28], [1, 0.286]],
		"PP": [[0, 0.077], [0.1, 0.0862], [0.14, 0.0875], [0.3, 0.0834], [0.5, 0.102]],
		"LHU": [[0.0, .06], [.14, .068], [.5, .062]], "LHL": .058,
		"MW": [[0, 0.0586], [0.1, 0.061], [0.165, 0.062], [0.3, 0.0748], [0.5, 0.123], [0.7, 0.139], [0.9, 0.131], [1, 0.131]],
		"MD": [[0.0, .15], [.1, .183], [.25, .214], [.5, .236], [.7, .244], [1.0, .25]], "web_back": [.9, .0], "chin_flesh": .035,
		"jowl": .12, "deep": .10, "pad": .08, "flew": .07, "chin_back": .0, "chin": .36, "nose": "bear", "corner": .26, "tuck": .06, "philtrum": .0, "lip_t": 1.35, "lip_line": .72,
		"cor": .40, "con": .30, "sig": .085, "dep": .489, "ext": .179, "flr": .551, "gon": .061, "gon_back": .0, "fall": .4,
		"teeth": "omnivore", "window": [], "diet": "omnivore", "inc_in_lo": 1.0, "lo_match": .9,
		"form": {
			"up": {"inc": [[.05, .013], [.053, .0135], [.058, .0145]], "can": [.1, .027, 0.0],
				"cheek": [["premolar", .045, .015, .06], ["premolar", .05, .018, .1], ["molar", .056, .025, .148], ["molar", .054, .028, .203]]},
			"lo": {"inc": [[.043, .0115], [.046, .012], [.05, .013]], "can": [.078, .024, .045],
				"cheek": [["premolar", .038, .013, .04], ["premolar", .042, .016, .08], ["molar", .05, .024, .128], ["molar", .05, .027, .183]]},
			"low": ["molar"]}},
	# Grazer (Pastor), horse by eye and the horse mandible (jaw-measured.json: ramus height .606 of its length, width .197, angle 88 deg, hinge
	# .466 above the row). Owner 2026-12-22: "is this a herbivore? face doesnt look like it": a LONG face, the muzzle about twice the braincase, a
	# straight nose line with nothing on top, nostrils on the sides of the tip, a slim muzzle in front of a deep round jaw angle (the masseter),
	# nipping incisors, a long toothless gap, a long battery of flat grinders behind soft lips, a small gape.
	"horse": {
		"zn": 2.9, "L": 4.8, "skull": "horse", "Lm": .74, "drop": .3, "gape": .34,
		"BW": [[0, 0.068], [0.04, 0.077], [0.08, 0.077], [0.14, 0.0809], [0.22, 0.107], [0.32, 0.116], [0.42, 0.157], [0.5, 0.18], [0.58, 0.191], [0.7, 0.2], [1, 0.18]],
		"HT": [[0, 0.125], [0.04, 0.149], [0.08, 0.169], [0.14, 0.185], [0.22, 0.203], [0.32, 0.222], [0.42, 0.242], [0.5, 0.256], [0.58, 0.267], [0.7, 0.264], [1, 0.267]],
		"PP": [[0, 0.0486], [0.1, 0.0612], [0.14, 0.0703], [0.3, 0.107], [0.5, 0.101]],
		"LHU": [[0.0, .05], [.14, .05], [.5, .05]], "LHL": .042,
		"MW": [[0, 0.0457], [0.1, 0.0465], [0.165, 0.0505], [0.3, 0.0719], [0.5, 0.115], [0.7, 0.122], [0.9, 0.116], [1, 0.115]],
		"MD": [[0.0, .096], [.25, .118], [.5, .18], [.7, .25], [1.0, .27]], "chin_flesh": .03,
		"jowl": .18, "deep": .2, "pad": .07, "flew": .06, "chin": .4, "nose": "skin", "nostril": {"z": .89, "h": .5, "a": .075, "b": .05, "rise": .02, "rot": .5}, "corner": .36, "tuck": .04, "philtrum": .0, "lip_t": 1.6,
		"cor": .38, "con": .44, "sig": .07, "dep": .30, "ext": .08, "flr": .42, "gon": .10, "gon_back": .05, "fall": .05,
		"teeth": "horse", "window": [], "diet": "herbivore (grazer)", "lo_match": .9, "inc_lean": .45, "inc_back": .02, "inc_back_lo": .03, "inc_in_lo": 1.6,
		"form": {
			"up": {"inc": [[.026, .0085], [.027, .009], [.028, .0095]], "can": [],
				"cheek": [["grinder", .022, .015, .17], ["grinder", .024, .016, .205], ["grinder", .025, .0165, .24], ["grinder", .025, .0165, .275], ["grinder", .024, .016, .31]]},
			"lo": {"inc": [[.017, .0075], [.018, .008], [.019, .0085]], "can": [],
				"cheek": [["grinder", .02, .0135, .185], ["grinder", .022, .0145, .22], ["grinder", .023, .015, .255], ["grinder", .023, .015, .29], ["grinder", .022, .0145, .325]]},
			"low": ["grinder"]}},
	# The giant (Coloso, cinematics round 3; owner 2026-12-23: "cuida mas la mandibula del gigante"). A heavy browser: the caribou cranium from above and the moose's
	# profile (both CC BY 4.0, skull-specimens.json), the horse mandible (CC BY 4.0, measured from the bone: hinge .466 above the row), a broad blunt soft muzzle with a
	# thick closed lip line, a deep round jaw angle, no tooth outside the lips. The gape is the roar's; chewing uses a fifth of it. Flesh numbers are starting values
	# judged on docs/evidence/cinematics/giant-head.jpg.
	"coloso": {
		"zn": 2.5, "L": 4.3, "skull": "caribou + moose", "Lm": .74, "drop": .12, "gape": .5,
		"BW": [[0, 0.0608], [0.04, 0.088], [0.08, 0.106], [0.14, 0.109], [0.22, 0.118], [0.32, 0.108], [0.42, 0.147], [0.5, 0.17], [0.58, 0.161], [0.7, 0.235], [1, 0.211]],
		"HT": [[0, 0.159], [0.04, 0.167], [0.08, 0.175], [0.14, 0.187], [0.22, 0.177], [0.32, 0.199], [0.42, 0.298], [0.5, 0.298], [0.58, 0.283], [0.7, 0.271], [1, 0.298]],
		"PP": [[0, 0.0434], [0.1, 0.0833], [0.14, 0.0946], [0.3, 0.103], [0.5, 0.0956]],
		"LHU": [[0.0, .05], [.14, .05], [.5, .05]], "LHL": .042,
		"MW": [[0, 0.0535], [0.1, 0.0629], [0.165, 0.0631], [0.3, 0.0735], [0.5, 0.108], [0.7, 0.105], [0.9, 0.137], [1, 0.135]],
		"MD": [[0.0, .185], [.15, .20], [.35, .215], [.55, .29], [.75, .39], [1.0, .41]], "chin_flesh": .10, "mouth_dark": .55,
		"jowl": .18, "deep": .2, "pad": .12, "flew": .13, "chin": .55, "nose": "skin", "nostril": {"z": .89, "h": .5, "a": .075, "b": .05, "rise": .02, "rot": .5}, "corner": .36, "tuck": .04, "philtrum": .0, "lip_t": 1.6,
		"cor": .38, "con": .44, "sig": .07, "dep": .30, "ext": .08, "flr": .42, "gon": .10, "gon_back": .05, "fall": .05,
		"teeth": "horse", "window": [], "diet": "herbivore (giant browser)", "lo_match": .9, "inc_lean": .45, "inc_back": .02, "inc_back_lo": .03, "inc_in_lo": 1.6,
		"form": {
			"up": {"inc": [[.026, .0085], [.027, .009], [.028, .0095]], "can": [],
				"cheek": [["grinder", .022, .015, .17], ["grinder", .024, .016, .205], ["grinder", .025, .0165, .24], ["grinder", .025, .0165, .275], ["grinder", .024, .016, .31]]},
			"lo": {"inc": [[.017, .0075], [.018, .008], [.019, .0085]], "can": [],
				"cheek": [["grinder", .02, .0135, .185], ["grinder", .022, .0145, .22], ["grinder", .023, .015, .255], ["grinder", .023, .015, .29], ["grinder", .022, .0145, .325]]},
			"low": ["grinder"]}},
	# Big grazer (Rondo; owner 2026-12-22: "still dont like the mouth on the rondo"), a big
	# grazer on the elk's skull. Lower jaw INTERIM (2026-12-23), from the CC BY horse mandible alone (depth .178 of its length, hinge .466 above the row,
	# ramus .197 wide; `MD` sits at the deep end of its range). Re-measure from a CC BY hippo mandible (University of Wyoming Libraries,
	# UWYMV:Mamm:6683) when it is in the library. A muzzle broadest at the front,
	# deep and blunt, its swollen top (Rondo's old boss) part of the same skin, nostrils high on it; thick lips over blunt peg nippers, a gap and
	# broad flat grinders; heavy cheeks into the head; a wide, not extreme, gape. No lower tusks: the measured file has no tusk numbers.
	"hippo": {
		"zn": 1.8, "L": 3.45, "skull": "elk", "Lm": .72, "drop": .14, "gape": .6,
		"BW": [[0, 0.119], [0.04, 0.152], [0.08, 0.176], [0.14, 0.187], [0.22, 0.185], [0.32, 0.17], [0.42, 0.222], [0.5, 0.27], [0.58, 0.3], [0.7, 0.296], [1, 0.27]],
		"HT": [[0, 0.234], [0.04, 0.246], [0.08, 0.258], [0.14, 0.275], [0.22, 0.3], [0.32, 0.325], [0.42, 0.355], [0.5, 0.369], [0.58, 0.391], [0.7, 0.434], [1, 0.434]],
		"PP": [[0, 0.056], [0.1, 0.0846], [0.14, 0.0941], [0.3, 0.102], [0.5, 0.11]],
		"LHU": [[0.0, .065], [.14, .068], [.5, .062]], "LHL": .06,
		"MW": [[0, 0.0909], [0.1, 0.105], [0.165, 0.111], [0.3, 0.126], [0.5, 0.161], [0.7, 0.185], [0.9, 0.182], [1, 0.183]],
		"MD": [[0.0, .115], [.25, .165], [.5, .215], [.7, .25], [1.0, .27]], "chin_flesh": .05,
		"jowl": .12, "deep": .10, "pad": .14, "flew": .08, "chin": .4, "nose": "skin", "nostril": {"z": .84, "h": .84, "a": .085, "b": .055, "rise": .014, "rot": -.5, "dark": .45}, "corner": .26, "tuck": .06, "philtrum": .0, "lip_t": 1.7, "lip_line": .72,
		"cor": .36, "con": .35, "sig": .07, "dep": .30, "ext": .08, "flr": .36, "gon": .10, "gon_back": .05, "fall": .05,
		"teeth": "hippo", "window": [], "diet": "herbivore (big grazer)", "lo_match": .9, "inc_lean": .3, "inc_back": .02, "inc_back_lo": .03, "inc_in_lo": 1.2,
		"inc_tip": .78, "web_back": [1.0, -.1],
		"form": {
			"up": {"inc": [[.036, .018], [.034, .0185]], "can": [],
				"cheek": [["grinder", .028, .026, .14], ["grinder", .03, .029, .195], ["grinder", .03, .03, .255], ["grinder", .028, .028, .315]]},
			"lo": {"inc": [[.026, .0155], [.026, .016]], "can": [],
				"cheek": [["grinder", .026, .023, .15], ["grinder", .028, .026, .205], ["grinder", .028, .027, .265], ["grinder", .026, .025, .32]]},
			"low": ["grinder"]}},
	# Lizard (Reptante, the armoured sprawler; owner 2026-12-22: "mouth is more or less okay, we need work on the lips and nose"): the short blunt
	# wide head it has today, thin tight lips, nostrils set into the snout tip. Monitor by eye; J range `reptile` (Komodo, T. rex). Its parts say
	# herbivore: even rows of small pegs (iguana), hidden behind the lips.
	"lizard": {
		"zn": 1.35, "L": 3.2, "skull": "komodo + caiman", "Lm": .80, "drop": .1, "gape": .55,
		"BW": [[0, 0.0771], [0.04, 0.113], [0.08, 0.144], [0.14, 0.173], [0.22, 0.195], [0.32, 0.205], [0.42, 0.219], [0.5, 0.253], [0.58, 0.281], [0.7, 0.3], [1, 0.27]],
		"HT": [[0, 0.0962], [0.04, 0.127], [0.08, 0.138], [0.14, 0.162], [0.22, 0.205], [0.32, 0.257], [0.42, 0.31], [0.5, 0.31], [0.58, 0.31], [0.7, 0.31], [1, 0.31]],
		"PP": [[0, 0.042], [0.1, 0.0725], [0.14, 0.0867], [0.3, 0.0945], [0.5, 0.0844]],
		"LHU": [[0.0, .045], [.14, .045], [.5, .045]], "LHL": .042,
		"MW": [[0, 0.0729], [0.1, 0.0943], [0.165, 0.0982], [0.3, 0.101], [0.5, 0.112], [0.7, 0.127], [0.9, 0.142], [1, 0.142]],
		"MD": [[0.0, .1], [.25, .115], [.5, .14], [.7, .165], [1.0, .175]], "chin_flesh": .02,
		"jowl": .08, "deep": .05, "pad": .02, "flew": .0, "chin": .3, "nose": "skin", "nostril": {"z": .87, "h": .6, "a": .042, "b": .03, "rise": .014, "rot": .3},
		"corner": .14, "tuck": .02, "philtrum": .0, "lip_t": .75, "lip_pink": .08,
		"cor": .13, "con": .10, "sig": .02, "dep": .3, "ext": .17, "flr": .5, "gon": .04, "gon_back": .0, "fall": .3,
		"teeth": "lizard", "window": [], "diet": "herbivore (lizard)",
		"form": {
			"up": {"inc": [[.02, .008], [.021, .0085], [.022, .009]], "can": [],
				"cheek": [["premolar", .022, .009, .0], ["premolar", .022, .009, .045], ["premolar", .021, .009, .09], ["premolar", .02, .009, .135], ["premolar", .018, .0085, .18]]},
			"lo": {"inc": [[.017, .0075], [.018, .008], [.019, .0085]], "can": [],
				"cheek": [["premolar", .018, .0085, .02], ["premolar", .018, .0085, .065], ["premolar", .017, .0085, .11], ["premolar", .016, .008, .155]]},
			"low": ["premolar"]}},
	# Great ape (Nudillos, the knuckle-walker; owner 2026-12-22, yes to an ape-type face): chimpanzee and gorilla by eye, J range `omnivore` (the
	# baboon is its nearest measured jaw). A heavy brow over the eyes, a dished face, a flat broad nose with open nostrils, a prominent broad muzzle
	# with tall wide thin lips, big canines hidden when closed, broad flat molars, a strong jaw, a low crest.
	"ape": {
		"zn": 1.4, "L": 3.2, "skull": "gorilla", "Lm": .70, "drop": .16, "gape": .68, "crest": .07, "brow": .1, "brow_side": 1.5, "brow_to": .55,
		"BW": [[0, 0.1], [0.04, 0.206], [0.08, 0.215], [0.14, 0.229], [0.22, 0.247], [0.32, 0.27], [0.42, 0.292], [0.5, 0.3], [0.58, 0.292], [0.7, 0.279], [1, 0.27]],
		"HT": [[0, 0.242], [0.04, 0.254], [0.08, 0.266], [0.14, 0.297], [0.22, 0.346], [0.32, 0.408], [0.42, 0.42], [0.5, 0.42], [0.58, 0.42], [0.7, 0.431], [1, 0.431]],
		"PP": [[0, 0.0667], [0.1, 0.136], [0.14, 0.143], [0.3, 0.155], [0.5, 0.123]],
		"LHU": [[0.0, .075], [.14, .078], [.5, .07]], "LHL": .07,
		"MW": [[0, 0.112], [0.1, 0.129], [0.165, 0.137], [0.3, 0.16], [0.5, 0.177], [0.7, 0.158], [0.9, 0.139], [1, 0.139]],
		"MD": [[0.0, .2], [.25, .235], [.5, .265], [.7, .28], [1.0, .285]], "chin_flesh": .09,
		"jowl": .14, "deep": .12, "pad": .03, "flew": .015, "chin": .4, "nose": "ape", "corner": .2, "tuck": .04, "philtrum": .0, "lip_t": .9, "lip_pink": .3,
		"cor": .40, "con": .36, "sig": .085, "dep": .489, "ext": .179, "flr": .551, "gon": .061, "gon_back": .0, "fall": .4,
		"teeth": "ape", "window": [], "diet": "omnivore (ape)", "inc_in_lo": 1.0,
		"form": {
			"up": {"inc": [[.034, .015], [.032, .0145]], "can": [.095, .027, 0.0],
				"cheek": [["molar", .022, .022, .07], ["molar", .023, .025, .12], ["molar", .023, .026, .175], ["molar", .022, .025, .23]]},
			"lo": {"inc": [[.026, .012], [.026, .0125]], "can": [.07, .023, .055],
				"cheek": [["molar", .02, .021, .105], ["molar", .021, .024, .16], ["molar", .021, .025, .215]]},
			"low": ["molar"]}},
	# High browser (Atalaya; owner 2026-12-22: "work on the head, mouth etc."): a moose's
	# skull; lower jaw depth and hinge are the horse look's (no browser mandible with a licence we accept). A long tapering muzzle, a prehensile upper lip that hangs past the lower one, slit nostrils that can close, a long
	# shallow lower jaw, nippers below only against a pad above, flat grinders, a small gape. The +20 % growth cap does not apply (owner).
	"browser": {
		"zn": 4.9, "L": 5.4, "skull": "moose", "Lm": .74, "drop": .0, "pitch": .42, "bend_len": .3, "eye": {"z": .33, "h": .8}, "web_back": [-.5, -1.1], "gape": .32,
		"BW": [[0, 0.0591], [0.04, 0.0698], [0.08, 0.0733], [0.14, 0.0781], [0.22, 0.0845], [0.32, 0.0833], [0.42, 0.118], [0.5, 0.138], [0.58, 0.158], [0.7, 0.18], [1, 0.162]],
		"HT": [[0, 0.0967], [0.04, 0.0998], [0.08, 0.106], [0.14, 0.118], [0.22, 0.136], [0.32, 0.152], [0.42, 0.228], [0.5, 0.228], [0.58, 0.217], [0.7, 0.208], [1, 0.228]],
		"PP": [[0, 0.0358], [0.1, 0.0502], [0.14, 0.0601], [0.3, 0.0706], [0.5, 0.0795]],
		"LHU": [[0.0, .04], [.14, .04], [.5, .04]], "LHL": .035,
		"MW": [[0, 0.0398], [0.1, 0.0448], [0.165, 0.0461], [0.3, 0.0562], [0.5, 0.0919], [0.7, 0.112], [0.9, 0.113], [1, 0.11]],
		"MD": [[0.0, .096], [.25, .118], [.5, .18], [.7, .25], [1.0, .27]], "chin_flesh": .03,
		"jowl": .2, "deep": .2, "pad": .05, "flew": .12, "flew_fade": .1, "chin": .5, "nose": "skin",
		"nostril": {"z": .88, "h": .62, "a": .1, "b": .032, "rise": .02, "rot": .35},
		"corner": .5, "tuck": .04, "philtrum": .0, "lip_t": 1.8, "lip_pink": .15,
		"cor": .32, "con": .44, "sig": .07, "dep": .29, "ext": .06, "flr": .40, "gon": .10, "gon_back": .05, "fall": .05,
		"teeth": "browser", "window": [], "diet": "herbivore (high browser)", "lo_match": .9, "inc_lean": .45, "inc_back": .02, "inc_back_lo": .03, "inc_in_lo": 1.6,
		"form": {
			"up": {"inc": [], "can": [],
				"cheek": [["grinder", .017, .0115, .19], ["grinder", .019, .0125, .22], ["grinder", .02, .013, .25], ["grinder", .02, .013, .28], ["grinder", .019, .0125, .31]]},
			"lo": {"inc": [[.016, .006], [.016, .0063], [.017, .0066]], "can": [],
				"cheek": [["grinder", .016, .0105, .205], ["grinder", .017, .0115, .235], ["grinder", .018, .012, .265], ["grinder", .018, .012, .295], ["grinder", .017, .0115, .325]]},
			"low": ["grinder"]}},
	# Browser / rodent (no creature wears it yet). J range `browser` (the horse; no rodent mandible measured). A short face, one pair of long
	# orange chisel incisors per jaw, a toothless gap, four small grinders, the hinge high above the row, a small gape.
	"rodent": {
		"zn": 1.1, "L": 2.7, "skull": "beaver", "Lm": .72, "drop": .1, "gape": .42,
		"BW": [[0, 0.0766], [0.04, 0.0938], [0.08, 0.107], [0.14, 0.123], [0.22, 0.14], [0.32, 0.234], [0.42, 0.306], [0.5, 0.333], [0.58, 0.35], [0.7, 0.338], [1, 0.315]],
		"HT": [[0, 0.264], [0.04, 0.276], [0.08, 0.288], [0.14, 0.307], [0.22, 0.326], [0.32, 0.337], [0.42, 0.34], [0.5, 0.347], [0.58, 0.347], [0.7, 0.327], [1, 0.347]],
		"PP": [[0, 0.0817], [0.1, 0.11], [0.14, 0.128], [0.3, 0.16], [0.5, 0.138]],
		"LHU": [[0.0, .08], [.14, .07], [.5, .06]], "LHL": .055,
		"MW": [[0, 0.0671], [0.1, 0.0723], [0.165, 0.0708], [0.3, 0.0977], [0.5, 0.147], [0.7, 0.147], [0.9, 0.14], [1, 0.141]],
		"MD": [[0.0, .092], [.25, .12], [.5, .18], [.7, .22], [1.0, .24]], "chin_flesh": .02,
		"jowl": .16, "deep": .08, "pad": .15, "flew": .06, "chin": .3, "nose": "cat", "corner": .34, "tuck": .05, "philtrum": .05, "lip_t": 1.2,
		"cor": .40, "con": .44, "sig": .07, "dep": .30, "ext": .06, "flr": .42, "gon": .10, "gon_back": .05, "fall": .05,
		"teeth": "rodent", "window": [], "diet": "herbivore (browser)", "lo_match": .9, "inc_lean": .1, "inc_back": .02, "inc_back_lo": .045, "inc_in_lo": 1.3, "inc_x": 1.08, 
		"enamel": "d98a3a",
		"form": {
			"up": {"inc": [[.105, .018]], "can": [],
				"cheek": [["grinder", .022, .017, .13], ["grinder", .024, .018, .17], ["grinder", .024, .018, .21], ["grinder", .022, .016, .25]]},
			"lo": {"inc": [[.05, .0125]], "can": [],
				"cheek": [["grinder", .02, .015, .15], ["grinder", .022, .016, .19], ["grinder", .022, .016, .23], ["grinder", .02, .015, .27]]},
			"low": ["grinder"]}},
	# Rooter (Espinodo jabali), pig by eye and the babirusa mandible: a long straight snout with a flat disc, a jaw as deep at the chin as at the
	# cheek (babirusa 1.54), the two halves nearly parallel (2 deg), upper canines turned into tusks that leave through a declared window and curl
	# out and up (wart hog), bumpy omnivore cheek teeth.
	"boar": {
		"zn": 1.6, "L": 3.3, "skull": "babirusa + archaeotherium", "Lm": .70, "drop": .02, "gape": .5,
		"BW": [[0, 0.0891], [0.04, 0.108], [0.08, 0.129], [0.14, 0.156], [0.22, 0.197], [0.32, 0.191], [0.42, 0.197], [0.5, 0.216], [0.58, 0.239], [0.7, 0.29], [1, 0.261]],
		"HT": [[0, 0.129], [0.04, 0.136], [0.08, 0.145], [0.14, 0.183], [0.22, 0.235], [0.32, 0.323], [0.42, 0.361], [0.5, 0.395], [0.58, 0.421], [0.7, 0.429], [1, 0.429]],
		"PP": [[0, 0.0624], [0.1, 0.103], [0.14, 0.122], [0.3, 0.137], [0.5, 0.0922]],
		"LHU": [[0.0, .045], [.14, .045], [.5, .055]], "LHL": .05,
		"MW": [[0, 0.104], [0.1, 0.125], [0.165, 0.139], [0.3, 0.151], [0.5, 0.143], [0.7, 0.144], [0.9, 0.145], [1, 0.145]],
		"MD": [[0.0, .27], [.25, .26], [.5, .225], [.7, .23], [1.0, .25]], "chin_flesh": .0,
		"jowl": .14, "deep": .14, "pad": .10, "flew": .02, "dip": .25, "chin": .3, "nose": "disc", "corner": .24, "tuck": .05, "philtrum": .0, "lip_t": 1.1,
		"cor": .42, "con": .385, "sig": .08, "dep": .4, "ext": .15, "flr": .5, "gon": .06, "gon_back": .0, "fall": .2,
		"teeth": "boar", "window": ["tusk"], "diet": "omnivore (rooter)", "inc_in_lo": 1.0,
		"form": {
			"up": {"inc": [[.02, .010], [.022, .011]], "can": [.10, .025, 0.0, "tusk"],
				"cheek": [["premolar", .02, .012, .08], ["molar", .023, .022, .125], ["molar", .024, .025, .175], ["molar", .024, .026, .23]]},
			"lo": {"inc": [[.02, .009], [.022, .0095]], "can": [],
				"cheek": [["premolar", .018, .011, .06], ["molar", .021, .021, .11], ["molar", .022, .024, .16], ["molar", .022, .025, .215]]},
			"low": ["molar"]}},
	# Crocodile (no creature wears it yet). J range `reptile` (T. rex, Komodo; no crocodilian mandible measured). A long flat narrow snout, the
	# hinge level with the row at the back, no cheeks, thin lips, a row of plain cones along both jaws, the upper row showing outside the closed
	# lower lip (declared window).
	"croc": {
		"zn": 2.25, "L": 3.8, "skull": "caiman", "Lm": .80, "drop": .02, "gape": .75,
		"BW": [[0, 0.117], [0.04, 0.154], [0.08, 0.163], [0.14, 0.173], [0.22, 0.195], [0.32, 0.206], [0.42, 0.216], [0.5, 0.229], [0.58, 0.249], [0.7, 0.26], [1, 0.234]],
		"HT": [[0, 0.0834], [0.04, 0.11], [0.08, 0.12], [0.14, 0.128], [0.22, 0.136], [0.32, 0.145], [0.42, 0.161], [0.5, 0.195], [0.58, 0.208], [0.7, 0.251], [1, 0.251]],
		"PP": [[0, 0.069], [0.1, 0.103], [0.14, 0.121], [0.3, 0.126], [0.5, 0.0873]],
		"LHU": [[0.0, .032], [.14, .032], [.5, .036]], "LHL": .036,
		"MW": [[0, 0.103], [0.1, 0.121], [0.165, 0.127], [0.3, 0.133], [0.5, 0.115], [0.7, 0.101], [0.9, 0.102], [1, 0.0998]],
		"MD": [[0.0, .1], [.25, .11], [.5, .135], [.7, .16], [1.0, .17]], "chin_flesh": .0,
		"jowl": .06, "deep": .04, "pad": .0, "flew": .0, "chin_back": .0, "lo_match": .0, "chin": .24, "nose": "skin", "nostril": {"z": .95, "h": .88, "a": .035, "b": .026, "rise": .018}, "corner": .24, "tuck": .02, "philtrum": .0, "lip_t": .7,
		"cor": .13, "con": .10, "sig": .02, "dep": .3, "ext": .17, "flr": .5, "gon": .04, "gon_back": .0, "fall": .3,
		"teeth": "croc", "window": ["cone"], "diet": "carnivore (crocodile)",
		"form": {
			"up": {"inc": [[.022, .008], [.026, .009]], "can": [],
				"cheek": [["cone", .072, .0125, -.02], ["cone", .058, .0115, .035], ["cone", .072, .013, .09], ["cone", .058, .0115, .145], ["cone", .052, .011, .2]]},
			"lo": {"inc": [[.02, .0075], [.024, .008]], "can": [],
				"cheek": [["cone", .028, .010, .008], ["cone", .026, .010, .063], ["cone", .028, .0105, .118], ["cone", .026, .010, .173], ["cone", .022, .009, .225]]},
			"low": ["cone"]}},
}

# ================================================================ the plan (head frame, metres)
## Head frame H: origin = centre of the head's last ring, x = ring s, y = ring u, z = ring t (forward along the head axis).
var P: Dictionary = LOOKS["cat"]
var look := "cat"
var R := .56
var k := 1.0          ## R / Merodeador's .56: absolute construction distances scale with it
var L := 1.568        ## skull length (nose to occiput)
var zn := .59         ## nose tip along the head axis
var Lm := 1.1         ## mandible length
var zm0 := .57        ## the chin
var base_x := PackedFloat32Array()   ## the head's last ring outline (after growth), per column
var base_y := PackedFloat32Array()
var x7 := .509        ## half-width of the ring at the lip-margin columns (7 and 15)
var y7 := -.209
var top0 := .594
var bot0 := -.504
var drop := .09
var canine_z := .29
var hinge := Vector3(0, .1, -.325)   ## the condyle in H
var tier_low := false
var fx: Fauces

func set_look(name: String) -> void:
	look = name
	P = LOOKS[name]

func plan(radius: float, outline: Array) -> void:
	R = radius
	k = R / .56
	L = float(P["L"]) * R
	zn = float(P["zn"]) * R
	Lm = float(P["Lm"]) * L
	zm0 = zn - .045 * L
	drop = float(P["drop"]) * R
	base_x.resize(RN)
	base_y.resize(RN)
	for j in RN:
		base_x[j] = outline[j].x
		base_y[j] = outline[j].y
	x7 = base_x[7]
	y7 = base_y[7]
	top0 = base_y[0]
	bot0 = base_y[11]
	canine_z = zn - .15 * L
	# The hinge: the condyle sits at about .9 of the mandible length from the chin, `con` of it above the tooth row (hyena .23, horse .47).
	hinge = Vector3(0, y7 + _tune("con") * Lm, zm0 - .90 * Lm)

func u_of(z: float) -> float:
	return (zn - z) / L

func um_of(z: float) -> float:
	return (zm0 - z) / Lm

## Lip line (occlusal plane) height along the head axis.
func yl(z: float) -> float:
	return y7 - drop * smoothstep(0.0, 1.0, z / zn)

## Upper muzzle rounding toward the nose (the front is a rounded block, not a point).
func fl_nose(z: float) -> float:
	var z0 := zn - .11 * k
	if z <= z0:
		return 1.0
	var f := clampf((z - z0) / (zn - z0), 0.0, 1.0)
	return lerpf(1.0, .5, f * f)

## Lower jaw rounding at the chin: an ellipse quadrant, so the chin is blunt and deep (not a beak).
func fl_chin(z: float) -> float:
	var zc := zn * .97
	var z0 := zc - float(P["chin"]) * R * .5
	if z <= z0:
		return 1.0
	var f := clampf((z - z0) / (zc - z0 + .02 * k), 0.0, 1.0)
	return maxf(sqrt(1.0 - f * f), .45)

func mand_depth(z: float) -> float:
	return tab(P["MD"], clampf(um_of(z), 0.0, 1.0)) * Lm

## The front of the muzzle region (whisker pads, flews): 0 at the mouth corner, 1 over the front third.
func front_w(z: float) -> float:
	return smoothstep(.12 * zn, .62 * zn, z) * (1.0 - .45 * smoothstep(.88 * zn, zn, z))

## Half-width of the upper lip margin (skin), of the lower lip margin, height of the top above the lip line, depth of the chin below it.
func w_up(z: float) -> float:
	var raw := tab(P["BW"], u_of(z)) * L + .028 * k
	return lerpf(x7, raw, smoothstep(0.0, .4 * zn, z)) * fl_nose(z) + brow_at(z) * float(P.get("brow_side", .6))

func w_lo(z: float) -> float:
	var raw := tab(P["MW"], clampf(um_of(z), 0.0, 1.0)) * L + .02 * k
	raw = maxf(raw, .62 * (tab(P["BW"], u_of(z)) * L + .028 * k))
	var dip := 0.0
	# the declared exit window: the lower lip narrows where the upper canine passes outside it
	if "canine" in P["window"] or "tusk" in P["window"]:
		dip = float(P.get("dip", .12)) * k * exp(-pow((z - canine_z - .01 * k) / (.11 * k), 2.0))
	# at the mouth corner the lower lip meets the upper one; it narrows to the chin's own width toward the front
	var zc := z_corner()
	var meet := w_up(z) + pad_of(z) - LIP_IN * k
	var w := lerpf(meet, raw, smoothstep(zc * .8, zc + .45 * (zn - zc), z))
	w = lerpf(x7, w, smoothstep(0.0, zc, z)) * fl_chin(z)
	# a lower jaw as wide as the upper lip (omnivore, grazer): the closed lips meet all round, nothing of the palate shows from below
	w = lerpf(w, maxf(w, (w_up(z) + pad_of(z) - LIP_IN * k) * fl_chin(z)), float(P.get("lo_match", .85))) - dip * smoothstep(0.0, zc, z)
	# a crocodile's upper row hangs outside the lower lip along the whole snout (the declared window)
	if "cone" in P["window"]:
		w = lerpf(w, minf(w, x_alv_up(z) + .01 * k), smoothstep(zc + .1 * zn, zc + .35 * zn, z))
	# under the flews the lower lip stays inside the upper lip
	var f := flew_of(z)
	if f > 0.0:
		w = minf(w, w_up(z) + pad_of(z) - LIP_IN * k - f * .1)
	return w

## The brow ridge over the eyes (ape): a bulge just in front of the join, upwards and to the sides.
func brow_at(z: float) -> float:
	return float(P.get("brow", 0.0)) * R * exp(-pow((z - .15 * zn) / (.12 * zn), 2.0)) * smoothstep(0.0, .06 * zn, z)

func h_top(z: float) -> float:
	var raw := tab(P["HT"], u_of(z)) * L + .03 * k
	var brow := brow_at(z)
	return lerpf(top0 - y7, raw, smoothstep(0.0, float(P.get("brow_to", .65)) * zn, z)) * fl_nose(z) + brow

func d_chin(z: float) -> float:
	var raw := mand_depth(z) + .03 * k + float(P.get("chin_flesh", 0.0)) * R * smoothstep(.5 * zn, .85 * zn, z)
	return lerpf(y7 - bot0, raw, smoothstep(0.0, .34 * zn, z)) * fl_chin(z)

func pad_of(z: float) -> float:
	return float(P["pad"]) * R * front_w(z)

func flew_of(z: float) -> float:
	return float(P["flew"]) * R * smoothstep(.1 * zn, .45 * zn, z) * (1.0 - float(P.get("flew_fade", .6)) * smoothstep(.85 * zn, .97 * zn, z))

## The mouth corner (commissure): behind it the lips are one closed cheek that stretches as a web when the jaw opens.
func z_corner() -> float:
	return float(P["corner"]) * zn

func fused_of(z: float) -> float:
	# a long ramp: the opening tapers into the corner in a curve, not a square notch
	return 1.0 - smoothstep(float(P.get("corner_from", .5)) * z_corner(), 1.06 * z_corner(), z)

## The cheek crease: the lip line sinks into the face behind the corner, so the jowls stand outside it.
func tuck_of(z: float) -> float:
	var zc := z_corner()
	return float(P["tuck"]) * R * smoothstep(0.0, .5 * zc, z) * (1.0 - smoothstep(.9 * zc, 1.5 * zc, z))

## Jaw weight of the cheek web: .5 on the closed lip line, the head above, the jaw below.
func web_of(z: float) -> float:
	var zc := z_corner()
	return smoothstep(0.0, .4 * zc, z) * (1.0 - smoothstep(.85 * zc, 1.2 * zc, z))

func w_web(y: float, z: float) -> float:
	return clampf(.5 - (y - yl(z)) / (.36 * R), 0.0, 1.0)

## The closed corner's margin weight: from the head ring's own (col 7) to half the jaw at the corner.
func wm_fused(z: float) -> float:
	return lerpf(col_w(7) * jaw_a(z), .5, smoothstep(0.0, .5 * z_corner(), z))

## Bone lines inside the skin.
func x_alv_up(z: float) -> float:
	return maxf(minf((tab(P["BW"], u_of(z)) - .03) * L, w_up(z) - .06 * k), .02 * k)

func x_alv_lo(z: float) -> float:
	return maxf(minf(tab(P["MW"], clampf(um_of(z), 0.0, 1.0)) * L - .024 * L, w_lo(z) - .07 * k), .018 * k)

func lip_h_up(z: float) -> float:
	return tab(P["LHU"], u_of(z)) * L

func lip_h_lo() -> float:
	return float(P["LHL"]) * L

func y_palate(z: float) -> float:
	return yl(z) + tab(P["PP"], u_of(z)) * L

func y_floor(z: float) -> float:
	return yl(z) - lip_h_lo() - .03 * k

## Weight of the jaw bone at a point of the lower head: 0 behind the ramus, 1 over the chin (the cheek stretches in between).
func jaw_a(z: float) -> float:
	var r: Array = P.get("web_back", [.58, .28])   # a short round neck (Rondo) needs a longer stretch, or the cheek folds in one crease
	return smoothstep(-float(r[0]) * k, -float(r[1]) * k, z)

## Column weight by height over the lip line: the lower head follows the jaw, the cheek between the lip line and the cheekbone blends.
func col_w(j: int) -> float:
	return 1.0 - smoothstep(y7 - .05 * k, y7 + .36 * k, base_y[j])

# ================================================================ BONE (construction geometry, never drawn)
## A construction number a debug sweep may override with the environment (V3_COR, ...); the default is the look's value.
func _tune(key: String) -> float:
	var e := OS.get_environment("V3_" + key.to_upper())
	return float(P[key]) if e == "" else float(e)

func bone_mandible(sections := 16) -> CreatureGeo:
	var g := CreatureGeo.new()
	var cor_h := _tune("cor") * Lm       # coronoid tip above the tooth row (hyena .414, horse .408)
	var con_h := _tune("con") * Lm
	var zrow_end := zm0 - .60 * Lm       # the last cheek tooth ends about here; the ramus rises behind it
	var zc := hinge.z
	var span := zrow_end - zc
	for i in sections + 1:
		var f := float(i) / sections
		var z := zm0 - f * (zm0 - zc + _tune("ext") * Lm)
		var w := tab(P["MW"], clampf(um_of(z), 0.0, 1.0)) * L
		var dep := mand_depth(z)
		var top := 0.0
		var back := clampf((zrow_end - z) / span, 0.0, 1.0)
		var beyond := clampf((zc - z) / maxf(_tune("ext") * Lm, .001), 0.0, 1.0)
		w += _tune("flr") * Lm * pow(back, 1.3)
		dep *= 1.0 - .30 * smoothstep(0.0, 1.0, back) - _tune("dep") * smoothstep(.10, .9, back)
		dep += _tune("gon") * Lm * smoothstep(.8, 1.0, back)   # the angular process: the lower back corner of the ramus
		dep += _tune("gon_back") * Lm * smoothstep(0.0, 1.0, beyond)
		if z < zrow_end:
			var s := clampf((zrow_end - z) / span, 0.0, 1.0)
			var cor := cor_h * exp(-pow((s - .55) / _tune("sig"), 2.0)) if s > 0.0 else 0.0
			var con := con_h * exp(-pow((s - 1.0) / .10, 2.0))
			top = maxf(maxf(cor, con), .06 * Lm * smoothstep(0.0, .3, s))
			# behind the condyle the bone is only the angular process: the top falls to it, so the posterior border slopes back and down
			# from the condyle to the gonion (a carnivore's ramus leans back: hyena 72 deg)
			top = lerpf(top, top * (1.0 - _tune("fall")), smoothstep(0.0, 1.0, beyond))
		var y_top := yl(z) + top
		var y_bot := yl(z) - dep
		var pts := [Vector3(0, y_top, z), Vector3(w * .55, y_top, z), Vector3(w, lerpf(y_top, y_bot, .35), z), Vector3(w * .7, y_bot, z), Vector3(0, y_bot, z), Vector3(-w * .7, y_bot, z), Vector3(-w, lerpf(y_top, y_bot, .35), z), Vector3(-w * .55, y_top, z)]
		for p in pts:
			g.pos.append(p)
	var n := 8
	for i in sections:
		for j in n:
			var a := i * n + j
			var b := i * n + (j + 1) % n
			g.idx.append_array([a, a + n, b, b, a + n, b + n])
	g.nrm.resize(g.pos.size())
	return g.compute_vertex_normals()

func bone_cranium(sections := 16) -> CreatureGeo:
	var g := CreatureGeo.new()
	for i in sections + 1:
		var u := float(i) / sections
		var z := zn - u * L
		var w := tab(P["BW"], u) * L
		var top := tab(P["HT"], u) * L
		var pal := tab(P["PP"], u) * L
		var y0 := yl(z) + lip_h_up(z)
		var pts := [Vector3(0, yl(z) + top, z), Vector3(w * .75, yl(z) + top * .85, z), Vector3(w, yl(z) + top * .4, z), Vector3(w * .75, y0, z), Vector3(0, yl(z) + pal, z), Vector3(-w * .75, y0, z), Vector3(-w, yl(z) + top * .4, z), Vector3(-w * .75, yl(z) + top * .85, z)]
		for p in pts:
			g.pos.append(p)
	var n := 8
	for i in sections:
		for j in n:
			var a := i * n + j
			var b := i * n + (j + 1) % n
			g.idx.append_array([a, a + n, b, b, a + n, b + n])
	g.nrm.resize(g.pos.size())
	return g.compute_vertex_normals()

# ================================================================ the section loops (one station of each jaw)
## Station z -> {"up_out": 15 points, "lo_out": 9, "up_in": 9, "lo_in": 9}: H coordinates. Outer arcs follow the head ring's own column
## pattern (so the first station IS the head's last ring), scaled to the hull, with whisker pads and flews; the inner arcs are a rolled lip
## and the bone offsets (gum, palate, floor).
const UP_COLS := [15, 16, 17, 18, 19, 20, 21, 0, 1, 2, 3, 4, 5, 6, 7]
const LO_COLS := [7, 8, 9, 10, 11, 12, 13, 14, 15]
const CH := 11   ## lining chain length: margin, roll, 7 inner, roll, margin

## x of the skin between two outline points at height y (clamped to the segment).
func _skin_x(a: Vector3, b: Vector3, y: float) -> float:
	return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0)) if absf(b.y - a.y) > 1e-5 else minf(a.x, b.x)

func station(z: float, open_: float, roll_: float) -> Dictionary:
	var ylz := yl(z)
	var wu := w_up(z)
	var wl := w_lo(z)
	var ht := h_top(z)
	var dc := d_chin(z)
	var su := wu / x7
	var hu := ht / (top0 - y7)
	var sl := wl / x7
	var hl := dc / (y7 - bot0)
	var fz := fused_of(z) if z > 0.0 else 1.0
	# the upper lip closes a little over the lower one (the seam hides under it and reads as a soft crease, not a drawn stroke)
	var t_lip := .026 * k * float(P.get("lip_t", 1.0))
	# the skin of each jaw ends half a lip short of the lip line; the lip itself is a rounded bead in front of it (the lining's first strip), and
	# the two beads touch on the line
	var bead := minf(LIP_H * t_lip, .02 * k)
	var gap := bead * roll_
	var pad := pad_of(z)
	var flew := flew_of(z) * (1.0 - fz)
	var up_out := []
	for j in UP_COLS:
		var x: float = base_x[j] * su
		var h: float = (base_y[j] - y7) / (top0 - y7)    # 0 at the margin .. 1 at the top
		var y: float = ylz + gap + (base_y[j] - y7) * hu
		# whisker pad / muzzle side: a bulge low on the side of the upper jaw, strongest a little above the margin
		var lw := exp(-pow((h - .16) / .2, 2.0))
		x += signf(x) * pad * lw
		# flews: the lip margin and the band just above it hang down, outside the lower lip
		y -= flew * pow(1.0 - smoothstep(0.0, .3, h), 2.0)
		up_out.append(Vector3(x, y, z))
	var lo_out := []
	for j in LO_COLS:
		var h: float = (y7 - base_y[j]) / (y7 - bot0)    # 0 at the margin .. 1 under the chin
		var x: float = base_x[j] * sl
		# the lower lip: a full rounded jaw, the chin a little flattened underneath
		x *= 1.0 + .10 * exp(-pow((h - .35) / .25, 2.0)) * smoothstep(.1 * zn, .5 * zn, z)
		lo_out.append(Vector3(x, ylz - gap + (base_y[j] - y7) * hl, z))
	if z > 0.0 and fz > 0.0:
		# behind the corner the two margins are ONE closed lip line, sunk into a crease
		var tk := tuck_of(z)
		for pr in [[14, 0, 13, 1], [0, 8, 1, 7]]:
			var a: Vector3 = up_out[pr[0]]
			var b: Vector3 = lo_out[pr[1]]
			var mm := (a + b) * .5
			mm.x -= signf(mm.x) * tk
			up_out[pr[0]] = a.lerp(mm, fz)
			lo_out[pr[1]] = b.lerp(mm, fz)
			var a2: Vector3 = up_out[pr[2]]
			var b2: Vector3 = lo_out[pr[3]]
			up_out[pr[2]] = Vector3(a2.x - signf(a2.x) * tk * .35 * fz, a2.y, a2.z)
			lo_out[pr[3]] = Vector3(b2.x - signf(b2.x) * tk * .35 * fz, b2.y, b2.z)
	# at the tip the lower lip stands a little behind the upper one, so the closed mouth shows its line across the front too (no underbite)
	var back := float(P.get("chin_back", CHIN_BACK)) * k * smoothstep(.72 * zn, .97 * zn, z)
	for q in lo_out.size():
		lo_out[q] = (lo_out[q] as Vector3) - Vector3(0, 0, back)
	var mR: Vector3 = up_out[up_out.size() - 1]
	var mL: Vector3 = up_out[0]
	var lR: Vector3 = lo_out[0]
	var lL: Vector3 = lo_out[lo_out.size() - 1]
	var xa := x_alv_up(z)
	var lh := lip_h_up(z)
	var yp := y_palate(z)
	var wallx := maxf(xa - .04 * k, .012 * k)
	# upper chain from the +x margin: roll (the rounded lip edge), inner lip face, gum ridge, gum wall, palate centre, mirrored
	# behind the corner the cheek is thick (masseter): the inner cheek wall sits near the tooth row, deep inside the skin
	var xin_u := lerpf(mR.x - t_lip, minf(mR.x - t_lip, xa + .03 * k), fz)
	var xin_l := lerpf(lR.x - t_lip, minf(lR.x - t_lip, x_alv_lo(z) + .03 * k), fz)
	# tall lips (ape) reach where the skin has already narrowed: the inner face stays inside the skin at its own height
	xin_u = minf(xin_u, _skin_x(up_out[14], up_out[13], ylz + .5 * lh) - .5 * t_lip)
	xin_l = minf(xin_l, _skin_x(lo_out[0], lo_out[1], ylz - .5 * lip_h_lo()) - .5 * t_lip)
	var up_raw := [
		mR + Vector3(t_lip * LIP_OUT, -bead, 0), Vector3(xin_u, ylz + .5 * lh, z), Vector3(xa, ylz + lh, z), Vector3(wallx, lerpf(ylz + lh, yp, .8), z),
		Vector3(0, yp, z),
		Vector3(-wallx, lerpf(ylz + lh, yp, .8), z), Vector3(-xa, ylz + lh, z), Vector3(-xin_u, ylz + .5 * lh, z), mL + Vector3(-t_lip * LIP_OUT, -bead, 0)]
	var xl := x_alv_lo(z)
	var lhl := lip_h_lo()
	var yf := y_floor(z)
	var lw := maxf(xl - .035 * k, .012 * k)
	# where an upper canine, tusk or cone passes outside the lower lip, the lower bead stays inside
	var lo_o := LIP_OUT
	if "canine" in P["window"] or "tusk" in P["window"]:
		lo_o = lerpf(LIP_OUT, -.5, exp(-pow((z - canine_z - .01 * k) / (.12 * k), 2.0)))
	elif "cone" in P["window"]:
		lo_o = -.1
	var lo_raw := [
		lL + Vector3(-t_lip * lo_o, bead, 0), Vector3(-xin_l, ylz - .5 * lhl, z - back), Vector3(-xl, ylz - lhl, z - back), Vector3(-lw, lerpf(ylz - lhl, yf, .8), z - back),
		Vector3(0, yf, z - back),
		Vector3(lw, lerpf(ylz - lhl, yf, .8), z - back), Vector3(xl, ylz - lhl, z - back), Vector3(xin_l, ylz - .5 * lhl, z - back), lR + Vector3(t_lip * lo_o, bead, 0)]
	var up_in := []
	var lo_in := []
	var mid_u := (mR + mL) * .5 + Vector3(0, float(P.get("philtrum", 0.0)) * R, -.4 * float(P.get("philtrum", 0.0)) * R) * (1.0 - open_)
	var mid_l := (lR + lL) * .5
	var ends_u := [mR, mR, mR, mR, mid_u, mL, mL, mL, mL]
	var ends_l := [lL, lL, lL, lL, mid_l, lR, lR, lR, lR]
	for q in 9:
		var o := roll_ if (q == 0 or q == 8) else open_
		up_in.append((ends_u[q] as Vector3).lerp(up_raw[q], o))
		lo_in.append((ends_l[q] as Vector3).lerp(lo_raw[q], o))
	return {"up_out": up_out, "lo_out": lo_out, "up_in": up_in, "lo_in": lo_in}

# ================================================================ the weld (called by Creature._weld_mouth, once the skeleton exists)
var c: Creature
var O := Vector3.ZERO
var Hb := Basis.IDENTITY
var last := 0
var stations: Array = []
var lining: CreatureGeo
var lin_bones := PackedInt32Array()
var lin_weights := PackedFloat32Array()
var report := {}
var grown := false

## Head space (x side, y up, z toward the nose; origin the join) to body space. `bend`: a neck that ends steeply (Atalaya) meets a skull that lies
## near level: the first zb of the head turns forward along an arc, everything in front of it is rigid in the turned frame (Of, Hf).
var bend := 0.0
var zb := 0.0
var Of := Vector3.ZERO
var Hf := Basis.IDENTITY

func hb(p: Vector3) -> Vector3:
	if bend <= 0.0 or p.z <= 0.0:
		return O + Hb * p
	if p.z >= zb:
		return Of + Hf * p
	var th := bend * p.z / zb
	var rho := zb / bend
	return O + Hb.z * rho * sin(th) - Hb.y * rho * (1.0 - cos(th)) + Hb.x * p.x + (Hb.y * cos(th) + Hb.z * sin(th)) * p.y

## The face axis points `pitch` radians below the horizon (looks that set it), whatever the neck does.
func _set_bend() -> void:
	bend = 0.0
	Of = O
	Hf = Hb
	if not P.has("pitch"):
		return
	var up_now := asin(clampf(Hb.z.y, -1.0, 1.0))
	bend = maxf(0.0, up_now + float(P["pitch"]))
	if bend < .05:
		bend = 0.0
		return
	zb = float(P["bend_len"]) * zn
	Hf = Basis(Hb.x, Hb.y * cos(bend) + Hb.z * sin(bend), Hb.z * cos(bend) - Hb.y * sin(bend))
	var rho := zb / bend
	Of = O + Hb.z * rho * sin(bend) - Hb.y * rho * (1.0 - cos(bend)) - Hf.z * zb

## Where a look puts the eyes itself (P.eye = {z, h}, fractions as in _skin_frame): an anchor like Creature.anchor, or {} (the genes' own place).
func eye_anchor(side: float) -> Dictionary:
	var at: Dictionary = P.get("eye", {})
	if OS.get_environment("V3_EYE") != "":   # debug only: "z,h" shows a proposal without changing the look
		var e := OS.get_environment("V3_EYE").split(",")
		at = {"z": float(e[0]), "h": float(e[1])}
	if at.is_empty():
		return {}
	var fr := _skin_frame(zn * float(at["z"]), float(at["h"]))
	var m := Vector3(side, 1, 1)
	return {"p": hb((fr[0] as Vector3) * m), "n": Hf * ((fr[1] as Vector3) * m).normalized(), "t": Hf.z, "u": Hf.y}

func nsta() -> int:
	return 6 if tier_low else 12

func z_of(kk: int, m: int) -> float:
	return zn * (.25 * (1.0 - cos(PI * float(kk) / m)) + .5 * float(kk) / m) * (1.0 - .03)

## How open the inner arcs are: open at the mouth corner (the throat behind it), closed onto the lip chord at the front cap.
func open_of(z: float) -> float:
	return 1.0 - smoothstep(zn * .97 - .07 * k, zn * .97, z)

func roll_of(z: float) -> float:
	return (1.0 - fused_of(z)) * open_of(z)

func body_vert(p_h: Vector3, uvv: Vector2, uv2v: Vector2, dd: float, jaw_w: float) -> int:
	var geo := c._body_geo
	var p := hb(p_h)
	var vi := geo.pos.size()
	geo.pos.append(p)
	geo.nrm.append(Vector3.UP)
	geo.uv.append(uvv)
	geo.uv2.append(uv2v)
	geo.skin.append_array([p.x, p.y, p.z, dd])
	c._body_bones.append_array([c.head_bone, c.jaw_bone, 0, 0])
	c._body_weights.append_array([1.0 - jaw_w, jaw_w, 0.0, 0.0])
	return vi

func lin_vert(p_h: Vector3, uvv: Vector2, jaw_w: float) -> int:
	var vi := lining.pos.size()
	lining.pos.append(hb(p_h))
	lining.nrm.append(Vector3.UP)
	lining.uv.append(uvv)
	lin_bones.append_array([c.head_bone, c.jaw_bone, 0, 0])
	lin_weights.append_array([1.0 - jaw_w, jaw_w, 0.0, 0.0])
	return vi

func tri_out(geo: CreatureGeo, a: int, b: int, c2: int, want: Vector3) -> void:
	var n := (geo.pos[c2] - geo.pos[b]).cross(geo.pos[a] - geo.pos[b])
	if n.dot(want) >= 0.0:
		geo.idx.append_array([a, b, c2])
	else:
		geo.idx.append_array([a, c2, b])

## Reads the head's last ring and fits the landmark plan to it (called by the skeleton builder for the hinge, and again by the weld).
func setup(creature: Creature) -> void:
	c = creature
	tier_low = low
	set_look(v3_look(c.bio))
	last = Creature.NC + Creature.NSP - 1
	var fr: Dictionary = c.frames[last]
	O = c.rest[last]
	Hb = Basis(fr["s"], fr["u"], fr["t"])
	_read_outline()
	fx = Fauces.new(maker)
	fx.L = Looks.params(Fauces.look_override if Fauces.look_override != "" else str(c.bio.get("mouth", "starter")))

func _read_outline() -> void:
	var fr: Dictionary = c.frames[last]
	var outline := []
	for j in RN:
		var q: Vector3 = c._body_geo.pos[last * RN + j] - O
		outline.append(Vector3(q.dot(fr["s"]), q.dot(fr["u"]), q.dot(fr["t"])))
	plan(float(c.rad[last]), outline)
	_set_bend()

## The jaw bone's global rest transform (body space): the condyle, axes of the head ring. The hinge is planned on the GROWN outline, so the
## skeleton builder grows the head first (idempotent: the weld does not grow it twice).
func hinge_transform() -> Transform3D:
	return Transform3D(Hf, hb(hinge))

## The head grows to the skull (owner A251.1): the last rings widen low on the sides (jowls over the masseter) and deepen underneath (the
## mandible's depth), fading out toward the neck. Upper columns (eyes, horns, ears) do not move.
func grow_head() -> void:
	var fr: Dictionary = c.frames[last]
	var geo := c._body_geo
	var jowl := float(P["jowl"])
	var deep := float(P["deep"])
	var n_r := 5
	var mx := {"w": 0.0, "d": 0.0}
	var y_mid := y7
	# Eyes, horns, ears and crests mount on this skin (Creature._project_skin): growth fades to zero around each mount point, so they do not
	# move (eye/horn displacement 0 vs main); the skin around them still grows, which reads as an orbit / a horn base.
	var keep := _mount_points()
	for i in range(last - n_r, last + 1):
		var ramp := smoothstep(0.0, 1.0, float(i - (last - n_r)) / n_r)
		for j in RN:
			var vi := i * RN + j
			var q: Vector3 = geo.pos[vi] - c.rest[i]
			var x := q.dot(fr["s"])
			var y := q.dot(fr["u"])
			var zz := q.dot(fr["t"])
			# lateral: strongest a little below the lip line, nothing above the cheekbone or under the chin midline
			var hw := exp(-pow((y - (y_mid - .08 * k)) / (.26 * k), 2.0))
			var fxw := 1.0 + jowl * ramp * hw
			var fyd := 1.0
			if y < y_mid:
				fyd = 1.0 + deep * ramp * smoothstep(y_mid, bot0, y)
			# cheekbones (zygomatic arches, hyena): width at eye level; a sagittal crest: a midline ridge on top, highest a few rings back
			fxw += float(P.get("zyg", 0.0)) * ramp * exp(-pow((y - (y_mid + .14 * k)) / (.13 * k), 2.0))
			var nx := x * fxw
			var ny := y_mid + (y - y_mid) * fyd if y < y_mid else y
			if y > 0.0 and float(P.get("crest", 0.0)) > 0.0:
				var along := exp(-pow(float(i - (last - 3)) / 2.2, 2.0))
				ny += float(P["crest"]) * R * along * exp(-pow(x / (.09 * k), 2.0)) * smoothstep(0.0, top0, y)
			var np: Vector3 = c.rest[i] + fr["s"] * nx + fr["u"] * ny + fr["t"] * zz
			var hold := 1.0
			for kp in keep:
				hold = minf(hold, smoothstep(float(kp[1]) * .55, float(kp[1]) * 1.25, (geo.pos[vi] as Vector3).distance_to(kp[0])))
			np = (geo.pos[vi] as Vector3).lerp(np, hold)
			mx["w"] = maxf(mx["w"], fxw - 1.0)
			mx["d"] = maxf(mx["d"], fyd - 1.0)
			geo.pos[vi] = np
			geo.skin[vi * 4] = geo.pos[vi].x
			geo.skin[vi * 4 + 1] = geo.pos[vi].y
			geo.skin[vi * 4 + 2] = geo.pos[vi].z
	report["grow_ring_width_max"] = mx["w"]
	report["grow_ring_depth_max"] = mx["d"]

## Body-space mount points of the parts that sit on the head skin (both sides), with a hold radius.
func _mount_points() -> Array:
	var out := []
	var plist: Array = c.genome.get("parts", [])
	for p in plist:
		var ty := str(p["type"])
		if ty in ["fauces", "romo", "jaw_nipper", "pico"] or c.maker.is_leg(ty):
			continue
		var t := float(p["t"])
		if t < float(last - 7) / (Creature.NS - 1):
			continue
		for sg in [1.0, -1.0]:
			var a: Dictionary = c.anchor(t, float(p["ang"]) * sg)
			out.append([a["p"], .42 * R * clampf(float(p.get("size", 1.0)), .6, 1.6)])
	return out

func prepare(creature: Creature) -> void:
	setup(creature)
	if not bool(c.get_meta("v3_grown", false)):
		grow_head()
		c.set_meta("v3_grown", true)
	_read_outline()

func weld(creature: Creature, g: Node3D, xf: Transform3D) -> void:
	prepare(creature)
	var fr: Dictionary = c.frames[last]
	var geo := c._body_geo
	report.merge({"look": look, "R": R, "L": L, "zn": zn, "Lm": Lm})
	# --- jaw weights of the head rings behind the join (the cheek stretches over them)
	for i in range(last - 8, last + 1):
		var z_i: float = ((c.rest[i] as Vector3) - O).dot(fr["t"])
		var a := jaw_a(z_i)
		if a <= 0.001:
			continue
		for j in RN:
			var w := a * col_w(j)
			if w <= 0.0:
				continue
			var vi := i * RN + j
			for slot in 2:
				c._body_weights[vi * 4 + slot] *= (1.0 - w)
			c._body_bones[vi * 4 + 2] = c.jaw_bone
			c._body_weights[vi * 4 + 2] = w
	# --- the old cap is gone: its triangles are dropped (the head's last ring is the join)
	var keep := PackedInt32Array()
	var cap_from := (last + 1) * RN
	var dropped := 0
	for q in range(0, geo.idx.size(), 3):
		if geo.idx[q] >= cap_from or geo.idx[q + 1] >= cap_from or geo.idx[q + 2] >= cap_from:
			dropped += 1
			continue
		keep.append_array([geo.idx[q], geo.idx[q + 1], geo.idx[q + 2]])
	geo.idx = keep
	report["cap_tris_dropped"] = dropped
	var body_tris_before := geo.idx.size() / 3
	# --- stations
	var m := nsta()
	lining = CreatureGeo.new()
	lin_bones = PackedInt32Array()
	lin_weights = PackedFloat32Array()
	stations = []
	var arc65: float = (geo.uv[last * RN] as Vector2).x
	# UV2.y drives the exoskeleton's joint rings (skin_common.gdshaderinc). The snout starts at the head's own value and settles on a plate, not on
	# a joint: a jump at the join drew a pale ring round the Reptante's head.
	var t_ring: float = (geo.uv2[last * RN] as Vector2).y
	var segs = mats.skin.get_shader_parameter("seg_rings")
	var seg_n: float = float(segs) if segs != null and float(segs) > 0.0 else 9.0   # 9: the shader's own default
	var t_plate := roundf(t_ring * seg_n) / seg_n
	var first_body_new := geo.pos.size()
	var su_up := [0.0, .05, .1, .2, .3, .42, .3, .2, .1, .05, 0.0]
	for kk in range(0, m + 1):
		var z := 0.0 if kk == 0 else z_of(kk, m)
		var st := station(z, open_of(z), 0.0 if kk == 0 else roll_of(z))
		var s_up: Array = st["up_out"]
		var s_lo: Array = st["lo_out"]
		var cj := {}
		var acc := 0.0
		var prev: Vector3 = s_up[7]
		cj[0] = 0.0
		for j in range(1, 8):
			var pnt: Vector3 = s_up[7 + j]
			acc += pnt.distance_to(prev)
			prev = pnt
			cj[j] = acc
		for q in range(1, 5):
			var pnt: Vector3 = s_lo[q]
			acc += pnt.distance_to(prev)
			prev = pnt
			cj[7 + q] = acc
		var r_eff := acc / PI
		var path := z
		var t_z := lerpf(t_ring, t_plate, smoothstep(0.0, .5 * zn, z))
		var up_ids := PackedInt32Array()
		var lo_ids := PackedInt32Array()
		var web := web_of(z)
		var fz := fused_of(z)
		var wm_f := wm_fused(z)
		var wm_up := lerpf(lerpf(col_w(7) * jaw_a(z) * (1.0 - smoothstep(0.0, .9 * z_corner(), z)), w_web((s_up[14] as Vector3).y, z), web), wm_f, fz)
		var wm_lo := lerpf(lerpf(jaw_a(z), w_web((s_lo[0] as Vector3).y, z), web), wm_f, fz)
		# UV2.x scales the skin shader's muscle and shell swelling. The lip margins get 0: the lining does not swell, and the two would part.
		for i in UP_COLS.size():
			var j: int = UP_COLS[i]
			if kk == 0:
				up_ids.append(last * RN + j)
			else:
				var jm := j if j <= 11 else RN - j
				var cv := float(cj.get(jm, cj[7]))
				var w := lerpf(col_w(j) * jaw_a(z) * (1.0 - smoothstep(0.0, .9 * z_corner(), z)), w_web((s_up[i] as Vector3).y, z), web)
				if i == 0 or i == 14:
					w = wm_up
				up_ids.append(body_vert(s_up[i], Vector2(arc65 + path, cv), Vector2(0.0 if i == 0 or i == 14 else r_eff, t_z), cos(TAU * float(j) / RN), w))
		for i in LO_COLS.size():
			var j: int = LO_COLS[i]
			if kk == 0:
				lo_ids.append(last * RN + j)
			else:
				var jm := j if j <= 11 else RN - j
				var cv := float(cj.get(jm, cj[11]))
				var w := lerpf(jaw_a(z), w_web((s_lo[i] as Vector3).y, z), web)
				if i == 0 or i == 8:
					w = wm_lo
				lo_ids.append(body_vert(s_lo[i], Vector2(arc65 + path, cv), Vector2(0.0 if i == 0 or i == 8 else r_eff, t_z), cos(TAU * float(j) / RN), w))
		# lining chains (margin, roll, 7 inner points, roll, margin): the upper chain's inner points stay with the head, its margin follows
		# the skin; the lower chain follows the jaw
		var lin_up := PackedInt32Array()
		var lin_lo := PackedInt32Array()
		var dep := 1.0 - smoothstep(0.0, .3 * k, z)
		var chain_u := [s_up[14]]
		chain_u.append_array(st["up_in"])
		chain_u.append(s_up[0])
		var chain_l := [s_lo[8]]
		chain_l.append_array(st["lo_in"])
		chain_l.append(s_lo[0])
		var wj_l := wm_lo
		if kk == 0:
			wj_l = col_w(7) * jaw_a(z)
			wm_up = wj_l
		for i in CH:
			var uvx := float(su_up[i])
			if i >= 2 and i <= 8:
				uvx = lerpf(uvx, .6, dep * .6)
			# behind the corner the inner cheek follows the web, fading toward the gum (it must stay inside the stretched cheek)
			var near: float = [1.0, 1.0, .75, .4, 0.0, 0.0, 0.0, .4, .75, 1.0, 1.0][i]
			var fzk := 1.0 if kk == 0 else fz
			var wu := wm_up if (i <= 1 or i >= 9) else lerpf(0.0, wm_up, fzk * near)
			lin_up.append(lin_vert(chain_u[i], Vector2(uvx, z), wu))
			var wl := wj_l if (i <= 1 or i >= 9) else lerpf(jaw_a(z), wj_l, fzk * near)
			lin_lo.append(lin_vert(chain_l[i], Vector2(uvx, z), wl))
		stations.append({"z": z, "up": up_ids, "lo": lo_ids, "lin_up": lin_up, "lin_lo": lin_lo, "st": st})
	# --- triangles
	for kk in range(0, m):
		var a: Dictionary = stations[kk]
		var b: Dictionary = stations[kk + 1]
		for p in 14:
			_quad(geo, a["up"][p], a["up"][p + 1], b["up"][p], b["up"][p + 1])
		for p in 8:
			_quad(geo, a["lo"][p], a["lo"][p + 1], b["lo"][p], b["lo"][p + 1])
		for p in CH - 1:
			_quad(lining, a["lin_up"][p], a["lin_up"][p + 1], b["lin_up"][p], b["lin_up"][p + 1])
			_quad(lining, a["lin_lo"][p], a["lin_lo"][p + 1], b["lin_lo"][p], b["lin_lo"][p + 1])
	# --- the throat: behind the mouth corner the cavity tapers into the head (upper half with the head, lower half with the jaw)
	_throat(stations[0])
	# --- the front: outer cap (skin) and inner cap (cavity wall) of each jaw meet along the lip chord
	var fz := zn * .97
	var e: Dictionary = stations[m]
	for upper in [true, false]:
		var ids: PackedInt32Array = e["up"] if upper else e["lo"]
		var cen := Vector3.ZERO
		for id in ids:
			cen += geo.pos[id]
		cen /= ids.size()
		var jw := 0.0 if upper else jaw_a(fz)
		var cv := body_vert(Vector3.ZERO, Vector2.ZERO, Vector2(.1, 1.0), 0.0, jw)
		geo.pos[cv] = cen + Hf * Vector3(0, 0, (.05 if upper else .015) * k)
		_sync_skin(geo, cv)
		geo.uv[cv] = geo.uv[ids[ids.size() / 2]]
		geo.uv2[cv] = geo.uv2[ids[ids.size() / 2]]
		var mv := body_vert(Vector3.ZERO, Vector2.ZERO, Vector2(.1, 1.0), 0.0, jw)
		var i_last := ids[ids.size() - 1]
		var i_first := ids[0]
		# the lip chord's midpoint is the lining's collapsed centre point (the same position: no T-junction); on the upper jaw it carries the
		# philtrum (station(): the front midline drawn up and in under the nose, the cat's inverted Y)
		geo.pos[mv] = hb((e["st"]["up_in"] if upper else e["st"]["lo_in"])[4])
		_sync_skin(geo, mv)
		geo.uv[mv] = (geo.uv[i_last] + geo.uv[i_first]) * .5
		geo.uv2[mv] = geo.uv2[i_first]
		for p in ids.size() - 1:
			tri_out(geo, ids[p], ids[p + 1], cv, Hf * Vector3(0, 0, 1))
		tri_out(geo, i_last, mv, cv, Hf * Vector3(0, 0, 1))
		tri_out(geo, mv, i_first, cv, Hf * Vector3(0, 0, 1))
		# the lining needs no front cap: at the front station its chain has collapsed onto the lip chord, the same polyline the skin cap closes
	report["body_tris_added"] = geo.idx.size() / 3 - body_tris_before
	report["lining_tris"] = lining.idx.size() / 3
	_normals(geo, first_body_new)
	lining.compute_vertex_normals()
	# the lip is one surface rolling from the skin into the mouth: the lining's margin takes the skin's normal and the roll blends half way,
	# so the lip edge shades round instead of a hard crease (the pale outline of stage 1)
	for st_ in stations:
		for pr in [[st_["lin_up"], st_["up"], 0, 14, 1], [st_["lin_up"], st_["up"], CH - 1, 0, CH - 2], [st_["lin_lo"], st_["lo"], 0, 8, 1], [st_["lin_lo"], st_["lo"], CH - 1, 0, CH - 2]]:
			var lv: int = pr[0][pr[2]]
			var bn: Vector3 = geo.nrm[pr[1][pr[3]]]
			lining.nrm[lv] = bn
			var rv: int = pr[0][pr[4]]
			lining.nrm[rv] = ((lining.nrm[rv] as Vector3) + bn).normalized()
	report["stations"] = m
	# --- rebuild the body mesh and add the lining as a skinned mesh of the same skeleton
	var dbg := OS.get_environment("V3_DBG_TRIS")   # debug only: "new" keeps the snout's triangles, "old" the rest
	if dbg != "":
		var kp := PackedInt32Array()
		for q in range(0, geo.idx.size(), 3):
			var is_new := geo.idx[q] >= first_body_new or geo.idx[q + 1] >= first_body_new or geo.idx[q + 2] >= first_body_new
			if is_new == (dbg == "new"):
				kp.append_array([geo.idx[q], geo.idx[q + 1], geo.idx[q + 2]])
		geo.idx = kp
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geo.to_arrays(c._body_bones, c._body_weights), [], {}, CreatureGeo.SURFACE_FLAGS)
	c.body_mesh.mesh = mesh
	var lm := MeshInstance3D.new()
	lm.name = "MouthLining"
	var lmesh := ArrayMesh.new()
	lmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lining.to_arrays(lin_bones, lin_weights), [], {}, CreatureGeo.SURFACE_FLAGS)
	lm.mesh = lmesh
	lm.material_override = lining_material()
	c.skeleton.add_child(lm)
	lm.skeleton = NodePath("..")
	lm.skin = c.skeleton.create_skin_from_rest_transforms()
	lm.set_meta("v3_geo", lining)   # NOT "geo": a later pass rebuilds every mesh that carries "geo" from it, which would drop the bone weights
	g.set_meta("v3_lining", lm)
	g.set_meta("v3_report", report)

func _sync_skin(geo: CreatureGeo, v: int) -> void:
	geo.skin[v * 4] = geo.pos[v].x
	geo.skin[v * 4 + 1] = geo.pos[v].y
	geo.skin[v * 4 + 2] = geo.pos[v].z

## The throat tube from the cavity's back loop (station 0's inner chains, margins shared) into the head, ending in a dark cap.
func _throat(s0: Dictionary) -> void:
	var loop := []      # lining vertex ids at station 0, around the cavity
	var up: PackedInt32Array = s0["lin_up"]
	var lo: PackedInt32Array = s0["lin_lo"]
	for i in CH:
		loop.append(up[i])
	for i in range(1, CH - 1):
		loop.append(lo[i])
	var n := loop.size()
	var cen := Vector3.ZERO
	for id in loop:
		cen += lining.pos[id]
	cen /= n
	var cen_h: Vector3 = Hb.inverse() * (cen - O)
	var rings := [[-.08 * k, .62, .75], [-.17 * k, .42, .9], [-.25 * k, .26, 1.0]] if not tier_low else [[-.2 * k, .35, 1.0]]
	var prev := loop.duplicate()
	for rr in rings:
		var cur := []
		for q in n:
			var src: int = loop[q]
			var p_h: Vector3 = Hb.inverse() * (lining.pos[src] - O)
			var d := p_h - cen_h
			var np := cen_h + Vector3(d.x * float(rr[1]), d.y * float(rr[1]) * 1.1, 0) + Vector3(0, 0, float(rr[0]))
			var w := lin_weights[src * 4 + 1]
			cur.append(lin_vert(np, Vector2(float(rr[2]), 0.0), w))
		for q in n:
			var a: int = prev[q]
			var b: int = prev[(q + 1) % n]
			_quad(lining, b, a, cur[(q + 1) % n], cur[q])   # the tube runs backward: the winding is the stations' mirrored
		prev = cur
	var endv := lin_vert(cen_h + Vector3(0, 0, float(rings[rings.size() - 1][0]) - .05 * k), Vector2(1.0, 0.0), .5)
	for q in n:
		tri_out(lining, prev[q], prev[(q + 1) % n], endv, Hb * Vector3(0, 0, 1))

## A quad of a loft: the same template as the body tube (a = this ring, b = next column, c = next ring).
func _quad(geo: CreatureGeo, a: int, b: int, c2: int, d: int) -> void:
	var dup := func(p: int, q: int) -> bool:
		return geo.pos[p].distance_squared_to(geo.pos[q]) < 1e-10
	if dup.call(a, b):
		geo.idx.append_array([b, c2, d])
	elif dup.call(c2, d):
		geo.idx.append_array([a, c2, b])
	else:
		geo.idx.append_array([a, c2, b, b, c2, d])

## Normals of the appended vertices and of the join rings, from the surface itself.
func _normals(geo: CreatureGeo, first_new: int) -> void:
	var acc := {}
	var ring_lo := (last - 8) * RN
	for q in range(0, geo.idx.size(), 3):
		var ia := geo.idx[q]
		var ib := geo.idx[q + 1]
		var ic := geo.idx[q + 2]
		if ia < ring_lo and ib < ring_lo and ic < ring_lo:
			continue
		var fn := (geo.pos[ic] - geo.pos[ib]).cross(geo.pos[ia] - geo.pos[ib])
		for v in [ia, ib, ic]:
			acc[v] = (acc[v] if acc.has(v) else Vector3.ZERO) + fn
	for v in acc:
		var n: Vector3 = (acc[v] as Vector3)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		if v < first_new:
			var ring: int = v / RN
			var w := smoothstep(0.0, 1.0, float(ring - (last - 8)) / 2.0)
			geo.nrm[v] = (geo.nrm[v] as Vector3).lerp(n, w).normalized()
		else:
			geo.nrm[v] = n

## Lining: UV.x 0 lip edge (dark, wet) .. gum (pink) .. palate (ridged) .. throat (dark); UV.y = station z (palate ridges).
func lining_material() -> Material:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 c_skin : source_color; uniform vec3 c_lip : source_color; uniform vec3 c_gum : source_color; uniform vec3 c_pal : source_color; uniform vec3 c_throat : source_color;
uniform float ridge_f = 55.0; uniform float dbg = 0.0;
void fragment() {
	float u = UV.x;
	vec3 col = mix(c_skin, c_lip, smoothstep(.0, .05, u));
	col = mix(col, c_gum, smoothstep(.07, .2, u));
	float pal = smoothstep(.22, .32, u) * (1.0 - smoothstep(.55, .7, u));
	col = mix(col, c_pal, smoothstep(.2, .3, u));
	col *= 1.0 - .22 * pal * smoothstep(.2, .8, sin(UV.y * ridge_f));
	col = mix(col, c_throat, smoothstep(.55, .98, u));
	ALBEDO = col;
	if (dbg > .5) { ALBEDO = vec3(0.0, .3, 1.0); }
	ROUGHNESS = mix(.62, .5, smoothstep(.06, .2, u));
	SPECULAR = mix(.2, .3, smoothstep(.06, .2, u));
}"""
	var mt := ShaderMaterial.new()
	mt.shader = sh
	var skin_c: Color = (fx.skin_pal()[2] as Color).lerp(fx.skin_pal()[1], .35)
	mt.set_shader_parameter("c_skin", skin_c)
	# lips: the skin next to the mouth (between the belly and the flank colour), a little warmer and darker. Never the nose's near-black.
	var pal := fx.skin_pal()
	mt.set_shader_parameter("c_lip", (pal[2] as Color).lerp(pal[1], .4).lerp(Color("8a5148"), float(P.get("lip_pink", .22))).darkened(.08 + .5 * float(P.get("mouth_dark", 0.0))))
	if P.has("lip_line"):   # alpha-art A6: the closed line is one dark crease from the nose to the corner (the bead's pale edge showed in the front half only)
		var line := (pal[1] as Color).lerp(pal[0], .6).darkened(float(P["lip_line"]))
		mt.set_shader_parameter("c_skin", line)
		mt.set_shader_parameter("c_lip", line.lerp(Color("8a5148"), .25))
	mt.set_shader_parameter("c_gum", Color("9a5552").darkened(float(P.get("mouth_dark", 0.0))))
	mt.set_shader_parameter("c_pal", Color("b06a68").darkened(float(P.get("mouth_dark", 0.0))))
	mt.set_shader_parameter("c_throat", Color("2a0f13"))
	mt.set_shader_parameter("ridge_f", 55.0 / k)
	mt.set_shader_parameter("dbg", 1.0 if OS.get_environment("V3_DEBUG_COL") == "1" else 0.0)
	return mt

# ================================================================ the part root: jaw hook, teeth, tongue, nose
## Called by CreatureParts instead of Fauces.mouth. The skin is welded later (Creature._weld_mouth -> weld), when the skeleton exists.
func mouth(p: Dictionary, radius: float) -> Node3D:
	set_look(v3_look(mats.bio))
	var root := Node3D.new()
	var jaw: Node3D = maker._group(root, "jaw")
	root.set_meta("jaw", jaw)
	root.set_meta("look", look)
	root.set_meta("open", .62)
	root.set_meta("v3", true)
	root.set_meta("v3_craneo", self)
	jaw.set_meta("gape_max", float(P["gape"]))
	return root

## Tooth specs from the look's formula: kind (canine, incisor, premolar, carnassial, molar, grinder), seat (x for front teeth, z otherwise), crown
## length, radius. No two teeth are the same: a small fixed jitter per tooth (from the creature's seed and the tooth's place) and the formula's own
## grading (incisors grow toward the canine, cheek teeth by position).
func _jit(i: int, salt: int) -> float:
	var h := hash([int(mats.bio.get("seed", 0)) if mats != null else 0, i, salt])
	return float(h % 2001) / 1000.0 - 1.0

func tooth_specs() -> Dictionary:
	var out := {"up": [], "lo": []}
	var F: Dictionary = P["form"]
	var keep_low: Array = F.get("low", [])
	for jaw in ["up", "lo"]:
		var J: Dictionary = F[jaw]
		var lst := []
		var n := 0
		for s in [-1.0, 1.0]:
			var x := 0.0
			var prev_r := 0.0
			var inc: Array = J["inc"]
			for q in inc.size():
				var e: Array = inc[q]
				var rad := float(e[1]) * L * (1.0 + .06 * _jit(n, 1))
				x = rad * float(P.get("inc_x", 1.9)) if q == 0 else x + (prev_r + rad) * 1.1
				prev_r = rad
				# the low tier keeps only the outer incisor pair
				if not (low and q < inc.size() - 1):
					lst.append({"k": "incisor", "x": s * x, "len": float(e[0]) * L * (1.0 + .1 * _jit(n, 2)), "rad": rad, "j": _jit(n, 3)})
				n += 1
			var can: Array = J["can"]
			if not can.is_empty():
				lst.append({"k": str(can[3]) if can.size() > 3 else "canine", "side": s, "z": canine_z + float(can[2]) * L, "len": float(can[0]) * L, "rad": float(can[1]) * L, "j": _jit(n, 3)})
				n += 1
			# low tier: one cheek tooth of each kept kind per side, the biggest (the hyena keeps its bone-cracking P3)
			var biggest := {}
			for e in J["cheek"]:
				if float(e[1]) * float(e[2]) > float(biggest.get(str(e[0]), [0, 0, 0])[1]) * float(biggest.get(str(e[0]), [0, 0, 0])[2]):
					biggest[str(e[0])] = e
			for e in J["cheek"]:
				var kind := str(e[0])
				n += 1
				if low and (not kind in keep_low or biggest[kind] != e):
					continue
				lst.append({"k": kind, "side": s, "z": canine_z - float(e[3]) * L, "len": float(e[1]) * L * (1.0 + .1 * _jit(n, 2)), "rad": float(e[2]) * L * (1.0 + .05 * _jit(n, 4)), "j": _jit(n, 3)})
		out[jaw] = lst
	return out

## Everything rigid: upper teeth and the nose on the part root (rigid with the head); lower teeth and the tongue on the jaw.
func furnish(g: Node3D, xf: Transform3D) -> void:
	var inv := xf.affine_inverse()
	var jaw: Node3D = g.get_meta("jaw")
	var hinge_g: Vector3 = inv * hb(hinge)
	if jaw.get_parent() != g:   # CreatureParts wraps the part in an "inner" node with an offset: the jaw hangs from the part root
		jaw.get_parent().remove_child(jaw)
		g.add_child(jaw)
	jaw.transform = Transform3D(Basis.IDENTITY, hinge_g)
	jaw.set_meta("bone", c.jaw_bone)
	jaw.set_meta("skeleton", c.skeleton)
	var gb: Basis = inv.basis * Hf         # H -> part frame
	var specs := tooth_specs()
	var tri := 0
	for upper in [true, false]:
		var all := CreatureGeo.new()
		var meta := []
		var par: Node3D = g if upper else jaw
		var id := 0 if upper else 100
		for sp in (specs["up"] if upper else specs["lo"]):
			var z: float
			var x: float
			var kind := str(sp["k"])
			if sp.has("x"):
				x = float(sp["x"])
				var z0 := zn * .97 - .075 * k - float(P.get("inc_back", 0.0)) * L
				var w0 := minf(x_alv_up(z0), w_lo(z0) - .03 * k) if upper else x_alv_lo(z0) - float(sp["rad"]) * float(P.get("inc_in_lo", 0.0))
				if absf(x) > w0:
					x = signf(x) * w0
				z = _z_for_x(absf(x), upper) - (0.0 if upper else float(P.get("inc_back_lo", 0.0)) * L)
				if not upper and P.has("inc_back_lo"):
					x = signf(x) * minf(absf(x), x_alv_lo(z) - .004 * k)
			else:
				z = float(sp["z"])
				x = float(sp["side"]) * ((x_alv_up(z) + ((.046 if low else .055) * k if kind in ["canine", "tusk", "cone"] and kind in P["window"] else 0.0)) if upper else x_alv_lo(z) - ((.012 * k if low else (.007 * k if str(P["teeth"]) == "hyena" else (.006 * k if "canine" in P["window"] else .01 * k))) if kind == "canine" else 0.0))
			var seat := Vector3(x, (yl(z) + lip_h_up(z)) if upper else (yl(z) - lip_h_lo()), z)
			var dirn := -1.0 if upper else 1.0
			var splay := .06 if kind == "canine" else .02
			var jt := float(sp.get("j", 0.0)) if kind != "canine" else 0.0
			var axis := Vector3(signf(x) * splay * (1.0 if upper else -.5) + .03 * jt, dirn, .03 * jt).normalized()
			if kind == "incisor":
				axis = Vector3(.03 * jt, dirn, float(P.get("inc_lean", .15)) * (1.0 if upper else .15) + .04 * jt).normalized()
			var vis: float = float(sp["len"])
			var tg := tusk_geo(vis, float(sp["rad"]), signf(x)) if kind == "tusk" else tooth_geo(kind, vis, float(sp["rad"]), id)
			var yy := axis
			var zz := Vector3(0, 0, 1.0).slide(yy).normalized()
			var xx := yy.cross(zz)
			var bas := gb * Basis(xx, yy, zz)
			var pos_g: Vector3 = inv * hb(seat)
			var local := Transform3D(bas, pos_g - (jaw.position if not upper else Vector3.ZERO))
			var v0 := all.pos.size()
			var t0 := all.idx.size() / 3
			tg.apply_transform(local)
			all.append(tg)
			meta.append({"id": id, "kind": kind, "upper": upper, "v0": v0, "v1": all.pos.size(), "t0": t0, "t1": all.idx.size() / 3,
				"seat_h": seat, "visible_h": vis, "sink": SINK * k, "root": local.origin, "axis": local.basis.y.normalized()})
			id += 1
		var tm := piece(par, "Tooth_up" if upper else "Tooth_lo", all, _tooth_mat())
		tm.set_meta("tooth", true)
		tm.set_meta("teeth", meta)
		tm.set_meta("upper", upper)
		tri += all.idx.size() / 3
	report["teeth_tris"] = tri
	_tongue(jaw, inv)
	_build_nose(g, inv, gb)

func _tongue(jaw: Node3D, inv: Transform3D) -> void:
	var tong := CreatureGeo.new()
	var ns := 8 if not low else 4
	var sides := 10 if not low else 6
	var zt0 := -.2 * k
	var zt1 := zn * .7
	for i in ns:
		var f := float(i) / (ns - 1)
		var z := lerpf(zt0, zt1, f)
		var wt := maxf(x_alv_lo(maxf(z, 0.0)) - .03 * k, .03 * k) * (1.0 - .35 * pow(f, 2.5)) * (.45 + .55 * smoothstep(0.0, .35, f))
		var ht := (.085 * k) * (1.0 - .45 * f) * (.6 + .4 * smoothstep(0.0, .3, f))
		var cy := y_floor(maxf(z, 0.0)) + .004 * k + ht * .45 - .03 * k * (1.0 - smoothstep(0.0, .3, f))
		for j in sides:
			var a := TAU * j / sides
			var sx := cos(a)
			var sy := sin(a)
			# a rounded top with a faint median groove, a flatter underside
			var groove := .18 * ht * exp(-pow(sx / .25, 2.0)) if sy > 0.0 else 0.0
			tong.pos.append(Vector3(sx * wt, cy + sy * ht * (1.0 if sy > 0 else .45) - groove, z))
	for i in ns - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			tong.idx.append_array([a, a + sides, b, b, a + sides, b + sides])
	var c0 := tong.pos.size()
	tong.pos.append(Vector3(0, tong.pos[0].y - .01 * k, zt0 - .02 * k))
	var c1 := tong.pos.size()
	var tipc := Vector3.ZERO
	for j in sides:
		tipc += tong.pos[(ns - 1) * sides + j]
	tipc /= sides
	tong.pos.append(tipc + Vector3(0, 0, .045 * k))
	for j in sides:
		tong.idx.append_array([c0, (j + 1) % sides, j])
		tong.idx.append_array([c1, (ns - 1) * sides + j, (ns - 1) * sides + (j + 1) % sides])
	tong.nrm.resize(tong.pos.size())
	for i in tong.pos.size():
		tong.pos[i] = inv * hb(tong.pos[i]) - jaw.position
	var tmesh := piece(jaw, "Tongue", _orient_out(tong), CreatureMaterials.phys("b05a62", .36, .3))
	tmesh.set_meta("rigid_orient", true)

## One tooth, root at y = -sink inside the gum, crown to y = vis. Kinds: canine (stout recurved cone, oval), incisor (small peg/chisel),
## premolar (stout cone), carnassial (a shearing blade with two cusps), molar (a low block with a cusped top), tusk.
func tooth_geo(kind: String, vis: float, rad: float, seed_i: int) -> CreatureGeo:
	var sink := SINK * k
	var rings := 2 if low else 4
	var sides := 5 if low else 7
	var rx := 1.0
	var rz := 1.0
	var curve := 0.0
	var expo := .6
	var tip := .08
	match kind:
		"canine":
			rz = 1.2
			curve = .16
			expo = .62
			tip = .05
		"incisor":
			rx = 1.1
			rz = .75
			expo = .9
			tip = float(P.get("inc_tip", .45))
			rings = 1 if low else 2
			sides = 4 if low else 5
		"cone":
			rz = 1.1
			curve = .08
			expo = .75
			tip = .08
			rings = 1 if low else 3
			sides = 4 if low else 6
		"premolar":
			rz = 1.3
			expo = .7
			tip = .12
			rings = 1 if low else 2
			sides = 4 if low else 6
		"carnassial":
			rx = .5
			rz = 1.9
			expo = .8
			tip = .1
			rings = 1 if low else 2
			sides = 4 if low else 6
		"molar":
			rx = 1.0
			rz = 1.2
			expo = .25
			tip = .7
			rings = 1 if low else 2
			sides = 4 if low else 6
		"grinder":
			# a hypsodont cheek tooth (horse): a tall square block, its flat top crossed by enamel ridges
			rx = 1.0
			rz = 1.3
			expo = .12
			tip = .88
			rings = 1 if low else 2
			sides = 4
	var g := CreatureGeo.new()
	var n_r := rings + 1
	for i in n_r:
		# ring 0 is the root inside the gum, ring 1 the gum line, the rest the crown
		var y: float
		var w: float
		var t := 0.0
		if i == 0:
			y = -sink
			w = rad * .82
		else:
			t = float(i - 1) / (rings - 1) if rings > 1 else 1.0
			t = minf(t, 1.0)
			y = vis * t
			w = rad * (tip + (1.0 - tip) * pow(1.0 - t, expo))
			if i == 1:
				w = rad * 1.04   # a slight bulge at the gum line (the cingulum)
		var cz := -curve * vis * t * t
		for j in sides:
			var a := TAU * j / sides + (PI / sides if kind in ["molar", "incisor", "grinder"] else 0.0)
			var px := cos(a) * w * rx
			var pz := sin(a) * w * rz
			var py := y
			if kind == "carnassial" and i == n_r - 1:
				py -= vis * .35 * (1.0 - absf(sin(a)))   # two cusps front and back, a notch between
			if kind == "molar" and i == n_r - 1:
				py += vis * .22 * cos(a * 2.0)   # bunodont: four low rounded cusps (bear, pig)
			if kind == "grinder" and i == n_r - 1:
				py += vis * .08 * sin(a * 2.0)
			g.pos.append(Vector3(px, py, pz + cz))
			g.uv.append(Vector2(clampf(y / maxf(vis, .001), 0.0, 1.0), 0))
	for i in n_r - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			g.idx.append_array([a, a + sides, b, b, a + sides, b + sides])
	var end := (n_r - 1) * sides
	var apex := g.pos.size()
	var ah := 1.0 if kind in ["canine", "premolar", "cone"] else (.92 if kind == "carnassial" else (.9 if kind == "molar" else .97))
	g.pos.append(Vector3(0, vis * ah + (vis * .04 if kind == "canine" else 0.0), -curve * vis * 1.05))
	g.uv.append(Vector2(1, 0))
	for j in sides:
		g.idx.append_array([apex, end + (j + 1) % sides, end + j])
	# no bottom cap: the root end is buried in the gum
	g.nrm.resize(g.pos.size())
	g.compute_vertex_normals()
	var out := 0.0
	for q in g.pos.size():
		out += g.nrm[q].dot(Vector3(g.pos[q].x, 0, g.pos[q].z))
	if out < 0.0:
		g.flip_winding()
		g.compute_vertex_normals()
	return g

## An upper tusk (wart hog): straight down until it is clear of the lip, then an arc outward and up, then a straight rising tip. `ln` is the
## length of the rising tip; side = sign of x in H. Local frame: y along the axis (down), x points inward for side > 0 (see furnish).
func tusk_geo(ln: float, rad: float, side: float) -> CreatureGeo:
	var down := .085 * L
	var arc := .045 * L
	var last := 2.6
	var pts := [[Vector2(0, -SINK * k), 0.0, .9], [Vector2(0, 0), 0.0, 1.04], [Vector2(0, down), 0.0, 1.0]]
	var na := 2 if low else 5
	for i in range(1, na + 1):
		var th := last * i / na
		pts.append([Vector2(arc * (1.0 - cos(th)), down + arc * sin(th)), th, lerpf(1.0, .7, float(i) / na)])
	var g := CreatureGeo.new()
	var sides := 4 if low else 6
	for q in pts:
		var th: float = q[1]
		for j in sides:
			var a := TAU * j / sides
			var e := cos(a) * rad * float(q[2])
			g.pos.append(Vector3(-side * ((q[0] as Vector2).x + e * cos(th)), (q[0] as Vector2).y - e * sin(th), sin(a) * rad * float(q[2]) * 1.15))
			g.uv.append(Vector2(1, 0))
	for i in pts.size() - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			g.idx.append_array([a, a + sides, b, b, a + sides, b + sides])
	var tipp: Vector2 = pts[-1][0] + Vector2(sin(last), cos(last)) * ln
	var apex := g.pos.size()
	g.pos.append(Vector3(-side * tipp.x, tipp.y, 0))
	g.uv.append(Vector2(1, 0))
	for j in sides:
		g.idx.append_array([apex, (pts.size() - 1) * sides + (j + 1) % sides, (pts.size() - 1) * sides + j])
	g.nrm.resize(g.pos.size())
	g.compute_vertex_normals()
	if g.nrm[sides].dot(Vector3(g.pos[sides].x, 0, g.pos[sides].z)) < 0.0:   # the gum-line ring sits around the axis
		g.flip_winding()
		g.compute_vertex_normals()
	return g

func _tooth_mat() -> Material:
	var tip_c := Color("e6dcc0")
	if P.has("enamel"):   # rodent incisors: iron-orange enamel
		return fx.grad_mat(Color("b9a57c"), Color(str(P["enamel"])), .0, .55, .32, .45)
	return fx.grad_mat(Color("b9a57c"), tip_c, .0, .55, .32, .45)

## First z (from the nose backward) where the upper/lower ridge half-width reaches x.
func _z_for_x(x: float, upper: bool) -> float:
	var z := zn * .97 - .075 * k - float(P.get("inc_back", 0.0)) * L
	var step := .004
	while z > canine_z:
		var w := x_alv_up(z) if upper else x_alv_lo(z)
		if w >= x:
			return z
		z -= step
	return zn * .97 - .075 * k - float(P.get("inc_back", 0.0)) * L

## Makes a loft's triangles face outward from its own centroid (the tongue and other convex blobs).
func _orient_out(geo: CreatureGeo) -> CreatureGeo:
	var cen := Vector3.ZERO
	for p in geo.pos:
		cen += p
	cen /= geo.pos.size()
	for q in range(0, geo.idx.size(), 3):
		var a := geo.idx[q]
		var b := geo.idx[q + 1]
		var c2 := geo.idx[q + 2]
		var n := (geo.pos[c2] - geo.pos[b]).cross(geo.pos[a] - geo.pos[b])
		var mid := (geo.pos[a] + geo.pos[b] + geo.pos[c2]) / 3.0
		if n.dot(mid - cen) < 0.0:
			geo.idx[q + 1] = c2
			geo.idx[q + 2] = b
	return geo.compute_vertex_normals()

## Side of the upper muzzle at station z, a fraction h of the way from the lip margin to the top: (half-width, height, z).
func _side(z: float, h: float) -> Vector3:
	var st := station(z, open_of(z), roll_of(z))
	var up: Array = st["up_out"]      # 7 = the midline top, 14 = the margin on the + side
	var y := lerpf((up[14] as Vector3).y, (up[7] as Vector3).y, h)
	for i in range(7, 14):
		var a: Vector3 = up[i]
		var b: Vector3 = up[i + 1]
		if y <= a.y and y >= b.y:
			return Vector3(lerpf(a.x, b.x, (a.y - y) / maxf(a.y - b.y, .0001)), y, z)
	return Vector3((up[13] as Vector3).x, y, z)

## A point of the upper muzzle's skin (z, fraction h of the height) with its outward normal and the forward tangent; side +1.
func _skin_frame(z: float, h: float) -> Array:
	var p := _side(z, h)
	var e := .02 * zn
	var dz := (_side(z + e, h) - _side(z - e, h)).normalized()
	var dh := (_side(z, minf(h + .06, .98)) - _side(z, h - .06)).normalized()
	var n := dh.cross(dz).normalized()
	if n.x < 0.0 and h < .9:
		n = -n
	elif h >= .9 and n.y < 0.0:
		n = -n
	return [p, n, dz]

## One nostril, the same for every look: a hole with a soft rim that grows out of the skin (no ball). n = outward, t = the long axis, a / b the
## half axes, rise the height of the rim. uv.x: 0 skin .. 1 the dark inside.
func nostril_geo(at: Vector3, n: Vector3, t: Vector3, a: float, b: float, rise: float) -> CreatureGeo:
	var g := CreatureGeo.new()
	var sides := 6 if low else 10
	var tt := t.slide(n).normalized()
	var bb := n.cross(tt)
	var prof := [[1.0, -.5, 0.0], [.74, .75, .0], [.58, 1.0, .25], [.44, .7, .8], [.3, .25, 1.0]] if not low else [[1.0, -.5, 0.0], [.62, 1.0, .2], [.4, .4, 1.0]]
	for q in prof:
		for j in sides:
			var an := TAU * j / sides
			g.pos.append(at + tt * cos(an) * a * float(q[0]) + bb * sin(an) * b * float(q[0]) + n * rise * float(q[1]))
			g.uv.append(Vector2(q[2], 0))
	for i in prof.size() - 1:
		for j in sides:
			var v0 := i * sides + j
			var v1 := i * sides + (j + 1) % sides
			g.idx.append_array([v0, v1, v0 + sides, v1, v1 + sides, v0 + sides])
	var ce := g.pos.size()
	g.pos.append(at + n * rise * .2)
	g.uv.append(Vector2(1, 0))
	for j in sides:
		g.idx.append_array([ce, (prof.size() - 1) * sides + j, (prof.size() - 1) * sides + (j + 1) % sides])
	g.nrm.resize(g.pos.size())
	g.compute_vertex_normals()
	if g.nrm[sides].dot(n) < 0.0:
		g.flip_winding()
		g.compute_vertex_normals()
	return g

## The shared nose. `nostril` = {z, h: where on the muzzle (fractions of zn and of its height), a, b: half axes, rise: rim, rot: turn of the long
## axis} for noses that are only nostrils in the skin (horse, big grazer, lizard, browser, crocodile). `nose` = a bare pad with the nostrils set into its
## front: cat (leather triangle), bear (blunt), disc (pig), ape (low and broad). One mesh, one draw.
func _build_nose(g: Node3D, inv: Transform3D, gb: Basis) -> void:
	var kind := str(P["nose"])
	var all := CreatureGeo.new()
	var skin: Color = mats.skin.get_shader_parameter("cA")
	var ncol := skin
	if P.has("nostril"):
		var N: Dictionary = P["nostril"]
		var fr := _skin_frame(zn * float(N["z"]), float(N["h"]))
		ncol = skin.lerp(mats.skin.get_shader_parameter("cC"), float(N.get("pale", .15)))
		if N.has("dark"):   # a nostril in the dark of the back: its rim takes that colour, or it reads as a pale ring stuck on the skin (alpha-art A6)
			ncol = skin.lerp(fx.skin_pal()[0], float(N["dark"]))
		for s in [-1.0, 1.0]:
			var m := Vector3(s, 1, 1)
			var n: Vector3 = (fr[1] as Vector3) * m
			var t: Vector3 = ((fr[2] as Vector3) * m).rotated(n, s * float(N.get("rot", 0.0)))
			all.append(nostril_geo((fr[0] as Vector3) * m, n, t, float(N["a"]) * k, float(N["b"]) * k, float(N["rise"]) * k))
	else:
		var zf := zn * .97
		var zt := zf * .94
		var ctr := Vector3(0, yl(zt) + h_top(zt) * .74, zf - .012 * k)
		var rad := Vector3(.105, .062, .04) * k
		var flat := 1.0
		var lean := 0.0   # turn of the pad about x: 0 faces forward, negative tips it up onto the face
		ncol = fx.nose_col()
		if kind == "bear":
			rad = Vector3(.11, .065, .05) * k
			flat = .55
		elif kind == "disc":
			rad = Vector3(.17, .1, .06) * k
			flat = .5
			ctr.y -= .04 * k
			ncol = Color("614338")
		elif kind == "ape":
			# low and broad, skin-coloured, set on the face between the brow and the lip
			rad = Vector3(.185, .09, .045) * k
			var za := zn * .8
			var ty := func(q: float) -> float: return yl(q) + h_top(q)
			var slope: float = (float(ty.call(za + .05 * zn)) - float(ty.call(za - .05 * zn))) / (.1 * zn)
			lean = -clampf(atan2(1.0, -slope) * .75, 0.0, 1.3)
			ctr = Vector3(0, float(ty.call(za)) - .012 * k, za)
			ncol = skin.lerp(mats.skin.get_shader_parameter("cC"), .12)
		var pad := CreatureGeo.sphere(1, 12 if not low else 6, 6 if not low else 4).scale(rad.x, rad.y, rad.z)
		for i in pad.pos.size():
			var p: Vector3 = pad.pos[i]
			if kind == "cat":   # a rounded triangle, wide on top, pointing down into the philtrum
				p.x *= 1.0 - .45 * clampf(-p.y / rad.y, 0.0, 1.0)
			pad.pos[i] = Vector3(p.x, p.y, minf(p.z, rad.z * flat))
		var tilt := Basis(Vector3.RIGHT, lean)
		pad.apply_transform(Transform3D(tilt, ctr))
		pad.uv.resize(pad.pos.size())
		pad.uv.fill(Vector2.ZERO)
		all.append(pad)
		var big := {"disc": [.045, .03], "ape": [.05, .034], "bear": [.026, .018]}.get(kind, [.022, .014]) as Array
		for s in [-1.0, 1.0]:
			var fx_ := .5 if kind != "cat" else .46
			var zz := minf(sqrt(1.0 - fx_ * fx_), flat) * rad.z
			var n := Vector3(s * (.55 if flat == 1.0 else .12), -1.1 if kind == "ape" else 0.0, 1).normalized()
			all.append(nostril_geo(ctr + tilt * Vector3(s * rad.x * fx_, -rad.y * (.55 if kind == "ape" else .08), zz * (.8 if kind == "ape" else 1.0)), tilt * n, tilt * Vector3(1, s * .5, 0), float(big[0]) * k, float(big[1]) * k, .005 * k))
	all.apply_transform(Transform3D(gb, inv * Of))
	piece(g, "NosePad", all, fx.grad_mat(ncol, Color("1c1012"), .3, .85, .6, .25))
