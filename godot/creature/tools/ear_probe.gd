extends SceneTree
## Ear measurements for tools/eval/eval_ears.py (rules in tools/eval/looks/ears.json). Headless, no rendering.
##   godot --headless --path godot --script res://creature/tools/ear_probe.gd -- <old|new> <high,low> [creature ids (comma)] [family]
## One "PROBE {json}" line per creature (and tier), carrying one row per ear. Look only: nothing here touches the sim.
const Oreja := preload("res://creature/oreja.gd")
const EarLooks := preload("res://creature/ear_looks.gd")
const Exemplars := preload("res://creature/exemplars.gd")
const DrawMerge := preload("res://creature/draw_merge.gd")
const IDS := ["rondo", "zanco", "acechalunas", "starters/a_grazer", "starters/b_runner", "canon/atalaya", "canon/hondero", "canon/lanudo", "canon/odrero", "canon/saltarroca"]
const HEADS := ["ojo", "cuerno", "cresta", "romo", "jaw_nipper", "fauces", "pico", "asta", "pinzas", "tallo", "eye_stalk", "antena", "trompa"]
var c: Creature

func _initialize() -> void:
	_run.call_deferred()

func _genome(id: String) -> Dictionary:
	if id == "family":
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/a_grazer.json"))
		g.parts = g.parts.filter(func(p): return p.type == "ojo")
		g.parts.append({"type": "oreja", "t": .86, "ang": .55, "size": .5})
		g.name = "Family"
		return g
	var path := "res://game/data/%s.json" % id
	if id.begins_with("canon/"):
		path = "res://data/creatures/%s.json" % id
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var old := a[0] == "old"
	Oreja.NEW = not old
	Exemplars.NEW_MOUTH = OS.get_environment("CPORE_NEW_MOUTH") != "0"
	var tiers: PackedStringArray = a[1].split(",")
	var ids: Array = (a[2].split(",") if a.size() > 2 and a[2] != "" else IDS)
	var jobs := []
	for tier in tiers:
		for id in ids:
			jobs.append([tier, id, ""])
		if a.size() > 3 and a[3] == "family":
			for lk in EarLooks.ORDER:
				jobs.append([tier, "family", lk])
	for j in jobs:
		root.get_node("Game").settings.quality = j[0]
		EarLooks.look_override = j[2]
		var row := await _one(j[1], j[0], j[2], old)
		print("PROBE " + JSON.stringify(row))
	quit()

func _one(id: String, tier: String, look: String, old: bool) -> Dictionary:
	c = Creature.new()
	root.add_child(c)
	c.load_genome(_genome(id))
	await process_frame
	var inv := c.body_root.global_transform.affine_inverse()   # the body mesh and the rest pose live in body_root's frame (ground offset removed)
	var out := {"id": id, "tier": tier, "forced_look": look, "old": old, "ears": [], "name": str(c.genome.get("name", ""))}
	var cA: Color = c.materials.skin.get_shader_parameter("cA")
	var cB: Color = c.materials.skin.get_shader_parameter("cB")
	var cC: Color = c.materials.skin.get_shader_parameter("cC")
	out["palette"] = [[cA.r, cA.g, cA.b], [cB.r, cB.g, cB.b], [cC.r, cC.g, cC.b]]
	var ears := c.parts.filter(func(e): return str(e.type) == "oreja")
	var others := c.parts.filter(func(e): return str(e.type) in HEADS)
	var other_tris := []
	for e in others:
		other_tris.append(_tris(e.node, inv))
	var head_r := float(ears[0].mount_radius) if not ears.is_empty() else .15
	var body := _body_tris()
	for e in ears:
		var n: Node3D = e.node
		var tris := _tris(n, inv)
		var row := {"side": e.side}
		row["tris"] = tris.size() / 3
		var meta: Dictionary = n.get_meta("ear_info", {})
		var D := 2.0 * float(e.mount_radius)
		row["D"] = D
		var look_name := str(meta.get("look", ""))
		if old:
			look_name = EarLooks.look_for({}, str(c.genome.get("name", "")))
		row["look"] = look_name
		var P := EarLooks.params(look_name)
		row["len_lo"] = P.len_lo
		row["len_hi"] = P.len_hi
		var blade := _blade_tris(n, inv, old)
		var pca := _pca(blade)
		var ext: Vector3 = pca.ext
		var root_p: Vector3 = (inv * n.global_transform).origin
		var reach := 0.0
		for q_ in blade:
			reach = maxf(reach, q_.distance_to(root_p))
		row["length_over_D"] = reach / D
		row["width_over_length"] = ext.y / maxf(ext.x, 1e-6)
		row["thickness_over_width"] = 0.0
		row["closed_share"] = 0.0
		var th := _thickness(blade, pca)
		row["thickness_over_width"] = th.t / maxf(ext.y, 1e-6)
		row["closed_share"] = th.share
		row["cup_over_width"] = maxf(ext.z - 2.0 * th.t, 0.0) / maxf(ext.y, 1e-6)
		row["ellipse_iou"] = _ellipse_iou(blade, pca)
		row.merge(_weld(n, inv, body, head_r))
		row["colour"] = _colour(n, old)
		row["hits"] = _hits(blade, others, other_tris)
		row["fold_count"] = int(P.folds)
		row["draws"] = _draws(n)
		out.ears.append(row)
	if ears.size() >= 2:
		out["symmetry"] = _symmetry(ears, inv)
	var tt := 0
	var dr := 0
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.visible:
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var ix = arr[Mesh.ARRAY_INDEX]
				tt += (ix.size() if ix != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
	out["creature_tris"] = tt
	DrawMerge.merge(c)
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.visible:
			dr += mi.mesh.get_surface_count()
	out["creature_draws_merged"] = dr
	c.queue_free()
	await process_frame
	return out

# ---------------------------------------------------------------- geometry helpers

func _draws(n: Node3D) -> int:
	var k := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			k += mi.mesh.get_surface_count()
	return k

## Every triangle (creature space) of the meshes under `n`, as a flat PackedVector3Array (3 per triangle).
func _tris(n: Node3D, inv: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		out.append_array(_mesh_tris(mi, inv))
	return out

func _mesh_tris(mi: MeshInstance3D, inv: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var xf := inv * mi.global_transform
	for s in mi.mesh.get_surface_count():
		var arr: Array = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix = arr[Mesh.ARRAY_INDEX]
		if ix == null:
			continue
		for i in ix.size():
			out.append(xf * v[ix[i]])
	return out

## The blade (outer + inner skin + tuft) of the new ear; for the old ear everything above the root.
func _blade_tris(n: Node3D, inv: Transform3D, old: bool) -> PackedVector3Array:
	if old:
		return _tris(n, inv)
	var all := _tris(n, inv)
	var info: Dictionary = n.get_meta("ear_info", {})
	var root_p: Vector3 = (inv * n.global_transform).origin
	var out := PackedVector3Array()
	var cut := float(info.get("L", .3)) * .2
	for i in range(0, all.size(), 3):
		var cen := (all[i] + all[i + 1] + all[i + 2]) / 3.0
		if cen.distance_to(root_p) > cut:
			out.append_array([all[i], all[i + 1], all[i + 2]])
	return out

func _body_tris() -> PackedVector3Array:
	var g: CreatureGeo = c._body_geo
	var out := PackedVector3Array()
	for i in g.idx.size():
		out.append(g.pos[g.idx[i]])
	return out

## Principal axes of the vertices: `a` longest, `b` middle, `n` smallest; `ext` extents along them (x length, y width, z depth).
func _pca(tris: PackedVector3Array) -> Dictionary:
	var m := Vector3.ZERO
	for p in tris:
		m += p
	m /= maxf(tris.size(), 1)
	var cov := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	var xx := 0.0
	var xy := 0.0
	var xz := 0.0
	var yy := 0.0
	var yz := 0.0
	var zz := 0.0
	for p in tris:
		var d := p - m
		xx += d.x * d.x
		xy += d.x * d.y
		xz += d.x * d.z
		yy += d.y * d.y
		yz += d.y * d.z
		zz += d.z * d.z
	cov = Basis(Vector3(xx, xy, xz), Vector3(xy, yy, yz), Vector3(xz, yz, zz))
	# power iteration for the three axes
	var axes := []
	var cur := cov
	for k in 3:
		var v := Vector3(.57, .6, .55 + .1 * k).normalized()
		for it in 60:
			v = (cur * v).normalized()
		var lam := v.dot(cur * v)
		axes.append(v)
		cur = Basis(cur.x - lam * v * v.x, cur.y - lam * v * v.y, cur.z - lam * v * v.z)
	var b: Vector3 = (axes[1] - axes[0] * axes[0].dot(axes[1])).normalized()
	var n_: Vector3 = axes[0].cross(b).normalized()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in tris:
		var d := p - m
		var q := Vector3(d.dot(axes[0]), d.dot(b), d.dot(n_))
		lo = lo.min(q)
		hi = hi.max(q)
	return {"m": m, "a": axes[0], "b": b, "n": n_, "ext": hi - lo, "lo": lo, "hi": hi}

## Median thickness along the smallest axis over a grid of rays, and the share of rays that cross the mesh at least twice.
func _thickness(tris: PackedVector3Array, pca: Dictionary) -> Dictionary:
	var n: Vector3 = pca.n
	var a: Vector3 = pca.a
	var b: Vector3 = pca.b
	var lo: Vector3 = pca.lo
	var hi: Vector3 = pca.hi
	var ts := []
	var rays := 0
	var closed := 0
	var nu := 14
	var nv := 8
	for i in nu:
		for j in nv:
			var u := lerpf(lo.x, hi.x, (i + .5) / nu)
			var v := lerpf(lo.y, hi.y, (j + .5) / nv)
			var o: Vector3 = pca.m + a * u + b * v - n * (hi.z - lo.z + .1) * 2.0
			var hits := _ray_hits(tris, o, n)
			if hits.is_empty():
				continue
			rays += 1
			if hits.size() >= 2:
				closed += 1
				ts.append(hits[-1] - hits[0])
	ts.sort()
	return {"t": (ts[ts.size() / 2] if not ts.is_empty() else 0.0), "share": float(closed) / maxf(rays, 1)}

func _ray_hits(tris: PackedVector3Array, o: Vector3, d: Vector3) -> Array:
	var hits := []
	for i in range(0, tris.size(), 3):
		var t = Geometry3D.ray_intersects_triangle(o, d, tris[i], tris[i + 1], tris[i + 2])
		if t != null:
			hits.append((t as Vector3 - o).dot(d))
	hits.sort()
	return hits

## Intersection over union of the face-on silhouette of the blade against the ellipse with the same centre, area and spread.
func _ellipse_iou(tris: PackedVector3Array, pca: Dictionary) -> float:
	var G := 96
	var lo: Vector3 = pca.lo
	var hi: Vector3 = pca.hi
	var sx := (hi.x - lo.x) * 1.04
	var sy := (hi.y - lo.y) * 1.04
	var mask := PackedByteArray()
	mask.resize(G * G)
	var m: Vector3 = pca.m
	var pts := PackedVector2Array()
	for p in tris:
		var d: Vector3 = p - m
		pts.append(Vector2((d.dot(pca.a) - lo.x) / sx * G + .02 * G, (d.dot(pca.b) - lo.y) / sy * G + .02 * G))
	for i in range(0, pts.size(), 3):
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var p2 := pts[i + 2]
		var x0 := maxi(int(floor(minf(p0.x, minf(p1.x, p2.x)))), 0)
		var x1 := mini(int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))), G - 1)
		var y0 := maxi(int(floor(minf(p0.y, minf(p1.y, p2.y)))), 0)
		var y1 := mini(int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))), G - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				if Geometry2D.point_is_inside_triangle(Vector2(x + .5, y + .5), p0, p1, p2):
					mask[y * G + x] = 1
	var area := 0.0
	var cx := 0.0
	var cy := 0.0
	for y in G:
		for x in G:
			if mask[y * G + x] == 1:
				area += 1.0
				cx += x + .5
				cy += y + .5
	if area < 4.0:
		return 1.0
	cx /= area
	cy /= area
	var sxx := 0.0
	var sxy := 0.0
	var syy := 0.0
	for y in G:
		for x in G:
			if mask[y * G + x] == 1:
				var dx := x + .5 - cx
				var dy := y + .5 - cy
				sxx += dx * dx
				sxy += dx * dy
				syy += dy * dy
	sxx /= area
	sxy /= area
	syy /= area
	# ellipse with the same covariance: points with (d^T C^-1 d) <= 4 (a uniform ellipse has covariance a^2/4)
	var det := sxx * syy - sxy * sxy
	if det < 1e-9:
		return 0.0
	var inter := 0.0
	var uni := 0.0
	for y in G:
		for x in G:
			var dx := x + .5 - cx
			var dy := y + .5 - cy
			var q := (syy * dx * dx - 2.0 * sxy * dx * dy + sxx * dy * dy) / det
			var e := q <= 4.0
			var mk: bool = mask[y * G + x] == 1
			if e and mk:
				inter += 1.0
			if e or mk:
				uni += 1.0
	return inter / maxf(uni, 1.0)

## Distance of a point to the body mesh (signed: positive outside) and the surface normal there.
func _surface(p: Vector3, body: PackedVector3Array) -> Dictionary:
	var best := INF
	var bn := Vector3.UP
	var bq := p
	for i in range(0, body.size(), 3):
		var q := _closest(p, body[i], body[i + 1], body[i + 2])
		var d := p.distance_to(q)
		if d < best:
			best = d
			bq = q
			bn = (body[i + 1] - body[i]).cross(body[i + 2] - body[i]).normalized()
	return {"d": best, "n": bn, "q": bq}

func _closest(p: Vector3, a: Vector3, b: Vector3, c_: Vector3) -> Vector3:
	var ab := b - a
	var ac := c_ - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0 and d2 <= 0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0 and d1 >= 0 and d3 <= 0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c_
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0 and d5 <= d6:
		return c_
	var vb := d5 * d2 - d1 * d6
	if vb <= 0 and d2 >= 0 and d6 <= 0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0 and (d4 - d3) >= 0 and (d5 - d6) >= 0:
		return b + (c_ - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)

## Root weld: the ear's vertices that are within a head-radius share of the body surface (the root ring, or the line where the old disc
## cuts the skin): the smallest distance (floating if large), and how well their normals follow the body's (1 = tangent, the skin runs on).
func _weld(n: Node3D, inv: Transform3D, body: PackedVector3Array, head_r: float) -> Dictionary:
	var verts := []
	var norms := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf: Transform3D = inv * (mi as MeshInstance3D).global_transform
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in v.size():
				verts.append(xf * v[i])
				norms.append((xf.basis * nn[i]).normalized())
	# the vertices closest to the body: sort by a cheap distance to the nearest body vertex first (the body has ~1.5k triangles near the head)
	var cand := []
	var centre := Vector3.ZERO
	for v in verts:
		centre += v
	centre /= maxf(verts.size(), 1)
	var near := PackedVector3Array()
	for i in range(0, body.size(), 3):
		if body[i].distance_to(centre) < head_r * 6.0:
			near.append_array([body[i], body[i + 1], body[i + 2]])
	for i in verts.size():
		var sf := _surface(verts[i], near)
		cand.append([sf.d, i, sf.n])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	# the vertices that count for the join are those at the skin or just above it (not the skirt that runs on under it)
	var xf0: Transform3D = inv * n.global_transform
	var z_out := xf0.basis.z.normalized()
	var dots := 0.0
	var ring := 0
	for cd in cand:
		if cd[0] > head_r * .05:
			break
		var h := ((verts[cd[1]] as Vector3) - xf0.origin).dot(z_out)
		if OS.get_environment("EAR_DEBUG") != "":
			print("W d=%.4f h=%.4f dot=%.2f ear_n=%s body_n=%s" % [cd[0], h, (norms[cd[1]] as Vector3).dot(cd[2]), norms[cd[1]], cd[2]])
		if h >= -.003:
			dots += absf((norms[cd[1]] as Vector3).dot(cd[2]))
			ring += 1
	return {"root_gap_over_r": float(cand[0][0]) / head_r, "root_normal_dot": (dots / ring if ring > 0 else 0.0), "root_vertices": ring}

func _colour(n: Node3D, old: bool) -> Dictionary:
	var inner: Color
	var found := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("ear_inner"):
			inner = m.get_shader_parameter("col_pale")
			found = true
		elif old and m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("keratin") and not found:
			var r: Color = m.get_shader_parameter("root_col")
			var t: Color = m.get_shader_parameter("tip_col")
			inner = r.lerp(t, .5)
			found = true
	if not found:
		return {"found": false}
	var pal := []
	for k in ["cA", "cB", "cC"]:
		pal.append(c.materials.skin.get_shader_parameter(k))
	var dmin := 9.0
	for p in pal:
		dmin = minf(dmin, Vector3(inner.r - p.r, inner.g - p.g, inner.b - p.b).length())
	var la: Color = pal[0]
	return {"found": true, "palette_distance": dmin, "inner_lum": .2126 * inner.r + .7152 * inner.g + .0722 * inner.b, "skin_lum": .2126 * la.r + .7152 * la.g + .0722 * la.b}

## Share of the ear's mesh edges that cross a triangle of another head part (the ear running through an eye, a horn, a crest, the skull mouth).
func _hits(tris: PackedVector3Array, others: Array, other_tris: Array) -> Dictionary:
	var worst := 0.0
	var which := ""
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in tris:
		lo = lo.min(p)
		hi = hi.max(p)
	var box := AABB(lo, hi - lo).grow(.01)
	for k in others.size():
		var ot: PackedVector3Array = other_tris[k]
		var near := []
		for i in range(0, ot.size(), 3):
			var tb := AABB(ot[i], Vector3.ZERO).expand(ot[i + 1]).expand(ot[i + 2])
			if box.intersects(tb):
				near.append(i)
		if near.is_empty():
			continue
		var crossed := 0
		var edges := 0
		for i in range(0, tris.size(), 3):
			for e in 3:
				var a := tris[i + e]
				var b := tris[i + (e + 1) % 3]
				edges += 1
				for ti in near:
					if Geometry3D.segment_intersects_triangle(a, b, ot[ti], ot[ti + 1], ot[ti + 2]) != null:
						crossed += 1
						break
		var share := float(crossed) / maxf(edges, 1)
		if share > worst:
			worst = share
			which = str(others[k].type)
	return {"share": worst, "part": which}

## How far the two ears are from mirror images: the worst distance between a vertex of one and the nearest vertex of the mirrored other, over the ear length.
func _symmetry(ears: Array, inv: Transform3D) -> float:
	var a := _tris(ears[0].node, inv)
	var b := _tris(ears[1].node, inv)
	var worst := 0.0
	var step := maxi(a.size() / 120, 1)
	for i in range(0, a.size(), step):
		var p := a[i]
		p.x = -p.x
		var best := INF
		for q in b:
			best = minf(best, p.distance_squared_to(q))
		worst = maxf(worst, sqrt(best))
	var info: Dictionary = ears[0].node.get_meta("ear_info", {})
	var L := float(info.get("L", 0.0))
	if L <= 0.0:
		L = (_pca(a).ext as Vector3).x
	return worst / L
