extends SceneTree
## Stills and clip frames of the winged creatures (docs/briefs/wings.md). Software GL only.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot \
##     --script res://devtools/tools/wings_shots.gd -- <genome.json> <out_dir> <frame.json> [stills|clip|stats|sheet:<wing look>]
## The camera of the first run is written to <frame.json>; later runs (the "after") reuse it. Poses go through the real hooks:
## "folded" = the action layer at rest, "spread" = the flight glide pose, "up"/"down" = the ends of the beat.
const LocoWing := preload("res://locomotion/loco_wing.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const DrawMerge := preload("res://creature/draw_merge.gd")
const SIZE := Vector2i(640, 480)
const BG := Color("8fa3b0")

var vp: SubViewport
var cam: Camera3D
var animal: Creature
var wing: LocoWing
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	out = args[1]
	var frame_file: String = args[2]
	var mode: String = args[3] if args.size() > 3 else "stills"
	DirAccess.make_dir_recursive_absolute(out)
	CreatureJoints.level = 3
	_stage()
	animal = Creature.new()
	vp.add_child(animal)
	animal.build(g)
	animal.pose_legs_rest()
	DrawMerge.merge(animal)
	await process_frame
	var infos := []
	for e in animal.parts:
		if e.node.has_meta("wing_info"):
			infos.append(e.node.get_meta("wing_info"))
	if infos.is_empty():
		push_error("no wings on this creature")
		quit(1)
		return
	wing = LocoWing.new(30.0, infos[0])
	_stats()
	if mode == "stats":
		quit()
		return
	var fr := _framing(frame_file)
	if mode == "clip":
		await _clip(fr)
	else:
		for pose in ["folded", "spread", "up", "down"]:
			_pose(pose)
			for view in ["side", "front", "top", "3q", "game"]:
				await _shot("%s_%s" % [pose, view], view, fr, pose != "folded")
	quit()


func _stage() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff5eb")
	env.ambient_light_energy = .7
	cam = Camera3D.new()
	cam.environment = env
	cam.near = .02
	vp.add_child(cam)
	for rot in [Vector3(-48, 34, 0), Vector3(-15, -140, 0)]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.rotation_degrees = rot
		light.light_energy = 1.2 if rot.y > 0 else .6
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("7d8a62")
	fm.roughness = 1.0
	floor_mesh.material_override = fm
	floor_mesh.name = "floor"
	vp.add_child(floor_mesh)


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _framing(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	_pose("folded")
	var shown := []
	for e in animal.parts:
		if e.node.has_meta("wing_info"):
			e.node.visible = false
			shown.append(e.node)
	var body := _bounds(animal)
	for n in shown:
		n.visible = true
	_pose("spread")
	var all := _bounds(animal)
	var fr := {"body_c": [body.get_center().x, body.get_center().y, body.get_center().z], "body_r": body.size.length() * .5,
		"all_r": all.size.length() * .5, "h": body.size.y}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(fr))
	return fr


func _pose(name: String) -> void:
	ActionRig.reset(animal)
	animal.position = Vector3.ZERO
	var w := LocoWing.new(30.0, wing.info)
	match name:
		"spread":
			w.step(0.0, {"mode": "glide"})
			LocoWing.apply(animal, w.channels())
		"up", "down":
			w.step(0.0, {"mode": "flap"})
			w.phase = 0.0 if name == "up" else float(w.info.get("down", LocoWing.DOWNSTROKE))
			LocoWing.apply(animal, w.channels())


func _camera(view: String, fr: Dictionary, open: bool, close := 1.0) -> void:
	var c := Vector3(fr.body_c[0], fr.body_c[1], fr.body_c[2]) + animal.position
	var r: float = fr.all_r if open else maxf(float(fr.body_r) * 1.15, .25)
	var dir: Vector3 = {"side": Vector3(1, .06, 0), "front": Vector3(0, .06, 1), "top": Vector3(0.001, 1, 0),
		"3q": Vector3(.75, .5, .75), "game": Vector3(.35, sin(deg_to_rad(15.0)), -1)}[view]
	dir = dir.normalized()
	var up := Vector3(0, 0, 1) if view == "top" else Vector3.UP
	cam.fov = 30.0
	var dist := r / sin(deg_to_rad(cam.fov) * .5) * 1.02
	if view == "game":   # the chase camera's rule: max(1.6 m, 4 body heights), elevation 15 degrees, fov 48 (approximation)
		cam.fov = 48.0
		dist = maxf(1.6, 4.0 * float(fr.h))
		if open:
			dist = maxf(dist, r * 2.4)
	cam.position = c + dir * dist * close
	cam.look_at(c, up)


func _save(path: String) -> void:
	for k in 2:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_jpg(path, .9)


func _shot(name: String, view: String, fr: Dictionary, open: bool) -> void:
	animal.position = Vector3(0, float(fr.all_r) * .6, 0) if open else Vector3.ZERO
	(vp.get_node("floor") as Node3D).visible = view != "top" or not open
	_camera(view, fr, open)
	await _save("%s/%s.jpg" % [out, name])


## 30 fps: rest 0.8 s, take off (unfold), glide 0.7 s, flap 2.4 s, glide, land (fold), rest.
func _clip(fr: Dictionary) -> void:
	var dt := 1.0 / 30.0
	var w := LocoWing.new(30.0, wing.info)
	var script := [["ground", .8], ["glide", .7], ["flap", 2.4], ["glide", .5], ["ground", 1.2]]
	ActionRig.reset(animal)
	var n := 0
	var lift := float(fr.all_r) * .6
	for seg in script:
		for i in int(round(float(seg[1]) / dt)):
			w.step(dt, {"mode": seg[0]})
			ActionRig.reset(animal)
			LocoWing.apply(animal, w.channels())
			animal.position = Vector3(0, lift * w.deploy + w.bob() * w.deploy, 0)
			var base: Vector3 = animal.position
			_camera("3q", fr, true, .62)
			await _save("%s/a_%04d.jpg" % [out, n])
			animal.position = base
			_camera("front", fr, true, .7)
			await _save("%s/b_%04d.jpg" % [out, n])
			n += 1


## Triangles and draw calls (mesh instances) of each wing part, as the game draws it (after DrawMerge).
func _stats() -> void:
	for e in animal.parts:
		if not e.node.has_meta("wing_info"):
			continue
		var tris := 0
		var draws := 0
		var names := []
		for mi in e.node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible:
				continue
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				draws += 1
		# pieces the merge moved into the bone attachment of this part are counted through the whole animal
		print("WING side=%d type=%s tris=%d meshes=%d info=%s" % [int(e.side), e.type, tris, draws, JSON.stringify(e.node.get_meta("wing_info"))])
	var total := 0
	var total_tris := 0
	for mi in animal.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		for s in mi.mesh.get_surface_count():
			total += 1
			total_tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("CREATURE draws=%d tris=%d" % [total, total_tris])
