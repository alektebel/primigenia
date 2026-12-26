extends SceneTree
# Storyboard stills (docs/briefs/cinematics.md round 5) on the real valley, from a list of boards in JSON. Nothing here ships.
#   godot ... --script res://game/tests/cine_boards.gd -- boards=<file.json> out=<dir> [only=a1,b2] [measure]        (software GL + xvfb)
# It runs on integration/alpha-candidate-4 (new valley) with cine_pose.gd, cine_shell.gd, eye_looks.gd and action_rig.gd of ui/cinematics copied in; g2 and g3 with AIR_START 95, AIR_DENSITY .006,
# AIR_FALLOFF 70 in look.gdshaderinc.
# Board: {lens [x, y, z], at [x, y, z], fov, hour, eggs, who: [...]}. Plan: metres; origin `o` (world x, z; the nest when left out), z towards `to` (the raider mound when left
# out), x to the right, y over the ground under the point. who: {g, k, p [x, z], yaw (0 = along z, + = left), pose {channel: value}, look [x, y, z], v m/s, egg}
const ActorHost := preload("res://game/actors/actor_host.gd")
const TerrainCache := preload("res://game/island/terrain_cache.gd")
const BODY := {"starter": "starters/e_first", "espinodo": "espinodo", "garfio": "garfio", "rondo": "rondo", "giant": "coloso"}
var game
var island
var out := ""
var temp: Array = []
var o := Vector2.ZERO
var yaw := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.get_slice("=", 1)
	return d

func at(x: float, z: float, y := 0.0) -> Vector3:
	var p := o + Vector2(sin(yaw), cos(yaw)) * z + Vector2(-cos(yaw), sin(yaw)) * x
	return Vector3(p.x, game.visual_ground(p.x, p.y) + y, p.y)

func _run() -> void:
	var file := ""
	var only: PackedStringArray = []
	var measure := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("boards="): file = a.substr(7)
		elif a.begins_with("only="): only = a.substr(5).split(",")
		elif a == "measure": measure = true
	DirAccess.make_dir_recursive_absolute(out)
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": 1, "first_loop": true, "island": "greybox", "quality": "high", "grass": int(_arg("grass", "252000")), "language": "es"}, true)
	RenderingServer.render_loop_enabled = false
	game.set_island(TerrainCache.get_or_build(TerrainCache.game_params(1, "greybox")).entry)
	game.goto_island()
	while game.stage == null or current_scene == null or current_scene.get("stage_ui") == null:
		await process_frame
	island = current_scene
	while not island.hosts.has(0) or island.hosts[0].has_meta(&"hatch_hold"):
		await process_frame
	for i in 60:
		await process_frame
	game.stage.paused = true
	print("nest ", island._nest, " sites ", island.first_loop_sites, " guard ", island.valley_props.guard.position)
	for e in game.stage.cur.entities:
		print("ent sp=%s x=%.1f z=%.1f r=%s fam=%s" % [e.get("species"), e.x, e.z, e.get("radius_cm"), e.get("family")])
	for i in island.hosts:
		print("host %d scale %.3f h %.2f" % [i, island.hosts[i].scale.y, island.hosts[i].height()])
	if measure:
		await _measure()
		quit()
		return
	if "search" in OS.get_cmdline_user_args():
		_search()
		quit()
		return
	if "small" in OS.get_cmdline_user_args():
		root.size = Vector2i(640, 360)
	island.set_process(false)
	for n in root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	for n in ["ground_marks", "icons", "pointer_fx"]:
		if island.get(n) != null and "visible" in island.get(n):
			island.get(n).visible = false
	for h in island.hosts.values():
		h.visible = false
	if island.family != null:
		for q in island.family.sibs:
			q.host.visible = false
	for n in island.find_children("*", "Label3D", true, false) + island.find_children("HpBar", "MeshInstance3D", true, false):
		n.layers = 1 << 19
	island.camera.cull_mask &= ~(1 << 19)
	for n in island.find_children("PassGiant", "", true, false):
		if n is Node3D:
			n.visible = false
	island.valley_props.guard.visible = false
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for id in list:
		if only.is_empty() or id in only:
			await _board(id, list[id])
	quit()

## From where on the walked lines the giant shows over the land: share of its 8.9 m seen from the eye of the play camera (2.5 m up) and its height on a 720 px picture at 48 degrees.
func _measure() -> void:
	var g: Vector3 = island.valley_props.guard.position
	var tall := 8.9
	for line in [["nest-overlook", [Vector2.ZERO, Vector2(2, -134)]], ["nest-mound", [Vector2.ZERO, island.first_loop_sites.raider.pos]], ["nest-herd", [Vector2.ZERO, island.first_loop_sites.grazer.pos]],
			["mound-overlook", [island.first_loop_sites.raider.pos, Vector2(2, -134)]], ["herd-overlook", [island.first_loop_sites.grazer.pos, Vector2(2, -134)]]]:
		var a: Vector2 = line[1][0]
		var b: Vector2 = line[1][1]
		var n := int(a.distance_to(b) / 4.0)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			var s := "%s d=%.0f at (%.0f, %.0f) ground %.1f to giant %.0f m:" % [line[0], a.distance_to(p), p.x, p.y, game.visual_ground(p.x, p.y), p.distance_to(Vector2(g.x, g.z))]
			for eye: float in [1.0, 2.5, 5.0, 12.0]:
				var seen := 0
				for k in 20:
					seen += int(_clear(Vector3(p.x, game.visual_ground(p.x, p.y) + eye, p.y), g + Vector3.UP * tall * (k + 0.5) / 20.0))
				s += "  eye %.1f: %d%%" % [eye, seen * 5]
			s += "  full %d px" % int(tall / p.distance_to(Vector2(g.x, g.z)) / (2.0 * tan(deg_to_rad(24.0))) * 720.0)
			print(s)

func _clear(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b))
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if q.y < game.visual_ground(q.x, q.z):
			return false
	return true

func _actor(w: Dictionary) -> void:
	var h = ActorHost.new()
	island.add_child(h)
	temp.append(h)
	var genome: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % BODY.get(w.g, w.g)))
	genome.parts.append_array(w.get("parts", []))        # more parts than its own (the bodies you evolve into)
	genome.skin.merge(w.get("skin", {}), true)
	h.setup(genome, 900 + temp.size(), {"radius_cm": 300 if w.g == "giant" else 60}, Callable(game, "visual_ground"), game.creature_cache)
	var k := float(w.get("k", 1.0))
	var pose = load("res://game/stage/cine/cine_pose.gd").new()
	pose.pace = 3.0
	pose.to(w.get("pose", {}))
	h.set_meta(&"hatch_pose", pose)
	var a: float = yaw + deg_to_rad(float(w.yaw))
	var v := float(w.get("v", 0.0)) / k
	var goal := at(w.p[0], w.p[1])
	pose.scale = k
	pose.at = goal
	pose.virt = goal
	var dir := Vector3(sin(a), 0, cos(a))
	if w.has("look"):
		pose.look_at = at(w.look[0], w.look[2], w.look[1])
		pose.want["eyes.aim"] = 1.0
	h.scale = Vector3.ONE * k
	var n := 90 + int(w.get("beat", 0))
	for i in n:
		var p := goal - dir * v * k * (n - 1 - i) / 30.0
		p.y = game.visual_ground(p.x, p.z)
		h.update(1.0 / 30.0, {"pos": p, "yaw": a, "speed": v, "speed_c": v, "vel": dir * v, "sliding": false, "grip_deg": 51.6},
			{"sig": {}, "tick": i, "alpha": 0.0, "beat_phase": 0, "lod": 0, "mode": "", "attend": false})
		h.scale = Vector3.ONE * k                # the driver writes the basis every frame: the size goes on after it, as island.gd does
	h.position.y += float(w.get("up", 0.0))
	if w.has("tilt"):                        # thrown: degrees about its own x (nose up), y, z
		h.basis = h.basis * Basis.from_euler(Vector3(deg_to_rad(w.tilt[0]), deg_to_rad(w.tilt[1]), deg_to_rad(w.tilt[2])))
	if w.has("egg"):
		var e: MeshInstance3D = island.NestEgg.make()
		island.add_child(e)
		temp.append(e)
		e.global_position = h.global_position + (h.mouth_world() - h.global_position) * k + dir * float(w.egg[0]) + Vector3.UP * float(w.egg[1])
		e.global_basis = (Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 1.2)).scaled(Vector3.ONE * island.NestEgg.HEIGHT)

func _board(id: String, b: Dictionary) -> void:
	o = Vector2(b.o[0], b.o[1]) if b.has("o") else island._nest
	var to: Vector2 = Vector2(b.to[0], b.to[1]) if b.has("to") else island.first_loop_sites.raider.pos
	yaw = atan2(to.x - o.x, to.y - o.y)
	island.props.set_eggs(int(b.get("eggs", 3)))
	for i in int(b.get("roll", 0)):
		island.props.make_way([], 0.1)
	if island.day_night != null:
		island.day_night.force_hour = float(b.get("hour", 17.0))
		island.day_night.force_light = 1.0
		island.day_night.k = 1.0
	for w in b.get("who", []):
		_actor(w)
	if b.has("birds"):
		_birds(b.birds)
	if b.has("shell"):
		var e: MeshInstance3D = island.NestEgg.make(float(b.shell[2]))
		island.add_child(e)
		temp.append(e)
		e.global_position = at(b.shell[0], b.shell[1], float(b.shell[2]) * 0.48)
	if b.has("hatch"):                       # [x, z, name of the shell's state, its time]
		var c = load("res://game/stage/cine/cine_shell.gd").new()
		island.add_child(c)
		temp.append(c)
		c.front = -yaw - PI / 2
		c.setup(1.05 * 0.87, Color(0.74, 0.59, 0.41))
		c.global_position = at(b.hatch[0], b.hatch[1], 0.02)
		c.show_at(String(b.hatch[2]), float(b.hatch[3]))
	var from := at(b.lens[0], b.lens[2], b.lens[1])
	var look := at(b.at[0], b.at[2], b.at[1])
	if b.get("abs", false):                  # heights over the nest, not over the ground under the point
		var y0: float = game.visual_ground(o.x, o.y)
		from.y = y0 + float(b.lens[1])
		look.y = y0 + float(b.at[1])
	if b.get("far", false):
		var far := preload("res://game/stage/cine/cine_far.gd").new()
		island.add_child(far)
		far.setup(game.visual_ground(island._nest.x, island._nest.y))
		far.plume_at(float(b.get("t", 6.5)))
		temp.append(far)
	var env: Environment = island.world_env.environment
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_light_energy = 1.0
	env.fog_enabled = b.has("haze")
	if b.has("haze"):                        # [from m, full at m, how thick]
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = b.haze[0]
		env.fog_depth_end = b.haze[1]
		env.fog_density = b.haze[2]
		env.fog_depth_curve = 0.5
		env.fog_sky_affect = 0.0
		env.fog_light_color = Color(b.haze[3], b.haze[4], b.haze[5]) if b.haze.size() > 3 else Color(0.62, 0.68, 0.74)
	var cam: Camera3D = island.camera
	cam.global_transform = Transform3D(Basis(), from).looking_at(look, Vector3.UP)
	cam.fov = float(b.fov)
	cam.near = 0.08
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	island.set_process(false)
	if island.grass != null:
		island.grass.set_center(from.lerp(look, minf(0.5, 14.0 / maxf(1.0, from.distance_to(look)))))
	for i in 30:
		if island.day_night != null and island.day_night.has_method("_process"):
			pass
		await process_frame
	cam.global_transform = Transform3D(Basis(), from).looking_at(look, Vector3.UP)
	for n in island.find_children("*", "CPUParticles3D", true, false):
		n.visible = false
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().get_region(Rect2i(0, root.size.y / 10, root.size.x, root.size.y * 8 / 10)).save_jpg("%s/%s.jpg" % [out, id], 0.93)
	print("board ", id, " lens ", from, " look ", look)
	for n in temp:
		n.free()
	temp.clear()

## Dark specks circling: [x, z, y, how many, ring radius, wing span]
func _birds(q: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in int(q[3]):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := float(q[5]) * 0.5
		for v in [Vector3(0, 0, 0.2 * w), Vector3(-w, 0.35 * w, 0), Vector3(0, 0, -0.25 * w), Vector3(0, 0, 0.2 * w), Vector3(w, 0.35 * w, 0), Vector3(0, 0, -0.25 * w)]:
			s.add_vertex(v)
		var m := MeshInstance3D.new()
		m.mesh = s.commit()
		m.material_override = mat
		island.add_child(m)
		temp.append(m)
		var a := TAU * i / float(q[3]) + 0.5 * (i % 3)
		m.global_position = at(q[0], q[1], q[2]) + Vector3(cos(a) * q[4], (i % 4) * 1.6, sin(a) * q[4])
		m.rotation.y = -a

## Where a lens sees the giant clear of land and trees: x east, z north of the nest, metres over the ground; the share of 8.9 m that shows.
func _search() -> void:
	var g: Vector3 = island.valley_props.guard.position
	var occ = island.chase.occluders
	for h: float in [2.5, 6.0, 9.0, 12.0, 16.0, 20.0, 26.0, 34.0]:
		var rows := []
		for x in range(-60, 45, 3):
			for z in range(0, 130, 4):
				var a := Vector3(x, game.visual_ground(x, -z) + h, -z)
				var seen := 0
				for k in 10:
					var b := g + Vector3.UP * 8.9 * (k + 0.5) / 10.0
					if _clear(a, b) and float(occ.cast(a, b, 0.6)) > 0.98 and float(occ.cast(a, b + Vector3.RIGHT * 4.0, 0.6)) > 0.98 and float(occ.cast(a, b - Vector3.RIGHT * 4.0, 0.6)) > 0.98:
						seen += 1
				if seen >= 5:
					rows.append([Vector2(x, z).length(), x, z, seen * 10])
		rows.sort_custom(func(p, q): return p[0] < q[0])
		print("lens +%.1f: " % h, rows.slice(0, 14))
