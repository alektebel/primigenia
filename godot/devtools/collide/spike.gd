extends SceneTree
const H := preload("res://actions/test/harness.gd")
func _initialize() -> void:
	_run.call_deferred()
func _manual(c: Creature, mi: Node3D) -> Transform3D:
	var chain := Transform3D.IDENTITY
	var n: Node = mi
	while n != null and not (n is BoneAttachment3D) and n != c:
		chain = (n as Node3D).transform * chain
		n = n.get_parent()
	if n is BoneAttachment3D:
		return c.skeleton.global_transform * c.skeleton.get_bone_global_pose((n as BoneAttachment3D).bone_idx) * chain
	return mi.global_transform
func _run() -> void:
	# triangle mesh orientation
	var bm := BoxMesh.new()
	var faces := bm.get_faces()
	var tm := TriangleMesh.new()
	print("create ", tm.create_from_faces(faces))
	var r := tm.intersect_ray(Vector3(0, 0, 5), Vector3(0, 0, -1))
	print("outside ray ", r)
	var r2 := tm.intersect_ray(Vector3(0, 0, 0), Vector3(0, 0, -1))
	print("inside ray ", r2)
	var raw := H.load_raw()
	var h = H.new()
	h.build(root, OS.get_cmdline_user_args()[0], raw)
	h.run(0.5)
	var c: Creature = h.c
	h.pos = Vector3(0, 0, 0)
	var maxerr := 0.0
	for k in 120:
		h.vel = Vector3(0, 0, 2.0)
		h.pos += h.vel / 60.0
		h.frame(1.0 / 60.0)
	await process_frame
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi == c.body_mesh: continue
		var a: Transform3D = mi.global_transform
		var b := _manual(c, mi)
		var e := (a.origin - b.origin).length() + (a.basis.x - b.basis.x).length()
		maxerr = maxf(maxerr, e)
		if e > 0.01 and "@503" in str(mi.name):
			var n: Node = mi
			while n != c:
				print("   ", n.name, " ", n.get_class(), " tl=", (n as Node3D).top_level, " o=", (n as Node3D).transform.origin, " g=", (n as Node3D).global_transform.origin)
				n = n.get_parent()
		if e > 0.01: print(c.get_path_to(mi), " err ", e, " a ", a.origin, " b ", b.origin)
	print("max err global vs manual ", maxerr, " creature pos ", c.global_position)
	var t0 := Time.get_ticks_usec()
	for k in 100:
		h.frame(1.0 / 60.0)
	print("frame us ", (Time.get_ticks_usec() - t0) / 100.0)
	print("bind ", c.body_mesh.skin.get_bind_count(), " bones ", c.skeleton.get_bone_count())
	quit()
