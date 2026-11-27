extends Node3D
## Forest real lab, playable: WASD + mouse, Shift fast, F walk/fly, 1-4 presets (meadow eye 0.8 m, meadow 3 m, forest edge, aerial 150 m),
## Q/E down/up in fly mode, Esc frees the mouse, G toggles vegetation, T cycles the time of day.
## Env: FR_TIER=light (no SDFGI/volumetric fog/SSIL), FR_VEG=0 (terrain only), FR_PRESET=n (start preset).

var PRESETS := {
	1: {"name": "meadow eye 0.8 m", "xz": Vector2(-8, 52), "eye": 0.8, "yaw": -65.0, "pitch": 2.0, "walk": true},
	2: {"name": "meadow 3 m", "xz": Vector2(-30, 40), "eye": 3.0, "yaw": -40.0, "pitch": -4.0, "walk": true},
	3: {"name": "forest edge", "xz": Vector2(150, 95), "eye": 1.7, "yaw": -95.0, "pitch": 3.0, "walk": true},
	4: {"name": "aerial 150 m", "xz": Vector2(40, -240), "eye": 150.0, "yaw": 160.0, "pitch": -16.0, "walk": false},
	# 5-8 are placed from the data at start (see _resolve_presets): stream bank, pond shore, forest floor, stream from 30 m
	5: {"name": "stream bank eye 0.8 m", "xz": Vector2.ZERO, "eye": 0.8, "yaw": 0.0, "pitch": -4.0, "walk": true},
	6: {"name": "pond eye 0.8 m", "xz": Vector2.ZERO, "eye": 0.8, "yaw": 0.0, "pitch": -3.0, "walk": true},
	7: {"name": "forest floor eye 0.8 m", "xz": Vector2.ZERO, "eye": 0.8, "yaw": 0.0, "pitch": -2.0, "walk": true},
	8: {"name": "stream from 30 m", "xz": Vector2.ZERO, "eye": 30.0, "yaw": 0.0, "pitch": -30.0, "walk": false},
}

var data: FRData
var cam: Camera3D
var env_node: FREnv
var terrain_node: FRTerrain
var veg: FRVeg
var yaw := 0.0
var pitch := 0.0
var walk := true
var eye_h := 1.7
var hud: Label
var tod := 15.3
var _fps_t := 0.0
var overlay: FROverlay

func _ready() -> void:
	data = FRData.new()
	if not data.load_all():
		return
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 12000.0
	add_child(cam)
	cam.make_current()
	env_node = FREnv.new()
	env_node.name = "Env"
	add_child(env_node)
	env_node.build(OS.get_environment("FR_TIER") if OS.get_environment("FR_TIER") != "" else "rtx")
	env_node.apply_camera_attributes(cam)
	terrain_node = FRTerrain.new()
	terrain_node.name = "Terrain"
	add_child(terrain_node)
	terrain_node.build(data, cam)
	if OS.get_environment("FR_VEG") != "0":
		veg = _create_veg()
		veg.name = "Vegetation"
		add_child(veg)
		veg.build(data, cam)
	var layer := CanvasLayer.new()
	hud = Label.new()
	hud.position = Vector2(12, 10)
	hud.add_theme_color_override("font_color", Color(1, 1, 1))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hud.add_theme_constant_override("shadow_offset_x", 1)
	hud.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(hud)
	add_child(layer)
	overlay = FROverlay.new()
	overlay.name = "Overlay"
	overlay.scene_stats = func() -> String:
		var w: Dictionary = terrain_node.water.stats if terrain_node and terrain_node.water else {}
		var v: Dictionary = veg.stats if veg else {}
		return "loaded instances %s   water %s" % [v, w]
	add_child(overlay)
	_resolve_presets()
	var p := 1
	if OS.get_environment("FR_PRESET") != "":
		p = int(OS.get_environment("FR_PRESET"))
	goto_preset(p)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## stream sample whose z is nearest to `z` (in the clearing the stream runs roughly along +z)
func _stream_at_z(z: float) -> int:
	var best := 0
	var bd := 1e9
	for i in data.stream.size():
		var d := absf(data.stream[i].y - z)
		if d < bd:
			bd = d
			best = i
	return best

static func _yaw_to(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return atan2(-d.x, -d.y)

## Presets 5-8 sit on the data: stream bank (clearing, 4.5 m off the water), pond shore, a forest-floor spot under canopy, the stream from 30 m up.
func _resolve_presets() -> void:
	var i := _stream_at_z(8.0)
	var s := data.stream[i]
	var a := data.stream[i - 1]
	var b := data.stream[i + 1]
	var t := Vector2(b.x - a.x, b.y - a.y).normalized()
	var n := Vector2(-t.y, t.x)
	var cam5 := Vector2(s.x, s.y) + n * 4.5
	PRESETS[5]["xz"] = cam5
	PRESETS[5]["yaw"] = rad_to_deg(_yaw_to(cam5, Vector2(s.x, s.y) + t * 3.0))
	# pond: stand on the shore at the side of the long axis, look across it; the axis direction is the stream tangent at the pond
	var pc := Vector2(data.pond.x, data.pond.y)
	var pi := _stream_at_z(pc.y)
	var pa := data.stream[maxi(pi - 1, 0)]
	var pb := data.stream[mini(pi + 1, data.stream.size() - 1)]
	var pt := Vector2(pb.x - pa.x, pb.y - pa.y).normalized()
	var pn := Vector2(-pt.y, pt.x)
	var cam6 := pc + pn * 13.5 - pt * 4.0
	# walk inwards until we are just outside the water
	for k in 40:
		if not data.is_water(cam6.x, cam6.y):
			break
		cam6 += pn * 0.5
	var shore_step := 0
	while not data.is_water(cam6.x, cam6.y) and shore_step < 40:
		cam6 -= pn * 0.5
		shore_step += 1
	cam6 += pn * 1.0
	PRESETS[6]["xz"] = cam6
	PRESETS[6]["yaw"] = rad_to_deg(_yaw_to(cam6, pc + pt * 2.0))
	# forest floor: first flat, dry, forest-covered spot scanning out from (210, 60) that is at least 3.5 m from every trunk, looking down the clearest line
	var best := Vector2(210, 60)
	var found := false
	for r in range(0, 160, 6):
		for ang in range(0, 360, 30):
			var q := Vector2(210, 60) + Vector2(cos(deg_to_rad(ang)), sin(deg_to_rad(ang))) * r
			if not found and data.meadow_w(q.x, q.y) < 0.02 and data.slope_deg(q.x, q.y) < 9.0 and data.stream_dist(q.x, q.y) > 25.0 and data.ctrl_base(q.x, q.y) == 1 and data.ctrl_overlay(q.x, q.y) != 2 and (veg == null or veg.nearest_tree(q.x, q.y) > 3.5):
				best = q
				found = true
	PRESETS[7]["xz"] = best
	var best_yaw := -95.0
	if veg != null:
		var best_score := -1.0
		for yd in range(0, 360, 30):
			var dv := Vector2(-sin(deg_to_rad(yd)), -cos(deg_to_rad(yd)))
			var sc := 0.0
			for dist in [3.0, 6.0, 9.0, 12.0]:
				var pp: Vector2 = best + dv * dist
				sc += minf(veg.nearest_tree(pp.x, pp.y), 6.0)
			if sc > best_score:
				best_score = sc
				best_yaw = yd
	PRESETS[7]["yaw"] = best_yaw
	var j := _stream_at_z(50.0)
	var sj := data.stream[j]
	var tj := Vector2(data.stream[j + 1].x - data.stream[j - 1].x, data.stream[j + 1].y - data.stream[j - 1].y).normalized()
	var nj := Vector2(-tj.y, tj.x)
	# the side with more meadow (clear view), 38 m off the water, 30 m up, looking at the stream and a little downstream
	var side := 1.0 if data.meadow_w(sj.x + nj.x * 38.0, sj.y + nj.y * 38.0) >= data.meadow_w(sj.x - nj.x * 38.0, sj.y - nj.y * 38.0) else -1.0
	var cam8 := Vector2(sj.x, sj.y) + nj * 38.0 * side
	PRESETS[8]["xz"] = cam8
	PRESETS[8]["yaw"] = rad_to_deg(_yaw_to(cam8, Vector2(sj.x, sj.y) + tj * 6.0))

func goto_preset(n: int) -> void:
	var s: Dictionary = PRESETS[n]
	var xz: Vector2 = s["xz"]
	walk = s["walk"]
	eye_h = s["eye"]
	yaw = deg_to_rad(s["yaw"])
	pitch = deg_to_rad(s["pitch"])
	cam.position = Vector3(xz.x, data.h(xz.x, xz.y) + eye_h, xz.y)
	_apply_look()

func _apply_look() -> void:
	cam.rotation = Vector3(pitch, yaw, 0.0)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= ev.relative.x * 0.0025
		pitch = clampf(pitch - ev.relative.y * 0.0025, -1.5, 1.5)
		_apply_look()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				goto_preset(ev.keycode - KEY_0)
			KEY_F3:
				overlay.toggle()
			KEY_F:
				walk = not walk
				if walk:
					eye_h = clampf(cam.position.y - data.h(cam.position.x, cam.position.z), 0.8, 3.0)
			KEY_G:
				if veg:
					veg.visible = not veg.visible
			KEY_T:
				tod = fmod(tod + 2.0, 24.0)
				env_node.set_time(tod)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif ev is InputEventMouseButton and ev.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(dt: float) -> void:
	var fast := Input.is_key_pressed(KEY_SHIFT)
	var speed := (60.0 if fast else 14.0) if not walk else (7.0 if fast else 2.6)
	var d := Vector3.ZERO
	var basis_yaw := Basis(Vector3.UP, yaw)
	var fwd := -cam.global_transform.basis.z if not walk else -basis_yaw.z
	var right := basis_yaw.x
	if Input.is_key_pressed(KEY_W): d += fwd
	if Input.is_key_pressed(KEY_S): d -= fwd
	if Input.is_key_pressed(KEY_D): d += right
	if Input.is_key_pressed(KEY_A): d -= right
	if not walk:
		if Input.is_key_pressed(KEY_E): d += Vector3.UP
		if Input.is_key_pressed(KEY_Q): d -= Vector3.UP
	if d.length() > 0.0:
		cam.position += d.normalized() * speed * dt
	cam.position.x = clampf(cam.position.x, -900.0, 900.0)
	cam.position.z = clampf(cam.position.z, -900.0, 900.0)
	var gh := data.h(cam.position.x, cam.position.z)
	if walk:
		cam.position.y = lerpf(cam.position.y, gh + eye_h, clampf(dt * 12.0, 0.0, 1.0))
	else:
		cam.position.y = maxf(cam.position.y, gh + 1.0)
	_fps_t += dt
	if _fps_t > 0.4 and hud:
		_fps_t = 0.0
		hud.text = "%d fps  %s   pos %.0f %.0f %.0f   [1-8 presets  F3 stats  F walk/fly  Shift fast  G vegetation  T time  Esc mouse]" % [Engine.get_frames_per_second(), "walk" if walk else "fly", cam.position.x, cam.position.y, cam.position.z]

func _create_veg() -> FRVeg:
	return FRVeg.new()
