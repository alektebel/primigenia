extends SceneTree
# Storyboard stills for the owner (docs/briefs/cinematics.md): the real valley and the real bodies, posed and lit as in the game, one still per shot. Nothing here ships.
#   godot ... --script res://game/tests/cine_storyboard.gd -- out=<dir> [only=<prefix>]        (software GL + xvfb; it moves the player with the debug teleport)
# A board: {place, lens [x, y, z], at [x, y, z], fov, who: [...], ...} in the ground plan of cine_scene.gd: metres, x right, z ahead, y over the ground.
#   who: {g: body, p: [x, z], yaw: degrees (+ = left), pose: {channel: value}, look: [x, y, z], v: m/s it walks at, up: metres, egg: true = one in its mouth}
const ActorHost := preload("res://game/actors/actor_host.gd")
const Pose := preload("res://game/stage/cine/cine_pose.gd")
const PASS := Vector2(5, -174)
const HIDE := {"root.lift": -0.3, "root.pitch": 0.06, "head.pitch": -0.2, "tail.pitch": -0.6, "jaw.tremble": 0.06}

const BOARDS := {
	"g1": {"place": "pass", "lens": [3.1, 0.3, 1.9], "at": [1.0, 0.42, -0.35], "fov": 38, "hop": 1.0,
		"who": [{"g": "starter", "p": [1.5, -0.4], "yaw": 5, "v": 1.0, "pose": {"head.pitch": 0.2}}]},
	"g2": {"place": "pass", "lens": [3.0, 0.42, 1.5], "at": [0.55, 0.42, -0.2], "fov": 38,
		"who": [{"g": "starter", "p": [0.62, -0.45], "yaw": -20, "pose": {"root.lift": -0.24, "head.pitch": 0.5, "head.aim": 0.8, "tail.pitch": -0.6}, "look": [7, 6, 6]}]},
	"g3": {"place": "pass", "lens": [-0.9, 0.42, -2.3], "at": [0.7, 0.95, 3.0], "fov": 50,
		"who": [{"g": "starter", "p": [0.0, -0.3], "yaw": -15, "pose": HIDE}, {"g": "giant", "p": [3.4, 5.2], "yaw": 95, "v": 2.0}]},
	"g4": {"place": "pass", "lens": [0.5, 0.35, -2.8], "at": [-0.6, 5.2, 6.0], "fov": 62,
		"who": [{"g": "starter", "p": [0.0, -0.3], "yaw": -15, "pose": HIDE}, {"g": "giant", "p": [2.6, 6.4], "yaw": 100}]},
	"g5": {"place": "pass", "lens": [0.5, 0.35, -2.4], "at": [-1.0, 7.3, 6.0], "fov": 40,
		"who": [{"g": "giant", "p": [2.6, 6.4], "yaw": 112, "pose": {"head.aim": 1.0}, "look": [0, 0.5, -0.5]}]},
	"g6": {"place": "pass", "lens": [-2.0, 11.4, 12.6], "at": [-0.9, 2.6, 2.2], "fov": 44,
		"who": [{"g": "starter", "p": [0.0, -0.35], "yaw": 0, "pose": HIDE}, {"g": "giant", "p": [2.6, 6.4], "yaw": 125, "pose": {"head.aim": 1.0}, "look": [0, 0.5, -0.5]}]},
	"g7": {"place": "pass", "lens": [2.2, 0.42, -1.7], "at": [-0.3, 0.75, 0.6], "fov": 42,
		"who": [{"g": "starter", "p": [0.1, -0.35], "yaw": 5, "pose": {"root.lift": 0.04, "head.pitch": 0.35, "head.aim": 0.7}, "look": [-6, 5, 12]}, {"g": "giant", "p": [-6.0, 11.0], "yaw": 60, "v": 2.0}]},
	"g8": {"place": "pass", "lens": [2.9, 1.5, -6.2], "at": [-0.6, 2.5, 8.0], "fov": 48,
		"who": [{"g": "starter", "p": [1.3, -0.6], "yaw": 5, "pose": {"head.pitch": 0.3}}, {"g": "giant", "p": [-2.2, 12.0], "yaw": 62, "v": 2.0}]},
	"e1": {"place": "nest", "lens": [-0.9, 0.5, -2.0], "at": [0.1, 0.42, 0.5], "fov": 40, "eggs": 3,
		"who": [{"g": "starter", "p": [1.0, 2.3], "yaw": -25, "v": 1.2}]},
	"e2": {"place": "nest", "lens": [0.45, 0.6, -1.75], "at": [-0.1, 0.55, 2.0], "fov": 34, "eggs": 3,
		"who": [{"g": "scout", "p": [-1.05, 3.3], "yaw": 163, "pose": {"root.lift": 0.0, "head.pitch": 0.15, "head.aim": 0.8}, "look": [0, 0.3, 0]}]},
	"e3": {"place": "nest", "lens": [3.4, 0.55, -0.5], "at": [0.2, 0.55, 0.9], "fov": 40, "eggs": 3,
		"who": [{"g": "scout", "p": [0.1, 2.0], "yaw": 180, "pose": {"root.lift": -0.16, "head.pitch": -0.5, "jaw.open": 0.7, "head.aim": 0.9, "tail.pitch": 0.3}, "look": [0, 0.3, 0.1]}]},
	"e4": {"place": "nest", "lens": [1.9, 0.5, -1.1], "at": [0.0, 0.72, 0.9], "fov": 40, "eggs": 2,
		"who": [{"g": "scout", "p": [0.0, 1.95], "yaw": 172, "egg": true, "pose": {"root.lift": 0.05, "head.pitch": 0.5, "jaw.open": 0.5, "tail.yaw": 0.6}}]},
	"e5": {"place": "nest", "lens": [0.35, 0.42, -1.9], "at": [-0.2, 0.6, 2.5], "fov": 38, "eggs": 2,
		"who": [{"g": "scout", "p": [-0.7, 3.9], "yaw": 38, "v": 4.0, "egg": true, "pose": {"head.yaw": 0.3}}]},
	"e6": {"place": "nest", "lens": [2.0, 1.05, -3.6], "at": [-0.4, 0.75, 6.0], "fov": 42, "eggs": 2,
		"who": [{"g": "starter", "p": [0.9, -0.9], "yaw": 12, "pose": {"head.pitch": 0.3, "root.lift": 0.04, "tail.pitch": 0.5}}, {"g": "scout", "p": [-1.6, 10.0], "yaw": 25, "v": 4.0, "egg": true}]},
	"v1": {"place": "home", "lens": [1.9, 0.55, -2.4], "at": [0.0, 0.38, 0.0], "fov": 38,
		"who": [{"g": "starter", "p": [0.0, 0.0], "yaw": 150, "pose": {"root.lift": -0.42, "head.pitch": -0.6, "head.yaw": 0.9, "tail.yaw": 0.9, "tail.curl": 0.6, "lids": 0.9}}]},
	"v2": {"place": "home", "lens": [-0.5, 0.5, -3.2], "at": [0.0, 0.5, 0.0], "fov": 38, "shell": "egg",
		"who": [{"g": "starter", "p": [1.35, 0.7], "yaw": 118, "pose": {"root.lift": -0.1, "head.pitch": -0.3, "head.aim": 0.7}, "look": [0, 0.5, 0]}, {"g": "starter", "p": [-1.5, 0.5], "yaw": -110, "pose": {"head.aim": 0.7}, "look": [0, 0.5, 0]}]},
	"v3": {"place": "home", "lens": [1.2, 0.85, -2.5], "at": [0.0, 0.7, 0.0], "fov": 36, "shell": "spines", "who": []},
	"v4": {"place": "home", "lens": [-0.3, 0.3, -2.9], "at": [0.0, 0.62, 0.0], "fov": 38, "shell": "bowl",
		"who": [{"g": "new", "p": [0.0, 0.05], "yaw": 100, "up": 0.1, "pose": {"root.lift": -0.12, "head.pitch": 0.6}}]},
	"v5": {"place": "home", "lens": [2.2, 0.35, -1.7], "at": [0.05, 0.68, 0.0], "fov": 38,
		"who": [{"g": "new", "p": [0.0, 0.0], "yaw": 195, "pose": {"root.lift": 0.05, "head.pitch": 0.6, "jaw.open": 0.9, "tail.pitch": 0.6}}]},
	"v6": {"place": "home", "lens": [1.9, 1.0, -3.6], "at": [-0.2, 0.95, 4.0], "fov": 42,
		"who": [{"g": "new", "p": [0.55, -0.7], "yaw": 5, "pose": {"head.pitch": 0.3, "root.lift": 0.03}}, {"g": "starter", "p": [-1.0, 0.0], "yaw": -60, "pose": {"head.aim": 0.8}, "look": [0.6, 0.9, -0.7]}, {"g": "starter", "p": [-1.8, 1.3], "yaw": -75, "pose": {"head.aim": 0.7}, "look": [0.6, 0.9, -0.7]}]},
}

var game
var island
var out := ""
var only := ""
var temp: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _scene_is(s: String) -> bool:
	return current_scene != null and current_scene.get_script() != null and current_scene.get_script().resource_path.ends_with(s)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": 1, "first_loop": true, "wild": true, "herds": true, "quality": "low", "language": "es", "onboarding": 0, "cinematics_in_tests": true}, true)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://game/main.tscn")
	while not _scene_is("main_menu.gd"):
		await process_frame
	game.autosave_allowed = false            # the opening does not start by itself here
	current_scene.play_button.pressed.emit()
	while not _scene_is("island.gd"):
		await process_frame
	island = current_scene
	while not island.hosts.has(0) or island.cine == null or island.stage_ui == null:
		await process_frame
	while island.hosts[0].has_meta(&"hatch_hold") or island.stage_ui.hatch != null:
		await process_frame
	for i in 10:
		await process_frame
	var nest: Vector2 = island._nest
	for place in ["pass", "nest", "home"]:
		if BOARDS.keys().any(func(k): return BOARDS[k].place == place and k.begins_with(only)):
			await _place(place, nest)
	quit()

func _place(place: String, nest: Vector2) -> void:
	game.stage.paused = false
	island.set_process(true)
	island.cine.from_list(["egg", "bite", "giant", "friend", "mound"])      # nothing plays by itself
	var me: Vector2 = PASS + Vector2(0, 40) if place == "pass" else nest
	game.stage.debug_now({"op": 1, "id": 0, "x": me.x, "z": me.y})
	for i in 90:
		await process_frame
	game.stage.paused = true
	island.set_process(false)
	island.cine.set_process(false)
	island.cine.bars.open = 1.0
	if place != "nest" and island.day_night != null:     # late afternoon: the sun is low, behind the giant and the pass
		island.day_night.force_hour = 17.0
		island.day_night.force_light = 1.0
	for i in 40:
		await process_frame
	island.stage_ui.ui.visible = false
	island.ground_marks.visible = false
	island.icons.visible = false
	if island.pointer_fx != null:
		island.pointer_fx.visible = false
		island.pointer_fx._hud.visible = false
	island.camera.cull_mask &= ~(1 << 19)
	for n in island.find_children("*", "Label3D", true, false) + island.find_children("HpBar", "MeshInstance3D", true, false):
		n.layers = 1 << 19
	for h in island.hosts.values():
		h.visible = false
	island.cine.giant.visible = false
	var scene = load("res://game/stage/cine/cine_scene.gd").new()      # not preload: it names the autoload Game
	island.add_child(scene)
	if place == "pass":
		scene.setup(island, Vector3(me.x, 0, me.y), Vector3(PASS.x, 0, PASS.y))
		print("scene at ", scene.o, " yaw ", rad_to_deg(scene.yaw))
	else:
		scene.island = island
		scene.o = nest
		var to: Vector2 = (island.first_loop_sites.raider.pos if place == "nest" else PASS) - nest
		scene.yaw = atan2(to.x, to.y)
	for id in BOARDS:
		if BOARDS[id].place == place and id.begins_with(only):
			await _board(id, BOARDS[id], scene)
	scene.drop()

func _genome(g: String) -> Dictionary:
	var path: String = {"giant": "res://game/data/coloso.json", "scout": "res://game/data/garfio.json"}.get(g, "res://game/data/starters/e_first.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	if g == "new":                      # after the first evolution: a little bigger, with the spines of the broken mound
		for i in 4:
			d.parts.append({"type": "pua", "t": 0.3 + 0.13 * i, "ang": 0.0, "size": 0.45, "len": 0.36 - 0.03 * absf(i - 1.5), "level": 1, "tier": 0})
	return d

func _actor(w: Dictionary, scene) -> void:
	var h = ActorHost.new()
	island.add_child(h)
	temp.append(h)
	h.setup(_genome(w.g), 900 + temp.size(), {"radius_cm": 60}, Callable(game, "visual_ground"), game.creature_cache)
	var pose = Pose.new()
	pose.pace = 3.0
	pose.to(w.get("pose", {}))
	h.set_meta(&"hatch_pose", pose)
	var yaw: float = scene.yaw + deg_to_rad(float(w.yaw))
	var v := float(w.get("v", 0.0))
	var goal: Vector3 = scene.at(w.p[0], w.p[1])
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	if w.has("look"):
		pose.look_at = scene.at(w.look[0], w.look[2], w.look[1])
	var n := 90
	for i in n:
		var p := goal - dir * v * (n - 1 - i) / 30.0
		p.y = game.visual_ground(p.x, p.z)
		h.update(1.0 / 30.0, {"pos": p, "yaw": yaw, "speed": v, "speed_c": v, "vel": dir * v, "sliding": false, "grip_deg": 51.6},
			{"sig": {}, "tick": i, "alpha": 0.0, "beat_phase": 0, "lod": 0, "mode": "", "attend": false})
	h.position.y += float(w.get("up", 0.0))
	var k := 0.7 if w.g == "scout" else (1.15 if w.g == "new" else 1.0)
	h.scale = Vector3.ONE * k
	if w.has("egg"):
		var e: MeshInstance3D = island.cine._egg_mesh(0.36)
		temp.append(e)
		var root_xf: Transform3D = h.driver.controller.pose.root
		var mouth: Vector3 = root_xf * ((pose._solver.debug.mouth as Vector3) + Vector3(0.0, pose._solver.go, 0.0))
		e.global_position = h.global_position + (mouth - h.global_position) * k + dir * 0.06
		e.rotation = Vector3(1.3, yaw, 0.0)
		_tint(e)

func _tint(e: MeshInstance3D) -> void:
	e.material_override.albedo_color = Color(0.74, 0.58, 0.38)
	e.material_override.emission_energy_multiplier = 0.04

func _shell(kind: String, scene) -> void:
	var at: Vector3 = scene.at(0, 0)
	if kind == "bowl":
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.42
		s.height = 0.42
		s.is_hemisphere = true
		m.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.74, 0.58, 0.38)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		m.rotation.x = PI
		island.add_child(m)
		m.global_position = at + Vector3.UP * 0.45
		temp.append(m)
		return
	var e: MeshInstance3D = island.cine._egg_mesh(0.95)
	e.global_position = at + Vector3.UP * 0.5
	temp.append(e)
	_tint(e)
	if kind == "spines":
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.16, 0.14)
		mat.roughness = 0.4
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.13, 0.09, 0.06)
		for i in 4:
			var a := -0.75 + 0.42 * i
			var out_dir: Vector3 = (Basis(Vector3.UP, scene.yaw) * Vector3(sin(a) * 0.9, cos(a), -0.35)).normalized()
			var hit := Vector3(out_dir.x * 0.34, out_dir.y * 0.47, out_dir.z * 0.34)
			for part in 2:
				var c := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.0 if part == 0 else 0.055
				cyl.bottom_radius = 0.03 if part == 0 else 0.075
				cyl.height = 0.2 if part == 0 else 0.012
				c.mesh = cyl
				c.material_override = mat if part == 0 else dark
				island.add_child(c)
				c.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, out_dir)), e.global_position + hit * (1.0 if part == 1 else 1.12))
				temp.append(c)

func _board(id: String, b: Dictionary, scene) -> void:
	for w in b.who:
		_actor(w, scene)
	for i in int(b.get("eggs", 0)):
		var e: MeshInstance3D = island.cine._egg_mesh(0.42)
		var q: Array = [[-0.28, 0.0], [0.27, 0.05], [0.0, 0.3]][i]
		e.global_position = scene.at(q[0], q[1], 0.23)
		e.rotation = Vector3(0.3, i * 2.0, 0.25)
		_tint(e)
		temp.append(e)
	if b.has("shell"):
		_shell(b.shell, scene)
	for p in scene.pebbles:
		p[0].global_position.y = p[1] + (float(b.get("hop", 0.0)) * scene._rng.randf_range(0.02, 0.2))
	for n in island.find_children("*", "CPUParticles3D", true, false):      # dust of the run-up
		n.visible = false
	var cam: Camera3D = island.camera
	var from: Vector3 = scene.at(b.lens[0], b.lens[2], b.lens[1])
	var to: Vector3 = scene.at(b.at[0], b.at[2], b.at[1])
	cam.global_transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	cam.fov = float(b.fov)
	cam.near = 0.08
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	RenderingServer.global_shader_parameter_set("foliage_focus", Color(to.x, to.y, to.z, 1.0 if b.place == "pass" else 0.0))
	if island.grass != null:
		island.grass.set_center(from.lerp(to, 0.5))
		if b.place != "pass":
			island.grass.material.set_shader_parameter("clear_at", Vector4(from.x, from.z, 1.6, 0.15))
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().get_region(Rect2i(0, 72, 1280, 576)).save_jpg("%s/%s.jpg" % [out, id], 0.93)
	print("board ", id)
	for n in temp:
		n.free()
	temp.clear()
