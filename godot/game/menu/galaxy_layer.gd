extends Control
## The galaxy of the opening (docs/briefs/start-page-spec.md s4): one haze quad and one MultiMesh of 9,000 stars in a private SubViewport, plus one warm
## glare in 2D. `set_time(t)` draws shots G1 and G2 for any t (deterministic: the same seed every launch); the start screen owns the clock and G3, G4.
## Freed by the start screen when the opening ends.
const STAR_COUNT := 9000
const FOV := 30.0
const DIST := 3.0
const PITCH := 55.0
const ARM_T := 0.62            # the camera ends in the arm at this share of the galaxy radius
const GLARE_TINT := Color(1.0, 0.93, 0.82)

var star_alpha := 1.0:
	set(v):
		star_alpha = v
		if _stars_mat != null:
			_stars_mat.set_shader_parameter("fade", v)
var _vp: SubViewport
var _cam: Camera3D
var _root3d: Node3D
var _haze_mat: ShaderMaterial
var _stars_mat: ShaderMaterial
var _screen: TextureRect
var _glare: ColorRect
var _glare_mat: ShaderMaterial
var _arm_point: Vector3
var _arm_out: Vector3

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	_cam = Camera3D.new()
	_cam.environment = env
	_cam.fov = FOV
	_cam.near = 0.002
	_cam.far = 20.0
	_vp.add_child(_cam)
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	_build_haze()
	_build_stars()
	_screen = TextureRect.new()
	_screen.texture = _vp.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_screen.material = add               # the black of the galaxy adds nothing, so the planet below it stays whole: no fade to black anywhere
	add_child(_screen)
	_glare = ColorRect.new()
	_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glare_mat = ShaderMaterial.new()
	_glare_mat.shader = load("res://game/menu/galaxy_glare.gdshader")
	_glare.material = _glare_mat
	_glare.visible = false
	add_child(_glare)
	var a := 2.7 * log(1.0 + 2.2 * ARM_T)
	_arm_point = Vector3(ARM_T * cos(a), 0.012, ARM_T * sin(a))
	_arm_out = Vector3(cos(a + 0.35), 0.0, sin(a + 0.35)) * 1.1
	resized.connect(_fit)
	_fit()
	set_time(0.0)

func _fit() -> void:
	if _vp == null:
		return
	var sc := get_global_transform_with_canvas().get_scale()
	var px := Vector2i(maxi(2, int(size.x * sc.x)), maxi(2, int(size.y * sc.y)))
	_vp.size = px
	_stars_mat.set_shader_parameter("view_px", Vector2(px))

func _build_haze() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.2, 2.2)
	_haze_mat = ShaderMaterial.new()
	_haze_mat.shader = load("res://game/menu/galaxy_haze.gdshader")
	_haze_mat.set_shader_parameter("haze_t", load("res://game/menu/tex/galaxy_haze.png"))
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _haze_mat
	mi.name = "Haze"
	_root3d.add_child(mi)

func _build_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261125          # fixed: the same galaxy every launch
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1, 1)
	_stars_mat = ShaderMaterial.new()
	_stars_mat.shader = load("res://game/menu/galaxy_stars.gdshader")
	mesh.material = _stars_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = STAR_COUNT
	var buf := PackedFloat32Array()
	buf.resize(STAR_COUNT * 20)
	var warm := Color(1.0, 0.84, 0.60)
	var blue := Color(0.66, 0.80, 1.0)
	var pink := Color(1.0, 0.55, 0.60)
	for i in STAR_COUNT:
		var p := Vector3.ZERO
		var col := Color.WHITE
		var kind := rng.randf()
		if kind < 0.30:                                    # core: gaussian, warm
			var rr := absf(rng.randfn(0.0, 0.11))
			var th := rng.randf() * TAU
			p = Vector3(rr * cos(th), rng.randfn(0.0, 0.03), rr * sin(th))
			col = warm
		elif kind < 0.90:                                  # arms: same log spiral as the haze
			var t := pow(rng.randf(), 0.8)
			var a := 2.7 * log(1.0 + 2.2 * t) + (PI if rng.randf() < 0.5 else 0.0)
			var jit := 0.05 + 0.08 * t
			p = Vector3(t * cos(a) + rng.randfn(0.0, jit), rng.randfn(0.0, 0.02 + 0.03 * t), t * sin(a) + rng.randfn(0.0, jit))
			var c := rng.randf()
			col = pink if c < 0.06 else (blue if c < 0.53 else Color.WHITE)
		else:                                              # disc
			var rr := sqrt(rng.randf())
			var th := rng.randf() * TAU
			p = Vector3(rr * cos(th), rng.randfn(0.0, 0.03), rr * sin(th))
			col = Color.WHITE if rng.randf() < 0.5 else blue
		var size := 1.0 + 1.5 * pow(rng.randf(), 3.0)
		if i < 60:
			size = rng.randf_range(4.0, 6.0)
		var o := i * 20
		buf[o] = 1.0; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
		buf[o + 4] = 0.0; buf[o + 5] = 1.0; buf[o + 6] = 0.0; buf[o + 7] = p.y
		buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = 1.0; buf[o + 11] = p.z
		var br := 0.55 + 0.45 * rng.randf()
		buf[o + 12] = col.r * br; buf[o + 13] = col.g * br; buf[o + 14] = col.b * br; buf[o + 15] = 1.0
		buf[o + 16] = size; buf[o + 17] = 0.0; buf[o + 18] = 0.0; buf[o + 19] = 0.0
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	mmi.name = "Stars"
	_root3d.add_child(mmi)

static func ease_in_cubic(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x

## Shots G1 and G2 at time t (seconds): the dolly, the haze, the star brightness. The glare is placed by `place_glare`.
func set_time(t: float) -> void:
	var k := ease_in_cubic(t / 2.7)
	var pitch := deg_to_rad(PITCH)
	var start := Vector3(0.0, sin(pitch), cos(pitch)) * DIST
	var end := _arm_point + Vector3(0.0, 0.004, 0.02)
	_cam.position = start.lerp(end, k)
	_root3d.rotation.y = deg_to_rad(6.0) * clampf(t / 1.9, 0.0, 1.0)
	var target := Vector3.ZERO.lerp(_arm_out, k)
	_cam.look_at(target, Vector3.UP)
	_cam.h_offset = -0.11 * (1.0 - k)
	_cam.v_offset = 0.03 * (1.0 - k)
	_haze_mat.set_shader_parameter("fade", (0.6 + 0.4 * clampf(t / 0.25, 0.0, 1.0)) * (1.0 - smoothstep(1.9, 2.6, t)))
	_stars_mat.set_shader_parameter("fade", (0.6 + 0.4 * clampf(t / 0.25, 0.0, 1.0)) * star_alpha)

## Glare centre (canvas units) and diameter in px; amount 0 hides it.
func place_glare(centre: Vector2, diameter: float, amount: float) -> void:
	_glare.visible = amount > 0.001 and diameter > 0.5
	_glare.size = Vector2(diameter, diameter)
	_glare.position = centre - _glare.size * 0.5
	_glare_mat.set_shader_parameter("amount", amount)

func release() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	queue_free()
