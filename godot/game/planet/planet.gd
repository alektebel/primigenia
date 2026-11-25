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
## >= 0 freezes the clock (and with `libration` false the rotation), as the grey test needs.
var frozen_clock := -1.0
var libration := true
## Owner decision D4: the game's existing setting; callers may override it.
var reduced_motion := false
var debug_land := false:
	set(v):
		debug_land = v
		if _ready_done:
			_bg.visible = not v
		_apply()

var _clock := 0.0
var _push := 0.0
var _tween: Tween
var _home := Vector3.ZERO
var _home_solution := {}
var _stars := PackedVector4Array()
var _ready_done := false

@onready var _vp: SubViewport = $View
@onready var _cam: Camera3D = $View/Camera
@onready var _planet: MeshInstance3D = $View/Planet
@onready var _bg: MeshInstance3D = $View/Bg
@onready var _screen: TextureRect = $Screen

func _ready() -> void:
	_home = Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	_home_solution = Geom.solve_home(_home)
	_stars = _make_stars()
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

func capture_image() -> Image:
	return _vp.get_texture().get_image()

func disc() -> Dictionary:
	var s := Vector2(_vp.size)
	return {"center": Vector2(Geom.CENTER_FRAC.x * s.x, Geom.CENTER_FRAC.y * s.y), "radius": Geom.RADIUS_FRAC * s.y}

func _process(delta: float) -> void:
	if frozen_clock >= 0.0:
		_clock = frozen_clock
	else:
		_clock = fposmod(_clock + delta, 3600.0)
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
	var rad := Geom.RADIUS_FRAC * s.y * (1.0 + _push)
	var center := Vector2(Geom.CENTER_FRAC.x * s.x, Geom.CENTER_FRAC.y * s.y)
	var motion := 0.0 if reduced_motion else 1.0
	var lon := _home_solution.lon0 as float
	if libration and not reduced_motion:
		lon += Geom.LIB_DEG * sin(TAU * _clock / Geom.LIB_PERIOD)
	var rot := Geom.basis_of(lon, _home_solution.tilt as float)
	_planet.transform = Transform3D(rot.scaled(Vector3.ONE * rad), Vector3(center.x - s.x * 0.5, s.y * 0.5 - center.y, 0.0))
	var sun := Geom.sun_view(epoch)
	var pm := _planet.material_override as ShaderMaterial
	pm.set_shader_parameter("epoch", epoch)
	pm.set_shader_parameter("sun_dir", sun)
	pm.set_shader_parameter("clock", _clock)
	pm.set_shader_parameter("motion", motion)
	pm.set_shader_parameter("rad_px", rad)
	pm.set_shader_parameter("home_obj", _home)
	pm.set_shader_parameter("debug", 1 if debug_land else 0)
	var bm := _bg.material_override as ShaderMaterial
	bm.set_shader_parameter("epoch", epoch)
	bm.set_shader_parameter("sun_dir", sun)
	bm.set_shader_parameter("clock", _clock)
	bm.set_shader_parameter("motion", motion)
	bm.set_shader_parameter("view_px", s)
	bm.set_shader_parameter("center_px", center)
	bm.set_shader_parameter("rad_px", rad)
	bm.set_shader_parameter("stars", _stars)

## 52 stars, fixed seed: brightness u^3.5 (most barely visible, five clearly bright), none in the text column
## (x < 440 of 1280) except four in the empty bands y 180-230 and 440-600, none on the disc.
func _make_stars() -> PackedVector4Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261125
	var out := PackedVector4Array()
	var in_bands := 0
	var guard := 0
	while out.size() < 56 and guard < 20000:
		guard += 1
		var x := rng.randf_range(8.0, 1272.0)
		var y := rng.randf_range(8.0, 712.0)
		if x < 440.0:
			var in_band := (y > 180.0 and y < 230.0) or (y > 440.0 and y < 600.0)
			if not in_band or in_bands >= 4:
				continue
			in_bands += 1
		var d := Vector2(x - Geom.CENTER_FRAC.x * 1280.0, y - Geom.CENTER_FRAC.y * 720.0).length()
		if d < Geom.RADIUS_FRAC * 720.0 * 1.12:
			continue
		var u := rng.randf()
		var b := pow(u, 3.5)
		if out.size() < 5:
			b = rng.randf_range(0.7, 1.0)
		if out.size() >= 52:
			b = 0.0   # unused slots
		out.append(Vector4(x / 1280.0, y / 720.0, b, 0.0))
	while out.size() < 56:
		out.append(Vector4(0.5, 0.5, 0.0, 0.0))
	return out
