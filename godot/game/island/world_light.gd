extends RefCounted
## One light for the whole world (WL1, docs/godot/WORLD-LIT.md). Tiers: 1 low = `unshaded` fallback (baked sun visibility, no shadow map),
## 2 medium and 3 high = the ground shaders also receive the sun's shadow map (shaders/world_light.gdshaderinc).

## Shadow reach and cascades per tier (metres, split count). Low draws no sun shadows at all.
const SHADOW_MAX_DISTANCE := {1: 0.0, 2: 120.0, 3: 200.0}

static func lit(tier: int) -> bool:
	return tier >= 2


## I1: the engine lights the world (RenderTier.lit(): Forward+ by default, CPORE_LIT=0|1), whatever the rock tier (the tier only picks the
## self-lit shader variants).
static func engine_lit(_tier: int) -> bool:
	return RenderTier.lit()


## Engine-lit variant of a world shader (grass, water, river): the shader keeps its own `#ifdef LIT_TIER` branches that write linear
## ALBEDO, NORMAL, ROUGHNESS without scene_out(); here the self-light switches are dropped and LIT_TIER replaces WORLD_LIT.
static func lit_variant(base: Shader) -> Shader:
	var s := Shader.new()
	s.code = base.code.replace("ambient_light_disabled, specular_disabled,", "").replace("#define WORLD_LIT", "#define LIT_TIER")
	return s


## The painted look (painted-2, docs/plans/painted-world.md): the engine-lit shaders carry `#define PAINTED` and `ambient_light_disabled`; with the painted look
## off (CPORE_PAINT=0, the A/B of the engine-lit grey-green look) a copy without them is built.
## CPORE_PAINT_FREEZE=<seconds> (agents): the painted shaders read that time instead of TIME, so stills of two runs show the same patches and wind phase.
static func paint_freeze(code: String) -> String:
	var f := OS.get_environment("CPORE_PAINT_FREEZE")
	if f == "":
		return code
	return code.replace('#include "res://game/shaders/paint_ground.gdshaderinc"', "#define PM_TIME %s\n#include \"res://game/shaders/paint_ground.gdshaderinc\"" % f.to_float())


static func painted_variant(base: Shader) -> Shader:
	var dbg := OS.get_environment("CPORE_PAINT_DEBUG")   # agents: 1 = albedo only, 2 = attenuation, 3 = N.L (the light() body is replaced)
	if dbg != "" and RenderTier.painted():
		var d := Shader.new()
		if dbg == "6" or dbg == "7":   # palette probe: 8 m stripes of base, light patch and base-in-shade albedo, to read the light, exposure and tonemap on screen
			var c: String = base.code
			c = c.replace("uniform float flower_reach = 45.0;", "uniform float flower_reach = 45.0;\nvarying float v_dbg;\nvec3 pm_dbg(vec2 xz) { return mod(floor(xz.x * 0.125), 3.0) < 0.5 ? PM_BASE_LO : (mod(floor(xz.x * 0.125), 3.0) < 1.5 ? PM_LIGHT : PM_BASE_LO); }")
			var rx := RegEx.new()
			rx.compile("meadow = paint_meadow_flowers[^\\n]*")
			c = rx.sub(c, "meadow = pm_dbg(xz); v_dbg = mod(floor(xz.x * 0.125), 3.0) > 1.5 ? 0.0 : 1.0;")
			c = c.replace("ATTENUATION, 0.0, s, 0.0)", "ATTENUATION * v_dbg, 0.0, s, 0.0)")
			var what := OS.get_environment("CPORE_PAINT_DEBUG_LIGHT")   # lc = LIGHT_COLOR / PI, att = ATTENUATION, nl = N.L x key, sm = smoothstep of the attenuation
			if what != "":
				c = c.replace("DIFFUSE_LIGHT += paint_light(NORMAL, LIGHT, VIEW, ATTENUATION * v_dbg, 0.0, s, 0.0) * LIGHT_COLOR / PI + ambient_color;", "DIFFUSE_LIGHT += " + {"lc": "LIGHT_COLOR / PI", "att": "vec3(ATTENUATION)", "nl": "vec3(dot(NORMAL, LIGHT) * PAINT_KEY)", "sm": "vec3(smoothstep(0.35, 0.65, ATTENUATION))"}.get(what, "vec3(1.0)") + ";")
			if dbg == "7":   # grey albedo 0.5 on every stripe: the screen shows half the light multiplier (lit stripes, then the shaded one)
				c = c.replace("meadow = pm_dbg(xz);", "meadow = vec3(0.5);")
			d.code = c
		elif dbg == "5":   # white albedo, the real light: the screen shows the light multiplier alone
			d.code = base.code.replace("ALBEDO = godot_albedo(land);", "ALBEDO = godot_albedo(vec3(1.0));")
		else:
			d.code = base.code.replace("DIFFUSE_LIGHT += paint_light(NORMAL, LIGHT, VIEW, ATTENUATION, 0.0, s, 0.0) * LIGHT_COLOR / PI + ambient_color;", "DIFFUSE_LIGHT += " + {"1": "vec3(1.0)", "2": "vec3(ATTENUATION)", "3": "vec3(max(dot(NORMAL, LIGHT), 0.0))", "4": "LIGHT_COLOR / PI"}.get(dbg, "vec3(1.0)") + ";")
		return d
	if RenderTier.painted():
		if OS.get_environment("CPORE_PAINT_FREEZE") == "":
			return base
		var fz := Shader.new()
		fz.code = paint_freeze(base.code)
		return fz
	var s := Shader.new()
	s.code = base.code.replace("#define PAINTED", "").replace(", ambient_light_disabled;", ";")
	return s


## The shader for a tier: tiers >= 2 return `base` (written lit), tier 1 a copy with the lit parts replaced by `unshaded`.
static func shader_for(base: Shader, tier: int) -> Shader:
	if engine_lit(tier):
		return lit_variant(base)
	if lit(tier):
		return base
	var s := Shader.new()
	s.code = base.code.replace("ambient_light_disabled, specular_disabled,", "unshaded,").replace("#define WORLD_LIT", "")
	return s


## Sun shadow reach for the tier. The HQ (Forward+) path keeps its 4 splits and soft filter (RenderTier.apply_sun) and takes the distance.
static func configure_sun(sun: DirectionalLight3D, tier: int) -> void:
	if engine_lit(tier):
		# Lab values (fr_env.gd): the first cascade 0-20 m keeps shadows sharp where the camera is; creatures, trees and terrain share it.
		sun.directional_shadow_max_distance = 420.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.048
		sun.directional_shadow_split_2 = 0.2
		sun.directional_shadow_split_3 = 0.5
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_fade_start = 0.85
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 1.2
		return
	sun.directional_shadow_max_distance = maxf(SHADOW_MAX_DISTANCE[clampi(tier, 1, 3)], 1.0)
	match tier:
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_split_1 = 0.25
			sun.directional_shadow_blend_splits = true
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_split_1 = 0.08
			sun.directional_shadow_split_2 = 0.22
			sun.directional_shadow_split_3 = 0.5
			sun.directional_shadow_blend_splits = true
