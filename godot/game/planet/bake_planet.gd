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
var OUT := "res://game/planet/tex/"   # `out=DIR` redirects a trial bake
const Plates = preload("res://game/planet/bake_plates.gd")
const PICKED_SEED := 1   # round 5: the pick of the four-seed comparison (docs/evidence/godot/start-planet/round5/seeds.jpg)
var seed_ := PICKED_SEED
var preview_path := ""
const COAST_RANGE := 64.0   # B = 0.5 + signed distance in texels / 64
const RIVER_RANGE := 8.0    # A = river distance in texels / 8
const SLOPE_RANGE := 6.0    # RG = 0.5 + slope / (2 * 6)

var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed_ = int(a.get_slice("=", 1))
		elif a.begins_with("out="):
			OUT = a.get_slice("=", 1).trim_suffix("/") + "/"
		elif a.begins_with("preview="):
			preview_path = a.get_slice("=", 1)
		else:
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
	var pl: Dictionary = Plates.make(seed_)
	print("seed ", seed_, " continental crust share (unwarped) ", pl.crust)
	var params := pl.duplicate()
	params["sea_level"] = 0.0
	var raw := await _render(_shader(Plates.HEIGHT_BODY, Plates.UNIFORMS), Vector2i(W, H), params)
	var d := raw.get_data()
	var n := W * H
	var h := PackedFloat32Array()
	h.resize(n)
	var belt := PackedByteArray()
	belt.resize(n)
	for i in n:
		h[i] = (float(d[i * 4]) * 255.0 + float(d[i * 4 + 1])) / 65535.0
		belt[i] = d[i * 4 + 2]
	# sea level: move it so that LAND_SHARE of the sphere (area weighted) is land. The relief is never scaled.
	var hist := PackedFloat64Array()
	hist.resize(4096)
	var tot := 0.0
	for y in H:
		var cw := cos((0.5 - (float(y) + 0.5) / float(H)) * PI)
		for x in W:
			var hv := clampf(h[y * W + x], 0.0, 0.9999)
			hist[int(hv * 4096.0)] += cw
			tot += cw
	var acc := 0.0
	var q := 0.5
	for k in 4096:
		acc += hist[k]
		if acc >= tot * (1.0 - Plates.LAND_SHARE):
			q = (float(k) + 0.5) / 4096.0
			break
	var shift := Geom.SEA - q
	for i in n:
		h[i] = clampf(h[i] + shift, 0.0, 1.0)
	print("sea level shift ", shift)
	var hq := [0, 0, 0, 0]
	var lc := 0
	for i in n:
		var ev := h[i] - Geom.SEA
		if ev > 0.0:
			lc += 1
			if ev > 0.05:
				hq[0] += 1
			if ev > 0.10:
				hq[1] += 1
			if ev > 0.15:
				hq[2] += 1
	print("land relief: above 0.05 ", float(hq[0]) / float(maxi(lc, 1)), " above 0.10 ", float(hq[1]) / float(maxi(lc, 1)), " above 0.15 ", float(hq[2]) / float(maxi(lc, 1)))
	# turn the world about the pole so that the home coast has land to the west and sea to the east
	var col_shift := _home_shift(h)
	if col_shift != 0:
		var h2 := h.duplicate()
		var b2 := belt.duplicate()
		for y in H:
			for x in W:
				h2[y * W + x] = h[y * W + (x + col_shift) % W]
				b2[y * W + x] = belt[y * W + (x + col_shift) % W]
		h = h2
		belt = b2
	print("world turned by ", float(col_shift) / float(W) * 360.0, " degrees")
	_deltas(h)
	if Geom.HOME_LON < 900.0:
		_carve_home(h)
	# moisture pass: wind carries the sea's water over the land
	var hp := PackedByteArray()
	hp.resize(n * 4)
	for i in n:
		var v := int(clampf(h[i], 0.0, 1.0) * 65535.0 + 0.5)
		hp[i * 4] = v / 255
		hp[i * 4 + 1] = v % 255
		hp[i * 4 + 3] = 255
	var hv_img := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, hp)
	var wraw := await _render(_shader(Plates.WET_BODY, Plates.WET_UNIFORMS), Vector2i(W, H), {"hgt": ImageTexture.create_from_image(hv_img), "sea": Geom.SEA})
	var wd := wraw.get_data()
	var wet := PackedByteArray()
	wet.resize(n)
	for i in n:
		wet[i] = wd[i * 4]
	if preview_path != "":
		_preview(h, wet, preview_path)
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
	slope.resize(W / 2, H / 2, Image.INTERPOLATE_LANCZOS)   # round 3: the coarse relief at 1024 x 512, the fine relief comes from the detail tile
	_save(slope, "planet_normal.png")

## Column shift (texels) that turns the world about its pole so that (1) the home coast, at HOME_LAT and HOME_LON, has land to the west and sea to the
## east, and (2) the lit part of the disc at launch (Creature's sun, home at its rest position) shows a good amount of land around the bay, about 40 %.
func _home_shift(h: PackedFloat32Array) -> int:
	var hy := int((90.0 - Geom.HOME_LAT) / 180.0 * H)
	var hx := int((Geom.HOME_LON + 180.0) / 360.0 * W)
	var cl := cos(deg_to_rad(Geom.HOME_LAT))
	# launch view: object-space directions of a grid of lit disc points (Creature sun), turned so home sits at its rest position
	var sol: Dictionary = Geom.solve_home(Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON))
	var rot := Geom.basis_of(sol.lon0 as float, sol.tilt as float).transposed()
	var sun := Geom.sun_view(1.0)
	var vis: Array = []
	for yy in range(0, 40):
		for xx in range(0, 40):
			# the part of the disc inside the 16:9 frame: centre (0.8, 0.6) w, radius 0.74 h, in disc units x in [-1.8, 0.45], y in [-0.75, 0.97]
			var px := -1.2 + 1.65 * (float(xx) + 0.5) / 40.0
			var py := -0.75 + 1.72 * (float(yy) + 0.5) / 40.0
			var r2 := px * px + py * py
			if r2 > 0.9:
				continue
			var nv := Vector3(px, py, sqrt(1.0 - r2))
			if nv.dot(sun) < 0.08:
				continue
			var wo: Vector3 = rot * nv
			vis.append(Vector2(atan2(wo.x, wo.z) / TAU + 0.5, 0.5 - asin(clampf(wo.y, -1.0, 1.0)) / PI))
	var best := -9.0
	var bs := 0
	for s in range(0, W, 2):
		var lw := 0.0
		var le := 0.0
		var nw := 0
		var ne := 0
		for iy in range(-14, 15, 2):
			for ix in range(-14, 15, 2):
				var dy := float(iy) * 0.5   # degrees
				var dxl := float(ix) * 0.5
				if dy * dy + dxl * dxl > 49.0:
					continue
				var px := hx + int(dxl / 360.0 * float(W) / cl)
				var py := clampi(hy + int(-dy / 180.0 * float(H)), 0, H - 1)
				var land := 1.0 if h[py * W + (px + s + W * 4) % W] > Geom.SEA else 0.0
				if dxl < -1.5:
					lw += land
					nw += 1
				elif dxl > 1.5:
					le += land
					ne += 1
		var coast := lw / float(maxi(nw, 1)) - le / float(maxi(ne, 1))
		var vl := 0.0
		for q in vis:
			var qx := int(q.x * float(W))
			var qy := clampi(int(q.y * float(H)), 0, H - 1)
			vl += 1.0 if h[qy * W + (qx + s) % W] > Geom.SEA else 0.0
		vl /= float(maxi(vis.size(), 1))
		var sc := coast * 2.0 - absf(vl - 0.42) * 2.5
		if sc > best:
			best = sc
			bs = s
	print("home shift score ", best)
	return bs

## Deltas: where a wide shallow shelf lies off a lowland coast, a bird-foot fan of low land (Mississippi, Nile, Ganges-Brahmaputra type).
func _deltas(h: PackedFloat32Array) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = SEED + seed_
	var sites: Array = []
	var cands: Array = []
	for _t in 9000:
		var lat := rad_to_deg(asin(r2.randf_range(-0.7, 0.7)))
		var lon := r2.randf_range(-180.0, 180.0)
		var x := int(fposmod((lon + 180.0) / 360.0 * W, W))
		var y := clampi(int((90.0 - lat) / 180.0 * H), 2, H - 3)
		var hv := h[y * W + x]
		if hv <= Geom.SEA or hv > Geom.SEA + 0.025:
			continue
		var shallow := 0
		var landc := 0
		var cl := maxf(cos(deg_to_rad(lat)), 0.3)
		for k in 24:
			var a := float(k) / 24.0 * TAU
			for rr in [2.0, 4.0]:
				var px := int(fposmod(float(x) + cos(a) * rr * 5.7 / cl, W))
				var py := clampi(y + int(sin(a) * rr * 5.7), 0, H - 1)
				var v := h[py * W + px]
				if v <= Geom.SEA and v > Geom.SEA - 0.05:
					shallow += 1
				if v > Geom.SEA:
					landc += 1
		if landc > 16 and landc < 40:   # a coast, not an island or a lake
			cands.append([shallow, x, y, lat, lon])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var made := 0
	for c in cands:
		if made >= 4:
			break
		var dv := Geom.dir_of(c[3], c[4])
		var ok := true
		for s in sites:
			if _ang(s, dv) < 45.0:
				ok = false
		if not ok:
			continue
		sites.append(dv)
		made += 1
		var x0: int = c[1]
		var y0: int = c[2]
		var cl := maxf(cos(deg_to_rad(c[3])), 0.3)
		# seaward direction: mean direction to shallow sea within 4 degrees
		var sx := 0.0
		var sy := 0.0
		for dy in range(-24, 25, 3):
			for dx in range(-24, 25, 3):
				var px := (x0 + int(float(dx) / cl) + W) % W
				var py := clampi(y0 + dy, 0, H - 1)
				if h[py * W + px] <= Geom.SEA:
					sx += float(dx)
					sy += float(dy)
		var base := atan2(sy, sx)
		var rad_t := 11.0 + r2.randf_range(0.0, 5.0)   # texels: about 2-3 degrees
		for dy in range(-int(rad_t) - 2, int(rad_t) + 3):
			for dx in range(-int(rad_t / cl) - 2, int(rad_t / cl) + 3):
				var ddx := float(dx) * cl
				var dist := sqrt(ddx * ddx + float(dy) * float(dy))
				if dist > rad_t:
					continue
				var ang := atan2(float(dy), ddx)
				var fing := pow(0.5 + 0.5 * cos(3.0 * (ang - base)), 1.5) * (0.6 + 0.4 * cos(9.0 * (ang - base) + 1.3))
				var reach := rad_t * (0.30 + 0.70 * clampf(fing, 0.0, 1.0))
				if dist > reach:
					continue
				var px := (x0 + dx + W) % W
				var py := clampi(y0 + dy, 0, H - 1)
				var i := py * W + px
				if h[i] > Geom.SEA - 0.05:
					h[i] = maxf(h[i], Geom.SEA + 0.003 * (1.0 - dist / reach) + 0.0005)
	print("deltas made ", made)

## A hypsometric map and four globes of the geography, for comparing seeds at thumbnail size.
func _preview(h: PackedFloat32Array, wet: PackedByteArray, path: String) -> void:
	var mw := 800
	var mh := 400
	var gs := 200
	var sheet := Image.create(mw, mh + gs, false, Image.FORMAT_RGB8)
	var col := func(x: int, y: int) -> Color:
		var i: int = y * W + x
		var e: float = h[i] - Geom.SEA
		var lat: float = absf((0.5 - (float(y) + 0.5) / float(H)) * 180.0)
		if e <= 0.0:
			return Color(0.45, 0.80, 0.82).lerp(Color(0.04, 0.12, 0.30), clampf(-e / 0.03, 0.0, 1.0))
		var wt: float = float(wet[i]) / 255.0
		var c := Color(0.62, 0.52, 0.30).lerp(Color(0.16, 0.42, 0.14), clampf(wt * 1.6, 0.0, 1.0))
		c = c.lerp(Color(0.40, 0.35, 0.32), clampf((e - 0.05) / 0.06, 0.0, 1.0))
		var lon_r: float = (float(x) + 0.5) / float(W) * TAU - PI
		var edge_off: float = 2.4 * sin(3.0 * lon_r + 1.3) + 1.4 * sin(7.0 * lon_r + 4.1) + 6.0 * (_vn(float(x) / 64.0, float(y) / 128.0) - 0.5) * 2.0   # a stand-in for the planet shader's wandering ice edge (round 6; the shader reads the detail tile)
		if lat + edge_off > 66.0 or e > 0.17:
			c = c.lerp(Color(0.95, 0.96, 0.98), 0.85)
		return c
	for y in mh:
		for x in mw:
			sheet.set_pixel(x, y, col.call(x * W / mw, y * H / mh))
	var tilt := deg_to_rad(18.0)
	for g in 4:
		var lon0 := float(g) * 90.0 + 20.0
		for y in gs:
			for x in gs:
				var px := (float(x) + 0.5) / float(gs) * 2.0 - 1.0
				var py := 1.0 - (float(y) + 0.5) / float(gs) * 2.0
				var r2 := px * px + py * py
				if r2 >= 0.98:
					sheet.set_pixel(g * gs + x, mh + y, Color(0.02, 0.02, 0.03))
					continue
				var pz := sqrt(1.0 - r2)
				# tilt about X, then turn about Y
				var y1 := py * cos(tilt) + pz * sin(tilt)
				var z1 := -py * sin(tilt) + pz * cos(tilt)
				var lon := deg_to_rad(lon0) + atan2(px, z1)
				var lat := asin(clampf(y1, -1.0, 1.0))
				var tx := int(fposmod((lon / TAU + 0.5) * W, W))
				var ty := clampi(int((0.5 - lat / PI) * H), 0, H - 1)
				var c: Color = col.call(tx, ty)
				sheet.set_pixel(g * gs + x, mh + y, c * (0.55 + 0.45 * pz))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	sheet.save_jpg(path, 0.9)
	print("preview ", path)

## Round 6 (A116): the home bay is an open, broken bay, not a round basin. Real basis: drowned-valley (ria) and fjord coasts, e.g. the Bay of Fundy and Cook Inlet:
## a basin of irregular outline (two lobes and headlands) with a wide, funnel-shaped mouth to the sea on the east, narrow side inlets cut into the western land,
## and an irregular scatter of islets of unequal size, some at the mouth. Same centre as before (the largest islet is still home), so the screen position is unchanged.
func _vh(ix: int, iy: int) -> float:
	var n := (ix * 73856093) ^ (iy * 19349663) ^ 0x2545F49
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFFFF) / 16777215.0

func _vn(x: float, y: float) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - float(ix)
	var fy := y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(_vh(ix, iy), _vh(ix + 1, iy), fx), lerpf(_vh(ix, iy + 1), _vh(ix + 1, iy + 1), fx), fy)

## Distance (degrees) from p to the segment a-b.
func _seg(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.dot(ab), 1e-6), 0.0, 1.0)
	return Vector2((p - (a + ab * t)).length(), t)

## Signed water field of the bay at local tangent coordinates (x east, y north, degrees): positive inside the water.
func _bay_field(x: float, y: float) -> float:
	var p := Vector2(x, y)
	var th := atan2(y - 0.1, x + 0.3)
	var rb := 3.0 + 0.95 * cos(2.0 * (th - 0.7)) + 0.55 * cos(3.0 * th + 1.1)
	var s := rb - (p - Vector2(-0.3, 0.1)).length()
	# the mouth: a funnel to the east, wide and bent to the south-east, widening from 2.3 to 6 degrees across
	if x > -0.5:
		var xc := clampf(x, 0.0, 16.0)
		var yc := -0.40 * xc + 0.5 * sin(xc * 0.5) + 2.6 * (_vn(xc * 0.55 + 9.0, 4.2) - 0.5)
		var hw := (2.3 + 0.26 * xc) * (0.72 + 0.56 * _vn(xc * 0.62 + 3.0, 1.7))
		s = maxf(s, hw - absf(y - yc) - 9.0 * smoothstep(13.5, 17.0, x) - maxf(0.0, -x) * 2.0)
	# side inlets: narrow, sinuous, cut into the land on the west, north and south
	var inl := [[Vector2(-2.4, 1.6), Vector2(-5.3, 3.6), 0.34], [Vector2(-2.9, -0.7), Vector2(-6.6, -1.2), 0.42], [Vector2(-1.2, -2.6), Vector2(-3.0, -5.6), 0.30], [Vector2(-0.5, 2.7), Vector2(0.8, 5.4), 0.28]]
	for k in inl.size():
		var ia: Vector2 = inl[k][0]
		var ib: Vector2 = inl[k][1]
		var wob := Vector2(-(ib - ia).y, (ib - ia).x).normalized()
		var q := p + wob * 0.45 * sin(p.length() * 2.1 + float(k) * 1.7)
		var sd := _seg(q, ia, ib)
		var hwid: float = inl[k][2] * (1.0 - 0.55 * sd.y) + 0.12
		s = maxf(s, hwid - sd.x)
	# a ragged outline at three scales
	s += 0.55 * (_vn(x * 1.1 + 7.0, y * 1.1 + 3.0) - 0.5) + 0.34 * (_vn(x * 2.7 + 1.0, y * 2.7 + 9.0) - 0.5) + 0.16 * (_vn(x * 6.3 + 5.0, y * 6.3 + 2.0) - 0.5)
	return s

func _carve_home(h: PackedFloat32Array) -> void:
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	var isl := [[0.0, 0.0, 0.60], [2.3, 1.4, 0.34], [4.0, -1.6, 0.28], [5.5, 0.7, 0.22], [-1.9, -1.7, 0.26], [1.0, -2.4, 0.20], [1.55, -2.9, 0.15], [-1.3, 2.2, 0.22], [3.1, 0.2, 0.14], [-3.2, 0.6, 0.18]]
	var cl := cos(deg_to_rad(Geom.HOME_LAT))
	var lat_span := 17.0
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
			var lx := rad_to_deg(asin(clampf(dr.dot(east), -1.0, 1.0)))
			var ly := rad_to_deg(asin(clampf(dr.dot(north), -1.0, 1.0)))
			var i := y * W + x
			var sf := _bay_field(lx, ly)
			if sf > -0.3:
				var t := smoothstep(-0.12, 0.2, sf)
				var target := Geom.SEA - 0.012 - 0.014 * clampf(sf / 3.0, 0.0, 1.0)
				h[i] = lerpf(h[i], minf(h[i], target), t)
			for q in isl:
				var ddx: float = lx - float(q[0])
				var ddy: float = ly - float(q[1])
				var di := sqrt(ddx * ddx + ddy * ddy)
				var sg: float = float(q[2]) * 0.6
				if di > sg * 6.0:
					continue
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
	# round 3: rivers all round the world (the planet turns), 22 more sources over the whole globe
	tries = 0
	while sources.size() < 28 and tries < 60000:
		tries += 1
		var dv2 := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(dv2.y) > 0.92:
			continue
		var lon2 := rad_to_deg(atan2(dv2.x, dv2.z))
		var lat2 := rad_to_deg(asin(dv2.y))
		var x2 := int(fposmod((lon2 + 180.0) / 360.0 * W, W))
		var y2 := clampi(int((90.0 - lat2) / 180.0 * H), 1, H - 2)
		var i2 := y2 * W + x2
		if h[i2] < Geom.SEA + 0.10 or usea[i2] < 30.0:
			continue
		var ok2 := true
		for s in sources:
			if rad_to_deg(acos(clampf(dv2.dot(s[2]), -1.0, 1.0))) < 10.0:
				ok2 = false
		if ok2:
			sources.append([x2, y2, dv2])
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

# ---------------------------------------------------------------- clouds (round 4)
## RGB, 2048x1024. Weather, not strokes (round 3 combed): R low deck (ITCZ band, storm tracks at 40-60 degrees) with six real spiral cyclones
## (explicit logarithmic arms, a clear eye, broken edges), G cumulus fields in the trade-wind belts plus thin isotropic veils, B faint high cirrus.
## No anisotropic stretch anywhere, so nothing is combed. Clear subtropics. Seamless: everything is 3D noise on the sphere.
func _bake_cloud() -> void:
	var cyc := PackedVector4Array()
	var cs := PackedFloat32Array()
	var rg := RandomNumberGenerator.new()
	rg.seed = SEED + 77
	var placed: Array = []
	var tries := 0
	while placed.size() < 6 and tries < 4000:
		tries += 1
		var tropical := placed.size() >= 4
		var lat := rg.randf_range(14.0, 22.0) if tropical else rg.randf_range(34.0, 60.0)
		if rg.randf() < 0.5:
			lat = -lat
		var lon := rg.randf_range(-180.0, 180.0)
		var c := Geom.dir_of(lat, lon)
		var ok := _ang(Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON), c) > 40.0
		for q in placed:
			if _ang(q, c) < 50.0:
				ok = false
		if not ok:
			continue
		placed.append(c)
		var rad := deg_to_rad(rg.randf_range(6.0, 8.0) if tropical else rg.randf_range(10.0, 15.0))
		cyc.append(Vector4(c.x, c.y, c.z, rad))
		cs.append((1.0 if lat > 0.0 else -1.0) * rg.randf_range(1.2, 1.8))
	while cyc.size() < 6:
		cyc.append(Vector4(0, 1, 0, 0.001))
		cs.append(0.0)
	var geo_t := ImageTexture.create_from_image(_load_geo())
	var code := _shader("""
	vec3 w = dirof(UV);
	float lat = asin(w.y);
	float la = abs(lat);
	float onland = ss(-.8, .8, (texture(geo, UV).b - .5) * 64.);   // clouds gather over land a little more than over the open sea
	// cyclones: twist the sampling position about each centre so the field winds, plus explicit spiral arms and a clear eye
	vec3 p = w;
	float arms = 0.;
	float eye = 1.;
	for (int i = 0; i < 6; i++) {
		vec3 c = cyc[i].xyz;
		float d = acos(clamp(dot(p, c), -1., 1.));
		float tw = cs[i] * exp(-pow(d / cyc[i].w, 2.) * 0.9);
		vec3 pc = c * dot(p, c);
		vec3 pp = p - pc;
		p = pc + pp * cos(tw) + cross(c, pp) * sin(tw);
		vec3 t1 = normalize(abs(c.y) > .95 ? cross(c, vec3(1., 0., 0.)) : cross(c, vec3(0., 1., 0.)));
		vec3 t2 = cross(c, t1);
		float ang = atan(dot(w, t2), dot(w, t1)) * sign(cs[i]);
		float dn = max(d / cyc[i].w, .02);
		float ph = ang * 2. - 2.6 * log(dn + .25);
		float arm = pow(.5 + .5 * cos(ph), 1.3) * .85;
		float env = exp(-pow(dn / 2.0, 2.));
		arms = max(arms, arm * env * (1. - exp(-dn * dn * 9.)));
		eye *= 1. - .85 * exp(-dn * dn * 22.);
	}
	// bands by latitude: wet ITCZ, dry subtropics (about 25 degrees), storm tracks near 50, thin polar cover
	float itcz = exp(-pow((lat - .03) / .13, 2.));
	float track = exp(-pow((la - .90) / .30, 2.));
	float dry = exp(-pow((la - .45) / .17, 2.));
	float band = clamp(.26 + .50 * itcz + .62 * track - .45 * dry, 0., 1.);
	vec3 q = p * vec3(2.3, 2.5, 2.3);   // round 5: soft cores, nearly isotropic (a 9 % stretch only): round 2's 1.55 stretch combed
	vec3 wq = q + .55 * (vec3(no(q * 1.6 + 3.), no(q * 1.6 + 17.), no(q * 1.6 + 29.)) - .5);
	float base = fb(wq * 1.2 + 1.1);
	float fine = .50 * no(wq * 9. + 5.) + .30 * no(wq * 21. + 2.) + .20 * no(wq * 47. + 9.);
	float dens = base + .26 * (fine - .5) + .22 * arms + .12 * onland - .02;
	float thr = .560 - .27 * band;
	float deck = ss(thr, thr + .30, dens) * eye;   // round 5: a wide soft ramp, round 2's soft cores
	float thick = fb(wq * 2.3 + 4.) + .30 * (fine - .5);
	deck *= .55 + .45 * ss(.30, .70, thick);
	// thin veils: isotropic, wide, soft
	vec3 v = p * vec3(3., 3.2, 3.);
	vec3 wv = v + .8 * (vec3(no(v * .55 + 1.), no(v * .55 + 9.), no(v * .55 + 4.)) - .5);
	float vb = fb(wv + 2.7) + .14 * (fine - .5);
	float veil = ss(.38 - .06 * band, .66 - .06 * band, vb) * (.45 + .55 * band);
	// cumulus fields in the trade-wind belts, in patches, broken cells
	float belt = ss(.10, .22, la) * (1. - ss(.50, .62, la));
	float patch_ = ss(.42, .64, fb(w * 5. + 8.));
	float pop = clamp(pts(w * 15., .60, 8.) + .8 * pts(w * 29., .52, 9.) + .5 * pts(w * 53., .45, 9.), 0., 1.) * belt * patch_;
	pop = ss(.12, .75, pop) * .9;
	float low_cov = max(deck, .0);
	float g = clamp(max(veil * .95, pop) * (1. - .6 * deck), 0., 1.);
	// cirrus: faint, isotropic, jet-belt weighted
	float jet = clamp(.30 + .70 * exp(-pow((la - .75) / .35, 2.)) + .5 * itcz, 0., 1.);
	float ci = fb(w * 3.4 + vec3(3., 7., 1.)) + .12 * (fine - .5);
	float cir = ss(.52 - .10 * jet, .80 - .10 * jet, ci) * jet * .8;
	COLOR = vec4(low_cov, g, clamp(cir, 0., 1.), 1.);
	""", "uniform vec4 cyc[6];\nuniform float cs[6];\nuniform sampler2D geo : filter_linear;\n")
	var img := await _render(code, Vector2i(W, H), {"cyc": cyc, "cs": cs, "geo": geo_t})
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

## R clearings, G built ground, B coarse lava mask (the thin cracks are the detail tile's ridges under it), A lava glow (wide, faint). 1024 x 512.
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
	float cover = (.6 + .6 * no(w * 8.)) * ss(.25, .40, f3(w * 5. + 2.)) * lm;
	float mask = clamp(cover * (.35 + .9 * max(pow(cr, 5.), .8 * pow(cr2, 6.))), 0., 1.);
	float glow = max(max(pow(cr, 9.), .7 * pow(cr2, 12.)), .0) * cover;
	COLOR = vec4(clr, blt, mask, clamp(glow, 0., 1.));
	""", "uniform sampler2D geo : filter_linear;\nconst float CLEAR_LO = .33;\nconst float BUILT_LO = .50;\n")
	var img := await _render(code, Vector2i(W / 2, H / 2), {"geo": geo})
	_save(img, "planet_cover.png")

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

## Places a settlement: `kind` 0 city, 1 town, 2 village. Returns the direction or Vector3.ZERO.
func _pick_site(gd: PackedByteArray, placed: Array, min_sep: float, coast_max: float, alt_max: float) -> Vector3:
	for _t in 6000:
		var dv := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(dv.y) > 0.90:
			continue
		var cr := _cdrd(gd, dv)
		if cr.x < 2.5 or _alt_of(gd, dv) > alt_max:
			continue
		if not (cr.x < coast_max or cr.y < 3.0):
			continue
		var ok := true
		for q in placed:
			if _ang(q, dv) < min_sep:
				ok = false
				break
		if ok:
			return dv
	return Vector3.ZERO

func _bake_lights() -> void:
	var geoimg := _load_geo()
	var gd := geoimg.get_data()
	var hd := Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	rng.seed = SEED + 5
	# ---- fires (Band): all round the world, along coasts and rivers, irregular sizes, some close pairs. The first is at home.
	var fires: Array = [hd]
	var fsz: Array = [Vector2(0.58, 1.0)]
	var guard := 0
	while fires.size() < 70 and guard < 400:
		guard += 1
		var dv := _pick_site(gd, fires, 5.2, 12.0, 0.62)
		if dv == Vector3.ZERO:
			break
		fires.append(dv)
		var sg := exp(rng.randf_range(log(0.34), log(0.82)))
		fsz.append(Vector2(sg, lerpf(0.65, 1.0, (sg - 0.34) / 0.48)))
		if rng.randf() < 0.25 and fires.size() < 96:
			for _t in 400:
				var c := _rand_near(dv, 3.0)
				if _ang(dv, c) > 1.5 and _cdrd(gd, c).x > 0.5:
					fires.append(c)
					fsz.append(Vector2(0.34, 0.7))
					break
	print("fires placed ", fires.size())
	# ---- settlements: cities, towns, villages on coasts and rivers
	var sites: Array = [hd]
	var s_sig: Array = [1.7]
	var s_amp: Array = [1.0]
	var s_kind: Array = [1]
	for cls in [[0, 14, 15.0, 30.0, 2.6, 4.4, 0.9, 1.0], [1, 46, 6.8, 16.0, 1.4, 2.6, 0.65, 0.9], [2, 62, 3.6, 12.0, 0.7, 1.3, 0.5, 0.7]]:
		var made := 0
		var tries := 0
		while made < int(cls[1]) and tries < 400:
			tries += 1
			var dv := _pick_site(gd, sites, float(cls[2]), float(cls[3]), 0.60)
			if dv == Vector3.ZERO:
				break
			sites.append(dv)
			s_sig.append(exp(rng.randf_range(log(float(cls[4])), log(float(cls[5])))))
			s_amp.append(rng.randf_range(float(cls[6]), float(cls[7])))
			s_kind.append(int(cls[0]))
			made += 1
	var n := sites.size()
	print("settlements placed ", n)
	# ---- trunk network: least-cost routes over the terrain between the big places, then thinner links
	var roads = load("res://game/planet/bake_roads.gd").new()
	roads.setup(gd)
	var raster := PackedFloat32Array()
	raster.resize(W * H)
	var big: Array = []
	for i in n:
		if s_kind[i] <= 1:
			big.append(i)
	var in_tree: Array = [big[0]]
	var linked := {}
	var n_main := 0
	var n_mid := 0
	var n_thin := 0
	while in_tree.size() < big.size():
		var best := 1e9
		var bi := -1
		var bj := -1
		for i in in_tree:
			for j in big:
				if j in in_tree:
					continue
				var d := _ang(sites[i], sites[j]) / minf(s_amp[i] * 0.5 + 0.5, s_amp[j] * 0.5 + 0.5)
				if d < best:
					best = d
					bi = i
					bj = j
		if bi < 0 or best > 70.0:
			# the rest cannot be reached over land from the tree: start another tree from the first unreached big place
			var rest: Array = []
			for j in big:
				if not (j in in_tree):
					rest.append(j)
			if rest.is_empty():
				break
			in_tree.append(rest[0])
			continue
		in_tree.append(bj)
		var path: PackedVector2Array = roads.route(sites[bi], sites[bj])
		var gcd := _ang(sites[bi], sites[bj])
		if path.is_empty() or roads.length_deg(path) > 2.0 * gcd + 4.0:
			continue
		var imp := minf(s_amp[bi], s_amp[bj])
		var major: bool = s_kind[bi] == 0 or s_kind[bj] == 0
		roads.draw(raster, path, 1.15 if major else 0.85, 1.0 if major else 0.8)
		linked[Vector2i(mini(bi, bj), maxi(bi, bj))] = true
		n_main += 1
	# mid links: each city to its two nearest other big places not yet linked
	for i in big:
		if s_kind[i] != 0:
			continue
		var cand: Array = []
		for j in big:
			if j != i and not linked.has(Vector2i(mini(i, j), maxi(i, j))):
				cand.append([_ang(sites[i], sites[j]), j])
		cand.sort_custom(func(p, q): return p[0] < q[0])
		for k in mini(2, cand.size()):
			var j: int = cand[k][1]
			if cand[k][0] > 32.0:
				continue
			var path: PackedVector2Array = roads.route(sites[i], sites[j])
			if path.is_empty() or roads.length_deg(path) > 1.8 * cand[k][0] + 3.0:
				continue
			roads.draw(raster, path, 0.70, 0.62)
			linked[Vector2i(mini(i, j), maxi(i, j))] = true
			n_mid += 1
	# thin links: villages to the nearest town or city
	for i in n:
		if s_kind[i] != 2:
			continue
		var bestd := 1e9
		var bj2 := -1
		for j in big:
			var d := _ang(sites[i], sites[j])
			if d < bestd:
				bestd = d
				bj2 = j
		if bj2 < 0 or bestd > 14.0:
			continue
		var path: PackedVector2Array = roads.route(sites[i], sites[bj2])
		if path.is_empty() or roads.length_deg(path) > 1.8 * bestd + 2.0:
			continue
		roads.draw(raster, path, 0.52, 0.45)
		n_thin += 1
	print("routes: main ", n_main, " mid ", n_mid, " thin ", n_thin)
	var rdata := PackedByteArray()
	rdata.resize(W * H)
	for i in W * H:
		rdata[i] = int(clampf(raster[i], 0.0, 1.0) * 255.0 + 0.5)
	var road_img := Image.create_from_data(W, H, false, Image.FORMAT_L8, rdata)
	var fire_arr := PackedVector4Array()
	var famp := PackedFloat32Array()
	for i in 128:
		if i < fires.size():
			fire_arr.append(Vector4(fires[i].x, fires[i].y, fires[i].z, fsz[i].x))
			famp.append(fsz[i].y)
		else:
			fire_arr.append(Vector4(0, -1, 0, 0.1))
			famp.append(0.0)
	var town_arr := PackedVector4Array()
	var tamp_arr := PackedFloat32Array()
	var tbig := PackedFloat32Array()
	for i in 128:
		if i < n:
			town_arr.append(Vector4(sites[i].x, sites[i].y, sites[i].z, deg_to_rad(s_sig[i])))
			tamp_arr.append(s_amp[i])
			tbig.append(1.0 if s_kind[i] == 0 else 0.0)
		else:
			town_arr.append(Vector4(0, -1, 0, 0.001))
			tamp_arr.append(0.0)
			tbig.append(0.0)
	var code := _shader("""
	vec3 w = dirof(UV);
	vec4 g = texture(geo, UV);
	float alt = clamp((g.r - .5) / .22, 0., 1.);
	float cd = (g.b - .5) * 64.;
	float rd = g.a * 8.;
	float lm = ss(-.8, .8, cd);
	// R: fires, gaussian core plus a faint skirt, each with its own size
	float rf = 0.;
	for (int i = 0; i < 128; i++) {
		float dd = dot(w, fire[i].xyz);
		if (dd < .985) { continue; }
		float a = degrees(acos(clamp(dd, -1., 1.)));
		float s = fire[i].w;
		rf += famp[i] * (exp(-a * a / (2. * s * s)) + .10 * exp(-a * a / (2. * 2.2 * s * 2.2 * s)));
	}
	// towns: clusters hug the shore and the rivers, dark land between; halos only at the big cities
	float cb = exp(-pow(max(cd, 0.) / COAST_W, 2.));
	float rb = exp(-rd * rd / 3.);
	float mask = max(cb, .9 * rb) * .92 + .08;
	float gt = 0., prox = 0., node = 0., prox2 = 0., halo = 0., halo2 = 0.;
	for (int i = 0; i < 128; i++) {
		vec4 c = town[i];
		float dd = dot(w, c.xyz);
		if (dd < .80) { continue; }
		float a = acos(clamp(dd, -1., 1.));
		float dg = degrees(a);
		float cs = degrees(c.w);
		gt += tamp[i] * exp(-pow(a / (c.w * 1.7), 2.));
		prox = max(prox, tamp[i] * exp(-pow(dg / (cs * 2.8), 2.)));
		prox2 = max(prox2, tamp[i] * exp(-pow(dg / (cs * 1.6), 2.)));
		node = max(node, tamp[i] * exp(-pow(dg / (.20 + .10 * cs), 2.)));   // round 6: a node is a point, not a disc
		halo += tbig[i] * tamp[i] * exp(-pow(dg / (cs * 1.5), 2.));
		halo2 += tamp[i] * (tbig[i] * .55 + .45) * exp(-pow(dg / (cs * 3.4), 2.));
	}
	float dens = gt * mask * (.65 + .7 * no(w * 22. + 3.));
	float d1 = pts(w * 34., clamp(dens * 6.0, 0., .92), 26.);   // round 6: the densest fields thinned (the probability of a light is capped, so a core is dotted, not solid)   // round 4: smaller points, no solid fill, so a town is a handful of lights and not a blob
	float d2 = pts(w * 70., clamp(dens * 4.0, 0., .72), 30.);
	float strings = exp(-rd * rd / 2.) * pts(w * 60., .55, 40.) * .9 * ss(.02, .15, prox);
	float green = clamp((d1 + .6 * d2) * ss(.03, .14, dens) + strings * .8, 0., 1.) * lm;
	// B: routed trunk lines, fine branches along coasts and valleys, bright nodes, sprawl
	float tr = texture(roads, UV).r;
	float br1 = pow(1. - abs(2. * no(w * 20. + 3.) - 1.), BR_N1);
	float br2 = pow(1. - abs(2. * no(w * 44. + 8.) - 1.), BR_N2);
	float cm = max(exp(-pow(max(cd, 0.) / BR_COAST, 2.)), exp(-rd * rd / 4.));
	float branch = (br1 + .7 * br2) * cm * ss(.03, .30, prox);
	float sprawl = ss(.34, .80, prox * (.7 + .6 * no(w * 9. + 5.))) * (1. - .6 * ss(.6, .95, alt)) * (.45 + .55 * max(cm, exp(-pow(max(cd, 0.) / 40., 2.))));
	float spg = .14 + 1.05 * clamp(pts(w * 60., .75, 12.) + .5 * pts(w * 120., .6, 14.), 0., 1.);
	float net = clamp(max(max(max(tr * (.75 + .25 * no(w * 50.)), BR_AMP * branch), node), SPR_AMP * sprawl * spg) * lm, 0., 1.);   // round 6: no halo disc round a city
	// A: space-age fill, dots of varying density, brighter near the towns; sparse cool points at sea
	float dens2 = clamp(1.0 * f3(w * 4. + 3.) - .52 + 1.7 * prox2, 0., 1.);
	float urban = ss(.30, .75, dens2);
	float dotsU = clamp(pts(w * 46., .55, 34.) + .7 * pts(w * 80., .40, 40.), 0., 1.);   // round 4: discrete city lights, dark countryside, no milky blanket
	float dotsR = clamp(pts(w * 46., .03, 34.) + .5 * pts(w * 80., .02, 40.), 0., 1.);
	float big = pts(w * 24., .55, 60.) * clamp(prox * 1.4, 0., 1.);
	float fill = (.0 + .90 * mix(dotsR, dotsU, urban * urban) + .60 * big + .10 * (branch + tr)+ .02 * halo + .012 * halo2) * lm * (1. - .35 * ss(.55, .95, alt));
	float sea = clamp(pts(w * 22., .14, 200.), 0., 1.) * (1. - lm);
	COLOR = sqrt(vec4(clamp(rf, 0., 1.), green, net, clamp(fill + sea, 0., 1.)));   // sqrt-coded: the tails keep their precision in 8 bits
	""", "uniform sampler2D geo : filter_linear;\nuniform sampler2D roads : filter_linear;\nuniform vec4 fire[128];\nuniform float famp[128];\nuniform vec4 town[128];\nuniform float tamp[128];\nuniform float tbig[128];\nconst float COAST_W = 12.;\nconst float BR_N1 = 26.;\nconst float BR_N2 = 22.;\nconst float BR_COAST = 14.;\nconst float BR_AMP = .32;\nconst float SPR_AMP = .30;\n")
	var img := await _render(code, Vector2i(W, H), {"geo": ImageTexture.create_from_image(geoimg), "roads": ImageTexture.create_from_image(road_img), "fire": fire_arr, "famp": famp, "town": town_arr, "tamp": tamp_arr, "tbig": tbig})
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

