class_name CreatureJoints
extends RefCounted
## Size of the joint and vertebra meshes (owner note 456212: "vertebras are too big, so are joints").
## F10 option "joints" (devtools/tuning/option_defs.gd): `today` keeps the old size; the others keep 75 / 55 / 40 % of today's
## EXCESS, where excess = today's size minus the floor below which the part stops doing its job (a knee ball that still covers the
## ends of the two limb tubes, a vertebra that is still seen and grabbed). Starting values: the owner picks one (test 456212).
## Default 40 % (owner pick, A111); `today` stays for the mesh-hash guard and as an option.

const NAMES := ["today", "75%", "55%", "40%"]
const KEEP := [1.0, 0.75, 0.55, 0.40]
static var level := 3

static func keep() -> float:
	return KEEP[clampi(level, 0, KEEP.size() - 1)]

## today's size shrunk to keep `keep()` of its excess over `floor_size`.
static func eased(today_size: float, floor_size: float) -> float:
	return floor_size + keep() * (today_size - floor_size)

static func level_name() -> String:
	return NAMES[clampi(level, 0, NAMES.size() - 1)]

static func set_level_name(n: String) -> void:
	var i := NAMES.find(n)
	level = i if i >= 0 else 3
