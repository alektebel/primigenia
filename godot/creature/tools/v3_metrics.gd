extends SceneTree
## Mouth v3 acceptance numbers for Merodeador (prints `METRIC {json}` lines): triangles, draws, S1 (open edges), S2 (pattern jump across the join),
## L1 (teeth outside the closed lips), head growth per axis, and where the other parts sit. Run with MOUTH_V3=1 and without, same env otherwise.
const Ex := preload("res://creature/exemplars.gd")
const ActionRig := preload("res://actions/action_rig.gd")

func _initialize() -> void:
	_run.call_deferred()

func _key(p: Vector3) -> String:
	return "%d,%d,%d" % [roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0)]

func _run() -> void:
	Ex.NEW_MOUTH = OS.get_environment("V3_OLD") != "1"
	var gid := OS.get_environment("V3_ID") if OS.get_environment("V3_ID") != "" else "merodeador"
	if OS.get_environment("V3_LOOK") != "":
		preload("res://creature/fauces.gd").look_override = OS.get_environment("V3_LOOK")
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % gid))
	var out := {}
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		c.pose_legs_rest()
		ActionRig.apply_parts(c, {"parts": {"jaw": 0.0, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
		var m := {}
		var last := Creature.NC + Creature.NSP - 1
		var fr: Dictionary = c.frames[last]
		var O: Vector3 = c.rest[last]
		var Hb := Basis(fr["s"], fr["u"], fr["t"])
		var geo: CreatureGeo = c._body_geo
		# tris and draws
		var body_t := geo.idx.size() / 3
		var draws := 0
		var tris_all := 0
		var node: Node3D = null
		for p in c.parts:
			if (p.type == "fauces" or (p.node as Node3D).has_meta("v3")) and int(p.side) == 1:
				node = p.node
		var part_t := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			if mesh == null:
				continue
			draws += mesh.get_surface_count()
			var n := 0
			for s in mesh.get_surface_count():
				var a: Array = mesh.surface_get_arrays(s)
				n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else 0
			tris_all += n
			if node != null and node.is_ancestor_of(mi):
				part_t += n
			if str(mi.name) == "MouthLining":
				m["lining_tris"] = n
		m["body_tris"] = body_t
		m["part_tris"] = part_t
		m["tris_all"] = tris_all
		m["draws"] = draws
		# head bbox per axis in the head frame: rings last-8..last + everything welded at the front (verts with z beyond ring)
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for i in geo.pos.size():
			var q: Vector3 = Hb.inverse() * (geo.pos[i] - O)
			if q.z < -.05:
				continue
			mn = mn.min(q)
			mx = mx.max(q)
		m["head_min"] = [mn.x, mn.y, mn.z]
		m["head_max"] = [mx.x, mx.y, mx.z]
		# width / height of the join ring and of the rings behind it
		var rings := []
		for i in range(last - 3, last + 1):
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := Vector3(-1e9, -1e9, -1e9)
			for j in Creature.RN:
				var q: Vector3 = Hb.inverse() * (geo.pos[i * Creature.RN + j] - c.rest[i])
				lo = lo.min(q)
				hi = hi.max(q)
			rings.append([hi.x - lo.x, hi.y - lo.y])
		m["ring_wh"] = rings
		# head length reference: the head bone's span starts about 8 rings behind the join
		m["ring_z_back8"] = ((c.rest[last - 8] as Vector3) - O).dot(fr["t"])
		# parts
		var pp := {}
		for p in c.parts:
			var gp: Vector3 = (p.node as Node3D).global_transform.origin
			pp["%s%d" % [p.type, int(p.side)]] = [gp.x, gp.y, gp.z]
		m["parts"] = pp
		# S1: open edges of body head triangles + lining (position-welded), ignoring the cut at the far end of the head
		var edges := {}
		var degenerate := 0
		var add_tri := func(a: Vector3, b: Vector3, d: Vector3) -> void:
			if ((b - a).cross(d - a)).length_squared() < 1e-14:
				degenerate += 1
				return
			var ks := [_key(a), _key(b), _key(d)]
			for e in 3:
				var k1: String = ks[e]
				var k2: String = ks[(e + 1) % 3]
				var ek := k1 + "|" + k2 if k1 < k2 else k2 + "|" + k1
				edges[ek] = int(edges.get(ek, 0)) + 1
		var mesh_b: ArrayMesh = c.body_mesh.mesh
		var ab: Array = mesh_b.surface_get_arrays(0)
		var pv: PackedVector3Array = ab[Mesh.ARRAY_VERTEX]
		var pi: PackedInt32Array = ab[Mesh.ARRAY_INDEX]
		var cut_ring := last - 8
		for q in range(0, pi.size(), 3):
			var a := pi[q]
			var b := pi[q + 1]
			var d := pi[q + 2]
			# only triangles of the head region: any vertex after the cut ring (or an appended vertex)
			if a < (cut_ring + 1) * Creature.RN and b < (cut_ring + 1) * Creature.RN and d < (cut_ring + 1) * Creature.RN:
				continue
			add_tri.call(pv[a], pv[b], pv[d])
		var lm := c.skeleton.find_child("MouthLining", false, false)
		if lm != null:
			var al: Array = (lm as MeshInstance3D).mesh.surface_get_arrays(0)
			var lv: PackedVector3Array = al[Mesh.ARRAY_VERTEX]
			var li: PackedInt32Array = al[Mesh.ARRAY_INDEX]
			for q in range(0, li.size(), 3):
				add_tri.call(lv[li[q]], lv[li[q + 1]], lv[li[q + 2]])
		var open := 0
		var open_far := 0
		var z_cut: float = (Hb.inverse() * (c.rest[cut_ring] - O)).z
		var z_cut2: float = (Hb.inverse() * (c.rest[cut_ring + 1] - O)).z
		var over := 0
		for k in edges:
			var cnt: int = edges[k]
			if cnt == 1:
				var pt := (k.split("|")[0] as String).split(",")
				var z := ((Hb.inverse() * (Vector3(float(pt[0]), float(pt[1]), float(pt[2])) / 20000.0 - O)).z)
				if z < z_cut + .5 * (z_cut2 - z_cut):   # the far cut ring (scaled to this head)
					open_far += 1
				else:
					open += 1
					var pt2 := (k.split("|")[1] as String).split(",")
					print("OPENEDGE H ", (Hb.inverse() * (Vector3(float(pt[0]), float(pt[1]), float(pt[2])) / 20000.0 - O)).snappedf(.001), " -> ", (Hb.inverse() * (Vector3(float(pt2[0]), float(pt2[1]), float(pt2[2])) / 20000.0 - O)).snappedf(.001))
			elif cnt > 2:
				over += 1
				var q1 := (k.split("|")[0] as String).split(",")
				var q2 := (k.split("|")[1] as String).split(",")
				print("NONMANIFOLD x%d H " % cnt, (Hb.inverse() * (Vector3(float(q1[0]), float(q1[1]), float(q1[2])) / 20000.0 - O)).snappedf(.001), " -> ", (Hb.inverse() * (Vector3(float(q2[0]), float(q2[1]), float(q2[2])) / 20000.0 - O)).snappedf(.001))
		m["S1_open_edges"] = open
		m["S1_open_edges_at_cut"] = open_far
		m["S1_nonmanifold"] = over
		m["S1_degenerate_dropped"] = degenerate
		# S2: pattern jump across the join: UV change per edge length on edges between ring `last` and the first appended ring vs the body median
		var uvs: PackedVector2Array = geo.uv
		var ratios := []
		var jr := []
		for q in range(0, geo.idx.size(), 3):
			for e in 3:
				var a := geo.idx[q + e]
				var b := geo.idx[q + (e + 1) % 3]
				var l := geo.pos[a].distance_to(geo.pos[b])
				if l < 1e-4:
					continue
				var r := uvs[a].distance_to(uvs[b]) / l
				ratios.append(r)
				var ia := a / Creature.RN
				var ib := b / Creature.RN
				if (a < (last + 1) * Creature.RN and b >= (last + 1) * Creature.RN) or (b < (last + 1) * Creature.RN and a >= (last + 1) * Creature.RN) or (ia == last and ib == last):
					jr.append(r)
					if r > 2.0:
						print("JOIN r=%.2f at H %s" % [r, str((Hb.inverse() * (geo.pos[a] - O)).snappedf(.001))])
		ratios.sort()
		jr.sort()
		if not ratios.is_empty():
			m["S2_median_uv_per_m"] = ratios[ratios.size() / 2]
		if not jr.is_empty():
			m["S2_join_max_uv_per_m"] = jr[jr.size() - 1]
			m["S2_join_median_uv_per_m"] = jr[jr.size() / 2]
		# L1: closed mouth: upper-tooth vertices below the lower lip margin (outside the lips) other than the declared canine window
		if node != null and node.has_meta("v3_craneo"):
			var cr = node.get_meta("v3_craneo")
			var outside := 0
			var window := 0
			var total := 0
			for mi in node.find_children("Tooth*", "MeshInstance3D", true, false):
				var tg: CreatureGeo = mi.get_meta("geo")
				for t in mi.get_meta("teeth", []):
					var upper: bool = t.upper
					for vi in range(int(t.v0), int(t.v1)):
						var w: Vector3 = mi.global_transform * tg.pos[vi]
						var h: Vector3 = (cr.Hf as Basis).inverse() * (w - cr.Of)
						total += 1
						var ylz: float = cr.yl(h.z)
						# outside the lips = beyond the OTHER lip's half-width (an upper tooth below the lower lip line and wider than the lower lip), or in front of the nose
						if upper and h.z > 0.0 and ((h.y < ylz - .011 * cr.k and absf(h.x) > cr.w_lo(h.z) - .004 * cr.k) or h.z > cr.zn):
							# only the looks with big fangs show them closed (cat, hyena); grazers and omnivores hide every tooth (A250)
							if str(t.kind) in cr.P.get("window", []):
								window += 1
							else:
								outside += 1
								print("L1OUT upper ", t.id, " ", t.kind, " H ", h.snappedf(.001))
						elif (not upper) and h.z > 0.0 and ((h.y > ylz + .011 * cr.k and absf(h.x) > cr.w_up(h.z) + cr.pad_of(h.z) - .004 * cr.k) or h.z > cr.zn):
							outside += 1
							print("L1OUT lower ", t.id, " ", t.kind, " H ", h.snappedf(.001), " zn ", cr.zn)
			m["L1_teeth_vertices_outside_lips"] = outside
			m["L1_canine_window_vertices"] = window
			m["v3_report"] = (node.get_meta("v3_report") as Dictionary)
		out[tier] = m
		c.free()
		await process_frame
	print("METRIC ", JSON.stringify(out))
	quit()
