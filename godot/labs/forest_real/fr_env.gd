class_name FREnv
extends Node3D
## Sky and light: Sky3D (MIT, TokisanGames) for the physical sky, clouds and screen-space aerial haze, plus the Forward+ stack
## (SDFGI, volumetric fog, SSAO, SSIL, glow, AgX). Every number below is a STARTING value: verify on the RTX (see README).
## In the Compatibility renderer the Forward+ properties are accepted and ignored, so the same code runs for layout checks.

var sky3d: Node
var env: Environment
var sun: DirectionalLight3D
var tier := "rtx"   # "rtx" (full), "light" (no SDFGI/volumetric/SSIL)

func build(use_tier: String = "rtx") -> void:
	tier = use_tier
	sky3d = load("res://addons/sky_3d/src/Sky3D.gd").new()
	sky3d.name = "Sky3D"
	add_child(sky3d)
	sky3d.game_time_enabled = false       # fixed time of day: bright afternoon, long soft shadows
	sky3d.current_time = 15.3
	sky3d.wind_speed = 1.6
	var dome = sky3d.sky
	dome.cumulus_coverage = 0.62          # broken cloud deck like the meadow reference
	dome.cumulus_intensity = 0.9
	dome.cirrus_coverage = 0.45
	dome.fog_density = 0.0004            # screen-space atmospheric haze (Sky3D AtmFog): blue far ridges, starts light
	dome.fog_start = 60.0
	dome.fog_end = 4500.0
	dome.fog_falloff = 2.2
	sun = sky3d.get_node("SunLight")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_split_1 = 0.048   # first cascade 0-20 m: sharp shadows where the camera is (plan 2.6)
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 0.5      # soft penumbra
	sky3d.sun_energy = 1.0
	env = sky3d.environment
	_apply_environment()

func _apply_environment() -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.85
	env.tonemap_white = 6.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.ambient_light_energy = 1.8        # layout stills only: Compatibility has no SDFGI, so shade under the canopy would be black
	# --- Forward+ only from here ---
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.25
	env.ssao_ao_channel_affect = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	if tier == "rtx":
		env.sdfgi_enabled = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
		env.sdfgi_use_occlusion = true
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_read_sky_light = true
		env.sdfgi_energy = 1.0
		env.ssil_enabled = true
		env.ssil_radius = 4.0
		env.ssil_intensity = 0.8
		# Volumetric fog: SANE density. 0.0025/m = about 8 % extinction over 30 m. The first lab used far more and washed the frame white.
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0022
		env.volumetric_fog_albedo = Color(0.9, 0.95, 1.0)
		env.volumetric_fog_emission = Color(0, 0, 0)
		env.volumetric_fog_gi_inject = 0.6
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_length = 160.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.15
		env.volumetric_fog_sky_affect = 0.0
	else:
		env.sdfgi_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false

func set_time(hours: float) -> void:
	sky3d.current_time = hours

func apply_camera_attributes(cam: Camera3D) -> void:
	if sky3d.camera_attributes != null:
		cam.attributes = sky3d.camera_attributes
