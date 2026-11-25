extends Node
## H2 of docs/plans/island-realism.md part V: the real sky (Hillaire 2020). Owns the LUTs and drives the sky shader; H3 (aerial perspective)
## and H4 (space) are not here.
##   * transmittance 256x64 and multiple scattering 32x32: built on the CPU by the extension (CporeAtmosphere.build, RGBAF), once when the sky
##     is first switched on and again, on a worker thread, when the haze knob changes. Never per frame.
##   * sky-view 192x108: a SubViewport (use_hdr_2d, RGBA16F) with game/shaders/atmo_skyview.gdshader, re-rendered (UPDATE_ONCE) only when the
##     sun elevation, the camera height or a knob moved, at most every UPDATE_MIN_S (0.5 s).
## Mode: "painted" (default; today's gradient sky, nothing is built or rendered) or "real" (the F10 option `sky`). Quality low keeps painted.
## Night stays painted: the real sky is weighted by the sun's elevation (WEIGHT_FROM..WEIGHT_TO degrees) and the night layers are not touched.
const DayNight := preload("res://game/island/day_night.gd")
const SKYVIEW_SHADER := preload("res://game/shaders/atmo_skyview.gdshader")
const SKYVIEW_W := 192
const SKYVIEW_H := 108
const WEIGHT_FROM := -7.0     # sun elevation (deg) below which the sky is fully painted
const WEIGHT_TO := -2.0       # ... and above which it is fully real
const UPDATE_MIN_S := 0.5      # a sky-view pass costs ~100 ms on software GL (loaded llvmpipe); the sun moves ~0.5 deg/s at most, so 2 per second is smooth
const SUN_EL_EPS := 0.04      # deg; a smaller sun move does not re-render the sky-view
const CAM_REL_EPS := 0.03
const CAM_ABS_EPS_KM := 0.002
const MIN_CAM_KM := 0.002

# Owner-visible knobs (F10 group "sky"). Neutral values:
const EV_NEUTRAL := 1.0       # exposure multiplier on BASE_EV
const WARMTH_NEUTRAL := 0.0   # 0 = the physical sun colour; +1 tilts the sun illuminance x1.17 red, x0.70 blue; -1 the other way
const OZONE_NEUTRAL := 1.0    # multiplier on the ozone absorption (the real column varies about 0.6..1.6 x the standard one)
## ARTISTIC multipliers (round 2, A111). Each has its physical/neutral value; the shipped default is the artistic one. Starting values,
## checked by docs/evidence/sky/h2r2 (the 12-elevation strip and the painted/round 1/round 2 frames).
const OZONE_ART := 2.0        # neutral 1.0 = the standard column; real columns reach ~1.6 x; 2.0 deepens the blue of the twilight zenith (Chappuis band)
const SAT_NEUTRAL := 1.0      # display saturation after the tone map (ACES desaturates the bright blue sky: zenith 0.80 -> 0.62 at noon)
const SAT_ART := 1.3
const ADAPT_NEUTRAL := 1.0    # 1 = the exposure follows the zenith luminance fully (an eye or camera that adapts), 0 = fixed exposure (round 1)
const ADAPT_ART := 0.75
const EV_MAX := 150.0         # the exposure never exceeds this (soft cap): the sun at/below the horizon is a dim sky, not a bright one
const HAZE_NEUTRAL := 1.0     # multiplier on the Mie coefficients (canon is already x1.5 Earth, plan 7.2)
## sky_ev at neutral: calibrated so the noon zenith matches the painted zenith luminance (docs/evidence/sky/h2/gates.md). Starting value.
const BASE_EV := 9.0

static var mode_default := "painted"
## The live node of the island, for the F10 options (their callables must not capture the node: the registry outlives the island).
static var current: Node = null
var mode := "painted"
var exposure := EV_NEUTRAL
var warmth := WARMTH_NEUTRAL
var haze := HAZE_NEUTRAL
var ozone := OZONE_ART
var saturation := SAT_ART
var adapt := ADAPT_ART
var quality_low := false       # quality low keeps the painted sky whatever the option says

var env: Environment
var camera: Camera3D
var day_night: Node
var sky_mat: ShaderMaterial

var viewport: SubViewport
var rect: ColorRect
var params: Dictionary = {}
var _trans_tex: ImageTexture
var _ms_tex: ImageTexture
var _built := false
var _task := -1
var _pending_haze := -1.0
var _built_haze := -1.0
var _t_since := 99.0
var _last_el := 999.0
var _last_cam := -1.0
var _dirty := true
var _sun_dir := Vector3.UP
var _weight := 0.0
var _land_dir := Vector3.UP    # the terrain light's direction (the art arc with the 5 degree floor): the sun disc is drawn there
var _true_el := 90.0
var _ev_set := -1.0

# Cost counters (read by the tests): CPU time of the node's own work, per call that did something and in total.
var stats := {"updates": 0, "update_us_total": 0, "update_us_max": 0, "rebuilds": 0, "lut_build_ms": 0.0, "frames": 0, "frame_us_total": 0}

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func is_real() -> bool:
	return mode == "real" and not quality_low

func set_mode(m: String) -> void:
	mode = m
	_dirty = true
	if is_real() and not _built:
		_build_now()
	_apply_weight(true)

func set_knobs(ev: float, warm: float, hz: float) -> void:
	exposure = ev
	warmth = warm
	if not is_equal_approx(hz, haze):
		haze = hz
		if _built:
			_request_rebuild()
	_dirty = true

## Look knobs (A111): display saturation and how fully the exposure follows the sky's luminance (see SAT_ART, ADAPT_ART).
func set_look(sat: float, adapt_amount: float) -> void:
	saturation = sat
	adapt = adapt_amount
	_dirty = true
	_ev_set = -1.0

## The sun elevation (deg) and direction of an hour: the art arc of DayNight without the 5 degree floor and the moon swap.
static func true_sun(hour: float) -> Vector3:
	var e := DayNight.sun_elevation(hour)
	var u := (hour - DayNight.SUNRISE) / (DayNight.SUNSET - DayNight.SUNRISE)
	var horiz: Vector3 = DayNight.MID_AZ.rotated(Vector3.UP, -(u - 0.5) * PI)
	var er := deg_to_rad(e)
	return (horiz * cos(er) + Vector3.UP * sin(er)).normalized()

## The land sun: the direction DayNight.light_dir gives the terrain light (art arc, elevation floored at 5 degrees) without its moon swap
## below -6 degrees (the real sky is weight 0 there anyway). The sky's sun disc is drawn exactly here, so the disc, the terrain light and the
## shadows share one direction wherever the disc is visible (true elevation >= 5 degrees: identical to true_sun; below: the disc stays at
## 5 degrees, the terrain light does too, and the disc fades out between 0.5 and -2 degrees of TRUE elevation, see sky.gdshader).
static func land_sun(hour: float) -> Vector3:
	var e := maxf(DayNight.sun_elevation(hour), DayNight.LIGHT_FLOOR_DEG)
	var u := (hour - DayNight.SUNRISE) / (DayNight.SUNSET - DayNight.SUNRISE)
	var horiz: Vector3 = DayNight.MID_AZ.rotated(Vector3.UP, -(u - 0.5) * PI)
	var er := deg_to_rad(e)
	return (horiz * cos(er) + Vector3.UP * sin(er)).normalized()

## Sky exposure that follows the sun (A111). The sky's own luminance (the zenith of the LUT, measured with sky_diag.gd at ozone x2:
## docs/evidence/sky/h2r2/diag_oz2.json) falls 14x from 38 degrees to the horizon; a fixed exposure turned dawn and dusk dark and grey.
## ev = BASE_EV * (L_zenith(38) / L_zenith(el)) ^ adapt, smooth (Catmull-Rom on ln of the ratio, no kinks), soft-capped at EV_MAX.
const EV_NODE_EL := [-3.0, -2.0, -1.0, 0.0, 1.0, 3.0, 5.0, 10.0, 20.0, 38.0, 60.0]
const EV_NODE_LN := [4.69, 3.96, 3.21, 2.646, 2.244, 1.656, 1.273, 0.775, 0.365, 0.0, -0.313]    # ln(L_zenith(38) / L_zenith(el))
static func ev_for(el_deg: float, adapt_amount: float) -> float:
	var n := EV_NODE_EL.size()
	var e := clampf(el_deg, EV_NODE_EL[0], EV_NODE_EL[n - 1])
	var i := 0
	while i < n - 2 and e > EV_NODE_EL[i + 1]:
		i += 1
	var t0: float = EV_NODE_EL[i]
	var t1: float = EV_NODE_EL[i + 1]
	var w := (e - t0) / (t1 - t0)
	var pre: float = EV_NODE_LN[maxi(i - 1, 0)]
	var post: float = EV_NODE_LN[mini(i + 2, n - 1)]
	var pre_t: float = (EV_NODE_EL[maxi(i - 1, 0)] - t0) if i > 0 else -1.0
	var post_t: float = (EV_NODE_EL[mini(i + 2, n - 1)] - t0) if i + 2 < n else (t1 - t0) + 1.0
	var r := cubic_interp_ln(EV_NODE_LN[i], EV_NODE_LN[i + 1], pre, post, w, t1 - t0, pre_t, post_t)
	var raw := BASE_EV * exp(adapt_amount * r)
	return raw / pow(1.0 + pow(raw / EV_MAX, 8.0), 0.125)

## Display saturation vs the TRUE sun elevation: the artistic boost fades out as the sun goes down (the pure red afterglow of round 2's first frames).
static func sat_for(el_deg: float, sat_amount: float) -> float:
	return lerpf(1.0, sat_amount, smoothstep(-2.0, 4.0, el_deg))

static func cubic_interp_ln(a: float, b: float, pre: float, post: float, w: float, b_t: float, pre_t: float, post_t: float) -> float:
	return cubic_interpolate_in_time(a, b, pre, post, w, b_t, pre_t, post_t)

static func weight_for(elev_deg: float) -> float:
	return smoothstep(WEIGHT_FROM, WEIGHT_TO, elev_deg)

func sun_tint() -> Vector3:
	return Vector3(exp(0.16 * warmth), 1.0, exp(-0.36 * warmth))

func _sky_material() -> ShaderMaterial:
	if sky_mat == null and env != null and env.sky != null:
		sky_mat = env.sky.sky_material as ShaderMaterial
	return sky_mat

func _params() -> Dictionary:
	var p: Dictionary = CporeAtmosphere.params_canon()
	p["mie_scattering"] = float(p["mie_scattering"]) * haze
	p["mie_absorption"] = float(p["mie_absorption"]) * haze
	p["ozone_absorption"] = (p["ozone_absorption"] as Vector3) * ozone
	return p

func _build_now() -> void:
	if not ClassDB.class_exists("CporeAtmosphere"):
		push_warning("atmosphere: extension class CporeAtmosphere missing, the sky stays painted")
		mode = "painted"
		return
	params = _params()
	var r: Dictionary = CporeAtmosphere.build(params, 0)
	_adopt(r)
	_make_viewport()

func _adopt(r: Dictionary) -> void:
	_trans_tex = ImageTexture.create_from_image(r["transmittance"])
	_ms_tex = ImageTexture.create_from_image(r["multiscatter"])
	stats["rebuilds"] += 1
	stats["lut_build_ms"] = float(r["ms_total"])
	_built = true
	_built_haze = haze
	_push_params()
	_dirty = true

func _request_rebuild() -> void:
	if _task >= 0:
		_pending_haze = haze
		return
	var p := _params()
	params = p
	_task = WorkerThreadPool.add_task(func() -> void: _result = CporeAtmosphere.build(p, 0))
var _result: Dictionary = {}

func _make_viewport() -> void:
	if viewport != null:
		return
	viewport = SubViewport.new()
	viewport.name = "SkyViewLUT"
	viewport.size = Vector2i(SKYVIEW_W, SKYVIEW_H)
	viewport.use_hdr_2d = true
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rect = ColorRect.new()
	rect.size = Vector2(SKYVIEW_W, SKYVIEW_H)
	var m := ShaderMaterial.new()
	m.shader = SKYVIEW_SHADER
	rect.material = m
	viewport.add_child(rect)
	add_child(viewport)
	_push_params()

## The LUT constants go to the sky-view generator and to the sky shader (the same uniform names, from atmo.gdshaderinc).
func _push_params() -> void:
	var mats: Array = []
	if rect != null:
		mats.append(rect.material)
	if _sky_material() != null:
		mats.append(sky_mat)
	for m in mats:
		m.set_shader_parameter("atmo_trans", _trans_tex)
		m.set_shader_parameter("atmo_ms", _ms_tex)
		m.set_shader_parameter("atmo_rg", float(params["ground_radius_km"]))
		m.set_shader_parameter("atmo_rt", float(params["top_radius_km"]))
		m.set_shader_parameter("atmo_ray", params["rayleigh_scattering"])
		m.set_shader_parameter("atmo_ray_h", float(params["rayleigh_scale_height_km"]))
		m.set_shader_parameter("atmo_mie_s", float(params["mie_scattering"]))
		m.set_shader_parameter("atmo_mie_a", float(params["mie_absorption"]))
		m.set_shader_parameter("atmo_mie_h", float(params["mie_scale_height_km"]))
		m.set_shader_parameter("atmo_mie_g", float(params["mie_g"]))
		m.set_shader_parameter("atmo_oz", params["ozone_absorption"])
		m.set_shader_parameter("atmo_oz_c", float(params["ozone_center_km"]))
		m.set_shader_parameter("atmo_oz_w", float(params["ozone_half_width_km"]))
	if _sky_material() != null and viewport != null:
		sky_mat.set_shader_parameter("atmo_skyview", viewport.get_texture())

func _hour() -> float:
	if day_night == null:
		return 12.5
	return day_night.current_hour()

func _cam_km() -> float:
	var y := camera.global_position.y if camera != null else 0.0
	return maxf(y / 1000.0, MIN_CAM_KM)

func _apply_weight(force := false) -> void:
	var m := _sky_material()
	if m == null:
		return
	var w := 0.0
	if is_real() and _built:
		var elev := rad_to_deg(asin(clampf(_sun_dir.y, -1.0, 1.0)))
		w = weight_for(elev)
	if force or not is_equal_approx(w, _weight):
		_weight = w
		m.set_shader_parameter("atmo_w", w)

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_poll_rebuild()
	if is_real() and _built:
		var hr := _hour()
		_sun_dir = true_sun(hr)
		_land_dir = land_sun(hr)
		_true_el = rad_to_deg(asin(clampf(_sun_dir.y, -1.0, 1.0)))
		_apply_weight()
		_apply_look()
		_t_since += delta
		if _weight > 0.0 and _t_since >= UPDATE_MIN_S:
			_maybe_update()
	else:
		_apply_weight()
	stats["frames"] += 1
	stats["frame_us_total"] += Time.get_ticks_usec() - t0

## Exposure follows the sun, every frame (cheap: a few multiplies); the uniforms only change when the value moved 0.1 %.
func _apply_look() -> void:
	var s := _sky_material()
	if s == null:
		return
	var ev := ev_for(_true_el, adapt) * exposure
	if absf(ev - _ev_set) > 0.001 * ev:
		_ev_set = ev
		s.set_shader_parameter("atmo_ev", ev)
		s.set_shader_parameter("atmo_sat", sat_for(_true_el, saturation))
		s.set_shader_parameter("atmo_sun_mu", sin(deg_to_rad(_true_el)))
	s.set_shader_parameter("atmo_sun", _land_dir)

func _poll_rebuild() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_adopt(_result)
	if _pending_haze >= 0.0 and not is_equal_approx(_pending_haze, _built_haze):
		_pending_haze = -1.0
		_request_rebuild()

func _maybe_update() -> void:
	var el := rad_to_deg(asin(clampf(_sun_dir.y, -1.0, 1.0)))
	var cam := _cam_km()
	if not _dirty and absf(el - _last_el) < SUN_EL_EPS and absf(cam - _last_cam) <= CAM_REL_EPS * cam + CAM_ABS_EPS_KM:
		return
	update_now(el, cam)

## Re-render the sky-view for this sun elevation (deg) and camera height (km) and tell the sky shader. Returns the CPU microseconds.
func update_now(el_deg: float, cam_km: float) -> int:
	var t0 := Time.get_ticks_usec()
	_last_el = el_deg
	_last_cam = cam_km
	_dirty = false
	_t_since = 0.0
	var m := rect.material as ShaderMaterial
	m.set_shader_parameter("cam_km", cam_km)
	m.set_shader_parameter("sun_el", deg_to_rad(el_deg))
	m.set_shader_parameter("sun_E", sun_tint())
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var s := _sky_material()
	if s != null:
		s.set_shader_parameter("atmo_cam_km", cam_km)
		s.set_shader_parameter("atmo_sun", _land_dir)
		s.set_shader_parameter("atmo_E", sun_tint())
		s.set_shader_parameter("atmo_ev", ev_for(el_deg, adapt) * exposure)
		s.set_shader_parameter("atmo_sat", sat_for(el_deg, saturation))
		s.set_shader_parameter("atmo_sun_mu", sin(deg_to_rad(el_deg)))
	var us := Time.get_ticks_usec() - t0
	stats["updates"] += 1
	stats["update_us_total"] += us
	stats["update_us_max"] = maxi(stats["update_us_max"], us)
	return us

## Tests and evidence: pin the sun by hour and render now (the island's day_night.force_hour does the same through _process).
func refresh() -> void:
	_dirty = true
