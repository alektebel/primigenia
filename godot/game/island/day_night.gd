extends Node

const FrameProfile := preload("res://devtools/frame_profile.gd")
## Day and night (W8). The C world owns the clock (state().day.light, 0 night .. 1000 full day; 500 ticks an hour); this only
## dresses it: the sun's energy and colour, the ambient light and the exposure follow the light, smoothly. Inside the hidden
## cave the sun is off and the ambient nearly so; the cave's own cold lights do the rest.
const Look := preload("res://game/island/look.gd")
const DUSK := Color(1.0, 0.52, 0.30)
const MOON := Color(0.55, 0.68, 1.0)
const NIGHT_AMBIENT := Color(0.28, 0.36, 0.72)
# Engine-lit tier night fill (alpha-playfix C1, note 155613: the ground was pure black at night on Forward+). STARTING VALUES, to be judged on the RTX.
# Before: moon energy 0.12 * HQ_SUN_ENERGY, ambient only from the painted night sky (energy 0.65, contribution 0.85, sky ~0.03-0.1): the ground got ~0.005-0.012
# linear at midnight, which the AgX toe crushes to black. Now the ambient at night is a fixed blue colour (NIGHT_AMBIENT) instead of the sky, and the moon is stronger.
const LIT_MOON_ENERGY := 0.35            # sun.light_energy factor at night (was 0.12)
# Engine ambient on a skin over (ambient colour * energy), Compatibility, measured on the starter in shade (docs/briefs/alpha-art-result.md). Starting value.
const SKIN_AMBIENT_K := 0.8
const LIT_NIGHT_AMBIENT_ENERGY := 0.9    # env.ambient_light_energy at night (was 0.65, from the sky)
const LIT_SKY_CONTRIBUTION := 0.85       # share of the ambient that comes from the sky by day; 0 at night so the fill does not depend on the painted sky
var env: Environment
var sun: DirectionalLight3D
var k := 1.0           # smoothed light 0..1
var inside := 0.0      # smoothed 0..1, 1 inside the cave
var _light := 1.0
var _inside := 0.0
var force_light := -1.0   # tests and evidence: >= 0 overrides the C clock
var force_hour := -1.0    # tests and evidence: >= 0 overrides the C clock's hour (sun position)
var _hour := 12.5

# The world's light (LOOK 3, D-25). Every world shader reads these globals (project.godot [shader_globals]); this node is the one
# source. All keys are STARTING VALUES checked by the visual scorecard (docs/evidence/look/world-light.md); references to match:
# Wikimedia Commons volcanic-island photos (Galapagos, Hawai'i: warm low sun with long shadows, pale neutral noon, blue-grey moonlit dusk).
const SUNRISE := 6.0     # the C clock: light 0.5 at 06:00 and 19:00 (stage_secrets.c), noon at 12:30
const SUNSET := 19.0
const SUN_MAX_DEG := 38.0
const LIGHT_FLOOR_DEG := 5.0   # the terrain light never sinks below this (the sky's sun disc is drawn at the same floored direction: atmosphere.gd land_sun)
const MID_AZ := Vector3(-0.6259115, 0.0, -0.7268649)   # horizontal direction of the sun at noon (the old fixed sun's azimuth)
# key colours: low sun (dawn, dusk), full day, night. sun_color is the multiplier on the world's linear colour.
const K_SUN := {"low": Vector3(1.18, 0.86, 0.58), "day": Vector3(1.0, 1.0, 1.0), "night": Vector3(0.68, 0.82, 1.05)}
const K_ZENITH := {"low": Vector3(0.30, 0.33, 0.58), "day": Vector3(0.13, 0.39, 0.84), "night": Vector3(0.035, 0.055, 0.13)}   # low: slight off-Earth violet
const K_MID := {"low": Vector3(0.62, 0.50, 0.66), "day": Vector3(0.52, 0.70, 0.93), "night": Vector3(0.05, 0.08, 0.17)}
const K_HORIZON := {"low": Vector3(0.95, 0.72, 0.58), "day": Vector3(0.95, 0.84, 0.70), "night": Vector3(0.11, 0.15, 0.26)}
const K_GLOW := {"low": Vector3(0.95, 0.55, 0.30), "day": Vector3(1.0, 0.62, 0.30), "night": Vector3(0.0, 0.0, 0.0)}
const K_FOG := {"low": Vector3(0.72, 0.60, 0.66), "day": Vector3(0.34, 0.58, 0.88), "night": Vector3(0.09, 0.12, 0.22)}
const K_AMBIENT := {"low": Vector3(0.0, 0.0, 0.0), "day": Vector3(0.0, 0.0, 0.0), "night": Vector3(0.022, 0.03, 0.055)}

## Sun elevation in degrees for an hour 0..24 (negative below the horizon).
static func sun_elevation(hour: float) -> float:
	var u := (hour - SUNRISE) / (SUNSET - SUNRISE)
	return SUN_MAX_DEG * cos((u - 0.5) * PI)

## Direction towards the light (sun, or the moon when the sun is well below the horizon) for an hour.
static func light_dir(hour: float) -> Vector3:
	var e := sun_elevation(hour)
	var u := (hour - SUNRISE) / (SUNSET - SUNRISE)
	var az := (u - 0.5) * PI           # -90 deg at sunrise (east of noon), +90 at sunset
	var horiz := MID_AZ.rotated(Vector3.UP, -az)
	if e < -6.0:                        # the moon mirrors the sun across the sky
		horiz = -horiz
		e = clampf(-e, 14.0, 44.0)
	else:
		e = maxf(e, LIGHT_FLOOR_DEG)
	var er := deg_to_rad(e)
	return (horiz * cos(er) + Vector3.UP * sin(er)).normalized()

static func _mix3(key: Dictionary, t_day: float, w_night: float) -> Vector3:
	var v: Vector3 = (key.low as Vector3).lerp(key.day, t_day)
	return v.lerp(key.night, w_night)

## The palette for an hour: Dictionary of the shader globals.
static func palette(hour: float) -> Dictionary:
	var e := sun_elevation(hour)
	var w_night := 1.0 - smoothstep(-6.0, 3.0, e)
	var t_day := smoothstep(4.0, 32.0, e)
	return {
		"sun_dir": light_dir(hour),
		"sun_color": _mix3(K_SUN, t_day, w_night),
		"sun_vis": 1.0 - w_night,
		"sky_zenith": _mix3(K_ZENITH, t_day, w_night),
		"sky_mid": _mix3(K_MID, t_day, w_night),
		"sky_horizon": _mix3(K_HORIZON, t_day, w_night),
		"sky_glow": _mix3(K_GLOW, t_day, w_night),
		"ambient_color": _mix3(K_AMBIENT, t_day, w_night),
		"fog_color": _mix3(K_FOG, t_day, w_night),
		"sky_tod": clampf((hour - SUNRISE) / (SUNSET - SUNRISE), 0.0, 1.0),
	}

func apply_state(state: Dictionary) -> void:
	_light = float(state.get("day", {}).get("light", 1000)) / 1000.0
	_inside = 1.0 if int(state.get("cave", {}).get("inside", 0)) > 0 else 0.0
	_hour = float(state.get("day", {}).get("hour", 12.5))

## The hour the sky and the light follow (tests and evidence may pin it with force_hour).
func current_hour() -> float:
	return force_hour if force_hour >= 0.0 else _hour

func _process(delta: float) -> void:
	if not FrameProfile.enabled:
		_profile__process(delta)
		return
	FrameProfile.begin()
	_profile__process(delta)
	FrameProfile.end(&"day/night uniforms")

func _profile__process(delta: float) -> void:
	var target := _light if force_light < 0.0 else force_light
	k = lerpf(k, target, clampf(delta * 3.0, 0.0, 1.0))
	inside = lerpf(inside, _inside, clampf(delta * 5.0, 0.0, 1.0))
	update_now()

## The engine-lit tier's light numbers for a day factor (0 night .. 1 day) and cave factor. One place for update_now and the night test.
static func lit_params(day: float, inside_k: float) -> Dictionary:
	return {
		"sun_energy": Look.HQ_SUN_ENERGY * lerpf(LIT_MOON_ENERGY, 1.0, day) * (1.0 - inside_k),
		"ambient_color": NIGHT_AMBIENT.lerp(Color.BLACK, day),
		"sky_contribution": LIT_SKY_CONTRIBUTION * day,
		"ambient_energy": lerpf(LIT_NIGHT_AMBIENT_ENERGY, 1.0, day) * lerpf(1.0, 0.3, inside_k),
		"exposure": Look.HQ_EXPOSURE * lerpf(0.68, 1.0, day) * lerpf(1.0, 0.8, inside_k),
	}

## Linear light on flat ground of the given albedo (outside the cave) at an hour, engine-lit tier: albedo * (sun * N.L + ambient) * exposure.
## The sky share of the ambient is approximated by the palette's mid-sky colour. Used by the night test; not a render.
static func lit_ground_linear(hour: float, albedo: float) -> Vector3:
	var pal := palette(hour)
	var day := smoothstep(0.0, 0.8, _light_at(hour))
	var lp := lit_params(day, 0.0)
	var ndl: float = maxf((pal.sun_dir as Vector3).y, 0.0)
	var sun_c := Vector3(MOON.r, MOON.g, MOON.b).lerp(Vector3(1.0, 1.0, 1.0), day)   # warm colour is neutral by midday
	var amb_c: Color = lp.ambient_color
	var sky: Vector3 = pal.sky_mid
	var amb: Vector3 = Vector3(amb_c.r, amb_c.g, amb_c.b).lerp(sky, lp.sky_contribution) * lp.ambient_energy
	return albedo * (sun_c * (lp.sun_energy * ndl) + amb) * lp.exposure

## The C clock's light 0..1 for an hour (0.5 at 06:00 and 19:00, 1 from ~09:00 to ~16:00, 0 at night): a smooth stand-in for tests.
static func _light_at(hour: float) -> float:
	return smoothstep(-6.0, 12.0, sun_elevation(hour))

func update_now() -> void:
	if env == null or sun == null:
		return
	var warm: Color = Look.CREATURE_SUN_COLOR.lerp(DUSK, (1.0 - k) / 0.65) if k > 0.35 else DUSK.lerp(MOON, 1.0 - k / 0.35)
	var day := smoothstep(0.0, 0.8, k)
	var pal := palette(force_hour if force_hour >= 0.0 else _hour)
	for key in pal:
		RenderingServer.global_shader_parameter_set(key, pal[key])
	sun.transform = Transform3D(Basis.looking_at(-(pal.sun_dir as Vector3), Vector3.UP), Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("moon_k", 1.0 - day)   # creature skins: moonlight fill and rim (skin v1)
	sun.light_color = warm
	if RenderTier.lit():
		var lp := lit_params(day, inside)
		# Engine-lit (I1): the sun and the exposure follow the clock; the ambient comes from the sky (the environment's sky source), only dimmed
		# at night and in the cave; the haze colour follows the palette.
		sun.light_energy = lp.sun_energy
		env.ambient_light_color = lp.ambient_color
		env.ambient_light_sky_contribution = lp.sky_contribution
		env.ambient_light_energy = lp.ambient_energy
		var ac: Color = lp.ambient_color      # the sky's share is the palette's mid sky, as in lit_ground_linear
		RenderingServer.global_shader_parameter_set("skin_ambient", Vector3(ac.r, ac.g, ac.b).lerp(pal.sky_mid, lp.sky_contribution) * float(lp.ambient_energy))
		env.tonemap_exposure = lp.exposure
		var fc: Vector3 = pal.fog_color
		env.fog_light_color = Color(fc.x, fc.y, fc.z)
		return
	sun.light_energy = Look.CREATURE_SUN_ENERGY * lerpf(0.12, 1.0, day) * (1.0 - inside)
	env.ambient_light_color = NIGHT_AMBIENT.lerp(Look.CREATURE_AMBIENT_COLOR, day)
	env.ambient_light_energy = Look.CREATURE_AMBIENT_ENERGY * lerpf(0.65, 1.0, day) * lerpf(1.0, 0.3, inside)
	var al := env.ambient_light_color
	RenderingServer.global_shader_parameter_set("skin_ambient", Vector3(al.r, al.g, al.b) * env.ambient_light_energy * SKIN_AMBIENT_K)
	env.tonemap_exposure = Look.TONEMAP_EXPOSURE * lerpf(0.68, 1.0, day) * lerpf(1.0, 0.8, inside)
