extends RefCounted
## ONE place for how big head parts are drawn against the head they sit on (owner 2026-12-20: "ojos demasiado grandes y craneos demasiado pequeños").
## LOOK ONLY: the sim never reads these numbers (the first-quest hash does not move). Every number is a STARTING VALUE, to be judged by eye
## on tools/proportions.gd (ratio table) and the "Proporciones" sheets; nothing here is measured from the game's own data.
## Head parts scale from the HEAD's own girth (the local ring radius at the attach point, `radius`), never from an absolute size or the body's length.
## Sources for the shape of the rule: real animals' eyes are a smaller share of the head on bigger animals (eye size grows slower than body size,
## Kiltie 1982 / Howland et al. 2004, eye-axis ~ mass^0.2-0.25), and cartoon creatures stay readable with a bigger share than real ones.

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
	var share := EYE_FRAC * pow(head_d / EYE_REF_HEAD, -EYE_ALLOMETRY)
	share *= clampf(pow(maxf(size, .05) / EYE_SIZE_REF, EYE_SIZE_EXP), EYE_SIZE_CLAMP.x, EYE_SIZE_CLAMP.y)
	share = clampf(share, EYE_MIN, EYE_MAX) * look
	return share * radius   # globe diameter = share x head diameter, so globe radius = share x head radius

## Mouth r (the unit the whole skull is built in) so the muzzle is MOUTH_WIDTH_FRAC of the head, the player's size moving it inside the range.
static func mouth_r(radius: float, size: float, look_scale := 1.0) -> float:
	var f := MOUTH_WIDTH_FRAC * clampf(pow(maxf(size, .05) / MOUTH_SIZE_REF, MOUTH_SIZE_EXP), .85, 1.12)
	f = clampf(f, MOUTH_WIDTH_RANGE.x, MOUTH_WIDTH_RANGE.y)
	return f * 2.0 * radius / MOUTH_UNIT_WIDTH / look_scale

static func clamp_size(type: String, size: float) -> float:
	if SIZE_CLAMP.has(type):
		return clampf(size, SIZE_CLAMP[type].x, SIZE_CLAMP[type].y)
	return size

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
