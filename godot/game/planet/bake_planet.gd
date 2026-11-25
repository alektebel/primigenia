extends SceneTree
## Bakes the start-screen planet textures. Reproducible: fixed seed, software GL.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 900 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/bake_planet.gd -- [geo|cover|lights|all]
## Output: res://game/planet/tex/planet_geo.png planet_normal.png planet_cover.png planet_lights.png
## Stages are independent files: geo first (height, wetness, coast, rivers, slope), then cover and lights read planet_geo.png.
const Geom = preload("res://game/planet/planet_geom.gd")
const Common = preload("res://game/planet/bake_common.gd")
const SEED := 20261125
const W := 2048
const H := 1024
const OUT := "res://game/planet/tex/"
const COAST_RANGE := 64.0   # B = 0.5 + signed distance in texels / 64
const RIVER_RANGE := 8.0    # A = river distance in texels / 8
const SLOPE_RANGE := 6.0    # RG = 0.5 + slope / (2 * 6)

var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage := "all"
	for a in OS.get_cmdline_user_args():
		stage = a
	rng.seed = SEED
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if stage in ["geo", "all"]:
		await _bake_geo()
	if stage in ["cover", "all"]:
		await _bake_cover()
	if stage in ["lights", "all"]:
		await _bake_lights()
	quit(0)

# ---------------------------------------------------------------- rendering helper
func _render(code: String, size: Vector2i, params: Dictionary) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(size)
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	rect.material = m
	vp.add_child(rect)
	root.add_child(vp)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _shader(body: String, uniforms: String = "") -> String:
	return "shader_type canvas_item;\nrender_mode blend_disabled;\n" + uniforms + "\n" + Common.GLSL + "\nvoid fragment(){\n" + body + "\n}\n"

func _save(img: Image, name: String) -> void:
	var path := ProjectSettings.globalize_path(OUT + name)
	var err := img.save_png(path)
	print("saved ", name, " ", img.get_width(), "x", img.get_height(), " err=", err, " bytes=", FileAccess.get_file_as_bytes(path).size())

# ---------------------------------------------------------------- geo
func _bake_geo() -> void:
	var p1 := _shader("""
	vec3 w = dirof(UV);
	float h = clamp(land(w), 0., 1.);
	float v = h * 65535.;
	float hi = floor(v / 255.);
	float lo = v - hi * 255.;
	COLOR = vec4(hi / 255., lo / 255., f3(w * 3.1 + 2.), 1.);
	""")
	var raw := await _render(p1, Vector2i(W, H), {})
	var d := raw.get_data()
	var n := W * H
	var h := PackedFloat32Array()
	h.resize(n)
	var wet := PackedByteArray()
	wet.resize(n)
	for i in n:
		h[i] = (float(d[i * 4]) * 255.0 + float(d[i * 4 + 1])) / 65535.0
		wet[i] = d[i * 4 + 2]
	if Geom.HOME_LON < 900.0:
		_carve_home(h)
	# land mask, coast distance
	var seed_sea := PackedFloat32Array()   # for land pixels: distance to the sea
	var seed_land := PackedFloat32Array()  # for sea pixels: distance to the land
	seed_sea.resize(n)
	seed_land.resize(n)
	seed_sea.fill(1e9)
	seed_land.fill(1e9)
	var land_count := 0
	for y in H:
		var y0 := maxi(y - 1, 0)
		var y1 := mini(y + 1, H - 1)
		for x in W:
			var i := y * W + x
			var xl := y * W + (x + W - 1) % W
			var xr := y * W + (x + 1) % W
			var yu := y0 * W + x
			var yd := y1 * W + x
			var v := h[i]
			var is_land := v > Geom.SEA
			if is_land:
				land_count += 1
			var gm := maxf(maxf(absf(h[xr] - h[xl]), absf(h[yd] - h[yu])) * 0.5, 1e-5)
			var edge := (h[xl] > Geom.SEA) != is_land or (h[xr] > Geom.SEA) != is_land or (h[yu] > Geom.SEA) != is_land or (h[yd] > Geom.SEA) != is_land
			if edge:
				var dist := clampf(absf(v - Geom.SEA) / gm, 0.0, 0.9)
				if is_land:
					seed_sea[i] = dist
				else:
					seed_land[i] = dist
	_chamfer(seed_sea)
	_chamfer(seed_land)
	var coast := PackedFloat32Array()
	coast.resize(n)
	for i in n:
		coast[i] = seed_sea[i] if h[i] > Geom.SEA else -seed_land[i]
	print("land fraction ", float(land_count) / float(n))
	# rivers
	var river := PackedFloat32Array()
	river.resize(n)
	river.fill(1e9)
	var nr := _trace_rivers(h, seed_sea, river)
	_chamfer(river)
	print("rivers traced ", nr)
	# slope
	var slope := Image.create(W, H, false, Image.FORMAT_RGB8)
	var sdata := PackedByteArray()
	sdata.resize(n * 3)
	var gdata := PackedByteArray()
	gdata.resize(n * 4)
	for y in H:
		var lat := (0.5 - (float(y) + 0.5) / float(H)) * PI
		var dsx := (TAU / float(W)) * maxf(cos(lat), 0.12)
		var dsy := PI / float(H)
		var y0 := maxi(y - 1, 0)
		var y1 := mini(y + 1, H - 1)
		for x in W:
			var i := y * W + x
			var xl := y * W + (x + W - 1) % W
			var xr := y * W + (x + 1) % W
			var se := (h[xr] - h[xl]) / (2.0 * dsx)
			var sn := (h[y0 * W + x] - h[y1 * W + x]) / (2.0 * dsy)
			sdata[i * 3] = int(clampf(0.5 + se / (2.0 * SLOPE_RANGE), 0.0, 1.0) * 255.0 + 0.5)
			sdata[i * 3 + 1] = int(clampf(0.5 + sn / (2.0 * SLOPE_RANGE), 0.0, 1.0) * 255.0 + 0.5)
			sdata[i * 3 + 2] = 128
			gdata[i * 4] = int(clampf(h[i] - Geom.SEA + 0.5, 0.0, 1.0) * 255.0 + 0.5)
			gdata[i * 4 + 1] = wet[i]
			gdata[i * 4 + 2] = int(clampf(0.5 + coast[i] / COAST_RANGE, 0.0, 1.0) * 255.0 + 0.5)
			gdata[i * 4 + 3] = int(clampf(river[i] / RIVER_RANGE, 0.0, 1.0) * 255.0 + 0.5)
	slope = Image.create_from_data(W, H, false, Image.FORMAT_RGB8, sdata)
	_save(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, gdata), "planet_geo.png")
	_save(slope, "planet_normal.png")

func _carve_home(h: PackedFloat32Array) -> void:
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	# bay of 9 degrees (radius 4.5), shallow shelf water, and an arc of 5 islets; the largest (1.2 deg across) stands for home
	var islets := [[0.0, 0.0, 0.60], [1.9, 40.0, 0.38], [2.6, 110.0, 0.30], [2.2, 185.0, 0.26], [3.0, 250.0, 0.22]]
	var cl := cos(deg_to_rad(Geom.HOME_LAT))
	var lat_span := 9.0
	var lon_span := lat_span / maxf(cl, 0.2)
	var east := Vector3(cos(deg_to_rad(Geom.HOME_LON)), 0, -sin(deg_to_rad(Geom.HOME_LON)))
	var north := hd.cross(east).normalized()
	east = north.cross(hd).normalized()
	for y in H:
		var lat := (0.5 - (float(y) + 0.5) / float(H)) * 180.0
		if absf(lat - Geom.HOME_LAT) > lat_span:
			continue
		for x in W:
			var lon := (float(x) + 0.5) / float(W) * 360.0 - 180.0
			var dl := fposmod(lon - Geom.HOME_LON + 180.0, 360.0) - 180.0
			if absf(dl) > lon_span:
				continue
			var dr := Geom.dir_of(lat, lon)
			var d := rad_to_deg(acos(clampf(dr.dot(hd), -1.0, 1.0)))
			var i := y * W + x
			if d < 4.5:
				var t := 1.0 - smoothstep(3.3, 4.5, d)
				var target := Geom.SEA - 0.012 - 0.012 * (1.0 - d / 4.5)
				h[i] = lerpf(h[i], minf(h[i], target), t)
			for isl in islets:
				var ca := deg_to_rad(isl[1])
				var c := hd * cos(deg_to_rad(isl[0])) + (east * cos(ca) + north * sin(ca)) * sin(deg_to_rad(isl[0]))
				var di := rad_to_deg(acos(clampf(dr.dot(c.normalized()), -1.0, 1.0)))
				var sg: float = isl[2] * 0.6
				var bump := exp(-di * di / (2.0 * sg * sg))
				if bump > 0.02:
					h[i] = maxf(h[i], Geom.SEA - 0.012 + 0.05 * bump)

func _chamfer(d: PackedFloat32Array) -> void:
	var s2 := 1.41421356
	for _round in 2:
		for y in H:
			var row := y * W
			var up := (y - 1) * W
			for x in W:
				var i := row + x
				var v := d[i]
				var xl := row + (x + W - 1) % W
				v = minf(v, d[xl] + 1.0)
				if y > 0:
					var xm := (x + W - 1) % W
					var xp := (x + 1) % W
					v = minf(v, d[up + x] + 1.0)
					v = minf(v, d[up + xm] + s2)
					v = minf(v, d[up + xp] + s2)
				d[i] = v
		for y in range(H - 1, -1, -1):
			var row := y * W
			var dn := (y + 1) * W
			for x in range(W - 1, -1, -1):
				var i := row + x
				var v := d[i]
				var xr := row + (x + 1) % W
				v = minf(v, d[xr] + 1.0)
				if y < H - 1:
					var xm := (x + W - 1) % W
					var xp := (x + 1) % W
					v = minf(v, d[dn + x] + 1.0)
					v = minf(v, d[dn + xm] + s2)
					v = minf(v, d[dn + xp] + s2)
				d[i] = v

func _trace_rivers(h: PackedFloat32Array, usea: PackedFloat32Array, river: PackedFloat32Array) -> int:
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON if Geom.HOME_LON < 900.0 else 0.0)
	var sources: Array = []
	var tries := 0
	while sources.size() < 6 and tries < 20000:
		tries += 1
		var lat := rng.randf_range(-50.0, 60.0)
		var lon := rng.randf_range(-180.0, 180.0)
		if Geom.HOME_LON < 900.0:
			lat = Geom.HOME_LAT + rng.randf_range(-35.0, 35.0)
			lon = Geom.HOME_LON + rng.randf_range(-50.0, 50.0)
		var x := int(fposmod((lon + 180.0) / 360.0 * W, W))
		var y := clampi(int((90.0 - lat) / 180.0 * H), 1, H - 2)
		var i := y * W + x
		if h[i] < Geom.SEA + 0.10 or usea[i] < 30.0:
			continue
		var dv := Geom.dir_of(lat, lon)
		var ok := true
		for s in sources:
			if rad_to_deg(acos(clampf(dv.dot(s[2]), -1.0, 1.0))) < 10.0:
				ok = false
		if ok:
			sources.append([x, y, dv])
	for s in sources:
		var x: int = s[0]
		var y: int = s[1]
		var steps := 0
		var seen := {}
		while steps < 4000:
			steps += 1
			var i := y * W + x
			if h[i] <= Geom.SEA:
				break
			river[i] = 0.0
			seen[i] = true
			var best := 1e18
			var bx := x
			var by := y
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx := (x + dx + W) % W
					var ny := clampi(y + dy, 0, H - 1)
					var ni := ny * W + nx
					if seen.has(ni):
						continue
					var jitter := float((nx * 73856093 ^ ny * 19349663) & 1023) / 1023.0
					var f := usea[ni] + 120.0 * (h[ni] - Geom.SEA) + 1.6 * jitter
					if h[ni] <= Geom.SEA:
						f = -1.0
					if f < best:
						best = f
						bx = nx
						by = ny
			if best > 1e17:
				break
			x = bx
			y = by
	return sources.size()

# ---------------------------------------------------------------- cover
func _load_geo() -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(OUT + "planet_geo.png"))
	img.convert(Image.FORMAT_RGBA8)
	return img

func _bake_cover() -> void:
	var geo := ImageTexture.create_from_image(_load_geo())
	var code := _shader("""
	vec3 w = dirof(UV);
	vec4 g = texture(geo, UV);
	float alt = clamp((g.r - .5) / .22, 0., 1.);
	float cd = (g.b - .5) * 64.;
	float lm = ss(-.8, .8, cd);
	vec3 q = w * vec3(2.6, 4.2, 2.6);
	float cf = f3(q * 1.6 + 1.4 * f3(q + 3.)) + .20 * no(q * 7. + 1.) + .10 * no(q * 17. + 5.);
	float cl = ss(CLOUD_LO, CLOUD_LO + .30, cf);
	float low = (1. - ss(.40, .70, alt)) * lm;
	float clr = ss(CLEAR_LO, CLEAR_LO + .10, f3(w * 9. + 4.)) * low * (1. - ss(16., 30., cd));
	float blt = ss(BUILT_LO, BUILT_LO + .16, f3(w * 6. + 11.)) * low;
	float cr = 1. - abs(2. * fb(w * 4.6 + 6.) - 1.);
	float cr2 = 1. - abs(2. * fb(w * 9. + 2.) - 1.);
	float lava = max(pow(cr, 24.), .8 * pow(cr2, 30.)) * (.6 + .6 * no(w * 8.)) * ss(.25, .40, f3(w * 5. + 2.)) * lm;
	COLOR = vec4(cl, clr, blt, clamp(lava, 0., 1.));
	""", "uniform sampler2D geo : filter_linear;\nconst float CLOUD_LO = .655;\nconst float CLEAR_LO = .43;\nconst float BUILT_LO = .50;\n")
	var img := await _render(code, Vector2i(W, H), {"geo": geo})
	_save(img, "planet_cover.png")
	var d := img.get_data()
	var cn := 0
	var clr := 0
	var low := 0
	var blt := 0
	var gd := _load_geo().get_data()
	for i in W * H:
		if d[i * 4] > 128:
			cn += 1
		var lowland := gd[i * 4 + 2] > 160 and gd[i * 4] < int(255.0 * 0.62)
		if lowland:
			low += 1
			if d[i * 4 + 1] > 128:
				clr += 1
			if d[i * 4 + 2] > 128:
				blt += 1
	print("cover: cloud>0.5 ", float(cn) / float(W * H), " clearing share of lowland ", float(clr) / maxf(low, 1.0), " built share ", float(blt) / maxf(low, 1.0))

# ---------------------------------------------------------------- lights
func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))

func _bake_lights() -> void:
	var geoimg := _load_geo()
	var gd := geoimg.get_data()
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	var sol := Geom.solve_home(hd)
	var m := Geom.basis_of(sol.lon0, sol.tilt)
	var sun2 := Geom.sun_view(2.0)
	var picks := {"fires": [], "towns": []}
	# fires: home first, then lowland points on the night side of the Band epoch within 30 degrees of home
	var fires: Array = [hd]
	var tries := 0
	while fires.size() < 7 and tries < 40000:
		tries += 1
		var dv := _rand_near(hd, 30.0)
		if not _lowland(gd, dv, 6.0, 0.62):
			continue
		if (m * dv).dot(sun2) > -0.12:
			continue
		var ok := true
		for f in fires:
			if _ang(f, dv) < 6.0:
				ok = false
		if ok:
			fires.append(dv)
	print("fires placed ", fires.size(), " (tries ", tries, ")")
	for f in fires:
		print("  fire lat/lon ", snappedf(rad_to_deg(asin(f.y)), 0.1), " ", snappedf(rad_to_deg(atan2(f.x, f.z)), 0.1), " L(Band)=", snappedf((m * f).dot(sun2), 0.01))
	# towns: home first; coast or river clusters
	var towns: Array = [Vector4(hd.x, hd.y, hd.z, deg_to_rad(1.7))]
	tries = 0
	while towns.size() < 13 and tries < 60000:
		tries += 1
		var dv := _rand_near(hd, 62.0)
		if not _lowland(gd, dv, 3.0, 0.60):
			continue
		if (m * dv).dot(Geom.sun_view(3.0)) > -0.12:
			continue   # towns are authored on the night side of the Realm epoch, so they show from Realm to Space
		var tx := _texel(dv)
		var gi := (tx.y * W + tx.x) * 4
		var cd := (float(gd[gi + 2]) / 255.0 - 0.5) * COAST_RANGE
		var rd := float(gd[gi + 3]) / 255.0 * RIVER_RANGE
		if cd > 18.0 and rd > 3.0:
			continue
		var ok := true
		for t in towns:
			if _ang(Vector3(t.x, t.y, t.z), dv) < 7.0:
				ok = false
		if ok:
			towns.append(Vector4(dv.x, dv.y, dv.z, deg_to_rad(rng.randf_range(1.5, 2.6))))
	print("towns placed ", towns.size())
	var fire_arr := PackedVector3Array(fires)
	while fire_arr.size() < 8:
		fire_arr.append(Vector3(0, -1, 0))
	var town_arr := PackedVector4Array(towns)
	while town_arr.size() < 16:
		town_arr.append(Vector4(0, -1, 0, 0.001))
	var code := _shader("""
	vec3 w = dirof(UV);
	vec4 g = texture(geo, UV);
	float alt = clamp((g.r - .5) / .22, 0., 1.);
	float cd = (g.b - .5) * 64.;
	float rd = g.a * 8.;
	float lm = ss(-.8, .8, cd);
	// R fires: gaussian core 0.55 deg plus a faint skirt
	float rf = 0.;
	for (int i = 0; i < 8; i++) {
		float a = degrees(acos(clamp(dot(w, fire[i]), -1., 1.)));
		rf += exp(-a * a / (2. * .50 * .50)) + .10 * exp(-a * a / (2. * 1.1 * 1.1));
	}
	// G towns: envelopes with grain, plus strings of lights along the rivers
	float gt = 0., prox = 0.;
	for (int i = 0; i < 16; i++) {
		vec4 c = town[i];
		float a = acos(clamp(dot(w, c.xyz), -1., 1.));
		float env = exp(-pow(a / c.w, 2.));
		gt += env * (.30 + 1.1 * pts(w * 34., .75, 16.) + .6 * pts(w * 70., .7, 14.));
		prox = max(prox, exp(-pow(degrees(a) / (i == 0 ? 26. : 15.), 2.)) * (i == 0 ? 1.4 : 1.));
	}
	float strings = exp(-rd * rd / 2.) * pts(w * 60., .55, 40.) * .9;
	float rivglow = exp(-rd * rd / 2.) * .12;
	float green = clamp((gt + strings + rivglow) * lm, 0., 1.);
	// B net filaments (ridged noise, two scales), denser near the towns and at home
	float web1 = pow(1. - abs(2. * no(w * 13. + 3.) - 1.), 24.);
	float web2 = pow(1. - abs(2. * no(w * 31. + 8.) - 1.), 20.);
	float web = web1 + .6 * web2;
	float net = clamp((web1 * (NET_BASE + NET_PROX * prox) + .8 * web2 * prox * prox * NET_PROX) * lm, 0., 1.);
	// A space: land fill, dots, and sparse cool points at sea
	float wet = g.g;
	float fill = (.05 + .8 * clamp(pts(w * 46., .8, 12.) + .6 * pts(w * 80., .6, 14.), 0., 1.) + .12 * web * (.5 + .8 * wet)) * lm;
	float sea = clamp(pts(w * 22., .14, 200.), 0., 1.) * (1. - lm);
	COLOR = sqrt(vec4(clamp(rf, 0., 1.), green, net, clamp(fill + sea, 0., 1.)));   // sqrt-coded: the tails keep their precision in 8 bits
	""", "uniform sampler2D geo : filter_linear;\nuniform vec3 fire[8];\nuniform vec4 town[16];\nconst float NET_BASE = .30;\nconst float NET_PROX = 1.0;\n")
	var img := await _render(code, Vector2i(W, H), {"geo": ImageTexture.create_from_image(geoimg), "fire": fire_arr, "town": town_arr})
	_save(img, "planet_lights.png")
	var d := img.get_data()
	var nlit := [0, 0, 0, 0]
	for i in W * H:
		for c in 4:
			if d[i * 4 + c] > 60:
				nlit[c] += 1
	print("lights share of all texels >60: fires ", nlit[0], " towns ", nlit[1], " net ", nlit[2], " space ", nlit[3])

func _rand_near(c: Vector3, deg: float) -> Vector3:
	# uniform point on the cap of angular radius deg around c
	var cz := rng.randf_range(cos(deg_to_rad(deg)), 1.0)
	var az := rng.randf_range(0.0, TAU)
	var sz := sqrt(1.0 - cz * cz)
	var east := Vector3.UP.cross(c).normalized()
	var north := c.cross(east)
	return (c * cz + (east * cos(az) + north * sin(az)) * sz).normalized()

func _texel(dv: Vector3) -> Vector2i:
	var lon := atan2(dv.x, dv.z)
	var lat := asin(clampf(dv.y, -1.0, 1.0))
	return Vector2i(int(fposmod((lon / TAU + 0.5) * W, W)), clampi(int((0.5 - lat / PI) * H), 0, H - 1))

func _lowland(gd: PackedByteArray, dv: Vector3, inland: float, alt_max_h: float) -> bool:
	var tx := _texel(dv)
	var gi := (tx.y * W + tx.x) * 4
	var cd := (float(gd[gi + 2]) / 255.0 - 0.5) * COAST_RANGE
	return cd > inland and float(gd[gi]) / 255.0 < alt_max_h
