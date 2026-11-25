extends SceneTree
# H2 probe/gate: renders the sky-view LUT for several sun elevations, reads the exact RGBA16F radiance back and reports zenith
# luminance and horizon colour as display values (the same tm/srgb as the sky shader), against the painted sky of day_night.gd.
#   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a godot --rendering-driver opengl3 --resolution 640x360 --path godot --script res://game/tests/sky_lut_probe.gd -- [out.json] [ev] [haze]
const Atmo := preload("res://game/island/atmosphere.gd")
const DayNight := preload("res://game/island/day_night.gd")
var M := preload("res://game/tests/sky_math.gd").new()

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else ""
	var ev: float = float(args[1]) if args.size() > 1 else Atmo.BASE_EV
	var haze: float = float(args[2]) if args.size() > 2 else 1.0
	var a := Atmo.new()
	a.haze = haze
	root.add_child(a)
	a._build_now()
	var rows := []
	for el in [60.0, 38.0, 20.0, 10.0, 5.0, 3.0, 1.0, 0.0, -2.0, -4.0, -6.0]:
		a._sun_dir = Vector3(cos(deg_to_rad(el)), sin(deg_to_rad(el)), 0.0)
	a._land_dir = Vector3(cos(deg_to_rad(maxf(el, 5.0))), sin(deg_to_rad(maxf(el, 5.0))), 0.0)
		a.update_now(el, 0.01)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := a.viewport.get_texture().get_image()
		var W := img.get_width()
		var H := img.get_height()
		# zenith: elevation 90 deg is v = 1 (last row); horizon: v = 0 (first row); azimuth: toward the sun x = 0, away x = 1
		var zen: Color = img.get_pixel(W / 2, H - 1)
		var hor_away: Color = img.get_pixel(W - 1, 0)
		var hor_sun: Color = img.get_pixel(0, 0)
		# 30 deg elevation: l = el - el_h; v = sqrt(l / M) with M = pi/2 + dip
		var Mx := PI / 2.0 + 0.0017
		var v30 := sqrt(deg_to_rad(30.0) / Mx)
		var mid_away: Color = img.get_pixel(W - 1, int(v30 * H))
		var dz := M.disp(Vector3(zen.r, zen.g, zen.b), ev)
		var dh := M.disp(Vector3(hor_away.r, hor_away.g, hor_away.b), ev)
		var ds := M.disp(Vector3(hor_sun.r, hor_sun.g, hor_sun.b), ev)
		var dm := M.disp(Vector3(mid_away.r, mid_away.g, mid_away.b), ev)
		rows.append({"sun_el": el, "zenith_L": [zen.r, zen.g, zen.b], "zenith_disp": [dz.x, dz.y, dz.z], "zenith_lum": M.lum_lin(dz),
			"horizon_away_disp": [dh.x, dh.y, dh.z], "horizon_away_hue": M.hue(dh), "horizon_sun_disp": [ds.x, ds.y, ds.z], "horizon_sun_hue": M.hue(ds),
			"mid30_away_disp": [dm.x, dm.y, dm.z]})
		print("sun %5.1f  zenith L %.4f %.4f %.4f disp %.3f %.3f %.3f lum %.3f | horizon(away) disp %.3f %.3f %.3f hue %.0f | horizon(sun) %.3f %.3f %.3f hue %.0f" % [el, zen.r, zen.g, zen.b, dz.x, dz.y, dz.z, M.lum_lin(dz), dh.x, dh.y, dh.z, M.hue(dh), ds.x, ds.y, ds.z, M.hue(ds)])
	var pz := Vector3(0.13, 0.39, 0.84)
	var ph := Vector3(0.95, 0.84, 0.70)
	print("painted noon zenith disp %s lum %.3f | horizon %s hue %.0f" % [pz, M.lum_lin(pz), ph, M.hue(ph)])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"ev": ev, "haze": haze, "rows": rows, "painted_zenith_lum": M.lum_lin(pz)}, "  "))
		f.close()
	quit(0)
