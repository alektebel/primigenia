extends SceneTree
## Stills and a turning clip of ONE creature's eyes, for the "ahora | ajustado" page (round: sunk eyes, 2026-12-22). Run once per tree (HEAD overlay, working tree):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path <godot> --script res://creature/tools/eye_sunk_shots.gd -- <outdir> <genome res path> [clip]
## Writes <outdir>/<view>-<rest|blink>.jpg for front, q34 (three quarter), side, game (whole creature at game distance); with "clip", frames clip/0000.jpg...
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var clip := a.size() > 2 and a[2] == "clip"
	root.get_node("Game").settings.quality = "high"
	var stage := CreaturePreview.new(self, Vector2i(480, 360))
	var c := Creature.new()
	stage.world_root.add_child(c)
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	if str(a[1]).ends_with("e_first.json"):
		doc.parts.append({"type": "ojo", "t": .90, "ang": 1.0, "size": .3})
	assert(c.load_genome(doc).ok)
	for k in 5:
		await process_frame
	var eyes := c.parts.filter(func(p): return p.type in ["ojo", "tallo", "eye_stalk"])
	var e: Node3D = eyes[0].node
	var target := e.global_position + e.global_basis.z.normalized() * .015
	var radius: float = eyes[0].mount_radius
	if eyes[0].type != "ojo":
		var box := AABB(target, Vector3.ZERO)
		for m in e.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(m.global_transform * m.mesh.get_aabb())
		target = box.get_center()
		radius = box.size.length() * .44
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			lo = lo.min(b.get_endpoint(k))
			hi = hi.max(b.get_endpoint(k))
	var mid := (lo + hi) * .5
	var big := maxf(maxf(hi.y - lo.y, hi.z - lo.z), hi.x - lo.x) * .5
	var sign_x := signf(target.x)
	for state in ["rest", "blink"]:
		for m in c.find_children("Lids", "MeshInstance3D", true, false):
			(m as MeshInstance3D).set_blend_shape_value(0, 1.0 if state == "blink" else 0.0)
		for v in [["front", 0.0], ["q34", .85], ["side", PI / 2]]:
			stage.orbit(target, sign_x * float(v[1]), .015, radius * 12, 9)
			(await stage.capture(self, 4)).save_jpg("%s/%s-%s.jpg" % [out, v[0], state], .95)
		stage.orbit(mid, .62, .22, big / tan(deg_to_rad(15.0)) * 1.05, 30.0)
		(await stage.capture(self, 3)).save_jpg("%s/game-%s.jpg" % [out, state], .93)
	for m in c.find_children("Lids", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_blend_shape_value(0, 0.0)
	if clip and eyes.size() > 1:
		# 5 s at 12 fps: the head seen from -80 to +80 degrees, pitch a little above the eyes.
		var head: Vector3 = (eyes[0].node.global_position + eyes[1].node.global_position) * .5
		var n := 60
		for i in n:
			stage.orbit(head, lerpf(-1.4, 1.4, float(i) / (n - 1)), .12, radius * 17, 24.0)
			(await stage.capture(self, 2)).save_jpg("%s/clip-%04d.jpg" % [out, i], .9)
	c.free()
	quit()
