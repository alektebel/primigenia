class_name BLEnv
extends FREnv
## All values are WL-B1 starting look values; RTX verifies GI and volumetric dust.
func build(use_tier: String = "rtx") -> void:
	super.build(use_tier)
	sky3d.current_time = 16.8
	sky3d.sky.cumulus_coverage = .12
	sky3d.sky.cirrus_coverage = .18
	sky3d.sky.fog_density = .00028
	sun.light_color = Color(1.0, .83, .64)
	sun.light_energy = 1.25
	sun.light_indirect_energy = 1.4
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.68, .61, .48)
	env.ambient_light_energy = .65
	env.ambient_light_sky_contribution = .35
	env.adjustment_saturation = 1.0
	env.tonemap_exposure = 1.0
	env.volumetric_fog_density = .00065
	env.volumetric_fog_albedo = Color(.83, .68, .44)
	env.volumetric_fog_length = 420.0
	if use_tier == "light":
		sky3d.sky.fog_density = 0.0
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
