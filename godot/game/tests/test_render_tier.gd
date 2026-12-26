extends RefCounted
# RenderTier.lit() decision table (I1-1 step 2): lit by default only in Forward+, CPORE_LIT=0|1 overrides either way.

func run(t) -> void:
	for row in [["forward_plus", "", true], ["forward_plus", "0", false], ["forward_plus", "1", true],
			["gl_compatibility", "", false], ["gl_compatibility", "1", true], ["gl_compatibility", "0", false],
			["mobile", "", false], ["gl_compatibility", "2", false], ["forward_plus", "x", true]]:
		t.eq(RenderTier.decide_lit(row[0], row[1]), row[2], "decide_lit(%s, '%s')" % [row[0], row[1]])
	# Ablation hooks (step 7): unique keys, every budget names a feature, an unknown key or a missing island is refused.
	var seen := {}
	for key in RenderTier.FEATURES:
		t.check(not seen.has(key), "feature key %s is unique" % key)
		seen[key] = true
	for key in RenderTier.FEATURE_BUDGET_MS:
		t.check(RenderTier.FEATURES.has(key), "budget key %s is a feature" % key)
	t.check(not RenderTier.set_feature("ssao", false, null), "set_feature without an island is refused")
	t.check(not RenderTier.get_feature("ssao", null), "get_feature without an island is false")
	# valley-look: `clear`, the default, draws none of the Forward+ extras, so sun, fill and tone map are the only light, the same as in Compatibility
	var env := Environment.new()
	var was := OS.get_environment("CPORE_LIT")
	OS.set_environment("CPORE_LIT", "1")
	var Look := preload("res://game/island/look.gd")
	RenderTier.apply_world_environment(env)
	t.check(env.tonemap_mode == Environment.TONE_MAPPER_ACES and absf(env.tonemap_exposure - Look.TONEMAP_EXPOSURE) < 1e-4 and absf(env.tonemap_white - Look.TONEMAP_WHITE) < 1e-4, "engine-lit tone map is the self-lit one")
	t.check(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR, "engine-lit fill is a colour, not the sky's cube map")
	t.check(not (env.ssao_enabled or env.ssil_enabled or env.sdfgi_enabled or env.volumetric_fog_enabled or env.glow_enabled), "clear: no SSAO, SSIL, SDFGI, haze or glow")
	RenderTier.apply_look(env, "soft")
	t.check(env.ssao_enabled and env.ssao_light_affect == 0.0 and not env.sdfgi_enabled and not env.volumetric_fog_enabled, "soft: contact shadows never darken sunlit ground")
	RenderTier.apply_look(env, "rich")
	t.check(env.ssao_enabled and env.sdfgi_enabled and env.volumetric_fog_enabled, "rich: everything on")
	RenderTier.apply_look(env, "nonsense")
	t.check(RenderTier.world_look == "clear", "an unknown look is clear")
	OS.set_environment("CPORE_LIT", was)
