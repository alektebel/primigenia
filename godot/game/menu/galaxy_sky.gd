extends Control
## The galaxy behind the start screen (docs/briefs/start-galaxy.md), a trial with three variants the owner picks from; "off" (today) is the default.
## Procedural and deterministic: two 2D MultiMeshes (light, then dust over it), so two draw calls and the same picture on both renderers.
## The start screen owns where it sits (`pose`), how much of it shows and the planet's disc; this node owns the slow turn and the pointer parallax.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const CliArgs := preload("res://devtools/cli_args.gd")
const TerrainChunks := preload("res://game/island/terrain_chunks.gd")
const RenderChoice := preload("res://game/render_choice.gd")

const MODES := ["off", "a", "b", "c"]
const SEED := 20261224
const TURN_S := 300.0                                # one full turn: starting value, the owner judges it on the clip
const PARALLAX_PX := 10.0                            # starting value, same test
const STARS := {1: 5000, 2: 8000, 3: 14000}          # per graphics tier (TerrainChunks.resolve_tier); integrated graphics is tier 1 on "auto" (game/quality.gd)
const HAZE := 170                                     # soft sprites are what costs on integrated graphics: few, and the same on every tier
const GLOW := 24
const DUST := {1: 1100, 2: 1600, 3: 2400}
const FIELD := 420
const ARMS := 2
const WIND := 3.1                                    # theta = WIND * ln(r / R0): a pitch of about 18 degrees
const R0 := 0.09

static var forced_mode := ""                         # the dev key and tests

var spin_start := 0.6                                # radians; evidence sets it to sweep a turn
var still := false                                   # reduced motion or the light tier
var tier := 2
var pointer := Vector2(-1, -1)                       # >= 0 stands in for the mouse (evidence clips)
var particles := 0
var _clock := 0.0
var _shift := Vector2.ZERO
var _light: ShaderMaterial
var _dust: ShaderMaterial

## Which variant: the dev key, then CPORE_GALAXY, then --galaxy= (debug builds), then Game.settings, then [game] galaxy in settings.cfg.
static func mode() -> String:
	var v := forced_mode
	if v == "":
		v = OS.get_environment("CPORE_GALAXY")
	if v == "":
		for a in CliArgs.user_args():
			if a.begins_with("--galaxy="):
				v = a.substr(9)
	if v == "":
		v = str(Style.setting("galaxy", ""))
	if v == "":
		var cfg := ConfigFile.new()
		if cfg.load(RenderChoice.SETTINGS_PATH) == OK:
			v = str(cfg.get_value("game", "galaxy", ""))
	return v if v in MODES else "off"

## Where a variant sits on a screen of this size: centre and radius in canvas px, incline and roll in radians.
static func pose(name: String, s: Vector2) -> Dictionary:
	match name:
		"b":
			return {"centre": Vector2(s.x * 0.385, s.y * 0.15), "radius": s.x * 0.52, "incline": deg_to_rad(75.0), "roll": deg_to_rad(-10.0), "grain": 1.3}
		"c_start":
			return {"centre": Vector2(s.x * 0.5, s.y * 0.5), "radius": s.y * 0.66, "incline": deg_to_rad(50.0), "roll": deg_to_rad(-20.0), "grain": 1.25}
		_:
			return {"centre": Vector2(s.x * 0.425, s.y * 0.2), "radius": s.y * 0.23, "incline": deg_to_rad(60.0), "roll": deg_to_rad(-24.0), "grain": 1.0}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var quality := str(Style.setting("quality", "auto"))
	tier = TerrainChunks.resolve_tier(quality, RenderingServer.get_video_adapter_name())
	still = Style.reduced_motion() or tier == 1      # the light tier, chosen or found (game/quality.gd), like the planet beside it
	_build()
	resized.connect(_fit)
	_fit()

func set_pose(p: Dictionary) -> void:
	for m in [_light, _dust]:
		m.set_shader_parameter("centre", p.centre)
		m.set_shader_parameter("radius", p.radius)
		m.set_shader_parameter("incline", p.incline)
		m.set_shader_parameter("roll", p.roll)
		m.set_shader_parameter("grain", p.grain)

static func blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"centre": (a.centre as Vector2).lerp(b.centre, k), "radius": lerpf(a.radius, b.radius, k), "incline": lerpf(a.incline, b.incline, k), "roll": lerpf(a.roll, b.roll, k), "grain": lerpf(a.grain, b.grain, k)}

func set_param(param: String, v: Variant) -> void:
	_light.set_shader_parameter(param, v)
	_dust.set_shader_parameter(param, v)

func set_clock(seconds: float) -> void:
	_clock = seconds
	set_param("spin", spin_start + (0.0 if still else TAU * _clock / TURN_S))

func _fit() -> void:
	if _light != null:
		set_param("view", size)

func _process(delta: float) -> void:
	set_clock(_clock + delta)
	var target := Vector2.ZERO
	if not still and size.x > 0.0 and size.y > 0.0:
		var m := pointer if pointer.x >= 0.0 else get_local_mouse_position()
		if Rect2(Vector2.ZERO, size).has_point(m):
			target = -(m / size - Vector2(0.5, 0.5)) * 2.0 * PARALLAX_PX
	_shift = _shift.lerp(target, 1.0 - exp(-delta * 5.0))      # ease-out towards the pointer
	set_param("shift", _shift)

# --- the field ---------------------------------------------------------------------------------------------------

static func _arm(r: float, arm: int) -> float:
	return WIND * log(maxf(r, R0) / R0) + TAU * float(arm) / ARMS

static func _colour(r: float) -> Color:
	var warm := Palette.OCHRE.lerp(Palette.BONE, 0.35)
	if r < 0.35:
		return warm.lerp(Palette.BONE, clampf((r - 0.1) / 0.25, 0.0, 1.0))
	return Palette.BONE.lerp(Palette.MIST, clampf((r - 0.35) / 0.3, 0.0, 1.0))

## Every point as [x, z, height, size, Color].
func _points(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n: int = STARS[tier]
	var gain := sqrt(8000.0 / n)                       # fewer points are each a little stronger, so the tiers look alike
	for i in FIELD:                                    # the far field behind everything
		var b := pow(rng.randf(), 3.0)
		var c := Palette.BONE.lerp(Palette.MIST, rng.randf())
		out.append([rng.randf(), rng.randf(), 100.0, 1.6 + 2.2 * b, Color(c, 0.12 + 0.55 * b)])
	for i in HAZE:                                     # cool clouds along the arms
		var r := 0.12 + 0.82 * rng.randf()
		var th := _arm(r, i % ARMS) + rng.randfn(0.0, 0.06 / r)
		var c := Palette.OCHRE.lerp(Palette.MIST, clampf((r - 0.1) / 0.3, 0.0, 1.0))
		if i % 11 == 0:
			c = Palette.DUSK
		out.append([r * cos(th), r * sin(th), 0.0, -(0.12 + 0.12 * rng.randf()), Color(c.darkened(0.12), 0.12 * (1.0 - 0.5 * r))])
	for i in n:
		var kind := rng.randf()
		var x := 0.0
		var z := 0.0
		var h := 0.0
		var a := 1.0
		if kind < 0.17:                                # the bulge
			x = rng.randfn(0.0, 0.085)
			z = rng.randfn(0.0, 0.085)
			h = rng.randfn(0.0, 0.04)
			a = 0.75
		elif kind < 0.80:                              # the arms
			var r := R0 + (1.0 - R0) * pow(rng.randf(), 1.15)
			var th := _arm(r, i % ARMS)
			var w := 0.02 + 0.045 * r
			x = r * cos(th) + rng.randfn(0.0, w)
			z = r * sin(th) + rng.randfn(0.0, w)
			h = rng.randfn(0.0, 0.012)
		else:                                          # the faint disc between them
			var r := minf(-log(1.0 - rng.randf() * 0.97) * 0.34, 1.1)
			var th := rng.randf() * TAU
			x = r * cos(th)
			z = r * sin(th)
			h = rng.randfn(0.0, 0.025)
			a = 0.4
		var rr := Vector2(x, z).length()
		var s := 1.5 + 1.5 * pow(rng.randf(), 4.0) * (1.0 - 0.4 * minf(rr, 1.0))
		if rng.randf() < 0.006:
			s = 4.0 + 2.5 * rng.randf()                # a few near, large ones
		var br := (0.35 + 0.65 * rng.randf()) * (1.0 - 0.45 * smoothstep(0.55, 1.05, rr))
		out.append([x, z, h, s, Color(_colour(rr), minf(a * br * gain, 1.0))])
	for i in GLOW:                                     # the core's glow, warm and layered
		var k := float(i) / GLOW
		out.append([rng.randfn(0.0, 0.018), rng.randfn(0.0, 0.018), 0.0, -(0.10 + 0.45 * k * k), Color(Palette.OCHRE.lerp(Palette.COPPER, k), 0.2 * (1.0 - k) + 0.025)])
	for i in 3:
		out.append([0.0, 0.0, 0.0, -(0.055 + 0.04 * i), Color(Palette.BONE, 0.42 - 0.12 * i)])
	return out

## Dust lanes: dark points just inside each arm.
func _lanes(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n: int = DUST[tier]
	for i in n:
		var r := 0.22 + 0.62 * pow(rng.randf(), 1.1)
		var th := _arm(r, i % ARMS) - (0.05 + 0.03 * r) / r + rng.randfn(0.0, 0.028 / r)
		out.append([r * cos(th), r * sin(th), 0.0, -(0.022 + 0.03 * rng.randf()), Color(Color("05080B"), 0.17 * (1.0 - 0.6 * r) * sqrt(1600.0 / n))])
	return out

func _layer(points: Array, shader: String) -> ShaderMaterial:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = points.size()
	for i in points.size():
		var p: Array = points[i]
		mm.set_instance_transform_2d(i, Transform2D.IDENTITY)
		mm.set_instance_color(i, p[4])
		mm.set_instance_custom_data(i, Color(p[0], p[1], p[2], p[3]))
	var mi := MultiMeshInstance2D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	mi.material = mat
	add_child(mi)
	# the instances are placed by the shader, so the engine's own bounds (all at the origin) must not cull them
	RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-4000, -4000, 12000, 12000))
	particles += points.size()
	return mat

func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_light = _layer(_points(rng), "res://game/menu/galaxy_sky_light.gdshader")
	_dust = _layer(_lanes(rng), "res://game/menu/galaxy_sky_dust.gdshader")
	set_clock(0.0)
