extends Node3D
## WL-B1: two exact Star massif crops, visual-only. Controls inherited from the forest lab.
## BL_PRESET=1..6, FR_TIER=light|rtx, FR_VEG=0 disables scatter, BL_SIM=1 unrefined reference.
var PRESETS := {
    1: {"name":"canyon floor eye 0.8 m", "crop":"canyon", "world":Vector2(-730,1120), "target":Vector2(-738,990), "eye":.8, "pitch":5.0, "walk":true},
    2: {"name":"canyon 30 m", "crop":"canyon", "world":Vector2(-730,1120), "target":Vector2(-738,990), "eye":30.0, "pitch":-12.0, "walk":false},
    3: {"name":"canyon rim", "crop":"canyon", "world":Vector2(-884,1080), "target":Vector2(-730,1120), "eye":2.0, "pitch":-30.0, "walk":false},
    4: {"name":"mesa cliff foot eye 0.8 m", "crop":"mesa", "world":Vector2(-1182,-873), "target":Vector2(-1450,-900), "eye":.8, "pitch":22.0, "walk":true},
    5: {"name":"mesa aerial 150 m above plateau", "crop":"mesa", "world":Vector2(-1300,-650), "target":Vector2(-1653.6,-873.6), "eye":150.0, "pitch":-22.0, "walk":false},
    6: {"name":"badlands and Split Spire", "crop":"canyon", "world":Vector2(-810,1400), "target":Vector2(-998.4,1435.2), "eye":8.0, "pitch":3.0, "walk":false},
    7: {"name":"canyon shape reference 150 m", "crop":"canyon", "world":Vector2(-730,1120), "target":Vector2(-876,1092), "eye":150.0, "pitch":-30.0, "walk":false},
}

var data: BLData
var cache := {}
var cam: Camera3D
var env_node: BLEnv
var terrain_node: BLTerrain
var veg: BLScatter
var yaw := 0.0
var pitch := 0.0
var walk := true
var eye_h := .8
var hud: Label
var tod := 16.8
var _fps_t := 0.0
var overlay: FROverlay
var current_crop := ""

func _ready() -> void:
 cam=Camera3D.new()
 cam.fov=75.0
 cam.near=.04
 cam.far=1800.0
 add_child(cam)
 cam.make_current()
 env_node=BLEnv.new()
 add_child(env_node)
 var tier := OS.get_environment("FR_TIER")
 env_node.build(tier if tier!="" else "rtx")
 env_node.apply_camera_attributes(cam)
 var layer := CanvasLayer.new()
 hud=Label.new()
 hud.position=Vector2(12,10)
 hud.add_theme_color_override("font_shadow_color",Color.BLACK)
 hud.add_theme_constant_override("shadow_offset_x",1)
 hud.add_theme_constant_override("shadow_offset_y",1)
 layer.add_child(hud)
 add_child(layer)
 overlay=FROverlay.new()
 overlay.scene_stats=func() -> String: return "%s world origin %s | loaded scatter %s" % [current_crop,data.origin,veg.stats if veg else {}]
 add_child(overlay)
 var preset := int(OS.get_environment("BL_PRESET"))
 goto_preset(preset if preset in PRESETS else 1)
 if DisplayServer.get_name()!="headless":
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func goto_preset(n: int) -> void:
 var s: Dictionary=PRESETS[n]
 if current_crop!=s["crop"]:
  if terrain_node:
   remove_child(terrain_node)
   terrain_node.queue_free()
  if veg:
   remove_child(veg)
   veg.queue_free()
   veg=null
  current_crop=s["crop"]
  if not cache.has(current_crop):
   var d := BLData.new()
   if not d.load_crop(current_crop): return
   if OS.get_environment("BL_SIM")=="1":
    d.heights=d.sim
    d._hb=d.sim.to_byte_array()
   cache[current_crop]=d
  data=cache[current_crop]
  terrain_node=BLTerrain.new()
  add_child(terrain_node)
  terrain_node.build(data,cam)
  _landmark()
 var xz := data.local(s["world"])
 var target: Vector2=s["target"]-s["world"]
 walk=s["walk"]
 eye_h=s["eye"]
 yaw=atan2(-target.x,-target.y)
 pitch=deg_to_rad(s["pitch"])
 cam.position=Vector3(xz.x,data.h(xz.x,xz.y)+eye_h,xz.y)
 if n == 5:
  var top := data.local(s["target"])
  cam.position.y = data.h(top.x,top.y)+150.0
 _apply_look()
 if not veg and OS.get_environment("FR_VEG")!="0":
  veg=BLScatter.new()
  add_child(veg)
  veg.build(data,cam)
 print("BL preset %d %s | world %s height %.3f" % [n,s["name"],s["world"],cam.position.y])

func _landmark() -> void:
    if current_crop != "canyon": return
    # The frozen descriptor has a named mark, not terrain geometry. Lab-only proxy;
    # dimensions are WL-B1 starting values, not a new authoritative world feature.
    var mark := data.local(Vector2(-640,920)*1.56)
    var mat := ShaderMaterial.new()
    mat.shader=load("res://shaders/bl_block.gdshader")
    mat.set_shader_parameter("rock_tex",load("res://assets/biome/strata_ah.webp"))
    mat.set_shader_parameter("world_origin",data.origin)
    mat.set_shader_parameter("fade_start",1400.0)
    mat.set_shader_parameter("fade_end",1600.0)
    for spec in [Vector3(-6,37,6),Vector3(5,30,4.7)]:
        var mesh := CylinderMesh.new()
        mesh.top_radius=spec.z*.55
        mesh.bottom_radius=spec.z
        mesh.height=spec.y
        mesh.radial_segments=7
        mesh.rings=5
        var mi := MeshInstance3D.new()
        mi.mesh=mesh
        mi.material_override=mat
        mi.position=Vector3(mark.x+spec.x,data.h(mark.x+spec.x,mark.y)+spec.y*.5-1.5,mark.y)
        terrain_node.add_child(mi)

func _apply_look() -> void:
    cam.rotation = Vector3(pitch, yaw, 0.0)

func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        yaw -= ev.relative.x * 0.0025
        pitch = clampf(pitch - ev.relative.y * 0.0025, -1.5, 1.5)
        _apply_look()
    elif ev is InputEventKey and ev.pressed and not ev.echo:
        match ev.keycode:
            KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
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
    cam.position.x = clampf(cam.position.x, -505.0, 505.0)
    cam.position.z = clampf(cam.position.z, -505.0, 505.0)
    var gh := data.h(cam.position.x, cam.position.z)
    if walk:
        cam.position.y = lerpf(cam.position.y, gh + eye_h, clampf(dt * 12.0, 0.0, 1.0))
    else:
        cam.position.y = maxf(cam.position.y, gh + 1.0)
    _fps_t += dt
    if _fps_t > 0.4 and hud:
        _fps_t = 0.0
        hud.text = "%d fps  %s   pos %.0f %.0f %.0f   [1-6 presets  F3 stats  F walk/fly  Shift fast  G vegetation  T time  Esc mouse]" % [Engine.get_frames_per_second(), "walk" if walk else "fly", cam.position.x, cam.position.y, cam.position.z]
