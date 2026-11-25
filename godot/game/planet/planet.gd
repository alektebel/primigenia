extends Control
## The start-screen planet: one world seen in six epochs (docs/briefs/start-page-spec.md).
## Scene: SubViewport (own World3D) with an orthographic camera, one sphere with the planet shader, one full-frame quad for halo, stars, ring.
## `epoch` (0-5) is the only state; go_to() tweens it. Nothing here touches the menu or any other UI.
const Geom = preload("res://game/planet/planet_geom.gd")

signal epoch_changed(value: float)

var epoch := 1.0:
	set = set_epoch
## Pixel size to render at; zero follows this control (times the stretch scale). The grey test and captures set it.
var render_size := Vector2i.ZERO:
	set(v):
		render_size = v
		_layout()
## >= 0 freezes the clock (clouds and flicker); `spin` false stops the rotation, as the grey test needs.
var frozen_clock := -1.0
var spin := true
## Test hook for clips: multiplies the rotation speed (1.0 in the game).
var spin_scale := 1.0
## Extra longitude turn in degrees, added to the rest position. The grey test and the sheets sweep it.
var phase_deg := 0.0
## Owner decision D4: the game's existing setting; callers may override it.
var reduced_motion := false
var debug_land := false:
	set(v):
		debug_land = v
		if _ready_done:
			_bg.visible = not v
		_apply()

## Shader debug view: 1 land mask, 2 tone-curve probe (n.x as grey).
var debug_mode := 0
## Evidence hooks (frames of the poles and of the whole disc): a full-disc framing and a tilt override. Defaults leave the start-screen layout untouched.
var debug_center_frac := Vector2(-1.0, -1.0)
var debug_radius_frac := -1.0
var debug_tilt := -999.0
var _clock := 0.0
var _spin_deg := 0.0
var _push := 0.0
var _tween: Tween
var _focus_tween: Tween
var _focusing := false
var _home := Vector3.ZERO
var _home_solution := {}
var _ready_done := false

@onready var _vp: SubViewport = $View
@onready var _cam: Camera3D = $View/Camera
@onready var _planet: MeshInstance3D = $View/Planet
@onready var _bg: MeshInstance3D = $View/Bg
@onready var _screen: TextureRect = $Screen

func _ready() -> void:
	_home = Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	_home_solution = Geom.solve_home(_home)
	_screen.texture = _vp.get_texture()
	var game := get_node_or_null("/root/Game")
	if game != null and game.get("settings") is Dictionary:
		reduced_motion = bool(game.settings.get("reduced_motion", false))
	resized.connect(_layout)
	_ready_done = true
	_layout()

func set_epoch(v: float) -> void:
	epoch = clampf(v, 0.0, 5.0)
	_apply()
	epoch_changed.emit(epoch)

## Tween `epoch` to a stop (0.8 s smoothstep with a small camera push; under reduced motion 0.2 s and no push).
func go_to(target: float) -> void:
	if is_equal_approx(target, 1.0):
		focus_home()   # choosing Creature brings the home bay into view together with the morph
	if _tween != null:
		_tween.kill()
	var from := epoch
	var dur := 0.2 if reduced_motion else 0.8
	_tween = create_tween()
	_tween.tween_method(func(k: float) -> void:
		var s := k * k * (3.0 - 2.0 * k)
		_push = 0.0 if reduced_motion else 0.018 * sin(PI * k)
		epoch = lerpf(from, target, s)
		_apply()
		epoch_changed.emit(epoch)
		, 0.0, 1.0, dur)
	_tween.finished.connect(func() -> void:
		_push = 0.0
		_apply())

## Round 4 (A110): ease the planet round to its rest position, where home is in view (Geom.solve_home), the shortest way, in 0.8 s with ease-out,
## alongside the epoch morph. Under reduced motion it jumps. The constant rotation resumes from there. `phase_deg` (a test and sheet hook) counts as part of the turn.
func focus_home(duration := 0.8) -> void:
	if _focus_tween != null:
		_focus_tween.kill()
	var total := _spin_deg + phase_deg
	var d := wrapf(-total, -180.0, 180.0)   # signed degrees to the nearest rest position: positive is the planet's own direction of travel
	if reduced_motion or duration <= 0.0 or absf(d) < 0.01:
		_spin_deg = fposmod(_spin_deg + d, 360.0)
		_focusing = false
		_apply()
		return
	_focusing = true
	var from := _spin_deg
	_focus_tween = create_tween()
	_focus_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_focus_tween.tween_method(func(k: float) -> void:
		_spin_deg = from + d * k
		_apply()
		, 0.0, 1.0, duration)
	_focus_tween.finished.connect(func() -> void:
		_spin_deg = fposmod(from + d, 360.0)
		_focusing = false
		_apply())

func capture_image() -> Image:
	return _vp.get_texture().get_image()

func disc() -> Dictionary:
	var s := Vector2(_vp.size)
	return {"center": Vector2(Geom.CENTER_FRAC.x * s.x, Geom.CENTER_FRAC.y * s.y), "radius": Geom.RADIUS_FRAC * s.y}

## Rotation is a constant west-to-east turn about the tilted axis (A109). It never depends on `epoch`, so an epoch change cannot jerk it.
## Reduced motion keeps the planet still. The first frame shows home at its rest position; call this to bring it back.
func reset_rotation() -> void:
	_spin_deg = 0.0

func _process(delta: float) -> void:
	if frozen_clock >= 0.0:
		_clock = frozen_clock
	else:
		_clock = fposmod(_clock + delta, 3600.0)
		if spin and not reduced_motion and not _focusing:
			_spin_deg = fposmod(_spin_deg + delta * spin_scale * 360.0 / Geom.SPIN_PERIOD, 360.0)
	_apply()

func _layout() -> void:
	if not _ready_done:
		return
	var size_px := render_size
	if size_px == Vector2i.ZERO:
		var sc := get_global_transform_with_canvas().get_scale()
		size_px = Vector2i(maxf(2.0, size.x * sc.x), maxf(2.0, size.y * sc.y))
	_vp.size = size_px
	_cam.size = float(size_px.y)
	_cam.position = Vector3(0.0, 0.0, 2000.0)
	_apply()

func _apply() -> void:
	if not _ready_done:
		return
	var s := Vector2(_vp.size)
	var rad := (debug_radius_frac if debug_radius_frac > 0.0 else Geom.RADIUS_FRAC) * s.y * (1.0 + _push)
	var center := Vector2(Geom.CENTER_FRAC.x * s.x, Geom.CENTER_FRAC.y * s.y)
	if debug_center_frac.x >= 0.0:
		center = Vector2(debug_center_frac.x * s.x, debug_center_frac.y * s.y)
	var motion := 0.0 if reduced_motion else 1.0
	var lon := (_home_solution.lon0 as float) + phase_deg + _spin_deg
	var rot := Geom.basis_of(lon, debug_tilt if debug_tilt > -900.0 else _home_solution.tilt as float)
	var sun := Geom.sun_view(epoch)
	var pm := _planet.material_override as ShaderMaterial
	pm.set_shader_parameter("epoch", epoch)
	pm.set_shader_parameter("sun_dir", sun)
	pm.set_shader_parameter("clock", _clock)
	pm.set_shader_parameter("motion", motion)
	pm.set_shader_parameter("rad_px", rad)
	pm.set_shader_parameter("view_px", s)
	pm.set_shader_parameter("center_px", center)
	pm.set_shader_parameter("obj_from_view", rot.transposed())
	pm.set_shader_parameter("home_obj", _home)
	pm.set_shader_parameter("debug", debug_mode if debug_mode > 0 else (1 if debug_land else 0))
	var bm := _bg.material_override as ShaderMaterial
	bm.set_shader_parameter("epoch", epoch)
	bm.set_shader_parameter("sun_dir", sun)
	bm.set_shader_parameter("clock", _clock)
	bm.set_shader_parameter("motion", motion)
	bm.set_shader_parameter("view_px", s)
	bm.set_shader_parameter("center_px", center)
	bm.set_shader_parameter("rad_px", rad)
