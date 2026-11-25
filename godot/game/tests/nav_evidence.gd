extends SceneTree
# Overhead tracks of the click-to-fly autopilot on the pure flight model (A147): 24 routes from 8 headings and 3 heights to one mark, the
# 25 m ridge and the tree wall. Plain image drawing, no GL.
#   godot --headless --path godot --script res://game/tests/nav_evidence.gd -- <out dir>

const FlightNav := preload("res://game/player/flight_nav.gd")

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	if out == "":
		printerr("usage: -- <out dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var T = load("res://game/tests/test_flight_nav.gd").new()
	var flat := Callable(T, "_flat")
	var none := Callable(T, "_no_top")
	# 1. the reach routes
	var routes: Array = []
	var misses: Array = []
	for hi in [20.0, 60.0, 120.0]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var f = T._model()
			T._start(f, Vector2(-150.0, 10.0), Vector2(sin(a), cos(a)), hi, flat)
			var nav := FlightNav.new(Vector2.ZERO)
			var res: Dictionary = T._fly(f, nav, flat, none, 240.0, 0.25)
			routes.append([res.track, hi])
			misses.append(res.end.distance_to(Vector2.ZERO))
	_draw(out.path_join("routes_8_headings_3_heights.jpg"), routes, Vector2(-260, -200), 400.0, [Vector2.ZERO], Callable(), Callable())
	print("reach misses (m): ", misses.map(func(m): return snappedf(m, 0.1)))
	# 2. the ridge
	var rf = T._model()
	var ridge := Callable(T, "_ridge")
	T._start(rf, Vector2(-240.0, 0.0), Vector2(1.0, 0.0), 16.0, ridge)
	var rres: Dictionary = T._fly(rf, FlightNav.new(Vector2(60.0, 0.0)), ridge, none, 240.0, 0.25)
	_draw(out.path_join("ridge_side.jpg"), [[rres.track, 16.0]], Vector2(-260, -40), 340.0, [Vector2(60, 0)], ridge, Callable(), true)
	# 3. the tree wall
	var tf = T._model()
	var trees := Callable(T, "_tree_top")
	T._start(tf, Vector2(-240.0, 0.0), Vector2(1.0, 0.0), 18.0, flat)
	var tres: Dictionary = T._fly(tf, FlightNav.new(Vector2(50.0, 0.0)), flat, trees, 240.0, 0.25)
	_draw(out.path_join("trees_side.jpg"), [[tres.track, 18.0]], Vector2(-260, -40), 340.0, [Vector2(50, 0)], flat, trees, true)
	print("ridge miss %.1f m, tree wall miss %.1f m" % [rres.end.distance_to(Vector2(60, 0)), tres.end.distance_to(Vector2(50, 0))])
	quit()

# top view (x right, z down), or side view (x right, height up) when `side`
func _draw(path: String, routes: Array, origin: Vector2, span: float, marks: Array, ground: Callable, top: Callable, side := false) -> void:
	var px := 720
	var img := Image.create(px, px if not side else 360, false, Image.FORMAT_RGB8)
	img.fill(Color(0.12, 0.14, 0.17))
	var sc := float(px) / span
	if side:
		for xx in px:
			var wx := origin.x + float(xx) / sc
			var h: float = ground.call(wx, 0.0) if ground.is_valid() else 0.0
			var tp: float = top.call(wx, 0.0) if top.is_valid() else -1e9
			for yy in range(int(360 - (maxf(h, 0.0) - origin.y) * sc), 360):
				if yy >= 0:
					img.set_pixel(xx, yy, Color(0.35, 0.4, 0.3))
			if tp > -1e8:
				for yy in range(int(360 - (tp - origin.y) * sc), int(360 - (h - origin.y) * sc)):
					if yy >= 0 and yy < 360:
						img.set_pixel(xx, yy, Color(0.1, 0.45, 0.2))
	var colors := {20.0: Color(1.0, 0.8, 0.2), 60.0: Color(0.4, 0.9, 1.0), 120.0: Color(1.0, 0.5, 0.8)}
	for r in routes:
		var col: Color = colors.get(r[1], Color.YELLOW)
		for p in r[0]:
			var ix: int = int((p.x - origin.x) * sc)
			var iy: int = int((p.z - origin.y) * sc) if not side else int(360 - (p.y - origin.y - 0.4) * sc)
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if ix + dx >= 0 and ix + dx < px and iy + dy >= 0 and iy + dy < img.get_height():
						img.set_pixel(ix + dx, iy + dy, col)
	for m in marks:
		var cx: int = int((m.x - origin.x) * sc)
		var cy: int = int((m.y - origin.y) * sc) if not side else 359
		for a in 90:
			var ang := TAU * float(a) / 90.0
			for rr in [5.0 * sc / 2.5, 5.0 * sc / 2.5 + 1.5]:
				var ix := cx + int(cos(ang) * rr)
				var iy := cy + int(sin(ang) * rr)
				if ix >= 0 and ix < px and iy >= 0 and iy < img.get_height():
					img.set_pixel(ix, iy, Color.WHITE)
	img.save_jpg(path, 0.9)
	print("wrote ", path)
