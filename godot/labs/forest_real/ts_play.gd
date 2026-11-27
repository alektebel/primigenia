extends "res://fl_play.gd"
## WL-T1 lab entry. 9=reference eye, 0=reference aerial; Y=time, V=vegetation.
var tree_style := 1
var painted_grass := false
var _far_original := {}
var _far_painted: ShaderMaterial

func _create_veg() -> FRVeg:
	return TSVeg.new()

func _ready() -> void:
	super._ready()
	PRESETS[9] = {"name":"reference under pines", "xz":PRESETS[7]["xz"], "eye":0.8, "yaw":PRESETS[7]["yaw"], "pitch":8.0, "walk":true}
	PRESETS[10] = {"name":"reference valley forest", "xz":Vector2(220,110), "eye":65.0, "yaw":-95.0, "pitch":-24.0, "walk":false}
	_resolve_reference_eye()
	if OS.get_environment("TS_STYLE") != "": tree_style = clampi(int(OS.get_environment("TS_STYLE")),0,2)
	_far_painted = ShaderMaterial.new()
	_far_painted.shader = load("res://shaders/ts_farland.gdshader")
	for child in terrain_node.get_children():
		if child is MeshInstance3D and child.name.begins_with("FarRing"):
			_far_original[child] = child.material_override
	set_style(tree_style)
	var preset := int(OS.get_environment("FR_PRESET"))
	if OS.get_environment("TS_GRASS") == "B": set_painted_grass(true)
	if preset >= 9: goto_preset(preset)
	_label()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_T:
				set_style((tree_style + 1) % 3)
				_label()
				return
			KEY_G:
				set_painted_grass(not painted_grass)
				_label()
				return
			KEY_9: goto_preset(9); return
			KEY_0: goto_preset(10); return
			KEY_Y: tod = fmod(tod + 2.0,24.0); env_node.set_time(tod); return
			KEY_V:
				if veg: veg.visible = not veg.visible
				return
	super._unhandled_input(ev)

func _process(dt: float) -> void:
	super._process(dt)
	_label()

func _label() -> void:
	if hud:
		hud.text = "Trees %s • Grass %s   T trees  G grass  1–8 lab  9 under pines  0 valley  F3 stats\nWASD mouse  F walk/fly  Shift fast  Y time  V vegetation  Esc mouse" % [["A realistic","B painted","C natural painted"][tree_style],"B" if painted_grass else "A"]

func goto_preset(n: int) -> void:
	if PRESETS.has(n): super.goto_preset(n)

var _ground_shader: Shader

func set_painted_grass(value: bool) -> void:
	painted_grass = value
	if veg: veg.set_grass(value)
	_set_ground(value)

func _set_ground(value: bool) -> void:
	var mat: Terrain3DMaterial = terrain_node.terrain.material
	if value and _ground_shader == null: _ground_shader = load("res://shaders/ts_ground.gdshader")
	mat.shader_override = _ground_shader
	mat.shader_override_enabled = value

var _sky_saved := {}

## B and C: bright blue sky, soft white clouds, pale blue haze (the reel). A keeps the stormy lab sky.
func _set_sky(painted: bool) -> void:
	if env_node == null or env_node.sky3d == null: return
	var dome = env_node.sky3d.sky
	var props := {"cumulus_coverage": 0.32, "cumulus_absorption": 0.35, "cumulus_mie_intensity": 0.6, "cirrus_visible": false, "atm_day_tint": Color(0.55, 0.80, 1.0), "atm_mie": 0.05, "atm_turbidity": 0.001, "atm_sun_intensity": 14.0, "atm_horizon_light_tint": Color(0.7, 0.86, 1.0), "sun_disk_color": Color(1.0, 0.97, 0.85), "fog_density": 0.0007}
	for k in props:
		if not _sky_saved.has(k): _sky_saved[k] = dome.get(k)
		dome.set(k, props[k] if painted else _sky_saved[k])
	if _far_painted: _far_painted.set_shader_parameter("sky_haze", Vector3(0.62, 0.79, 0.93) if painted else Vector3(0.30, 0.53, 0.62))

func _resolve_reference_eye() -> void:
	if veg == null: return
	var center: Vector2 = PRESETS[7]["xz"]
	var pines: Array[Vector2] = []
	var broad: Array[Vector2] = []
	var cx := int(floor((center.x+512)/64))
	var cz := int(floor((center.y+512)/64))
	for z in range(maxi(cz-1,0),mini(cz+2,16)):
		for x in range(maxi(cx-1,0),mini(cx+2,16)):
			var chunk: Dictionary = veg._gen_tree_chunk(x,z)
			for k in 5:
				var buf: PackedFloat32Array = chunk["bufs"][k]
				for i in range(0,buf.size(),16):
					var pos := Vector2(buf[i+3],buf[i+11])
					if k < 3: pines.append(pos)
					else: broad.append(pos)
	var best := -1e9
	for z in range(-3,4):
		for x in range(-3,4):
			var q := center+Vector2(x,z)*6.0
			if data.meadow_w(q.x,q.y)>0.05 or data.slope_deg(q.x,q.y)>15 or data.is_water(q.x,q.y) or veg.nearest_tree(q.x,q.y)<3.5: continue
			var score := 0.0
			var target := q
			var nearest := 1e9
			for tree in pines:
				var d := q.distance_to(tree)
				if d < 24: score += 1.0
				if d > 6 and d < nearest:
					nearest = d
					target = tree
			for tree in broad:
				if q.distance_to(tree)<18: score -= 1.5
			if nearest > 18: continue
			if score > best:
				best = score
				PRESETS[9]["xz"] = q
				PRESETS[9]["yaw"] = rad_to_deg(_yaw_to(q,target))

func set_style(value: int) -> void:
	tree_style = clampi(value,0,2)
	if veg: veg.set_style(tree_style)
	_set_sky(tree_style > 0)
	if _far_painted:
		_far_painted.set_shader_parameter("natural",tree_style == 2)
		for ring in _far_original:
			ring.material_override = _far_original[ring] if tree_style == 0 else _far_painted
	_label()
