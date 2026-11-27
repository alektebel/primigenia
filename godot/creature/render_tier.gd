class_name RenderTier
extends RefCounted
## Renderer quality tier. The project (and every test) runs the GL Compatibility renderer. Forward+ (Vulkan) is an
## OPT-IN high-quality tier chosen at launch with `--rendering-method forward_plus` (`make godot-play-hq`,
## `make godot-studio-hq`) or by the env var CPORE_RENDERER=forward_plus together with that flag. Nothing in the
## Compatibility path changes; these calls are no-ops there. See docs/godot/CREATURE-REALISM.md section 1.
##
## What the HQ tier turns on (Environment / light / viewport features that exist only in Forward+ and Mobile):
##   SSAO + SSIL  contact darkening and one bounce of colour under bodies, between legs, in skin folds
##   SDFGI        off by default (CPORE_HQ_SDFGI=1 to try; it needs a GPU and is costly on a big island)
##   soft shadows PSSM 4 splits, 8k atlas, light angular size (PCSS-like penumbra), blurred filter
##   volumetric fog  off by default (CPORE_HQ_FOG=1); thin morning haze, cheap with the low-res froxel grid below
##   TAA, FXAA    replace the 2x MSAA of the Compatibility project
##   subsurface   `skin.gdshader` writes SSS strength (a real screen-space scatter in Forward+ only); the Compatibility
##                tier uses the wrap-light approximation in the shader
## Not verified on a GPU here (the build machine has no software Vulkan); see the doc.

static func method() -> String:
	return RenderingServer.get_current_rendering_method()


static func is_hq() -> bool:
	return method() == "forward_plus"


## I1: the engine lights the world (terrain, grass, water) instead of the shaders' own light. High tier (Forward+) by default;
## CPORE_LIT=1 forces it on Compatibility (software GL layout checks, never the look), CPORE_LIT=0 forces the self-lit path in Forward+.
static func lit() -> bool:
	return decide_lit(method(), OS.get_environment("CPORE_LIT"))


## The painted look (painted-2, docs/plans/painted-world.md): on whenever the engine lights the world, unless CPORE_PAINT=0 (A/B against the I1-1 look).
static func painted() -> bool:
	return lit() and OS.get_environment("CPORE_PAINT") != "0"


## Tonemapper name of the engine-lit tier: CPORE_HQ_TONEMAP=linear|agx|aces; default linear on the painted look (A182, exposure 1.0), agx otherwise.
static func tonemap_name() -> String:
	var t := OS.get_environment("CPORE_HQ_TONEMAP").to_lower()
	if t in ["linear", "agx", "aces"]:
		return t
	return "linear" if painted() else "agx"


## Exposure at midday for the tonemapper above (day_night.gd scales it with the day): linear 1.0 (the palette hexes land as written), AgX / ACES 0.85.
static func base_exposure() -> float:
	return 1.0 if tonemap_name() == "linear" else 0.85


static func decide_lit(rendering_method: String, override: String) -> bool:
	if override == "1":
		return true
	if override == "0":
		return false
	return rendering_method == "forward_plus"


static func _flag(name: String) -> bool:
	return OS.get_environment(name) == "1"


## On unless the variable is "0".
static func _flag_on(name: String) -> bool:
	return OS.get_environment(name) != "0"


## Called by every Environment factory (game island, studio, previews).
static func apply_environment(env: Environment) -> void:
	if not is_hq():
		return
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.25
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	if _flag("CPORE_HQ_SDFGI"):
		env.sdfgi_enabled = true
		env.sdfgi_use_occlusion = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
	if _flag("CPORE_HQ_FOG"):
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.004
		env.volumetric_fog_albedo = Color(0.95, 0.85, 0.72)
		env.volumetric_fog_length = 80.0
		env.volumetric_fog_detail_spread = 2.0


## The island's world environment when the engine lights the world (`lit()`): the lab's Forward+ stack (forest-real fr_env.gd). Starting values; the
## owner retunes them on the RTX. Properties Compatibility does not have are accepted and ignored there, so CPORE_LIT=1 layout runs work.
## Switches: CPORE_HQ_TONEMAP=aces (A/B against the default AgX), CPORE_HQ_FOG=0 (no volumetric fog), CPORE_HQ_SDFGI=0 (no SDFGI), CPORE_HQ_SSIL=1.
static func apply_world_environment(env: Environment) -> void:
	if not lit():
		return
	match tonemap_name():
		"aces":
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.tonemap_white = 15.4
		"linear":
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			env.tonemap_white = 1.0
		_:
			env.tonemap_mode = Environment.TONE_MAPPER_AGX
			env.tonemap_white = 6.0
	env.tonemap_exposure = base_exposure()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Aerial perspective: exponential depth fog replaces aerial() of the self-lit shaders (density ~ AIR_DENSITY over the first kilometre).
	env.fog_enabled = OS.get_environment("CPORE_PAINT_DEBUG") == ""   # the debug runs of the painted light read raw colours
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0004
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.15
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.25
	env.ssao_ao_channel_affect = 0.6
	env.ssil_enabled = _flag("CPORE_HQ_SSIL")
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# The painted look lands its palette on screen as written: no contrast or saturation grade, glow low (plan section 2).
	env.adjustment_enabled = not painted()
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	if painted():
		env.glow_intensity = 0.15
	env.sdfgi_enabled = _flag_on("CPORE_HQ_SDFGI")
	if env.sdfgi_enabled:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
		env.sdfgi_use_occlusion = true
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_read_sky_light = true
		env.sdfgi_energy = 1.0
	env.volumetric_fog_enabled = _flag_on("CPORE_HQ_FOG")
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = 0.0022
		env.volumetric_fog_albedo = Color(0.9, 0.95, 1.0)
		env.volumetric_fog_emission = Color(0, 0, 0)
		env.volumetric_fog_gi_inject = 0.6
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_length = 160.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.15
		env.volumetric_fog_sky_affect = 0.0


## Ablation hooks for the AL-5 bench (`BENCH_ABLATE=1`, plans/i1-forward-plus.md section 3/4): `off=` keys that exist so far. Later briefs extend
## the list (ground_pbr, trees, clutter, props, decals, ssr, water) with the same set_feature(key, on) contract.
const FEATURES := ["shadows", "ssao", "sdfgi", "vfog", "glow", "grass"]
## GPU budgets of section 4 (ms, starting values): the bench prints them next to the measured cost.
const FEATURE_BUDGET_MS := {"shadows": 1.5, "grass": 1.2, "ssao": 0.5, "sdfgi": 1.5, "vfog": 0.6, "glow": 0.5}

## Switch one feature on or off on the running island (node = the island scene). Returns false for an unknown key or a missing part.
## Environment features are no-ops where the renderer lacks them (Compatibility), the bench then reports ~0 ms.
static func set_feature(key: String, on: bool, island: Node) -> bool:
	if island == null:
		return false
	var env: Environment = island.world_env.environment if island.get("world_env") != null else null
	match key:
		"shadows":
			if island.get("sun") == null:
				return false
			island.sun.shadow_enabled = on
		"ssao":
			if env == null:
				return false
			env.ssao_enabled = on
		"sdfgi":
			if env == null:
				return false
			env.sdfgi_enabled = on
		"vfog":
			if env == null:
				return false
			env.volumetric_fog_enabled = on
		"glow":
			if env == null:
				return false
			env.glow_enabled = on
		"grass":
			if island.get("grass") == null:
				return false
			island.grass.visible = on
		_:
			return false
	return true


## Current state of a feature (false for an unknown key).
static func get_feature(key: String, island: Node) -> bool:
	if island == null:
		return false
	var env: Environment = island.world_env.environment if island.get("world_env") != null else null
	match key:
		"shadows":
			return island.get("sun") != null and island.sun.shadow_enabled
		"ssao":
			return env != null and env.ssao_enabled
		"sdfgi":
			return env != null and env.sdfgi_enabled
		"vfog":
			return env != null and env.volumetric_fog_enabled
		"glow":
			return env != null and env.glow_enabled
		"grass":
			return island.get("grass") != null and island.grass.visible
	return false


static func apply_sun(sun: DirectionalLight3D) -> void:
	if not is_hq():
		return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = 0.5
	sun.shadow_blur = 1.5
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)


static func apply_viewport(vp: Viewport) -> void:
	if not is_hq():
		return
	vp.use_taa = true
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.msaa_3d = Viewport.MSAA_DISABLED
