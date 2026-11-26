extends Node3D
## Forest real lab, playable: WASD + mouse, Shift fast, F walk/fly, 1-4 presets (meadow eye 0.8 m, meadow 3 m, forest edge, aerial 150 m),
## Q/E down/up in fly mode, Esc frees the mouse, G toggles vegetation, T cycles the time of day.
## Env: FR_TIER=light (no SDFGI/volumetric fog/SSIL), FR_VEG=0 (terrain only), FR_PRESET=n (start preset).

const PRESETS := {
	1: {"name": "meadow eye 0.8 m", "xz": Vector2(-8, 52), "eye": 0.8, "yaw": -65.0, "pitch": 2.0, "walk": true},
	2: {"name": "meadow 3 m", "xz": Vector2(-30, 40), "eye": 3.0, "yaw": -40.0, "pitch": -4.0, "walk": true},
	3: {"name": "forest edge", "xz": Vector2(150, 95), "eye": 1.7, "yaw": -95.0, "pitch": 3.0, "walk": true},
	4: {"name": "aerial 150 m", "xz": Vector2(40, -240), "eye": 150.0, "yaw": 160.0, "pitch": -16.0, "walk": false},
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
		veg = FRVeg.new()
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
	var p := 1
	if OS.get_environment("FR_PRESET") != "":
		p = int(OS.get_environment("FR_PRESET"))
	goto_preset(p)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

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
			KEY_1, KEY_2, KEY_3, KEY_4:
				goto_preset(ev.keycode - KEY_0)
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
		hud.text = "%d fps  %s   pos %.0f %.0f %.0f   [1-4 presets  F walk/fly  Shift fast  G vegetation  T time  Esc mouse]" % [Engine.get_frames_per_second(), "walk" if walk else "fly", cam.position.x, cam.position.y, cam.position.z]
