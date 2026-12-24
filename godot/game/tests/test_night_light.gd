extends RefCounted
# Alpha playfix C1 (note 155613): on the engine-lit tier (Forward+) the ground was pure black at night. The check works from numbers:
# linear light on flat ground of albedo 0.12 (the forest floor) at midnight, from day_night.gd's own lit parameters, and what it shows after
# an sRGB encode (the tone map only lowers it, so this is an upper bound for the display value). It is a model, not a render.
const DayNight := preload("res://game/island/day_night.gd")

const Look := preload("res://game/island/look.gd")

const ALBEDO := 0.12
const MIN_NIGHT_LUM := 0.02      # linear luminance at midnight; sRGB ~0.15 (38/255). Starting value, owner judges on the RTX.
const MAX_NIGHT_OVER_DAY := 0.4  # night stays clearly darker than midday

static func _lum(v: Vector3) -> float:
	return v.dot(Vector3(0.2126, 0.7152, 0.0722))

static func _srgb(x: float) -> float:
	return 12.92 * x if x <= 0.0031308 else 1.055 * pow(x, 1.0 / 2.4) - 0.055

func run(t) -> void:
	var night := DayNight.lit_ground_linear(0.0, ALBEDO)
	var day := DayNight.lit_ground_linear(12.5, ALBEDO)
	var ln := _lum(night)
	var ld := _lum(day)
	print("night ground linear ", night, " lum ", ln, " srgb ", _srgb(ln), " | day ", day, " lum ", ld, " srgb ", _srgb(ld))
	t.check(ln >= MIN_NIGHT_LUM, "midnight ground luminance %.4f is at least %.3f (clearly above black)" % [ln, MIN_NIGHT_LUM])
	t.check(_srgb(ln) >= 0.15, "midnight ground shows at least sRGB 0.15 before the tone map (%.3f)" % _srgb(ln))
	t.check(ln <= MAX_NIGHT_OVER_DAY * ld, "night %.4f stays under %.0f%% of midday %.4f" % [ln, MAX_NIGHT_OVER_DAY * 100.0, ld])
	t.check(night.z >= 1.5 * night.x, "night ground is bluer than red (b %.4f, r %.4f)" % [night.z, night.x])
	t.check(night.z / maxf(night.x, 1e-6) > day.z / maxf(day.x, 1e-6), "night is bluer than day")
	# valley-look: the engine-lit ground takes the self-lit ground's share of the light, the same number in the shader and here
	var look := FileAccess.get_file_as_string("res://game/shaders/look.gdshaderinc")
	t.check(look.contains("const float LIT_K = %s;" % Look.LIT_K), "LIT_K is the same in the shader and look.gd")
	t.check(look.contains("const float LIT_NIGHT_FILL = %s;" % Look.LIT_NIGHT_FILL), "LIT_NIGHT_FILL is the same in the shader and look.gd")
	t.check(Look.HQ_SUN_ENERGY == Look.CREATURE_SUN_ENERGY, "both light paths have one sun: painted trees measure theirs against it")
	var p := DayNight.lit_params(0.0, 1.0)
	t.check(p.sun_energy == 0.0, "inside the cave the moon is off")
