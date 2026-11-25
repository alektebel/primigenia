extends SceneTree
# H2 round 2 diagnosis: sky-view radiance at zenith / horizon / 30 deg, toward and away from the sun, for 12 sun elevations, before and
# after exposure and tone mapping, with variants (ozone off, multiple scattering off). Optional user arg 1: out.json, arg 2: ev.
const Atmo := preload("res://game/island/atmosphere.gd")
var M := preload("res://game/tests/sky_math.gd").new()
const ELS := [60.0, 38.0, 20.0, 10.0, 5.0, 3.0, 1.0, 0.0, -2.0, -4.0, -6.0, -8.0]

func _init() -> void:
	_run.call_deferred()

func px(img: Image, x: int, y: int) -> Vector3:
	var c := img.get_pixel(x, y)
	return Vector3(c.r, c.g, c.b)

func sat(c: Vector3) -> float:
	var m := maxf(c.x, maxf(c.y, c.z))
	return 0.0 if m <= 1e-9 else (m - minf(c.x, minf(c.y, c.z))) / m

func samples(a, el: float, ev: float) -> Dictionary:
	a._sun_dir = Vector3(cos(deg_to_rad(el)), sin(deg_to_rad(el)), 0.0)
	a._land_dir = Vector3(cos(deg_to_rad(maxf(el, 5.0))), sin(deg_to_rad(maxf(el, 5.0))), 0.0)
	a.update_now(el, 0.01)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = a.viewport.get_texture().get_image()
	var W := img.get_width()
	var H := img.get_height()
	var v30 := sqrt(deg_to_rad(30.0) / (PI / 2.0 + 0.0017))
	var pts := {"zenith": [W / 2, H - 1], "hor_away": [W - 1, 0], "hor_sun": [0, 0], "el30_away": [W - 1, int(v30 * H)], "el30_sun": [0, int(v30 * H)]}
	var o := {}
	for k in pts:
		var L := px(img, pts[k][0], pts[k][1])
		var t := M.tm(L * ev)
		var d := M.disp(L, ev)
		var ev2 := Atmo.ev_for(el, Atmo.ADAPT_ART)
		var d2 := M.disp(L, ev2, Atmo.sat_for(el, Atmo.SAT_ART))
		o[k] = {"ev2": ev2, "disp2": [d2.x, d2.y, d2.z], "sat_disp2": sat(d2), "L": [L.x, L.y, L.z], "lum_L": 0.2126 * L.x + 0.7152 * L.y + 0.0722 * L.z, "sat_L": sat(L),
			"x_ev": [L.x * ev, L.y * ev, L.z * ev], "tm_lin": [t.x, t.y, t.z], "sat_tm": sat(t), "disp": [d.x, d.y, d.z], "sat_disp": sat(d)}
	return o

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ev: float = float(args[1]) if args.size() > 1 else Atmo.BASE_EV
	var a := Atmo.new()
	a.ozone = float(args[2]) if args.size() > 2 else 1.0
	root.add_child(a)
	a._build_now()
	var res := {"ev": ev, "base": [], "no_ozone": [], "no_ms": []}
	for el in ELS:
		res.base.append({"el": el, "s": await samples(a, el, ev)})
	var m: ShaderMaterial = a.rect.material
	var oz = a.params["ozone_absorption"]
	m.set_shader_parameter("atmo_oz", Vector3.ZERO)
	for el in ELS:
		res.no_ozone.append({"el": el, "s": await samples(a, el, ev)})
	m.set_shader_parameter("atmo_oz", oz)
	var black := ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBAF))
	m.set_shader_parameter("atmo_ms", black)
	for el in ELS:
		res.no_ms.append({"el": el, "s": await samples(a, el, ev)})
	for v in ["base"]:
		print("== round 2 display (ev_for, sat_for, ozone x%.1f)" % a.ozone)
		for r in res[v]:
			var z = r.s.zenith
			var h = r.s.hor_away
			var hs = r.s.hor_sun
			var mm = r.s.el30_away
			print("el %5.1f ev %6.1f  zen %.2f %.2f %.2f | 30away %.2f %.2f %.2f | hor_away %.2f %.2f %.2f | hor_sun %.2f %.2f %.2f" % [r.el, z.ev2, z.disp2[0], z.disp2[1], z.disp2[2], mm.disp2[0], mm.disp2[1], mm.disp2[2], h.disp2[0], h.disp2[1], h.disp2[2], hs.disp2[0], hs.disp2[1], hs.disp2[2]])
	for v in ["base", "no_ozone", "no_ms"]:
		print("== %s ev %.2f" % [v, ev])
		for r in res[v]:
			var z = r.s.zenith
			var h = r.s.hor_away
			var hs = r.s.hor_sun
			print("el %5.1f  zen lumL %.4f satL %.2f -> disp %.2f %.2f %.2f | hor_away lumL %.4f disp %.2f %.2f %.2f | hor_sun lumL %.4f disp %.2f %.2f %.2f" % [r.el, z.lum_L, z.sat_L, z.disp[0], z.disp[1], z.disp[2], h.lum_L, h.disp[0], h.disp[1], h.disp[2], hs.lum_L, hs.disp[0], hs.disp[1], hs.disp[2]])
	if args.size() > 0 and args[0] != "":
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(res, " "))
		f.close()
	quit(0)
