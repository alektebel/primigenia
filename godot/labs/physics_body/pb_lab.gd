extends Control
## Physics-body movement lab (A163). Left: today's rigid-root stand-in, right: the verlet physics body, same scripted sim
## target, same camera. Visual only.
##
## godot --path godot res://labs/physics_body/pb_lab.tscn -- [--body=worm|octopus|hexapod|biped|tripod] [--scene=walk|run|slope|rocks|turn|stop|hit|lunge] [--view=both|today|physics]
## Keys: 1-5 body, Left/Right scene, Tab view (both / today / physics), Space pause, R restart, + / - stiffness x, [ / ] damping x, Esc quit.
## Capture: add --seconds=N and run with --write-movie (the lab quits after N seconds).

const Body := preload("res://labs/physics_body/pb_body.gd")
const Target := preload("res://labs/physics_body/pb_target.gd")
const View := preload("res://labs/physics_body/pb_view.gd")
const BODIES_JSON := "res://labs/physics_body/bodies.json"
const ORDER := ["worm", "octopus", "hexapod", "biped", "tripod"]
const VIEWS := ["both", "today", "physics"]
const COLORS := {"today": Color(0.45, 0.62, 0.85), "physics": Color(0.92, 0.55, 0.25)}

var defs: Dictionary
var body_id := "worm"
var scene_id := "walk"
var view := "both"
var auto := true                  # false: a script (pb_shots.gd) advances the lab by hand
var paused := false
var seconds := -1.0
var tune_k := 1.0
var tune_zeta := 1.0
var tgt
var terr
var bodies := {}
var panels := {}
var views := {}
var cams := {}
var hud: Label
var tags := {}
var _acc := 0.0
var _hold := 0.0
var _terrain_mesh: ArrayMesh
var _built := false

func _ready() -> void:
	defs = JSON.parse_string(FileAccess.get_file_as_string(BODIES_JSON)).bodies
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--body="):
			body_id = a.substr(7)
		elif a.begins_with("--scene="):
			scene_id = a.substr(8)
		elif a.begins_with("--view="):
			view = a.substr(7)
		elif a.begins_with("--seconds="):
			seconds = a.substr(10).to_float()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 2)
	add_child(row)
	for mode in ["today", "physics"]:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sv := SubViewport.new()
		sv.own_world_3d = true
		sv.msaa_3d = Viewport.MSAA_DISABLED
		sv.size = Vector2i(640, 360)
		c.add_child(sv)
		row.add_child(c)
		panels[mode] = c
		var root := Node3D.new()
		sv.add_child(root)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.78, 0.84, 0.9)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.75, 0.78, 0.82)
		env.ambient_light_energy = 0.7
		we.environment = env
		root.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 35, 0)
		sun.light_energy = 1.1
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 30.0
		root.add_child(sun)
		var cam := Camera3D.new()
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = 60.0
		cam.far = 200.0
		root.add_child(cam)
		cams[mode] = cam
		views[mode] = root
		var tag := Label.new()
		tag.text = "TODAY (rigid root)" if mode == "today" else "PHYSICS (verlet chain)"
		tag.add_theme_font_size_override("font_size", 18)
		tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		tag.add_theme_constant_override("outline_size", 5)
		tag.position = Vector2(12, 8)
		c.add_child(tag)
		tags[mode] = tag
	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 14)
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hud.add_theme_constant_override("outline_size", 5)
	hud.position = Vector2(12, 0)
	hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(hud)
	_built = true
	set_case(body_id, scene_id)

func set_case(bid: String, sid: String) -> void:
	body_id = bid
	scene_id = sid
	var def: Dictionary = defs[bid]
	terr = Target.terrain_for(sid, float(def.unit))
	tgt = Target.new(sid, def, terr)
	_terrain_mesh = _build_terrain(def)
	for mode in ["today", "physics"]:
		for ch in views[mode].get_children():
			if ch.has_meta("pb"):
				ch.queue_free()
		var b = Body.new(def, mode, terr, tgt)
		b.tune_k = tune_k
		b.tune_zeta = tune_zeta
		bodies[mode] = b
		var v := View.new(b, COLORS[mode])
		v.set_meta("pb", true)
		views[mode].add_child(v)
		var ground := MeshInstance3D.new()
		ground.mesh = _terrain_mesh
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.roughness = 1.0
		ground.material_override = gm
		ground.set_meta("pb", true)
		views[mode].add_child(ground)
		views[mode].set_meta("v", v)
	_acc = 0.0
	_hold = 0.0
	apply_view()
	refresh()

func apply_view() -> void:
	panels.today.visible = view != "physics"
	panels.physics.visible = view != "today"

func advance(n: int) -> void:
	for i in n:
		for mode in bodies:
			bodies[mode].step()
	refresh()

func _process(delta: float) -> void:
	if not _built or not auto:
		return
	if not paused:
		_acc += minf(delta, 0.1)
		var guard := 0
		while _acc >= Target.DT and guard < 8:
			_acc -= Target.DT
			guard += 1
			if bodies.physics.step_i >= tgt.n:
				_hold += Target.DT
				if _hold > 1.0 and seconds < 0.0:
					set_case(body_id, scene_id)
				break
			advance_no_refresh()
		refresh()
	if seconds >= 0.0 and bodies.physics.step_i * Target.DT >= minf(seconds, tgt.n * Target.DT):
		get_tree().quit(0)

func advance_no_refresh() -> void:
	for mode in bodies:
		bodies[mode].step()

func refresh() -> void:
	var def: Dictionary = defs[body_id]
	var ph = bodies.physics
	var i: int = maxi(ph.step_i - 1, 0)
	var L: float = float(def.length)
	for mode in ["today", "physics"]:
		var b = bodies[mode]
		views[mode].get_meta("v").refresh()
		var zc := 0.0
		var zmin := 0.0
		var zmax := 0.0
		for rz in b.rest:
			zc += rz.z
			zmin = minf(zmin, rz.z)
			zmax = maxf(zmax, rz.z)
		zc /= float(b.nn)
		var c: Vector3 = b.sim_root() + Vector3(cos(tgt.yaw[i]), 0.0, sin(tgt.yaw[i])) * zc
		var d: float = (zmax - zmin) * 0.9 + 1.4
		cams[mode].position = c + Vector3(0.0, 0.42 * d + 0.3, 1.05 * d)
		cams[mode].look_at(c + Vector3(0.0, 0.15 * d, 0.0))
	hud.text = "%s | %s | t=%.2fs | stiffness x%.2f damping x%.2f | physics lag %.0f cm (%.2f L)   [1-5 body, <- -> scene, Tab view, Space, R, +/-, [ ]]" % [
		def.label, scene_id, ph.step_i * Target.DT, tune_k, tune_zeta, ph.lag_cm(), ph.lag_cm() / 100.0 / L]

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var k: int = e.keycode
	if k >= KEY_1 and k <= KEY_5:
		set_case(ORDER[k - KEY_1], scene_id)
	elif k == KEY_RIGHT or k == KEY_LEFT:
		var si: int = Target.SCENES.find(scene_id)
		si = posmod(si + (1 if k == KEY_RIGHT else -1), Target.SCENES.size())
		set_case(body_id, Target.SCENES[si])
	elif k == KEY_TAB:
		view = VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()]
		apply_view()
	elif k == KEY_SPACE:
		paused = not paused
	elif k == KEY_R:
		set_case(body_id, scene_id)
	elif k == KEY_EQUAL or k == KEY_KP_ADD or k == KEY_MINUS or k == KEY_KP_SUBTRACT:
		tune_k = clampf(tune_k * (1.25 if (k == KEY_EQUAL or k == KEY_KP_ADD) else 0.8), 0.1, 10.0)
		bodies.physics.tune_k = tune_k
	elif k == KEY_BRACKETRIGHT or k == KEY_BRACKETLEFT:
		tune_zeta = clampf(tune_zeta * (1.25 if k == KEY_BRACKETRIGHT else 0.8), 0.1, 6.0)
		bodies.physics.tune_zeta = tune_zeta
	elif k == KEY_ESCAPE:
		get_tree().quit(0)

# Flat-shaded patch around everything the scene walks over, checker tinted so ground motion reads.
func _build_terrain(def: Dictionary) -> ArrayMesh:
	var L: float = float(def.length)
	var x0 := -L * 2.0 - 1.0
	var x1: float = -x0
	var z0 := -L * 2.0 - 1.0
	var z1: float = -z0
	for i in range(0, tgt.n, 10):
		x0 = minf(x0, tgt.px[i] - L * 2.5 - 1.5)
		x1 = maxf(x1, tgt.px[i] + L * 2.5 + 1.5)
		z0 = minf(z0, tgt.pz[i] - L * 2.5 - 1.5)
		z1 = maxf(z1, tgt.pz[i] + L * 2.5 + 1.5)
	var cell := 0.25
	if scene_id == "rocks":
		cell = maxf(float(def.unit) * 0.1, 0.03)
	elif scene_id == "slope":
		cell = 0.1
	while ((x1 - x0) / cell) * ((z1 - z0) / cell) > 120000.0:
		cell *= 1.25
	var nx := int((x1 - x0) / cell) + 1
	var nz := int((z1 - z0) / cell) + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = terr.h(x0 + i * cell, z0 + j * cell)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var x := x0 + i * cell
			var z := z0 + j * cell
			verts[k] = Vector3(x, hs[k], z)
			var hx := hs[j * nx + mini(i + 1, nx - 1)] - hs[j * nx + maxi(i - 1, 0)]
			var hz := hs[mini(j + 1, nz - 1) * nx + i] - hs[maxi(j - 1, 0) * nx + i]
			norms[k] = Vector3(-hx, 2.0 * cell, -hz).normalized()
			var chk := (int(floor(x / 0.5)) + int(floor(z / 0.5))) & 1
			var base := Color(0.46, 0.55, 0.38) if chk == 0 else Color(0.40, 0.49, 0.33)
			cols[k] = base.lerp(Color(0.6, 0.55, 0.45), clampf(hs[k] * 0.8, 0.0, 0.6))
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var q := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx[q] = a
			idx[q + 1] = a + 1
			idx[q + 2] = a + nx
			idx[q + 3] = a + 1
			idx[q + 4] = a + nx + 1
			idx[q + 5] = a + nx
			q += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
