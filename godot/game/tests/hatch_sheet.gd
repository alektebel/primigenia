extends SceneTree
## Hatch frame sheets (brief docs/briefs/hatch-anim.md): one sheet per body, one row per version (current on top), 9 frames each.
## Software GL only:
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1024x768x24" godot --rendering-driver opengl3 \
##     --resolution 1024x768 --path godot --script res://game/tests/hatch_sheet.gd -- out=<dir> [bodies=starter,hero4] [versions=current,wriggle] [marks=..]
## Bodies at hatchling size: starter (hatchling.json), hero4 (Merodeador scaled), hexa (6 legs), biped (2 legs), legless.
var Genomes = null
var ActorHost = null
var Seq = null
var TW := 240
var TH := 180

class FakeProps extends RefCounted:
	var nest_scale := 0.5

class FakeIsland extends Node3D:
	var hosts := {}
	var camera: Camera3D
	var chase_enabled := true
	var _nest := Vector2.ZERO               # the nest bed the shell must rest on (same cross-section as island_props.nest_point)
	var props := FakeProps.new()

var out_dir := ""
var marks := [0.5, 1.0, 1.5, 1.9, 2.2, 2.45, 2.7, 2.9, 3.1, 3.3, 3.45, 3.58]
var last_report := {}

func _initialize() -> void:
	Seq = load("res://game/stage/hatch_sequence.gd")
	ActorHost = load("res://game/actors/actor_host.gd")
	Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func body_genome(id: String) -> Dictionary:
	var base = Genomes.genome("hero")
	match id:
		"starter":
			return Genomes.genome("startB")
		"hero4":
			return Genomes.scaled(base, 0.18)
		"hexa":
			return Genomes.scaled(Genomes.genome("hexapod"), 0.42)
		"biped":
			return Genomes.genome("mite")
		"legless":
			var g = Genomes.scaled(base, 0.18)
			g.parts = g.parts.filter(func(p): return not Genomes._is_leg(p))
			return g
	return {}

func build_scene(parent: Node = null) -> Node3D:
	var world := Node3D.new()
	(parent if parent != null else root).add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.68, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.8)
	e.ambient_light_energy = 0.7
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.5, 0.24)
	g.material_override = gm
	world.add_child(g)
	var nest := MeshInstance3D.new()       # the nest bed: the island's cross-section at scale 0.5, straw coloured
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 30
	var segs := 40
	for i in rings:
		for j in segs:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var r: float = float(q[0]) / rings * 1.3
				var a: float = TAU * float(q[1]) / segs
				var tt := clampf(1.0 - absf(r / 0.5 - 1.68) / 0.72, 0.0, 1.0)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(cos(a), 0, sin(a) * 0.82) * r + Vector3(0, 0.0125 + smoothstep(0.0, 1.0, tt) * 0.225, 0))
	nest.mesh = st.commit()
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.72, 0.55, 0.2)
	nm.cull_mode = BaseMaterial3D.CULL_DISABLED
	nest.material_override = nm
	world.add_child(nest)
	return world

func make_host(isl: Node3D, genome: Dictionary) -> Node3D:
	var h = ActorHost.new()
	isl.add_child(h)
	h.setup(genome, 0, {}, func(_x: float, _z: float) -> float: return 0.0)
	var s := {"pos": Vector3(0, 0, 0), "yaw": 0.5, "speed": 0.0, "vel": Vector3.ZERO}
	for i in 30:
		h.update(1.0 / 60.0, s)
	return h

func grab() -> Image:
	await settle(2)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im = im.get_region(Rect2i(212, 154, 600, 450))
	im.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return im

func run_one(version: String, genome: Dictionary, body: String) -> Array:
	Seq.version = version
	var world := build_scene()
	var isl := FakeIsland.new()
	world.add_child(isl)
	var host = make_host(isl, genome)
	var cam := Camera3D.new()
	isl.add_child(cam)
	cam.current = true
	var fwd := Vector3(sin(0.5), 0, cos(0.5))
	cam.global_position = -fwd * 5.5 + Vector3(0, 2.2, 0)
	cam.look_at(Vector3(0, 0.4, 0))
	isl.camera = cam
	isl.hosts[0] = host
	var rest_t = host.global_transform
	var seq = Seq.new()
	seq.start(isl, true)
	seq.set_process(false)
	var tiles: Array = []
	var t := 0.0
	for m in marks:
		while t < m - 0.0001:
			var dt := minf(1.0 / 30.0, m - t)
			seq._process(dt)
			t += dt
		tiles.append(await grab())
	var guard := 0
	while not seq.done and guard < 240:     # run on to the end (3.6 s for wriggle / burst, 5.4 s for the peck): it must hand the host back
		seq._process(1.0 / 30.0)
		guard += 1
	var report := {"version": version, "body": body, "done": seq.done}
	var was_done: bool = seq.done
	await settle(1)
	report["end_rest"] = host.global_transform.is_equal_approx(rest_t) if was_done else host.global_transform.origin.distance_to(rest_t.origin) < 0.05
	report["end_basis_delta"] = (host.global_transform.basis.x - rest_t.basis.x).length() + (host.global_transform.basis.y - rest_t.basis.y).length() + (host.global_transform.basis.z - rest_t.basis.z).length()
	report["hold_cleared"] = not host.has_meta(&"hatch_hold")
	var box: AABB = host.body.rest_aabb()
	report["aabb"] = box.size
	last_report = report
	if is_instance_valid(seq) and not seq.done:
		seq._finish()
	world.queue_free()
	await settle(2)
	return tiles

func _run() -> void:
	var bodies := ["starter", "hero4", "hexa", "biped", "legless"]
	var versions := ["current", "wriggle", "burst", "peck"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("bodies="): bodies = a.substr(7).split(",")
		elif a.begins_with("versions="): versions = a.substr(9).split(",")
		elif a.begins_with("tw="):
			TW = int(a.substr(3))
			TH = TW * 3 / 4
		elif a.begins_with("marks="):
			marks = []
			for s in a.substr(6).split(","): marks.append(float(s))
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1024, 768)
	var fails := 0
	for body in bodies:
		var genome = body_genome(body)
		var sheet := Image.create(TW * marks.size(), TH * versions.size(), false, Image.FORMAT_RGB8)
		var row := 0
		for v in versions:
			var tiles: Array = await run_one(v, genome, body)
			for i in tiles.size():
				sheet.blit_rect(tiles[i], Rect2i(0, 0, TW, TH), Vector2i(i * TW, row * TH))
			row += 1
			print("REPORT ", last_report)
			# `current` leaves the host yawed by its shake until the island rewrites the basis next frame (no island here): not a failure
			if not (last_report.done and last_report.hold_cleared and (v == "current" or (last_report.end_rest and last_report.end_basis_delta < 0.001))):
				fails += 1
		sheet.save_jpg(out_dir.path_join("hatch_%s.jpg" % body), 0.8)
		print("wrote ", body)
	print("hatch sheet: %d failures" % fails)
	quit(1 if fails else 0)
