extends SceneTree
## Bakes the start-screen planet textures. Reproducible: fixed seed, software GL.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 900 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/bake_planet.gd -- [geo|detail|cloud|cover|lights|all]
## Output: res://game/planet/tex/planet_geo.png planet_normal.png planet_detail.png planet_cloud.png planet_cover.png planet_lights.png planet_atmo.png
## Stages are independent files: geo first (height, wetness, coast, rivers, slope), then cover and lights read planet_geo.png.
##
## Atmosphere stage: single-scattering Rayleigh + Mie (Henyey-Greenstein) with ozone absorption, integrated along the view ray and the sun ray,
## the technique of the real-time planet renderers (reference read: ZyFou/ProceduralPlanets, MIT licence, Copyright (c) 2026 ZyFou, atmosphere()
## in PlanetPipeline.js). No code was copied: the integral is written here for the orthographic view of this scene and our planet's canon
## parameters (godot/extension/atmosphere.cpp canon_params). The licence notice is kept in docs/RESOURCES.md for the record.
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
	if stage in ["detail", "all"]:
		await _bake_detail()
	if stage in ["cloud", "all"]:
		await _bake_cloud()
	if stage in ["cover", "all"]:
		await _bake_cover()
	if stage in ["lights", "all"]:
		await _bake_lights()
	if stage in ["atmo", "all"]:
		await _bake_atmo()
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

func _save(img: Image, name: String, rgb := false) -> void:
	var path := ProjectSettings.globalize_path(OUT + name)
	var out := img
	if rgb:
		out = img.duplicate()
		out.convert(Image.FORMAT_RGB8)
	var err := out.save_png(path)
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

# ---------------------------------------------------------------- detail tile (round 2)
## 512x512 tileable: R fine height, GB its slope, A patchy albedo variation. Sampled at uv * (16, 8): one tile is 22.5 x 22.5 degrees,
## so its octaves run from 5.6 degrees down to 0.35 degrees (3 px at 1080p), three octaves finer than the 2048 geography.
func _bake_detail() -> void:
	var code := _shader("""
	vec2 uv = UV;
	float e = 1./512.;
	float h0 = pfb(uv, 4.);
	float hx = pfb(uv + vec2(e, 0.), 4.) - pfb(uv - vec2(e, 0.), 4.);
	float hy = pfb(uv + vec2(0., e), 4.) - pfb(uv - vec2(0., e), 4.);
	float a = pfb3(uv + vec2(.37, .81), 2.);
	COLOR = vec4(clamp((h0 - .5) * 2.4 + .5, 0., 1.), clamp(.5 + hx * 100., 0., 1.), clamp(.5 + hy * 100., 0., 1.), clamp((a - .5) * 2.0 + .5, 0., 1.));
	""")
	var img := await _render(code, Vector2i(512, 512), {})
	_save(img, "planet_detail.png")

# ---------------------------------------------------------------- clouds (round 3)
## RGB, 2048x1024. Weather, not blobs: R low deck (ITCZ band, storm tracks at 40-60 degrees, fronts as stretched swirls and a dozen cyclones
## whose noise field is twisted into spirals), G low cumulus (popcorn cells in the trade-wind belts) and thin veils, B high cirrus (long streaks
## along the parallels, strongest in the jet belts). Clear subtropics. Seamless: everything is 3D noise on the sphere.
func _bake_cloud() -> void:
	var cyc := PackedVector4Array()
	var cs := PackedFloat32Array()
	var rg := RandomNumberGenerator.new()
	rg.seed = SEED + 77
	var placed: Array = []
	var tries := 0
	while placed.size() < 16 and tries < 4000:
		tries += 1
		var tropical := placed.size() >= 12
		var lat := rg.randf_range(14.0, 22.0) if tropical else rg.randf_range(33.0, 64.0)
		if rg.randf() < 0.5:
			lat = -lat
		var lon := rg.randf_range(-180.0, 180.0)
		var c := Geom.dir_of(lat, lon)
		var ok := true
		for q in placed:
			if _ang(q, c) < (16.0 if not tropical else 12.0):
				ok = false
		if not ok:
			continue
		placed.append(c)
		var rad := deg_to_rad(rg.randf_range(5.0, 8.0) if tropical else rg.randf_range(8.0, 14.0))
		cyc.append(Vector4(c.x, c.y, c.z, rad))
		cs.append((1.0 if lat > 0.0 else -1.0) * rg.randf_range(2.0, 3.2))
	while cyc.size() < 16:
		cyc.append(Vector4(0, 1, 0, 0.001))
		cs.append(0.0)
	var code := _shader("""
	vec3 w = dirof(UV);
	float lat = asin(w.y);
	float la = abs(lat);
	// cyclones: twist the sampling position about each centre, strongest at the middle, so the noise field winds into a spiral
	vec3 p = w;
	for (int i = 0; i < 16; i++) {
		vec3 c = cyc[i].xyz;
		float d = acos(clamp(dot(p, c), -1., 1.));
		float tw = cs[i] * exp(-pow(d / cyc[i].w, 2.) * 0.9);
		vec3 pc = c * dot(p, c);
		vec3 pp = p - pc;
		p = pc + pp * cos(tw) + cross(c, pp) * sin(tw);
	}
	// bands by latitude: wet ITCZ, dry subtropics (about 25 degrees), storm tracks near 50, thin polar cover
	float itcz = exp(-pow((lat - .03) / .13, 2.));
	float track = exp(-pow((la - .90) / .30, 2.));
	float dry = exp(-pow((la - .45) / .17, 2.));
	float band = clamp(.30 + .55 * itcz + .62 * track - .42 * dry, 0., 1.);
	// frontal stretch: a gentle wave of the sampling position along the parallels
	vec3 q = p * vec3(2.4, 3.6, 2.4);
	vec3 wq = q + 1.05 * (vec3(no(q * 1.6 + 3.), no(q * 1.6 + 17.), no(q * 1.6 + 29.)) - .5);
	float base = fb(wq * 1.2 + 1.1);
	float fine = .55 * no(wq * 9. + 5.) + .30 * no(wq * 21. + 2.) + .15 * no(wq * 47. + 9.);
	float dens = base + .15 * (fine - .5);
	float thr = .64 - .27 * band;
	float deck = ss(thr, thr + .20, dens);
	// thin veils: stretched, wide, soft
	vec3 v = p * vec3(3., 11., 3.);
	vec3 wv = v + 1.5 * (vec3(no(v * .55 + 1.), no(v * .55 + 9.), no(v * .55 + 4.)) - .5);
	float vb = fb(wv + 2.7) + .10 * (no(wv * 6. + 3.) - .5);
	float veil = ss(.42 - .10 * band, .72 - .10 * band, vb) * (.25 + .75 * band);
	// popcorn cumulus in the trade-wind belts, in patches
	float belt = ss(.10, .22, la) * (1. - ss(.50, .62, la));
	float patch_ = ss(.40, .62, fb(w * 5. + 8.));
	float pop = clamp(pts(w * 15., .60, 8.) + .8 * pts(w * 29., .52, 9.) + .5 * pts(w * 53., .45, 9.), 0., 1.) * belt * patch_;
	pop = ss(.10, .75, pop) * .9;
	float low_cov = max(deck, .0);
	float g = clamp(max(veil * .85, pop) * (1. - .6 * deck), 0., 1.);
	// cirrus: long streaks along the parallels, sheared, jet-belt weighted
	float lon = atan(w.x, w.z);
	vec3 cq = vec3(cos(lon + .5 * sin(lat * 5.)) * 1.5, sin(lon + .5 * sin(lat * 5.)) * 1.5, lat * 15.);
	float ci = fb(cq + vec3(3., 7., 1.)) + .12 * (no(cq * vec3(2., 2., 7.) + 4.) - .5);
	float jet = clamp(.30 + .70 * exp(-pow((la - .75) / .35, 2.)) + .5 * itcz, 0., 1.);
	float cir = ss(.50 - .12 * jet, .78 - .12 * jet, ci) * jet * (.55 + .45 * no(cq * vec3(1., 1., 4.) * 5. + 2.));
	COLOR = vec4(low_cov, g, clamp(cir, 0., 1.), 1.);
	""", "uniform vec4 cyc[16];\nuniform float cs[16];\n")
	var img := await _render(code, Vector2i(W, H), {"cyc": cyc, "cs": cs})
	_save(img, "planet_cloud.png", true)
	var d := img.get_data()
	var c1 := 0
	var c2 := 0
	var c3 := 0
	var tot := 0.0
	for y in H:
		var cw := cos((0.5 - (float(y) + 0.5) / float(H)) * PI)
		for x in W:
			var i := (y * W + x) * 4
			tot += cw
			if d[i] > 128:
				c1 += int(1000.0 * cw)
			if d[i + 1] > 128:
				c2 += int(1000.0 * cw)
			if d[i + 2] > 128:
				c3 += int(1000.0 * cw)
	print("cloud (area weighted): deck>0.5 ", float(c1) / 1000.0 / tot, " veil/cumulus>0.5 ", float(c2) / 1000.0 / tot, " cirrus>0.5 ", float(c3) / 1000.0 / tot)

# ---------------------------------------------------------------- cover
func _load_geo() -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(OUT + "planet_geo.png"))
	img.convert(Image.FORMAT_RGBA8)
	return img

## R clearings, G built ground, B lava core (thin), A lava glow (wide, faint). 2048x1024.
func _bake_cover() -> void:
	var geo := ImageTexture.create_from_image(_load_geo())
	var code := _shader("""
	vec3 w = dirof(UV);
	vec4 g = texture(geo, UV);
	float alt = clamp((g.r - .5) / .22, 0., 1.);
	float cd = (g.b - .5) * 64.;
	float lm = ss(-.8, .8, cd);
	float low = (1. - ss(.40, .70, alt)) * lm;
	float clr = ss(CLEAR_LO, CLEAR_LO + .10, f3(w * 9. + 4.)) * low * (1. - ss(16., 30., cd));
	float blt = ss(BUILT_LO, BUILT_LO + .16, f3(w * 6. + 11.)) * low;
	float cr = 1. - abs(2. * fb(w * 4.6 + 6.) - 1.);
	float cr2 = 1. - abs(2. * fb(w * 9. + 2.) - 1.);
	float cr3 = 1. - abs(2. * no(w * 19. + 4.) - 1.);
	float cover = (.6 + .6 * no(w * 8.)) * ss(.25, .40, f3(w * 5. + 2.)) * lm;
	float core = max(max(pow(cr, LAVA_N1), .85 * pow(cr2, LAVA_N2)), .65 * pow(cr3, LAVA_N3)) * cover;
	float glow = max(max(pow(cr, 9.), .7 * pow(cr2, 12.)), .35 * pow(cr3, 16.)) * cover;
	COLOR = vec4(clr, blt, clamp(core, 0., 1.), clamp(glow, 0., 1.));
	""", "uniform sampler2D geo : filter_linear;\nconst float CLEAR_LO = .43;\nconst float BUILT_LO = .50;\nconst float LAVA_N1 = 46.;\nconst float LAVA_N2 = 56.;\nconst float LAVA_N3 = 80.;\n")
	var img := await _render(code, Vector2i(W, H), {"geo": geo})
	_save(img, "planet_cover.png")
	var d := img.get_data()
	var clr := 0
	var low := 0
	var blt := 0
	var lv := 0
	var gd := _load_geo().get_data()
	for i in W * H:
		if d[i * 4 + 2] > 128:
			lv += 1
		var lowland := gd[i * 4 + 2] > 160 and gd[i * 4] < int(255.0 * 0.62)
		if lowland:
			low += 1
			if d[i * 4] > 128:
				clr += 1
			if d[i * 4 + 1] > 128:
				blt += 1
	print("cover: clearing share of lowland ", float(clr) / maxf(low, 1.0), " built share ", float(blt) / maxf(low, 1.0), " lava core texels ", float(lv) / float(W * H))

# ---------------------------------------------------------------- lights
func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))

## signed coast distance (texels, > 0 on land) and river distance (texels) at a direction
func _cdrd(gd: PackedByteArray, dv: Vector3) -> Vector2:
	var tx := _texel(dv)
	var gi := (tx.y * W + tx.x) * 4
	return Vector2((float(gd[gi + 2]) / 255.0 - 0.5) * COAST_RANGE, float(gd[gi + 3]) / 255.0 * RIVER_RANGE)

func _alt_of(gd: PackedByteArray, dv: Vector3) -> float:
	var tx := _texel(dv)
	return float(gd[(tx.y * W + tx.x) * 4]) / 255.0

func _screen(m: Basis, dv: Vector3) -> Vector3:
	return m * dv

func _bake_lights() -> void:
	var geoimg := _load_geo()
	var gd := geoimg.get_data()
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	var sol := Geom.solve_home(hd)
	var m := Geom.basis_of(sol.lon0, sol.tilt)
	var sun2 := Geom.sun_view(2.0)
	var sun3 := Geom.sun_view(3.0)
	# ---- fires: along coasts and rivers near home, irregular sizes, no vertical line-up
	var fires: Array = [hd]
	var fsz: Array = [Vector2(0.58, 1.0)]
	var tries := 0
	while fires.size() < 5 and tries < 80000:
		tries += 1
		var dv := _rand_near(hd, 34.0)
		var cr := _cdrd(gd, dv)
		if cr.x < 1.0 or _alt_of(gd, dv) > 0.62:
			continue
		if not (cr.x < 11.0 or cr.y < 2.5):
			continue
		var pv := m * dv
		if pv.z < 0.25 or pv.dot(sun2) > -0.14:
			continue
		var sx := 1024.0 + 533.0 * pv.x
		var sy := 432.0 - 533.0 * pv.y
		if sx > 1250.0 or sy < 30.0 or sy > 690.0:
			continue
		var ok := true
		for f in fires:
			if _ang(f, dv) < 5.0:
				ok = false
			var q: Vector3 = m * f
			if absf(q.x - pv.x) < 0.075 and Vector2(q.x - pv.x, q.y - pv.y).length() > 0.04:
				ok = false   # no vertical line-ups
		if ok:
			fires.append(dv)
			var sg := rng.randf_range(0.33, 0.82)
			fsz.append(Vector2(sg, lerpf(0.65, 1.0, (sg - 0.33) / 0.49)))
	# two close pairs: a small partner 1.6-3 degrees from fire 1 and fire 3
	for k in [1, 3]:
		if k >= fires.size():
			continue
		var dv2 := hd
		for _t in 4000:
			var c := _rand_near(fires[k], 3.0)
			if _ang(fires[k], c) < 1.5 or _cdrd(gd, c).x < 0.5 or (m * c).dot(sun2) > -0.12:
				continue
			var okp := true
			var pc: Vector3 = m * c
			for fi in fires.size():
				var pq: Vector3 = m * fires[fi]
				if fi != k and absf(pq.x - pc.x) < 0.05 and Vector2(pq.x - pc.x, pq.y - pc.y).length() > 0.05:
					okp = false
			if okp and absf((m * fires[k]).x - pc.x) > 0.025:
				dv2 = c
				break
		fires.append(dv2)
		fsz.append(Vector2(0.34, 0.7))
	print("fires placed ", fires.size(), " (tries ", tries, ")")
	for i in fires.size():
		var q: Vector3 = m * fires[i]
		print("  fire ", i, " lat/lon ", snappedf(rad_to_deg(asin(fires[i].y)), 0.1), " ", snappedf(rad_to_deg(atan2(fires[i].x, fires[i].z)), 0.1), " sigma ", snappedf(fsz[i].x, 0.01), " screen(720p) ", Vector2i(int(1024.0 + 533.0 * q.x), int(432.0 - 533.0 * q.y)), " L(Band)=", snappedf(q.dot(sun2), 0.01))
	# ---- towns: coasts, rivers and bays, sizes from 1 to 3.6 degrees
	var towns: Array = [Vector4(hd.x, hd.y, hd.z, deg_to_rad(1.7))]
	var tamp: Array = [1.0]
	tries = 0
	while towns.size() < 14 and tries < 90000:
		tries += 1
		var dv := _rand_near(hd, 62.0)
		var cr := _cdrd(gd, dv)
		if cr.x < 3.0 or _alt_of(gd, dv) > 0.60:
			continue
		if (m * dv).dot(sun3) > -0.12:
			continue   # towns are authored on the night side of the Realm epoch, so they show from Realm to Space
		if cr.x > 16.0 and cr.y > 3.0:
			continue
		var ok := true
		for t in towns:
			if _ang(Vector3(t.x, t.y, t.z), dv) < 6.5:
				ok = false
		if ok:
			var sg := exp(rng.randf_range(log(1.3), log(4.6)))
			towns.append(Vector4(dv.x, dv.y, dv.z, deg_to_rad(sg)))
			tamp.append(lerpf(0.55, 1.0, (sg - 1.3) / 3.3) * rng.randf_range(0.85, 1.0))
	# two upland settlements on the plateau that read as a dark oval from orbit (screen box about x 740-930, y 130-350 at 720p)
	var hi := 0
	tries = 0
	while hi < 2 and tries < 90000:
		tries += 1
		var dv := _rand_near(hd, 62.0)
		var cr := _cdrd(gd, dv)
		var al := _alt_of(gd, dv)
		if cr.x < 3.0 or al < 0.50 or al > 0.90:
			continue
		var pv := m * dv
		var sx := 1024.0 + 533.0 * pv.x
		var sy := 432.0 - 533.0 * pv.y
		if pv.z < 0.2 or sx < 740.0 or sx > 930.0 or sy < 130.0 or sy > 350.0 or pv.dot(sun3) > -0.12:
			continue
		var ok := true
		for t in towns:
			if _ang(Vector3(t.x, t.y, t.z), dv) < 6.0:
				ok = false
		if ok:
			towns.append(Vector4(dv.x, dv.y, dv.z, deg_to_rad(2.4)))
			tamp.append(0.8)
			hi += 1
			print("  upland town at screen ", Vector2i(int(sx), int(sy)), " alt ", snappedf(al, 0.01))
	print("towns placed ", towns.size())
	# ---- trunk network: a minimum spanning tree over the towns (no closed loops), arcs that stay mostly on land
	var n := towns.size()
	var in_tree := [0]
	var edges: Array = []
	while in_tree.size() < n:
		var best := 1e9
		var bi := -1
		var bj := -1
		for i in in_tree:
			for j in n:
				if j in in_tree:
					continue
				var a3 := Vector3(towns[i].x, towns[i].y, towns[i].z)
				var b3 := Vector3(towns[j].x, towns[j].y, towns[j].z)
				var landf := 0
				for k in 17:
					var pt := a3.slerp(b3, float(k) / 16.0)
					if _cdrd(gd, pt).x > 0.0:
						landf += 1
				var cost := _ang(a3, b3) * (1.0 if landf >= 14 else 6.0)
				if cost < best:
					best = cost
					bi = i
					bj = j
		if bi < 0:
			break
		in_tree.append(bj)
		var a3 := Vector3(towns[bi].x, towns[bi].y, towns[bi].z)
		var b3 := Vector3(towns[bj].x, towns[bj].y, towns[bj].z)
		var landf2 := 0
		for k in 17:
			if _cdrd(gd, a3.slerp(b3, float(k) / 16.0)).x > 0.0:
				landf2 += 1
		if landf2 >= 14 and _ang(a3, b3) < 40.0:
			var imp := minf(tamp[bi], tamp[bj])
			edges.append([a3, b3, lerpf(0.15, 0.27, clampf((imp - 0.55) / 0.40, 0.0, 1.0)), lerpf(0.55, 1.0, clampf((imp - 0.55) / 0.40, 0.0, 1.0))])
	print("trunk edges ", edges.size())
	var fire_arr := PackedVector4Array()
	var famp := PackedFloat32Array()
	for i in 8:
		if i < fires.size():
			fire_arr.append(Vector4(fires[i].x, fires[i].y, fires[i].z, fsz[i].x))
			famp.append(fsz[i].y)
		else:
			fire_arr.append(Vector4(0, -1, 0, 0.1))
			famp.append(0.0)
	var town_arr := PackedVector4Array()
	var tamp_arr := PackedFloat32Array()
	for i in 16:
		if i < n:
			town_arr.append(towns[i])
			tamp_arr.append(tamp[i])
		else:
			town_arr.append(Vector4(0, -1, 0, 0.001))
			tamp_arr.append(0.0)
	var sa := PackedVector3Array()
	var sb := PackedVector3Array()
	var sn := PackedVector3Array()
	var sw := PackedVector2Array()
	for i in 16:
		if i < edges.size():
			var e: Array = edges[i]
			sa.append(e[0])
			sb.append(e[1])
			sn.append((e[0] as Vector3).cross(e[1]).normalized())
			sw.append(Vector2(e[2], e[3]))
		else:
			sa.append(Vector3(0, 1, 0))
			sb.append(Vector3(0, 1, 0))
			sn.append(Vector3(1, 0, 0))
			sw.append(Vector2(0, 0))
	var code := _shader("""
	vec3 w = dirof(UV);
	vec4 g = texture(geo, UV);
	float alt = clamp((g.r - .5) / .22, 0., 1.);
	float cd = (g.b - .5) * 64.;
	float rd = g.a * 8.;
	float lm = ss(-.8, .8, cd);
	// R: fires, gaussian core plus a faint skirt, each with its own size
	float rf = 0.;
	for (int i = 0; i < 8; i++) {
		float a = degrees(acos(clamp(dot(w, fire[i].xyz), -1., 1.)));
		float s = fire[i].w;
		rf += famp[i] * (exp(-a * a / (2. * s * s)) + .10 * exp(-a * a / (2. * 2.2 * s * 2.2 * s)));
	}
	// towns: clusters hug the shore and the rivers, dark land between
	float cb = exp(-pow(max(cd, 0.) / COAST_W, 2.));
	float rb = exp(-rd * rd / 3.);
	float mask = max(cb, .9 * rb) * .92 + .08;
	float gt = 0., prox = 0., node = 0., prox2 = 0.;
	for (int i = 0; i < 16; i++) {
		vec4 c = town[i];
		float a = acos(clamp(dot(w, c.xyz), -1., 1.));
		gt += tamp[i] * exp(-pow(a / c.w, 2.));
		prox = max(prox, tamp[i] * exp(-pow(degrees(a) / (i == 0 ? 26. : 15.), 2.)));
		prox2 = max(prox2, tamp[i] * exp(-pow(degrees(a) / (i == 0 ? 14. : 7.), 2.)));
		float nr = .45 + .25 * degrees(c.w);
		node = max(node, tamp[i] * exp(-pow(degrees(a) / nr, 2.)));
	}
	float dens = gt * mask * (.65 + .7 * no(w * 22. + 3.));
	// dots whose chance falls off with the density: bright grained centres thinning out along the shore, dark land between
	float d1 = pts(w * 34., clamp(dens * 2.2, 0., 1.), 6.);
	float d2 = pts(w * 70., clamp(dens * 1.4, 0., 1.), 7.);
	float strings = exp(-rd * rd / 2.) * pts(w * 60., .55, 40.) * .9 * ss(.02, .15, prox);
	float green = clamp((d1 + .6 * d2 + .38 * ss(.15, .8, dens)) * ss(.03, .14, dens) + strings * .8, 0., 1.) * lm;
	// B: trunk lines (a tree: no loops), fine branches along coasts and valleys, bright nodes
	vec3 wp = normalize(w + .045 * (vec3(no(w * 6. + 1.), no(w * 6. + 7.), no(w * 6. + 13.)) - .5));
	float tr = 0.;
	for (int i = 0; i < 16; i++) {
		if (sw[i].x > 0.) {
			float dd = asin(clamp(dot(wp, sn[i]), -1., 1.));
			bool inside = dot(cross(sa[i], wp), sn[i]) > 0. && dot(cross(wp, sb[i]), sn[i]) > 0.;
			float dist = degrees(inside ? abs(dd) : min(acos(clamp(dot(wp, sa[i]), -1., 1.)), acos(clamp(dot(wp, sb[i]), -1., 1.))));
			tr = max(tr, sw[i].y * exp(-dist * dist / (2. * sw[i].x * sw[i].x)));
		}
	}
	float br1 = pow(1. - abs(2. * no(w * 20. + 3.) - 1.), BR_N1);
	float br2 = pow(1. - abs(2. * no(w * 44. + 8.) - 1.), BR_N2);
	float cm = max(exp(-pow(max(cd, 0.) / BR_COAST, 2.)), exp(-rd * rd / 4.));
	float branch = (br1 + .7 * br2) * cm * ss(.03, .30, prox);
	float sprawl = ss(.22, .70, prox * (.7 + .6 * no(w * 9. + 5.))) * (1. - .6 * ss(.6, .95, alt)) * (.45 + .55 * max(cm, exp(-pow(max(cd, 0.) / 40., 2.))));
	float spg = .30 + .95 * clamp(pts(w * 60., .75, 12.) + .5 * pts(w * 120., .6, 14.), 0., 1.);
	float net = clamp(max(max(max(tr * (.75 + .25 * no(w * 50.)), BR_AMP * branch), node), SPR_AMP * sprawl * spg) * lm, 0., 1.);
	// A: space-age fill, dots of varying density, brighter near the towns; sparse cool points at sea
	float dens2 = clamp(2.2 * f3(w * 4. + 3.) - .85 + 1.4 * prox2, 0., 1.);
	float urban = ss(.30, .75, dens2);
	float dotsU = clamp(pts(w * 46., .9, 10.) + .7 * pts(w * 80., .7, 12.), 0., 1.);
	float dotsR = clamp(pts(w * 46., .22, 10.) + .5 * pts(w * 80., .14, 12.), 0., 1.);
	float big = pts(w * 24., .55, 26.) * clamp(prox * 1.4, 0., 1.);
	float fill = (.05 + .80 * mix(dotsR, dotsU, urban) + .55 * big + .10 * (branch + tr)) * lm * (1. - .35 * ss(.55, .95, alt));
	float sea = clamp(pts(w * 22., .14, 200.), 0., 1.) * (1. - lm);
	COLOR = sqrt(vec4(clamp(rf, 0., 1.), green, net, clamp(fill + sea, 0., 1.)));   // sqrt-coded: the tails keep their precision in 8 bits
	""", "uniform sampler2D geo : filter_linear;\nuniform vec4 fire[8];\nuniform float famp[8];\nuniform vec4 town[16];\nuniform float tamp[16];\nuniform vec3 sa[16];\nuniform vec3 sb[16];\nuniform vec3 sn[16];\nuniform vec2 sw[16];\nconst float COAST_W = 12.;\nconst float BR_N1 = 26.;\nconst float BR_N2 = 22.;\nconst float BR_COAST = 14.;\nconst float BR_AMP = .32;\nconst float SPR_AMP = .42;\n")
	var img := await _render(code, Vector2i(W, H), {"geo": ImageTexture.create_from_image(geoimg), "fire": fire_arr, "famp": famp, "town": town_arr, "tamp": tamp_arr, "sa": sa, "sb": sb, "sn": sn, "sw": sw})
	_save(img, "planet_lights.png")
	var d := img.get_data()
	var nlit := [0, 0, 0, 0]
	for i in W * H:
		for c in 4:
			if d[i * 4 + c] > 60:
				nlit[c] += 1
	print("lights share of all texels >60: fires ", nlit[0], " towns ", nlit[1], " net ", nlit[2], " space ", nlit[3])


# ---------------------------------------------------------------- atmosphere LUT (round 3)
## planet_atmo.png, 256 x 192 RGBA8: six slices (one per epoch sun) of 32 rows. x: impact parameter b of the view ray in ground radii, 0..1.0151,
## u = 1 - sqrt((1.0151 - b) / 1.0151) (fine near the limb). y inside a slice: t = cos of the angle between the pixel's radial direction on screen
## and the sun's screen direction, -1..1. RGB: sqrt(in-scattered radiance / 6) with the sun at irradiance pi, A: view transmittance at the green
## wavelength (the shader raises it to 0.43 / 1 / 2.44 for R / G / B, the Rayleigh ratio of the canon parameters).
func _bake_atmo() -> void:
	var suns := PackedVector3Array()
	for i in 6:
		suns.append(Geom.sun_view(float(i)))
	var code := _shader("""
	float slice = floor(UV.y * 6.);
	float j = UV.y * 6. - slice;
	float t = clamp(j * 2. - 1., -1., 1.);
	vec3 sv = suns[int(clamp(slice, 0., 5.))];
	float sz = sv.z;
	float sxy = sqrt(max(1. - sz * sz, 0.));
	vec3 s = vec3(sxy, 0., sz);
	const float RG = 6614.;
	const float RT = 6714.;
	const float HR = 7.6;
	const float HM = 1.2;
	const vec3 BR = 1.6 * vec3(5.802e-3, 13.558e-3, 33.1e-3);
	const float BMS = 5.994e-3;
	const float BME = 12.594e-3;
	const vec3 BO = vec3(.650e-3, 1.881e-3, .085e-3);
	float bmax = RT / RG;
	float bb = bmax * (1. - (1. - UV.x) * (1. - UV.x));
	float phi = acos(t);
	vec2 q = vec2(cos(phi), sin(phi));
	float bk = bb * RG;
	float zt = sqrt(max(RT * RT - bk * bk, 0.));
	bool hits = bb < 1.;
	float zg = hits ? sqrt(max(RG * RG - bk * bk, 0.)) : -zt;
	float mu = -sz;
	float pr = 3. / (16. * 3.14159265) * (1. + mu * mu);
	float g = .8;
	float pm = (1. - g * g) / (4. * 3.14159265 * pow(1. + g * g - 2. * g * mu, 1.5));
	const int N = 40;
	float ds = (zt - zg) / float(N);
	vec3 od = vec3(0.);
	vec3 ins = vec3(0.);
	for (int i = 0; i < N; i++) {
		float z = zt - (float(i) + .5) * ds;
		vec3 p = vec3(q * bk, z);
		float r = length(p);
		float h = max(r - RG, 0.);
		float dR = exp(-h / HR);
		float dM = exp(-h / HM);
		float dO = max(1. - abs(h - 25.) / 15., 0.);
		vec3 ext = BR * dR + vec3(BME * dM) + BO * dO;
		od += ext * ds;
		// sun ray from p
		float ps = dot(p, s);
		vec3 tsun = vec3(0.);
		float perp2 = r * r - ps * ps;
		if (!(ps < 0. && perp2 < RG * RG)) {
			float u1 = -ps + sqrt(max(ps * ps - r * r + RT * RT, 0.));
			float du = u1 / 6.;
			vec3 os = vec3(0.);
			for (int k = 0; k < 6; k++) {
				vec3 pk = p + s * ((float(k) + .5) * du);
				float hk = max(length(pk) - RG, 0.);
				os += (BR * exp(-hk / HR) + vec3(BME * exp(-hk / HM)) + BO * max(1. - abs(hk - 25.) / 15., 0.)) * du;
			}
			tsun = exp(-os);
		}
		vec3 tv = exp(-(od - ext * ds * .5));
		ins += tv * tsun * (BR * dR * pr + vec3(BMS * dM * pm)) * ds;
	}
	vec3 rad = ins * 3.14159265;
	float tview = exp(-od.g);
	COLOR = vec4(sqrt(clamp(rad / 6., 0., 1.)), tview);
	""", "uniform vec3 suns[6];\n")
	var img := await _render(code, Vector2i(256, 192), {"suns": suns})
	_save(img, "planet_atmo.png")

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
