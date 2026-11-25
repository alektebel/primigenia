extends SceneTree
# A111: the 12-elevation strip. Columns = sun elevation 60..-8; rows = painted (toward the sun), real (toward the sun), real (away from the sun).
#   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a godot --rendering-driver opengl3 --resolution 256x144 --path godot --script res://game/tests/sky_strip.gd -- <out.jpg>
const Atmo := preload("res://game/island/atmosphere.gd")
const DayNight := preload("res://game/island/day_night.gd")
const Clouds := preload("res://game/island/clouds.gd")
const SkyShader := preload("res://game/shaders/sky.gdshader")
const ELS := [60.0, 38.0, 20.0, 10.0, 5.0, 3.0, 1.0, 0.0, -2.0, -4.0, -6.0, -8.0]
const TW := 256
const TH := 144

func _init() -> void:
	_run.call_deferred()

func hour_for(el: float) -> float:
	var e := clampf(el, -30.0, DayNight.SUN_MAX_DEG)
	var u := 0.5 + acos(clampf(e / DayNight.SUN_MAX_DEG, -1.0, 1.0)) / PI
	return DayNight.SUNRISE + u * (DayNight.SUNSET - DayNight.SUNRISE)

func shot(cam: Camera3D, az: Vector3, pitch_deg: float) -> Image:
	cam.look_at(cam.position + Vector3(az.x, 0.0, az.z).normalized())
	cam.rotate_object_local(Vector3.RIGHT, deg_to_rad(pitch_deg))
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _run() -> void:
	root.size = Vector2i(TW, TH)
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = SkyShader
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.position = Vector3(0, 2.5, 0)
	cam.current = true
	var dn := DayNight.new()
	root.add_child(dn)
	var a := Atmo.new()
	a.env = env
	a.camera = cam
	a.day_night = dn
	root.add_child(a)
	a.set_process(false)   # the strip pins the sun itself
	Clouds.frozen_time = 40.0
	var out := Image.create(TW * ELS.size(), TH * 3, false, Image.FORMAT_RGB8)
	for ci in ELS.size():
		var el: float = ELS[ci]
		var hour := hour_for(el)
		dn.force_hour = hour
		var pal := DayNight.palette(hour)
		for key in pal:
			RenderingServer.global_shader_parameter_set(key, pal[key])
		Clouds.apply({"tod": clampf(pal.sky_tod, 0.0, 1.0), "cover": 0.55, "fog": 0.0})
		var az := Vector3(DayNight.MID_AZ.x, 0.0, DayNight.MID_AZ.z).normalized()   # the strip pins the azimuth: the sun can be raised to 60 deg here
		var ls := (az * cos(deg_to_rad(maxf(el, 5.0))) + Vector3.UP * sin(deg_to_rad(maxf(el, 5.0)))).normalized()
		RenderingServer.global_shader_parameter_set("sun_dir", ls)
		var toward := az
		var pitch_t := clampf(el * 0.5, 5.0, 30.0)
		a.set_mode("painted")
		out.blit_rect(await shot(cam, toward, pitch_t), Rect2i(0, 0, TW, TH), Vector2i(ci * TW, 0))
		a.set_mode("real")
		a._sun_dir = (az * cos(deg_to_rad(el)) + Vector3.UP * sin(deg_to_rad(el))).normalized()
		a._land_dir = ls
		a._true_el = rad_to_deg(asin(a._sun_dir.y))
		a._ev_set = -1.0
		a._apply_look()
		a.update_now(a._true_el, 0.0025)
		a._apply_weight(true)
		out.blit_rect(await shot(cam, toward, pitch_t), Rect2i(0, 0, TW, TH), Vector2i(ci * TW, TH))
		out.blit_rect(await shot(cam, -toward, 10.0), Rect2i(0, 0, TW, TH), Vector2i(ci * TW, TH * 2))
		print("el %.0f done (true el %.2f, hour %.2f)" % [el, a._true_el, hour])
	var args := OS.get_cmdline_user_args()
	out.save_jpg(args[0] if args.size() > 0 else "/tmp/sky_strip.jpg", 0.85)
	quit(0)
