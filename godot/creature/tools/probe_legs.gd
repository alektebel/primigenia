extends SceneTree
## Leg and foot probe (feet-result.md, rules in tools/eval/looks/legs.json, run by tools/eval/eval_legs.py). Headless, no rendering.
##   godot --headless --path godot --script res://creature/tools/probe_legs.gd -- <out.json> <ids,comma,separated> <legacy 0|1> <form -1|0|1|2> [leg types, default zanca] [walk 0|1] [slope 0|1]
## [quality: low] as 8th argument builds the low tier.
## Per leg (the first of each type per creature): static measures from the built meshes at rest, then (walk=1) a walk of the locomotion
## controller with the foot's lowest vertex against the ground and the planted foot's drift.
const ZancaLeg := preload("res://creature/zanca_leg.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")

func _initialize() -> void:
	_run.call_deferred()

func _meshes(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)

## Vertices of a mesh in the frame of `frame` (a Node3D ancestor or the node itself), via the node transforms below it.
func _verts(mi: MeshInstance3D, frame: Node3D) -> PackedVector3Array:
	var geo = mi.get_meta("geo", null)
	var out := PackedVector3Array()
	if geo == null:
		return out
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n != null and n != frame:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	for v in (geo as CreatureGeo).pos:
		out.append(xf * v)
	return out

func _tris(mi: MeshInstance3D, frame: Node3D) -> Array:
	var geo := mi.get_meta("geo") as CreatureGeo
	var v := _verts(mi, frame)
	var out := []
	for i in range(0, geo.idx.size(), 3):
		out.append([v[geo.idx[i]], v[geo.idx[i + 1]], v[geo.idx[i + 2]]])
	return out

## Shader factor of the lower limb at u (skin_common.gdshaderinc, muscle mode): the radius the eye sees over the mesh radius.
static func shin_k(u: float, flex := 0.0) -> float:
	return 1.0 + sin(PI * u) * (.07 + .34 * flex) * .8 - smoothstep(.55, 1.0, u) * .18

func _girth(node: Node3D, len: float, u0: float, u1: float, lower: bool) -> float:
	# smallest (lower) or largest (upper) over the slices of the band of the mean of the half width in x and half depth in z
	var slices := 12
	var best := 1e9 if lower else 0.0
	for s in slices:
		var u := lerpf(u0, u1, float(s) / (slices - 1))
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := -lo
		var band := len * .03
		var hit := false
		for mi in _meshes(node):
			for v in _verts(mi, node):
				if absf(-v.y - u * len) <= band:
					lo = lo.min(v)
					hi = hi.max(v)
					hit = true
		if not hit:
			continue
		var g := ((hi.x - lo.x) * .5 + (hi.z - lo.z) * .5) * .5
		g *= shin_k(u) if lower else 1.0
		best = minf(best, g) if lower else maxf(best, g)
	return best

func _project_area(tris: Array, down: bool, ymax: float, nymax: float) -> float:
	var a := 0.0
	for t in tris:
		if down and (maxf(t[0].y, maxf(t[1].y, t[2].y)) > ymax):
			continue
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
		var len := n.length()
		if len < 1e-12:
			continue
		n /= len
		if down and n.y > nymax:
			continue
		if not down and n.y < .2:
			continue
		a += absf(len * .5 * n.y)
	return a

func _leg_static(c: Creature, l: CreatureLegChain) -> Dictionary:
	var w := l.width
	var res := {"type": l.type, "w": w, "a": l.upper_length, "b": l.lower_length, "S": c._load_per_leg()}
	var tl := l.total_length()
	res["thigh_girth"] = _girth(l.upper, l.upper_length, .1, .6, false)
	var cannon := _girth(l.lower, l.lower_length, .6, .95, true)
	res["cannon_girth"] = cannon
	res["taper"] = res["thigh_girth"] / maxf(cannon, 1e-6)
	# heel: the mesh named Heel when there is one (zanca), else the ankle; height above the sole, over the leg length, in the rest stance
	c.pose_legs_rest()
	var ankle_world: Vector3 = l.ankle
	var heel_y: float = ankle_world.y
	for mi in _meshes(l.lower):
		if mi.has_meta("heel_local"):
			heel_y = (l.lower.transform * (mi.transform * (mi.get_meta("heel_local") as Vector3))).y
	res["heel_share"] = (heel_y - (ankle_world.y - w * .6)) / tl
	# foot, in its own frame
	var ft := l.foot
	var ymin := 1e9
	var all_tris := []
	for mi in _meshes(ft):
		for v in _verts(mi, ft):
			ymin = minf(ymin, v.y)
		all_tris.append_array(_tris(mi, ft))
	var contact := _project_area(all_tris, true, ymin + .05 * w, -.3)
	var S: float = res["S"]
	res["contact_area"] = contact
	res["contact_over_S2"] = contact / maxf(S * S, 1e-9)
	res["foot_min_y"] = ymin
	var flo := Vector3(1e9, 1e9, 1e9)
	var fhi := -flo
	for mi in _meshes(ft):
		for v in _verts(mi, ft):
			flo = flo.min(v)
			fhi = fhi.max(v)
	res["foot_len_over_w"] = (fhi.z - flo.z) / w
	res["foot_wid_over_w"] = (fhi.x - flo.x) / w
	res["foot_height_over_w"] = (fhi.y - flo.y) / w
	res["foot_front_over_w"] = fhi.z / w
	# toes: groups named Digit*/Hoof* (new), else the mesh pieces of the beak material (old cones)
	var toes := []
	for ch in ft.get_children():
		if ch is Node3D and (str(ch.name).begins_with("Digit") or str(ch.name).begins_with("Hoof")):
			toes.append(ch)
	var widths := []
	var angles := []
	var count := 0
	if not toes.is_empty():
		for d in toes:
			var best_w := 0.0
			var cen := Vector3()
			var cn := 0
			var lenz := 0.0
			for mi in _meshes(d):
				var tr := _tris(mi, d)
				var vs := _verts(mi, d)
				var zl := 0.0
				var z0 := 1e9
				var z1 := -1e9
				for v in vs:
					z0 = minf(z0, v.z)
					z1 = maxf(z1, v.z)
				zl = z1 - z0
				if zl > 1e-5 and str(mi.name) in ["Toe", "FlexorAndSheath", "HoofWall", "Pastern"]:
					best_w = maxf(best_w, _project_area(tr, false, 0.0, 0.0) / zl)
				for v in vs:
					cen += v
					cn += 1
			var local_c: Vector3 = (d as Node3D).transform * (cen / maxi(cn, 1))
			if local_c.z > 0.0:
				count += 1
				widths.append(best_w / w)
				angles.append(rad_to_deg(atan2(absf(local_c.x - d.position.x), local_c.z - d.position.z)) + rad_to_deg(l.toe_out))
	else:
		for mi in _meshes(ft):
			if mi.material_override == c.materials.beak:
				var vs := _verts(mi, ft)
				var cen := Vector3()
				var z0 := 1e9
				var z1 := -1e9
				for v in vs:
					cen += v
					z0 = minf(z0, v.z)
					z1 = maxf(z1, v.z)
				cen /= maxi(vs.size(), 1)
				if cen.z > 0.0:
					count += 1
					var zl: float = maxf(z1 - z0, 1e-5)
					widths.append(_project_area(_tris(mi, ft), false, 0.0, 0.0) / zl / w)
					angles.append(rad_to_deg(atan2(absf(cen.x - mi.position.x), cen.z - mi.position.z)) + rad_to_deg(l.toe_out))
	res["toe_count"] = count
	res["toe_width_over_w"] = (widths.reduce(func(a, b): return a + b, 0.0) / maxi(widths.size(), 1))
	res["toe_angle_max_deg"] = 0.0 if angles.is_empty() else angles.max()
	var tri_n := 0
	for n in [l.upper, l.lower, l.foot]:
		for mi in _meshes(n):
			tri_n += (mi.get_meta("geo") as CreatureGeo).idx.size() / 3
	res["triangles"] = tri_n
	var parts := {}
	for n in [l.upper, l.lower, l.foot]:
		for mi in _meshes(n):
			var k := "%s/%s" % [n.name.get_slice("_", 2), mi.name if not str(mi.name).begins_with("@") else "mesh"]
			parts[k] = int(parts.get(k, 0)) + (mi.get_meta("geo") as CreatureGeo).idx.size() / 3
	res["tri_parts"] = parts
	return res

func _lowest(l: CreatureLegChain) -> float:
	var lo := 1e9
	for mi in _meshes(l.foot):
		var geo = mi.get_meta("geo", null)
		if geo == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = mi.global_transform
		for v in (geo as CreatureGeo).pos:
			lo = minf(lo, (xf * v).y)
	return lo

func _walk(c: Creature, froude: float, slope: bool) -> Dictionary:
	var desc := Adapter.loco_describe(c, 1.0)
	var morph = Morph.analyse(desc)
	var ground := func(x: float, z: float) -> float: return (z * .12 if slope else 0.0)   # 12 % uphill, a gentle slope
	var ctl = Ctl.new(morph, ground)
	ctl.reset(Vector3.ZERO, 0.0)
	var speed := sqrt(froude * 9.81 * maxf(morph.hip_height, .1))
	var pos := Vector3.ZERO
	var dt := 1.0 / 90.0
	var errs := []
	var slips := []
	var starts := {}
	var maxslip := 0.0
	var minerr := 1e9
	var maxerr := -1e9
	var frames := 0
	var run := {}
	for s in int(7.0 / dt):
		var v := Vector3(0, 0, speed * minf(1.0, float(s) / 45.0))
		pos += v * dt
		pos.y = float(ground.call(pos.x, pos.z))
		ctl.step(dt, pos, 0.0, v)
		Adapter.loco_apply(c, ctl.pose, desc, ground)
		if s < int(1.5 / dt):
			continue
		for j in desc.leg_ids.size():
			var l: CreatureLegChain = c.legs[desc.leg_ids[j]]
			var key := int(j)
			if ctl.pose.contact[j]:
				frames += 1
				var lowest := _lowest(l)
				var gy := float(ground.call(l.foot.global_position.x, l.foot.global_position.z))
				var err := lowest - gy
				minerr = minf(minerr, err)
				maxerr = maxf(maxerr, err)
				var p2 := Vector2(l.foot.global_position.x, l.foot.global_position.z)
				if not run.has(key):
					run[key] = p2
				else:
					maxslip = maxf(maxslip, p2.distance_to(run[key]))
			else:
				run.erase(key)
	return {"speed": speed, "contact_frames": frames, "lowest_min": minerr, "lowest_max": maxerr, "slip_max": maxslip}

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out_path := a[0]
	ZancaLeg.legacy = a[2] == "1"
	preload("res://creature/exemplars.gd").GRIP_OLD = OS.get_environment("PATA_OLD") == "1"   # the grip foot before the toe-edge polish
	ZancaLeg.form_override = int(a[3])
	var types: Array = (a[4] if a.size() > 4 else "zanca").split(",")
	var do_walk: bool = a.size() > 5 and a[5] == "1"
	var slope: bool = a.size() > 6 and a[6] == "1"
	if a.size() > 7 and a[7] == "low":   # the low tier: the Game autoload's settings.quality = low, as Exemplars.low_detail reads it
		var gn := root.get_node_or_null("Game")
		if gn != null:
			gn.settings["quality"] = "low"
	var rows := []
	for id in a[1].split(","):
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		for t in types:
			for l in c.legs:
				if l.type == t:
					var r := _leg_static(c, l)
					r["id"] = id
					if do_walk:
						r["walk"] = _walk(c, .22, slope)
						r["run"] = _walk(c, .8, slope)
					rows.append(r)
					break
		c.queue_free()
		# draw calls of the whole creature as the game draws it (CreatureCache merges the rigid pieces of one frame and material)
		var c2 := Creature.new()
		root.add_child(c2)
		c2.load_genome(JSON.stringify(g))
		preload("res://creature/draw_merge.gd").merge(c2)
		var draws := 0
		for mi in c2.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh != null and mi.is_visible_in_tree():
				draws += mi.mesh.get_surface_count()
		for r in rows:
			if r["id"] == id:
				r["draw_calls"] = draws
		c2.queue_free()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f.close()
	print("saved ", out_path, " ", rows.size())
	quit()
