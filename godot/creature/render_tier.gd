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


static func decide_lit(rendering_method: String, override: String) -> bool:
	if override == "1":
		return true
	if override == "0":
		return false
	return rendering_method == "forward_plus"


static func _flag(name: String) -> bool:
	return OS.get_environment(name) == "1"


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
## What only Forward+ can draw comes in three looks (`apply_look`, F10 Light `look3d`, settings "world_look", env CPORE_LOOK).
## Switches: CPORE_HQ_TONEMAP=agx (A/B against the default ACES), CPORE_HQ_FOG=0|1, CPORE_HQ_SDFGI=0|1 (against the look), CPORE_HQ_SSIL=1.
static func apply_world_environment(env: Environment) -> void:
	if not lit():
		return
	if OS.get_environment("CPORE_HQ_TONEMAP").to_lower() == "agx":
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_white = 6.0
	else:                                                    # the tone map every world colour was picked under (look.gd TONEMAP_*)
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 15.4
	env.tonemap_exposure = 0.926
	# The fill is the self-lit path's own colour (day_night.gd sets it every frame), not the sky's cube map: that one holds display colours put through the inverse tone map.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Aerial perspective: exponential depth fog replaces aerial() of the self-lit shaders (density ~ AIR_DENSITY over the first kilometre).
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0004
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.034       # 0.15 at the old sun energy of 1.0; the sun is 4.4 now
	env.ssao_radius = 0.8
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_ao_channel_affect = 0.6
	env.ssil_enabled = _flag("CPORE_HQ_SSIL")
	env.glow_intensity = 0.3
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.5
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_read_sky_light = true
	env.sdfgi_energy = 1.0
	env.volumetric_fog_density = 0.0012      # STARTING VALUE (it was 0.0022: a lilac veil on every hill of the owner's shots of 2026-12-24)
	env.volumetric_fog_albedo = Color(0.9, 0.95, 1.0)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_gi_inject = 0.6
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_sky_affect = 0.0
	var want := OS.get_environment("CPORE_LOOK")
	apply_look(env, want if want in LOOKS else world_look)


## clear  none of the effects below: sun, fill and tone map are then the Compatibility ones (the default until the owner has compared them on the RTX)
## soft   contact shadows in the fill light only, and a little glow
## rich   the stack the owner played on 2026-12-24 over the corrected light: SSAO that also darkens sunlit ground (in a meadow every blade counts as a crease),
##        SDFGI (it replaces the fill colour with the sky's cube map: purple-grey hills), volumetric haze (0.0022: 30 % of a surface 160 m away; now 0.0012: 17 %), glow
const LOOKS := ["clear", "soft", "rich"]
static var world_look := "clear"

static func apply_look(env: Environment, look: String) -> void:
	if not lit():
		return
	world_look = look if look in LOOKS else "clear"
	var rich := world_look == "rich"
	env.ssao_enabled = world_look != "clear"
	env.ssao_intensity = 2.0 if rich else 1.0
	env.ssao_light_affect = 0.25 if rich else 0.0
	env.glow_enabled = world_look != "clear"
	env.sdfgi_enabled = _flag_or("CPORE_HQ_SDFGI", rich)
	env.volumetric_fog_enabled = _flag_or("CPORE_HQ_FOG", rich)


static func _flag_or(name: String, otherwise: bool) -> bool:
	var v := OS.get_environment(name)
	return v == "1" if v in ["0", "1"] else otherwise


## Ablation hooks for the AL-5 bench (`BENCH_ABLATE=1`, plans/i1-forward-plus.md section 3/4): `off=` keys that exist so far. Later briefs extend
## the list (ground_pbr, trees, clutter, props, decals, ssr, water) with the same set_feature(key, on) contract.
const FEATURES := ["shadows", "ssao", "sdfgi", "vfog", "glow", "grass", "ground_pbr"]
## GPU budgets of section 4 (ms, starting values): the bench prints them next to the measured cost.
const FEATURE_BUDGET_MS := {"shadows": 1.5, "grass": 1.2, "ssao": 0.5, "sdfgi": 1.5, "vfog": 0.6, "glow": 0.5, "ground_pbr": 1.5}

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
		"ground_pbr":
			if island.get("terrain_chunks") == null or not island.terrain_chunks.ground_pbr_on:
				return false
			island.terrain_chunks.set_ground_pbr(on)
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
		"ground_pbr":
			return island.get("terrain_chunks") != null and island.terrain_chunks.ground_pbr_on and island.terrain_chunks.materials[0][0].get_shader_parameter("ground_pbr") == true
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
