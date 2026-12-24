extends RefCounted
## Regional colour for one creature (A254 follow-up, owner 2026-12-22: Nudillos, "colour so it reads"): a lighter saddle on the back, a
## bare paler face and chest, darker hands and feet, in the natural palette (A36). Look only: the sim never reads colours.
## A scheme is picked by the genome's own main colour `skin.cA` (so a creature the player has repainted keeps the player's colours).
## The zones are shader masks in body rest space (skin_common.gdshaderinc, off for everyone else).

const SCHEMES := {
	# id        cA         cB         cC (belly)  saddle     face+chest  hands+feet
	"plata": {"cA": "#453a31", "cB": "#2b241f", "cC": "#7d6a57", "saddle": "#a49f96", "face": "#b08d74", "ends": "#43362c"},
	"rojizo": {"cA": "#6b4429", "cB": "#2e1d12", "cC": "#a47c56", "saddle": "#b89465", "face": "#c4a183", "ends": "#4a3222"},
	"ceniza": {"cA": "#383736", "cB": "#1b1a19", "cC": "#6e6a64", "saddle": "#cbc7bb", "face": "#bd9686", "ends": "#2f2b29"},
}
const WEARS := ["Starter D: Knuckle-walker", "Starter D"]
## Body rest space of starter D (nodes z -.43 .. .51, head end about .61).
const SADDLE_Z := Vector2(-.24, .2)
const FACE_Z := .5
const CHEST_Z := Vector2(.02, .45)

static func scheme_of(genome: Dictionary) -> Dictionary:
	if not str(genome.get("name", "")) in WEARS:
		return {}
	var a := str(genome.get("skin", {}).get("cA", "")).to_lower()
	for k in SCHEMES:
		if SCHEMES[k].cA == a:
			return SCHEMES[k]
	return {}

## After the legs are built: set the masks on the skin materials and give the foot meshes a darker copy of the skin.
static func apply(c) -> void:
	var s := scheme_of(c.genome)
	if s.is_empty():
		return
	var mats = c.materials
	var saddle := Color(s.saddle)
	var face := Color(s.face)
	for m in mats.skin_materials():
		m.set_shader_parameter("zone_saddle", Color(saddle.r, saddle.g, saddle.b, .92))
		m.set_shader_parameter("zone_face", Color(face.r, face.g, face.b, .9))
		m.set_shader_parameter("zone_z", Vector4(SADDLE_Z.x, SADDLE_Z.y, CHEST_Z.x, CHEST_Z.y))
		m.set_shader_parameter("zone_face_z", FACE_Z)
	var ends: ShaderMaterial = mats.skin.duplicate()
	for k in ["cA", "cB", "cC"]:
		ends.set_shader_parameter(k, Color(s.ends))
	ends.set_shader_parameter("zone_saddle", Color(0, 0, 0, 0))
	ends.set_shader_parameter("zone_face", Color(0, 0, 0, 0))
	mats.limb_mats.append(ends)
	for leg in c.legs:
		for mi in leg.foot.find_children("*", "MeshInstance3D", true, false):
			if mi.material_override == mats.skin:
				mi.material_override = ends
