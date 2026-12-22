extends SceneTree
## Water look variants (docs/briefs/water-look.md). Needs a renderer (software GL), run by `make water-test`:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot \
##     --script res://devtools/water_ab/tests/water_variants_test.gd -- [shots dir]
## The make target also fails on any SHADER ERROR in the log (a variant that does not compile renders nothing here).
## Checks, on the A/B pond, for both light paths (self-lit: Compatibility's default; engine-lit: CPORE_LIT=1, the Forward+ code path):
##   1. the game default is variant A and its material is exactly today's water shader;
##   2. every variant (pond and stream) draws: the water changes the pond's pixels, is not uniformly black or magenta;
##   3. debug_mode 1 (no absorption, no reflection) shows exactly the scene behind (screen and depth textures read right);
##   4. bed-to-deep luminance gap >= 20 % from above at noon (plan valley-look.md section 6), B and C, self-lit path (the engine-lit path on
##      Compatibility is an alpha-blend fallback, see water_real.gdshader; Forward+ cannot be rendered here).

const WaterLook := preload("res://game/island/water_look.gd")
const WorldLight := preload("res://game/island/world_light.gd")

var checks := 0
var failures := 0
var shots := ""


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL ", msg)
	else:
		print("ok   ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	root.size = Vector2i(1280, 720)   # unproject_position works in the project resolution
	# 1. default
	OS.set_environment("CPORE_WATER", "")
	OS.set_environment("CPORE_LIT", "1")
	ok(WaterLook.game_variant() == "d", "the game default on the lit tier is variant d (owner, A253)")
	OS.set_environment("CPORE_LIT", "0")
	ok(WaterLook.game_variant() == "a", "the game default on the light tier is variant a (today's water)")
	OS.set_environment("CPORE_LIT", "")
	ok(WaterLook.game_variant() == "a", "the default on Compatibility is variant a")
	for v in ["a", "b", "c", "d"]:
		OS.set_environment("CPORE_LIT", "1")
		OS.set_environment("CPORE_WATER", v)
		ok(WaterLook.game_variant() == v, "CPORE_WATER=%s overrides the lit-tier default" % v)
	OS.set_environment("CPORE_LIT", "")
	OS.set_environment("CPORE_WATER", "")
	_ripple_test()
	var old: Shader = WorldLight.shader_for(preload("res://game/shaders/water.gdshader"), 2)
	ok(WaterLook.shader("a", 2).code == old.code, "variant a is today's water.gdshader, unchanged")
	ok(WaterLook.shader("a", 2, true).code == WorldLight.shader_for(preload("res://game/shaders/river.gdshader"), 2).code, "variant a streams are today's river.gdshader")
	for v in ["b", "c", "d"]:
		OS.set_environment("CPORE_WATER", v)
		ok(WaterLook.game_variant() == v, "CPORE_WATER=%s selects %s" % [v, v])
	OS.set_environment("CPORE_WATER", "")
	var wt := WaterLook.normal_texture()
	var ct := WaterLook.caustic_texture()
	ok(wt.get_width() == 256 and ct.get_width() == 256, "generated wave and caustic textures exist")
	for lit in ["0", "1"]:
		OS.set_environment("CPORE_LIT", lit)
		await _path(lit == "1")
	print("water variants: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Ripple sources from creatures in or near the water: the 8 nearest to the camera, only those in a lake (level_at) and within 1.2 m above it.
func _ripple_test() -> void:
	var level_at := func(x: float, _z: float) -> float: return 10.0 if x > -50.0 else NAN   # water east of x = -50, none west
	var extra: Array = []
	for i in 12:   # twelve creatures in the water at distances 3, 6 ... 36 m east of the camera
		extra.append({"pos": Vector3(float(i + 1) * 3.0, 10.0, 0.0), "strength": 0.5})
	extra.append({"pos": Vector3(-60.0, 10.0, 0.0), "strength": 1.0})   # on land: no ripples
	extra.append({"pos": Vector3(1.0, 20.0, 0.0), "strength": 1.0})     # flying 10 m above the water: none
	var pk: Array = WaterLook.ripple_pack(0.016, Vector3.ZERO, extra, level_at)
	var packed: PackedVector4Array = pk[0]
	ok(pk[1] == 8 and packed.size() == 8, "ripples: 12 creatures in the water pack to 8 sources (%d)" % pk[1])
	var xs := []
	for v in packed:
		xs.append(v.x)
	xs.sort()
	ok(xs == [3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0], "ripples: the 8 nearest to the camera are kept %s" % [xs])
	var pk2: Array = WaterLook.ripple_pack(0.016, Vector3.ZERO, [{"pos": Vector3(-60, 10, 0), "strength": 1.0}], level_at)
	ok(pk2[1] == 0, "ripples: a creature on land makes none")
	# a node registered with add_source in the water counts, one out of it does not
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = Vector3(2.0, 10.0, 0.0)
	WaterLook.add_source(holder, 1.0)
	var pk3: Array = WaterLook.ripple_pack(0.016, Vector3.ZERO, [], level_at)
	ok(pk3[1] == 1, "ripples: a node registered with add_source makes a ring in the water")
	WaterLook.remove_source(holder)
	holder.queue_free()


func _path(lit: bool) -> void:
	var tag := "lit" if lit else "self-lit"
	var ab = load("res://devtools/water_ab/water_ab.tscn").instantiate()
	ab.capture = true
	root.add_child(ab)
	ab.help = false
	ab.label.visible = false
	for i in 4:
		await process_frame
	ab.set_tod(0)
	ab.set_view(2)                       # from above
	var cam: Camera3D = ab.camera
	var deep := cam.unproject_position(Vector3(-2.5, 0.0, -1.0))
	var shallow := cam.unproject_position(Vector3(5.2, 0.0, -2.4))
	var sp: Dictionary = ab.stream_pts[ab.stream_pts.size() - 6]   # near the inlet, in view from above
	var stream_p := Vector3(sp.p.x, sp.level, sp.p.y)
	print("  pixels: deep %s shallow %s stream %s" % [deep, shallow, cam.unproject_position(stream_p)])
	ab.hide_water = true
	ab.set_variants("a", "a")
	var dry := await _grab(ab, "%s_none" % tag)
	ab.hide_water = false
	for v in ["a", "b", "c", "d"]:
		ab.set_variants(v, v)
		var img := await _grab(ab, "%s_%s" % [tag, v])
		var d := _diff(img, dry, deep, 24)
		ok(d > 3.0, "%s %s: the pond changes the pixels (mean diff %.1f)" % [tag, v, d])
		var st := _stats(img, deep, 24)
		ok(not (st.mean < 2.0) and not st.magenta, "%s %s: the pond is not black or magenta (mean %.1f)" % [tag, v, st.mean])
		var cam_stream := cam.unproject_position(stream_p)
		if Rect2(Vector2.ZERO, Vector2(root.size)).has_point(cam_stream):
			ok(_diff(img, dry, cam_stream, 6) > 1.0, "%s %s: the stream draws" % [tag, v])
		if (v == "b" or v == "c") and not lit:   # the Compatibility lit path is the alpha-blend fallback, not the Forward+ look
			var ld: float = _stats(img, deep, 16).mean
			var ls: float = _stats(img, shallow, 16).mean
			var gap: float = (ls - ld) / maxf(ls, 1.0)
			print("  %s %s: luminance shallow %.1f deep %.1f" % [tag, v, ls, ld])
			ok(gap >= 0.2, "%s %s: bed-to-deep luminance gap %.0f %% (>= 20 %%)" % [tag, v, gap * 100.0])
	# 3. transparency check: no absorption, no reflection = the scene behind
	ab.set_variants("b", "b")
	for m in ab.water.b.mats:
		m.set_shader_parameter("debug_mode", 1)
	var clear := await _grab(ab, "%s_debug1" % tag)
	var dd := maxf(_diff(clear, dry, deep, 24), _diff(clear, dry, shallow, 24))
	ok(dd < 3.0, "%s: debug_mode 1 shows the scene behind (mean diff %.2f)" % [tag, dd])
	for m in ab.water.b.mats:
		m.set_shader_parameter("debug_mode", 0)
	ab.queue_free()
	await process_frame


func _grab(ab, name: String) -> Image:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if shots != "":
		img.save_jpg(shots.path_join(name + ".jpg"), 0.85)
	return img


func _stats(img: Image, c: Vector2, r: int) -> Dictionary:
	var sum := 0.0
	var mag := 0
	var n := 0
	for y in range(int(c.y) - r, int(c.y) + r + 1, 2):
		for x in range(int(c.x) - r, int(c.x) + r + 1, 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var p := img.get_pixel(x, y)
			sum += (0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b) * 255.0
			if p.r > 0.8 and p.b > 0.8 and p.g < 0.3:
				mag += 1
			n += 1
	return {"mean": sum / maxf(n, 1), "magenta": mag > n / 2}


func _diff(a: Image, b: Image, c: Vector2, r: int) -> float:
	var sum := 0.0
	var n := 0
	for y in range(int(c.y) - r, int(c.y) + r + 1, 2):
		for x in range(int(c.x) - r, int(c.x) + r + 1, 2):
			if x < 0 or y < 0 or x >= a.get_width() or y >= a.get_height():
				continue
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			sum += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0 * 255.0
			n += 1
	return sum / maxf(n, 1)
