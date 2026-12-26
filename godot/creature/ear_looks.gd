extends RefCounted
## Ear archetypes: ONE parametrised pinna (oreja.gd) turned into a family of animal ears. Look only: the sim reads nothing here
## (the part keeps `{"sing": 1, "p": ["size"]}`; the gene `size` still moves the ear inside its look's own length range).
##
## Lengths are in HEAD DIAMETERS (D = 2 x the head ring radius at the mount), so an ear follows its head, not an absolute size.
## Each parameter has its safe range in brackets; outside it the mesh stays valid but the joins start to show.
## Every number is a STARTING VALUE judged by eye on the family turntable (docs/briefs/ears-result.md); the animal each look comes from
## is in its comment. Original shapes: built from anatomy (pinna, rolled rim helix, cup, antihelix fold, ear opening), nothing copied.

## Which look a named creature wears (decision: look only, keyed by genome name like MouthLooks.BY_NAME). A creature whose name is not
## here (anything the player builds in the nest) gets DEFAULT.
const DEFAULT := "round"
const BY_NAME := {
	"Rondo": "small",                    # heavy wide-headed herbivore of the wetland: a hippo's or rhino's small low-set ears (heat is not its problem, bulk is)
	"Zanco": "long",                     # long-necked, fine-headed wader: an okapi's / donkey's long soft ears
	"Acechalunas": "leaf",               # night ambusher that finds prey by sound: a bat's or fennec's broad ears (ears at the size the heuristic allows)
	"Starter A: Grazer-hunter": "round", # the generalist starter: a bear's / mouse's friendly round ear
	"Starter B: Lean runner": "pointed", # long-legged runner: a wolf's / greyhound's upright pointed ear
	"Coloso": "laid",                    # the old giant: a rhinoceros's thick leaf, laid back along the neck; from the front its edge shows, not its cup
	"Atalaya": "pointed",                # dusk sentinel that stands motionless on a cliff shelf: a deer's / fox's alert upright ear
	"Hondero": "tufted",                 # canyon-rim hunter of Saltarroca stragglers: a caracal's / lynx's tufted ear
	"Lanudo": "droop",                   # woolly grazer of the frost mesa: a sheep's / goat's hanging ear
	"Odrero": "leaf",                    # desert animal that carries its water: a fennec's / jackrabbit's big broad ear (sheds heat)
	"Saltarroca": "round",               # rock-leaping lichen grazer: a klipspringer's / pika's round upright ear
}

static func for_name(creature_name: String) -> String:
	return str(BY_NAME.get(creature_name, ""))

## Look order for the family sheet. `round` is first on purpose: it is everybody's first ear.
const ORDER := ["round", "pointed", "long", "leaf", "small", "droop", "tufted"]

## Parameters and their safe ranges. Defaults are the neutral round ear.
const PARAMS := {
	"len_lo": .35,      # [.15 - 2.0] ear length / head diameter when the gene size is its smallest (.1)
	"len_hi": .7,       # [.2 - 2.4]  ... and when it is at its largest (.9). The two are the look's own clamp.
	"aspect": .95,      # [.25 - 1.1] width / length of the blade (hare .3, bear 1.0)
	"base": .30,        # [.15 - .6] diameter of the ear root (the muscle mound) / head diameter
	"wide_at": .5,      # [.25 - .6] where along the blade it is widest (0 root, 1 tip)
	"point": 0.0,       # [0 - 1] tip pointedness: 0 round (a half ellipse), 1 a sharp triangle's tip
	"cup": .2,          # [0 - .5] cup depth: how far the edges curl towards the front, as a share of the local half width
	"thick": .10,       # [.04 - .25] blade thickness at the base / blade width (it thins to a quarter of that at the tip)
	"rim": .6,          # [0 - 1] rolled rim: 0 the blade ends in a knife edge, 1 a thick round roll
	"folds": 1,         # [0 - 2] ridges on the inside (the antihelix): 0 smooth, 1 one long ridge, 2 two (a bat's)
	"fold_amp": .5,     # [0 - 1] height of the ridges as a share of the base thickness
	"fold_shear": 0.0,  # [-1 - 1] how much the ridges slant across the blade towards the tip
	"set": .15,         # [-.2 - .9] lean back of the whole ear from vertical, radians
	"out": .5,          # [0 - 1.3] splay outwards from vertical, radians (the ear's own angle on the head; the mount angle is taken into account)
	"face": .55,        # [0 - 1.5] how far the cup turns from facing out to facing forward, radians
	"twist": 0.0,       # [-.8 - .8] extra roll of the blade along its length, radians (a donkey's ear turns its cup forward at the tip)
	"droop": 0.0,       # [0 - 1] the blade bends over from its middle: .3 floppy tip, .85 a hound's hanging ear
	"notch": 0.0,       # [0 - 1] a V cut into the outer edge (a torn or naturally notched ear: hyena, deer)
	"tuft": 0.0,        # [0 - 1] strands of dark hair at the tip, as a share of .35 x the ear length (lynx, caracal)
	"rag": .015,        # [0 - .06] irregularity of the edge (fur or skin edge)
	"pit": .55,         # [0 - 1] how dark and how deep the ear opening at the base of the cup is
	"shade": 0.0,       # [0 - .8] how much darker the inside is than the skin
	"neck": 1.0,        # [.6 - 1.6] size of the muscle mound against the root
}

const LOOKS := {
	# Brown bear, Ursus arctos, and a house mouse: a short round blade as wide as it is long, thick rolled rim, no point.
	"round": {"len_lo": .38, "len_hi": .75, "aspect": .95, "base": .30, "wide_at": .5, "point": 0.0, "cup": .22, "thick": 0.16, "rim": .65,
		"folds": 1, "fold_amp": .45, "set": .1, "out": .55, "face": 1.0, "rag": .015, "pit": .5},
	# Grey wolf, Canis lupus, and red fox, Vulpes vulpes: upright, a narrow triangle with a sharp tip, tipped slightly forward.
	"pointed": {"len_lo": .75, "len_hi": 1.2, "aspect": .55, "base": .32, "wide_at": .25, "point": .85, "cup": .3, "thick": 0.11, "rim": .35,
		"folds": 1, "fold_amp": .5, "set": .12, "out": .25, "face": 1.1, "rag": .01, "pit": .6},
	# European hare, Lepus europaeus, and donkey, Equus asinus: very long and narrow, a rounded tip, tall thin cartilage with two folds, a floppy tip.
	"long": {"len_lo": 1.3, "len_hi": 2.1, "aspect": .30, "base": .22, "wide_at": .45, "point": .25, "cup": .38, "thick": 0.09, "rim": .3,
		"folds": 2, "fold_amp": .5, "fold_shear": .2, "set": .3, "out": .4, "face": 1.2, "twist": .35, "droop": .18, "rag": .012, "pit": .55, "neck": .85},
	# Fennec fox, Vulpes zerda, and greater mouse-eared bat, Myotis myotis: broad leaf, wide opening, transverse ridges, thin skin.
	"leaf": {"len_lo": 1.0, "len_hi": 1.7, "aspect": .68, "base": .38, "wide_at": .33, "point": .5, "cup": .38, "thick": 0.08, "rim": .25,
		"folds": 2, "fold_amp": .35, "fold_shear": .8, "set": .18, "out": .45, "face": 1.2, "twist": .15, "rag": .008, "pit": .8, "neck": .9},
	# Otter, Lutra lutra, and hippopotamus, Hippopotamus amphibius: a small thick rounded flap stuck out sideways, set low, fat rim, no ridge.
	"small": {"len_lo": .4, "len_hi": .62, "aspect": .9, "base": .36, "wide_at": .5, "point": .05, "cup": .12, "thick": 0.24, "rim": .85,
		"folds": 0, "set": 0.0, "out": 1.05, "face": 0.8, "rag": .02, "pit": .35, "neck": 1.15},
	# Black rhinoceros, Diceros bicornis: a short thick leaf; laid back, its hollow turned to the side and behind.
	"laid": {"len_lo": .5, "len_hi": .9, "aspect": .5, "base": .34, "wide_at": .4, "point": .45, "cup": .3, "thick": 0.2, "rim": .7,
		"folds": 0, "set": .85, "out": .55, "face": .15, "rag": .02, "pit": .8, "neck": 1.2, "shade": .5},
	# Beagle, Canis familiaris, and domestic goat, Capra hircus: a broad flap attached high on the skull that hangs over beside the cheek.
	"droop": {"len_lo": .6, "len_hi": .95, "aspect": .7, "base": .44, "wide_at": .4, "point": .15, "cup": .12, "thick": 0.13, "rim": .5,
		"folds": 1, "fold_amp": .35, "set": .8, "out": .75, "face": 1.4, "droop": .95, "rag": .02, "pit": .4, "neck": 1.1},
	# Eurasian lynx, Lynx lynx, and caracal, Caracal caracal: pointed upright with a black brush at the tip.
	"tufted": {"len_lo": .7, "len_hi": 1.1, "aspect": .55, "base": .30, "wide_at": .3, "point": .7, "cup": .3, "thick": 0.11, "rim": .4,
		"folds": 1, "fold_amp": .45, "set": .1, "out": .25, "face": 1.1, "tuft": .95, "rag": .012, "pit": .6},
}

## Set by tools to force one look on every ear (the family sheets, the before/after pages); "" = each creature's own.
static var look_override := ""

static func params(look: String) -> Dictionary:
	var d := PARAMS.duplicate()
	d.merge(LOOKS.get(look, LOOKS[DEFAULT]), true)
	d["name"] = look if LOOKS.has(look) else DEFAULT
	return d

## The look of one ear: a tool's override, the part's own `look` key (the creator may add it later), the creature's table entry, the default.
static func look_for(part: Dictionary, creature_name: String) -> String:
	if look_override != "":
		return look_override
	var own := str(part.get("look", ""))
	if LOOKS.has(own):
		return own
	var named := for_name(creature_name)
	return named if LOOKS.has(named) else DEFAULT
