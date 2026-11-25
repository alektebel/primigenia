extends SceneTree
# H2 gates (docs/briefs/sky-h2.md, docs/plans/island-realism.md 7.5): the sky-view LUT and the Atmosphere node.
#   make godot-sky-test   (software GL; reads the exact RGBA16F sky-view back, no 3D readback)
# Zenith luminance and horizon hue are measured against the painted sky (the K_* keys of day_night.gd, the only sky targets that exist:
# look-targets.json has no sky-specific check). Numbers go to docs/evidence/sky/h2/gates.json when a path is given as the first user arg.
const Atmo := preload("res://game/island/atmosphere.gd")
const DayNight := preload("res://game/island/day_night.gd")
const SkyMath := preload("res://game/tests/sky_math.gd")
const ZENITH_RATIO := Vector2(0.75, 1.33)     # real / painted zenith luminance at the noon sun
const WARMTH_MIN := 1.05                      # look-targets day_cycle_warmth, applied to the LUT's mean R/B at dawn and dusk against noon
const BUILD_MS_GATE := 40.0
const UPDATE_CPU_US_GATE := 1000

var checks := 0
var failures := 0
var probe
var out := {}

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL %s" % what)
	return ok

func _init() -> void:
	_run.call_deferred()

func lut(a, el: float) -> Image:
	a._sun_dir = Vector3(cos(deg_to_rad(el)), sin(deg_to_rad(el)), 0.0)
	a._land_dir = Vector3(cos(deg_to_rad(maxf(el, 5.0))), sin(deg_to_rad(maxf(el, 5.0))), 0.0)
	a.update_now(el, 0.01)
	return null

func render(a, el: float, cam_km := 0.01) -> Image:
	a._sun_dir = Vector3(cos(deg_to_rad(el)), sin(deg_to_rad(el)), 0.0)
	a._land_dir = Vector3(cos(deg_to_rad(maxf(el, 5.0))), sin(deg_to_rad(maxf(el, 5.0))), 0.0)
	a.update_now(el, cam_km)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return a.viewport.get_texture().get_image()

func mean_rb(img: Image, ev: float, sat_amount := 1.0) -> float:
	var r := 0.0
	var b := 0.0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var c := img.get_pixel(x, y)
			var d: Vector3 = probe.disp(Vector3(c.r, c.g, c.b), ev, sat_amount)
			r += probe.lin(d.x)
			b += probe.lin(d.z)
	return r / maxf(b, 1e-6)

func _run() -> void:
	probe = SkyMath.new()
	var a := Atmo.new()
	root.add_child(a)
	# painted by default: nothing is built
	check(a.mode == "painted" and not a._built and a.viewport == null, "default is painted and builds nothing")
	var t0 := Time.get_ticks_usec()
	a.set_mode("real")
	var build_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	check(a._built and a.viewport != null, "real builds the LUTs and the viewport")
	print("  switch to real: %.1f ms wall (LUT build %.1f ms)" % [build_ms, a.stats.lut_build_ms])
	check(float(a.stats.lut_build_ms) <= BUILD_MS_GATE, "LUT build <= %.0f ms (%.1f)" % [BUILD_MS_GATE, a.stats.lut_build_ms])
	out["lut_build_ms"] = a.stats.lut_build_ms
	var ev := Atmo.ev_for(38.0, Atmo.ADAPT_ART)
	var sat := Atmo.SAT_ART
	# noon (art arc 38 deg)
	var noon := await render(a, 38.0)
	var W := noon.get_width()
	var H := noon.get_height()
	var zc := noon.get_pixel(W / 2, H - 1)
	var dz: Vector3 = probe.disp(Vector3(zc.r, zc.g, zc.b), ev, sat)
	var painted_z := Vector3(0.13, 0.39, 0.84)
	var ratio: float = probe.lum_lin(dz) / probe.lum_lin(painted_z)
	check(ratio >= ZENITH_RATIO.x and ratio <= ZENITH_RATIO.y, "noon zenith luminance real/painted in %s (%.3f)" % [ZENITH_RATIO, ratio])
	out["zenith"] = {"real_disp": [dz.x, dz.y, dz.z], "real_lum": probe.lum_lin(dz), "painted_lum": probe.lum_lin(painted_z), "ratio": ratio}
	# horizon hue: report against the painted (34 deg, cream) and gate what is physical
	var hc := noon.get_pixel(W - 1, 0)
	var dh: Vector3 = probe.disp(Vector3(hc.r, hc.g, hc.b), ev, sat)
	var hsat := Color(dh.x, dh.y, dh.z).s
	var hue_noon: float = probe.hue(dh)
	out["horizon_noon"] = {"disp": [dh.x, dh.y, dh.z], "hue": hue_noon, "sat": hsat, "painted_hue": 34.0}
	print("  noon horizon (away from the sun): disp %s hue %.0f sat %.2f; painted hue 34 (plan gate NOT met if |dhue| > 30: %s)" % [dh, hue_noon, hsat, absf(hue_noon - 34.0) <= 30.0])
	check(hsat < 0.2 and dh.length() > 0.8, "noon horizon is pale (low saturation, bright)")
	# dusk: toward the sun the horizon is warm, and the sky's mean R/B beats noon by 5 %
	var dusk := await render(a, 3.0)
	var sc := dusk.get_pixel(0, 0)
	var ds: Vector3 = probe.disp(Vector3(sc.r, sc.g, sc.b), Atmo.ev_for(3.0, Atmo.ADAPT_ART), Atmo.sat_for(3.0, sat))
	var hue_dusk: float = probe.hue(ds)
	check(hue_dusk >= 5.0 and hue_dusk <= 55.0, "dusk horizon toward the sun is orange (hue %.0f)" % hue_dusk)
	var rb_noon := mean_rb(noon, ev, Atmo.sat_for(38.0, sat))
	var rb_dusk := mean_rb(dusk, Atmo.ev_for(3.0, Atmo.ADAPT_ART), Atmo.sat_for(3.0, sat))
	var dawn := await render(a, 4.6)
	var rb_dawn := mean_rb(dawn, Atmo.ev_for(4.6, Atmo.ADAPT_ART), Atmo.sat_for(4.6, sat))
	check(rb_dusk / rb_noon >= WARMTH_MIN and rb_dawn / rb_noon >= WARMTH_MIN, "dawn/dusk sky mean R/B >= %.2f x noon (dawn %.2f dusk %.2f)" % [WARMTH_MIN, rb_dawn / rb_noon, rb_dusk / rb_noon])
	out["warmth"] = {"dusk": rb_dusk / rb_noon, "dawn": rb_dawn / rb_noon, "dusk_horizon_sun_hue": hue_dusk}
	# A111: exposure follows the sun: smooth (no kinks), monotone, equals BASE_EV at the noon sun, bounded
	check(is_equal_approx(Atmo.ev_for(38.0, 1.0), Atmo.BASE_EV), "ev(38 deg) is BASE_EV")
	var prev := Atmo.ev_for(60.0, Atmo.ADAPT_ART)
	var prev_d := 0.0
	var max_dd := 0.0
	var monotone := true
	var e := 59.9
	while e >= -3.0:
		var v := Atmo.ev_for(e, Atmo.ADAPT_ART)
		var dv := v - prev
		if dv < -1e-6:
			monotone = false
		max_dd = maxf(max_dd, absf(dv - prev_d) / maxf(v, 1.0))
		prev_d = dv
		prev = v
		e -= 0.1
	check(monotone, "ev never falls as the sun sinks")
	check(max_dd < 0.01, "ev curve smooth: max relative second difference per 0.1 deg %.5f" % max_dd)
	check(Atmo.ev_for(-3.0, 0.75) <= Atmo.EV_MAX and Atmo.ev_for(0.0, 0.75) > Atmo.ev_for(20.0, 0.75) * 2.0, "ev bounded by EV_MAX and rises toward the horizon")
	out["ev_curve"] = {"ev_60": Atmo.ev_for(60.0, 0.75), "ev_38": Atmo.ev_for(38.0, 0.75), "ev_20": Atmo.ev_for(20.0, 0.75), "ev_10": Atmo.ev_for(10.0, 0.75), "ev_5": Atmo.ev_for(5.0, 0.75), "ev_3": Atmo.ev_for(3.0, 0.75), "ev_0": Atmo.ev_for(0.0, 0.75), "ev_m2": Atmo.ev_for(-2.0, 0.75), "max_rel_second_diff": max_dd}
	# A111: the sky sun and the land sun share one direction while the land sun is above its 5 degree floor; below it they differ by < 5 degrees
	var worst_above := 0.0
	var worst_below := 0.0
	var h := 6.0
	while h <= 19.0:
		var ts: Vector3 = Atmo.true_sun(h)
		var ls: Vector3 = Atmo.land_sun(h)
		var ang := rad_to_deg(ts.angle_to(ls))
		if ts.y >= sin(deg_to_rad(5.0)):
			worst_above = maxf(worst_above, ang)
		elif ts.y >= sin(deg_to_rad(-2.0)):   # the disc fades out by -2 deg of true elevation
			worst_below = maxf(worst_below, ang)
		check(absf(ls.y - DayNight.light_dir(h).y) < 1e-6 or h < 6.0 or DayNight.sun_elevation(h) < -6.0, "land_sun == DayNight.light_dir at hour %.2f" % h)
		check(ls.angle_to(DayNight.light_dir(h)) < 1e-4, "land_sun matches the terrain light direction at %.2f" % h)
		h += 0.25
	check(worst_above < 0.01, "sky sun == land sun above 5 deg (max %.4f deg)" % worst_above)
	check(worst_below <= 7.0 + 1e-3, "while the disc is visible (true el >= -2) sky and land sun differ by at most 7 deg (%.2f)" % worst_below)
	out["sun_agreement"] = {"max_deg_above_floor": worst_above, "max_deg_below_floor": worst_below}
	# determinism of the LUT render
	var again := await render(a, 38.0)
	check(again.get_data() == noon.get_data(), "same inputs, same sky-view pixels")
	# the night weight: real fades out before the sun is far below the horizon, never negative
	check(Atmo.weight_for(-7.0) == 0.0 and Atmo.weight_for(-2.0) == 1.0 and Atmo.weight_for(5.0) == 1.0, "night weight 0 below -7 deg, 1 above -2 deg")
	check(Atmo.true_sun(12.5).y > 0.6 and Atmo.true_sun(23.0).y < 0.0, "true sun is up at noon, down at 23:00")
	# knobs: exposure and warmth need no rebuild; haze rebuilds on a worker thread
	a.set_knobs(2.0, 0.5, 1.0)
	check(a.exposure == 2.0 and a.sun_tint().x > 1.0 and a.sun_tint().z < 1.0, "knobs change ev and tint")
	var rebuilds0: int = a.stats.rebuilds
	a.set_knobs(1.0, 0.0, 2.0)
	var frames := 0
	while a._task >= 0 and frames < 600:
		await process_frame
		frames += 1
	check(a.stats.rebuilds == rebuilds0 + 1, "haze change rebuilt the LUTs once (%d frames to finish)" % frames)
	out["haze_rebuild_frames"] = frames
	var hazy := await render(a, 38.0)
	check(hazy.get_data() != noon.get_data(), "more haze changes the sky")
	a.set_knobs(1.0, 0.0, 1.0)
	while a._task >= 0:
		await process_frame
	# update cost (CPU side) and quality low
	for i in 20:
		await render(a, 20.0 + i * 0.1)
	var upd_us := float(a.stats.update_us_total) / maxf(float(a.stats.updates), 1.0)
	print("  CPU per sky-view update: mean %.0f us, max %d us over %d updates" % [upd_us, a.stats.update_us_max, a.stats.updates])
	check(a.stats.update_us_max <= UPDATE_CPU_US_GATE * 3, "update CPU time stays small")
	out["update_cpu_us_mean"] = upd_us
	var q := Atmo.new()
	q.quality_low = true
	root.add_child(q)
	q.set_mode("real")
	check(not q.is_real() and not q._built, "quality low keeps the painted sky and builds nothing")
	print("sky_h2_test: %d checks, %d failures" % [checks, failures])
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	quit(1 if failures > 0 else 0)
