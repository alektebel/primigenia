extends RefCounted
## Self-collision checker for one built Creature (brief docs/briefs/self-collision.md, tracker COLL-1, decision A250.2).
## Pure geometry, no rendering. Use:
##   var chk := CollideCheck.new(); chk.build(creature)          # once, creature at rest
##   chk.update(); var found := chk.run(ground_fn, contact_info)  # once per sampled pose
## `run` returns an Array of findings {cls, a, b, depth, at} (metres, world). Aggregation and thresholds live in collide_probe.gd.
##
## Method, in short (details: docs/briefs/self-collision-result.md):
##  * components = every visible MeshInstance3D of the creature, grouped in UNITS (a part, a leg segment, a growth).
##    The body tube is skinned on the CPU from the skeleton pose (the same bone x bind matrices the GPU uses).
##  * broad phase: world AABB per component. Narrow phase: Godot's TriangleMesh (C++ BVH): a set of surface points of one
##    component (<= PTS) is tested inside the other component's closed solid with a 3-ray vote; the depth of an inside
##    point is its distance to the nearest exit triangle among 14 ray directions. Open meshes (teeth, tubes) are never
##    the target of the inside test; the mouth rule uses the edge-crossing test of TriangleMesh.intersect_segment instead.
##  * allowed contact is declared, per point: a ROOT zone (the part's base cap) against the body, a JOINT ball between
##    consecutive leg segments, consecutive spine sections by arc length. Everything else counts.

const PTS := 40                  ## surface sample points per component (strided + extremes + root slab)
const SLAB_PTS := 10             ## root slab points kept for the rim / gap test
const SKULL_SEAT := 1.6          ## starting value: a stalk's declared seat on a beaked head, in its own base radii (checked on Zanco: the eye pushed into the head is still a fault)
const ZONE_FRAC := 0.55          ## starting value: the root cap = the first 55 % of the part's length (looked at: crests, sacs and beaks sit with a fat base half-sunk) ...
const ZONE_BASE_K := 2.0         ## ... or 2 base radii, whichever is longer (the part may be buried as deep as it is wide)
const LEG_HIP_K := 1.6           ## starting value: a leg is allowed inside the body within 1.6 leg widths of the hip
const LEG_JOINT_K := 1.4         ## starting value: consecutive leg segments overlap within 1.4 leg widths of the joint
const SPINE_ARC_K := 0.5 * PI    ## sections closer along the spine than this x (r_i + r_j) are neighbours, never a fold
const MOUTH_ROOT_FRAC := 0.35    ## starting value: the buried 35 % of a tooth (from its root) may be inside the gum

const SOCKET_TYPES := ["ojo", "eye_triad", "tallo", "eye_stalk"]   ## set into the skin by design: the whole part may be buried (it is still tested against other parts)

const DIRS := [
	Vector3(0.577350, 0.577350, 0.577350), Vector3(-0.577350, -0.577350, -0.577350), Vector3(0.267261, 0.534522, -0.801784),
	Vector3(-0.267261, -0.534522, 0.801784), Vector3(0.801784, -0.267261, 0.534522), Vector3(-0.801784, 0.267261, -0.534522),
	Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
	Vector3(0.707107, 0, 0.707107), Vector3(-0.707107, 0, 0.707107)]

class Comp:
	var mi: MeshInstance3D
	var unit := -1
	var name := ""
	var verts := PackedVector3Array()
	var faces := PackedVector3Array()     ## triangle soup in local space
	var tm: TriangleMesh                   ## local space
	var closed := false
	var fsign := 1.0                       ## +1: (v1-v0)x(v2-v0) points outward
	var aabb := AABB()
	var pts := PackedVector3Array()        ## sample points, local
	var root := PackedByteArray()          ## 1 where a sample point is in the root zone
	var slab := PackedVector3Array()       ## local points of the root cap (rim test)
	var tooth := false
	var kind := ""
	var bone := -1
	var chain: Array = []                  ## Node3D from the mesh up to (excluding) the bone attachment / creature
	var w := Transform3D.IDENTITY
	var waabb := AABB()
	var wi := Transform3D.IDENTITY
	var smax := 0.0                        ## length of the part from its root along its axis
	var base_r := 0.0
	var root_pt := Vector3.ZERO
	var axis := Vector3.UP

class Unit:
	var id := 0
	var name := ""
	var kind := ""            ## part | leg_hip | leg_upper | leg_lower | leg_foot | growth | other
	var type := ""
	var side := 0
	var node: Node3D
	var leg: CreatureLegChain
	var leg_id := -1
	var comps: Array = []
	var waabb := AABB()
	var embedded := false     ## the haunch: buried in the body by design, only tested against other parts
	var mouth := false        ## has teeth: its skull pieces live inside the head by design (only teeth are tested against the body)

var c: Creature
var skel: Skeleton3D
var comps: Array = []
var units: Array = []
var unit_of_node := {}
var L := 1.0                    ## body length along the spine, m
var T := 0.005                  ## fault depth, m (set by the probe)
var bone_xf: Array = []         ## skeleton global x bind per bone, this sample
var body_ok := false
# body (skinned)
var b_rest := PackedVector3Array()
var b_idx := PackedInt32Array()
var b_bones := PackedInt32Array()
var b_weights := PackedFloat32Array()
var b_stride := 4
var b_bind: Array = []
var b_pos := PackedVector3Array()
var b_faces := PackedVector3Array()
var b_tm: TriangleMesh
var b_fsign := 1.0
var b_aabb := AABB()
var ring_c := PackedVector3Array()
var ring_r := PackedFloat32Array()
var ring_arc := PackedFloat32Array()
var radial := false
var stats := {"narrow": 0, "rays": 0}
var skip_body_fold := false

# ---------------------------------------------------------------- build

func build(creature: Creature) -> void:
	c = creature
	skel = c.skeleton
	radial = c.plan_kind == "radial" or skel == null
	comps = []
	units = []
	unit_of_node = {}
	_length()
	_units()
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi == c.body_mesh or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if mi.has_meta("v3_geo"):
			continue      # mouth v3's lining is the inner side of the body's own skin and is SKINNED: this rigid checker would hold it still in the rest pose (eval_pierce3.py tests it posed)
		var cp := _comp(mi)
		if cp != null:
			comps.append(cp)
			units[cp.unit].comps.append(cp)
	if not radial:
		_body_build()
	_zones()

func _length() -> void:
	L = 0.0
	if c.rest.size() > 1:
		for i in range(1, c.rest.size()):
			L += (c.rest[i] as Vector3).distance_to(c.rest[i - 1])
	if radial or L < 0.05:
		var bb: AABB = c.rest_aabb() if c.has_method("rest_aabb") else AABB(Vector3.ZERO, Vector3.ONE)
		L = maxf(bb.size.x, maxf(bb.size.z, 0.3))

func _new_unit(name: String, kind: String, node: Node3D) -> Unit:
	var u := Unit.new()
	u.id = units.size()
	u.name = name
	u.kind = kind
	u.node = node
	units.append(u)
	if node != null:
		unit_of_node[node] = u.id
	return u

func _units() -> void:
	for e in c.parts:
		var u := _new_unit("%s_%d%s" % [e.type, e.index, "" if int(e.side) > 0 else "_m"], "part", e.node)
		u.type = str(e.type)
		u.side = int(e.side)
	for j in c.legs.size():
		var l: CreatureLegChain = c.legs[j]
		var base := "%s_%d%s" % [l.type, l.part_index, "" if l.side > 0 else "_m"]
		var h := _new_unit(base + ".hip", "leg_hip", l.hip_marker)
		h.leg = l
		h.leg_id = j
		h.side = l.side
		h.embedded = true
		for pair in [[".upper", "leg_upper", l.upper], [".lower", "leg_lower", l.lower], [".foot", "leg_foot", l.foot]]:
			var u := _new_unit(base + str(pair[0]).strip_edges(), str(pair[1]), pair[2])
			u.leg = l
			u.leg_id = j
			u.side = l.side
			u.type = l.type
			u.embedded = str(pair[1]) == "leg_upper"     # the thigh may be buried (hidden inside the belly is not a visible fault); the shin and the foot may not
	for g in c.growth:
		var u := _new_unit("growth_%s" % str(g.region_id), "growth", g.node)
		u.side = int(g.side)
	_new_unit("other", "other", null)

func _unit_of(mi: Node) -> int:
	var n: Node = mi
	while n != null and n != c:
		if unit_of_node.has(n):
			return unit_of_node[n]
		n = n.get_parent()
	return units.size() - 1

func _comp(mi: MeshInstance3D) -> Comp:
	var m: Mesh = mi.mesh
	var cp := Comp.new()
	cp.mi = mi
	var vs := PackedVector3Array()
	var ix := PackedInt32Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := vs.size()
		vs.append_array(v)
		if a[Mesh.ARRAY_INDEX] != null and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			for k in a[Mesh.ARRAY_INDEX]:
				ix.append(base + k)
		else:
			for k in v.size():
				ix.append(base + k)
	if ix.size() < 3:
		return null
	cp.verts = vs
	var f := PackedVector3Array()
	f.resize(ix.size())
	for k in ix.size():
		f[k] = vs[ix[k]]
	cp.faces = f
	cp.tm = TriangleMesh.new()
	if not cp.tm.create_from_faces(f):
		return null
	cp.unit = _unit_of(mi)
	cp.name = str(c.get_path_to(mi)).get_slice("/", c.get_path_to(mi).get_name_count() - 1)
	cp.tooth = mi.has_meta("tooth")
	cp.kind = str(mi.get_meta("kind", ""))
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in vs:
		lo = lo.min(v)
		hi = hi.max(v)
	cp.aabb = AABB(lo, hi - lo)
	# chain to the bone attachment (or the creature)
	var n: Node = mi
	cp.bone = -1
	while n != null and n != c:
		if n is BoneAttachment3D:
			cp.bone = (n as BoneAttachment3D).bone_idx
			break
		cp.chain.append(n)
		n = n.get_parent()
	cp.closed = _is_closed(ix, vs)
	cp.fsign = _calibrate(cp.tm, cp.faces, cp.aabb) if cp.closed else 1.0
	return cp

## Watertight after welding equal positions: every undirected edge used by exactly two triangles.
func _is_closed(ix: PackedInt32Array, vs: PackedVector3Array) -> bool:
	var key := {}
	var weld := {}
	var id := PackedInt32Array()
	id.resize(vs.size())
	for i in vs.size():
		var p := vs[i]
		var k := Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))
		if weld.has(k):
			id[i] = weld[k]
		else:
			weld[k] = weld.size()
			id[i] = weld[k]
	var ec := {}
	for t in range(0, ix.size(), 3):
		var a := id[ix[t]]
		var b := id[ix[t + 1]]
		var d := id[ix[t + 2]]
		if a == b or b == d or a == d:
			continue
		for e in [[a, b], [b, d], [d, a]]:
			var lo: int = mini(e[0], e[1])
			var hi: int = maxi(e[0], e[1])
			var k2 := lo * 4194304 + hi
			ec[k2] = int(ec.get(k2, 0)) + 1
	for k3 in ec:
		if ec[k3] != 2:
			return false
	return not ec.is_empty()

## +1 when the cross product of a triangle (v1-v0)x(v2-v0) points out of the solid. Voted from rays shot from outside the box.
func _calibrate(tm: TriangleMesh, faces: PackedVector3Array, bb: AABB) -> float:
	var ctr := bb.get_center()
	var votes := 0.0
	var ext := bb.size.length() + 0.1
	for d in [Vector3(1, 0.1, 0.2), Vector3(-0.3, 1, 0.1), Vector3(0.2, -0.1, 1), Vector3(-1, 0.3, -0.2), Vector3(0.1, -1, 0.3), Vector3(0.3, 0.2, -1)]:
		var dir: Vector3 = (d as Vector3).normalized()
		var r := tm.intersect_ray(ctr - dir * ext, dir)
		if r.is_empty():
			continue
		var fi: int = r.face_index
		var n := (faces[fi * 3 + 1] - faces[fi * 3]).cross(faces[fi * 3 + 2] - faces[fi * 3])
		votes += -signf(n.dot(dir))
	return 1.0 if votes >= 0.0 else -1.0

# ---------------------------------------------------------------- body (CPU skin)

func _body_build() -> void:
	var m: ArrayMesh = c.body_mesh.mesh
	var a := m.surface_get_arrays(0)
	b_rest = a[Mesh.ARRAY_VERTEX]
	b_idx = a[Mesh.ARRAY_INDEX]
	b_bones = a[Mesh.ARRAY_BONES]
	b_weights = a[Mesh.ARRAY_WEIGHTS]
	b_stride = b_bones.size() / maxi(b_rest.size(), 1)
	b_bind = []
	var sk: Skin = c.body_mesh.skin
	for i in sk.get_bind_count():
		b_bind.append(sk.get_bind_pose(i))
	b_pos.resize(b_rest.size())
	b_faces.resize(b_idx.size())
	_pose_bones()
	_skin_body()
	b_fsign = _calibrate(b_tm, b_faces, b_aabb)
	body_ok = true

func _pose_bones() -> void:
	var xf: Transform3D = skel.global_transform
	bone_xf.resize(skel.get_bone_count())
	for b in skel.get_bone_count():
		bone_xf[b] = xf * skel.get_bone_global_pose(b)

func _skin_body() -> void:
	var mats: Array = []
	mats.resize(b_bind.size())
	var sx: Transform3D = skel.global_transform
	for b in b_bind.size():
		mats[b] = sx * skel.get_bone_global_pose(b) * (b_bind[b] as Transform3D)
	var n := b_rest.size()
	var st := b_stride
	for i in n:
		var p := b_rest[i]
		var acc := Vector3.ZERO
		for k in st:
			var w := b_weights[i * st + k]
			if w > 0.0:
				acc += (mats[b_bones[i * st + k]] as Transform3D) * p * w
		b_pos[i] = acc
	for k in b_idx.size():
		b_faces[k] = b_pos[b_idx[k]]
	b_tm = TriangleMesh.new()
	b_tm.create_from_faces(b_faces)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in b_pos:
		lo = lo.min(v)
		hi = hi.max(v)
	b_aabb = AABB(lo, hi - lo)
	_rings()

func _rings() -> void:
	var ns: int = Creature.NS
	var rn: int = Creature.RN
	ring_c.resize(ns)
	ring_r.resize(ns)
	ring_arc.resize(ns)
	for i in ns:
		var s := Vector3.ZERO
		for j in rn:
			s += b_pos[i * rn + j]
		s /= rn
		ring_c[i] = s
		var r := 0.0
		for j in rn:
			r += s.distance_to(b_pos[i * rn + j])
		ring_r[i] = r / rn
		ring_arc[i] = ring_arc[i - 1] + s.distance_to(ring_c[i - 1]) if i > 0 else 0.0

# ---------------------------------------------------------------- zones (static, from the rest pose)

func _rest_world(cp: Comp) -> Transform3D:
	return _world_of(cp)

func _world_of(cp: Comp) -> Transform3D:
	var x := Transform3D.IDENTITY
	for n in cp.chain:
		x = (n as Node3D).transform * x
	if cp.bone >= 0:
		return (skel.global_transform * skel.get_bone_global_pose(cp.bone)) * x
	return c.global_transform * x

func _zones() -> void:
	for cp: Comp in comps:
		var u: Unit = units[cp.unit]
		# the unit's anchor in the component's local frame
		var anchor_local := Vector3.ZERO
		var axis_hint := Vector3.ZERO
		if cp.tooth:
			u.mouth = true
			anchor_local = Vector3.ZERO
			axis_hint = Vector3.UP                 # place_tooth: the tooth's y axis runs root -> tip
		elif u.node != null:
			var cw := _world_of(cp)
			var uw := _unit_world(u)
			anchor_local = cw.affine_inverse() * uw.origin
			if u.kind.begins_with("leg_"):
				axis_hint = cw.basis.inverse() * (uw.basis * Vector3.DOWN)
		cp.root_pt = anchor_local
		var pts := cp.verts
		# axis: root -> the mean of the farthest 8 % of the vertices
		var d := PackedFloat32Array()
		d.resize(pts.size())
		var order := range(pts.size())
		for i in pts.size():
			d[i] = pts[i].distance_squared_to(anchor_local)
		var far := Vector3.ZERO
		var nf := maxi(3, pts.size() / 12)
		var best: Array = []
		for i in pts.size():
			best.append([d[i], i])
		best.sort_custom(func(x, y): return x[0] > y[0])
		for k in mini(nf, best.size()):
			far += pts[best[k][1]]
		far /= mini(nf, best.size())
		var ax := (far - anchor_local)
		ax = ax.normalized() if ax.length() > 1e-6 else Vector3.UP
		if axis_hint != Vector3.ZERO and axis_hint.length() > 0.1:
			ax = axis_hint.normalized() if cp.tooth or u.kind.begins_with("leg_") else ax
		cp.axis = ax
		var smin := 1e9
		var smax := -1e9
		for v in pts:
			var s := (v - anchor_local).dot(ax)
			smin = minf(smin, s)
			smax = maxf(smax, s)
		cp.smax = maxf(smax, 1e-4)
		# base radius: spread around the axis of the points in the first 20 % of the length
		var br := 0.0
		for v in pts:
			var rel := v - anchor_local
			var s := rel.dot(ax)
			if s <= 0.2 * cp.smax:
				br = maxf(br, (rel - ax * s).length())
		cp.base_r = br
		# sample points
		var chosen := PackedVector3Array()
		var flag := PackedByteArray()
		var step := maxi(1, pts.size() / (PTS - 8))
		var picks := {}
		for i in range(0, pts.size(), step):
			picks[i] = true
		var ext_i := [0, 0, 0, 0, 0, 0]
		for i in pts.size():
			for k in 3:
				if pts[i][k] < pts[ext_i[k * 2]][k]:
					ext_i[k * 2] = i
				if pts[i][k] > pts[ext_i[k * 2 + 1]][k]:
					ext_i[k * 2 + 1] = i
		for i in ext_i:
			picks[i] = true
		picks[best[0][1]] = true      # the tip
		# zone length
		var zl := _zone_len(u, cp)
		var slab := PackedVector3Array()
		for i in pts.size():
			var s := (pts[i] - anchor_local).dot(ax)
			if s <= 0.04 * cp.smax + 0.001 and slab.size() < 400:
				slab.append(pts[i])
		# thin the slab to SLAB_PTS evenly
		var thin := PackedVector3Array()
		var sk := maxi(1, slab.size() / SLAB_PTS)
		for i in range(0, slab.size(), sk):
			thin.append(slab[i])
		cp.slab = thin
		for i in picks:
			var s := (pts[i] - anchor_local).dot(ax)
			chosen.append(pts[i])
			flag.append(1 if (s <= zl or u.embedded) else 0)
		cp.pts = chosen
		cp.root = flag
		if u.kind == "leg_upper" and body_ok:
			_rest_zone(cp)

## The thigh may stay where the design buries it: points of the upper leg that are inside the body in the rest pose (and in its first 75 %).
func _rest_zone(cp: Comp) -> void:
	var w := _world_of(cp)
	for i in cp.pts.size():
		var p: Vector3 = w * cp.pts[i]
		var s := (cp.pts[i] - cp.root_pt).dot(cp.axis)
		if s <= 0.75 * cp.smax and b_aabb.has_point(p) and _inside(b_tm, b_faces, b_fsign, p):
			cp.root[i] = 1

func _zone_len(u: Unit, cp: Comp) -> float:
	if cp.tooth:
		return MOUTH_ROOT_FRAC * cp.smax
	if u.type in SOCKET_TYPES:
		return 1e9
	if u.kind == "leg_upper":
		return -1.0     # decided from the rest pose (the buried part of the thigh), see _rest_zone
	if u.kind == "leg_lower" or u.kind == "leg_foot" or u.kind == "leg_hip":
		return -1e9 if u.kind != "leg_hip" else 1e9
	return maxf(ZONE_FRAC * cp.smax, ZONE_BASE_K * cp.base_r)

func _unit_world(u: Unit) -> Transform3D:
	var x := Transform3D.IDENTITY
	var n: Node = u.node
	var chain: Array = []
	var bone := -1
	while n != null and n != c:
		if n is BoneAttachment3D:
			bone = (n as BoneAttachment3D).bone_idx
			break
		chain.append(n)
		n = n.get_parent()
	for q in chain:
		x = (q as Node3D).transform * x
	if bone >= 0:
		return (skel.global_transform * skel.get_bone_global_pose(bone)) * x
	return c.global_transform * x

# ---------------------------------------------------------------- per sample

func update() -> void:
	if not radial:
		_pose_bones()
		_skin_body()
	for cp: Comp in comps:
		var x := Transform3D.IDENTITY
		for n in cp.chain:
			x = (n as Node3D).transform * x
		if cp.bone >= 0 and not radial:
			x = (bone_xf[cp.bone] as Transform3D) * x
		else:
			x = c.global_transform * x
		cp.w = x
		cp.wi = x.affine_inverse()
		cp.waabb = x * cp.aabb
	for u: Unit in units:
		var first := true
		for cp: Comp in u.comps:
			if first:
				u.waabb = cp.waabb
				first = false
			else:
				u.waabb = u.waabb.merge(cp.waabb)

## 3-ray vote: is `p` (local to tm) inside the closed solid?
func _inside(tm: TriangleMesh, faces: PackedVector3Array, fsign: float, p: Vector3) -> bool:
	var votes := 0
	for k in 3:
		stats.rays += 1
		var r := tm.intersect_ray(p, DIRS[k])
		if r.is_empty():
			continue
		var fi: int = r.face_index
		var n := (faces[fi * 3 + 1] - faces[fi * 3]).cross(faces[fi * 3 + 2] - faces[fi * 3])
		if n.dot(DIRS[k]) * fsign > 0.0:
			votes += 1
		if k == 1 and votes == 0:
			return false
	return votes >= 2

## Distance from an inside point to the nearest exit triangle (min over 14 directions).
func _depth(tm: TriangleMesh, faces: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	for d in DIRS:
		stats.rays += 1
		var r := tm.intersect_ray(p, d)
		if r.is_empty():
			continue
		var fi: int = r.face_index
		var q := _closest_on_tri(p, faces[fi * 3], faces[fi * 3 + 1], faces[fi * 3 + 2])
		best = minf(best, p.distance_to(q))
	return best if best < INF else 0.0

## Distance from an OUTSIDE point to the surface (min over 14 directions of the distance to the first triangle hit).
func _gap(tm: TriangleMesh, faces: PackedVector3Array, p: Vector3) -> float:
	return _depth(tm, faces, p)

static func _closest_on_tri(p: Vector3, a: Vector3, b: Vector3, c_: Vector3) -> Vector3:
	var ab := b - a
	var ac := c_ - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp_ := p - c_
	var d5 := ab.dot(cp_)
	var d6 := ac.dot(cp_)
	if d6 >= 0.0 and d5 <= d6:
		return c_
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c_ - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)

# ---------------------------------------------------------------- the tests

## contact: {"planted": [leg ids in stance], "ground": Callable(x,z)->y}. Returns findings.
func run(ground: Callable, planted: Array, opts := {}) -> Array:
	_ground_fn = ground
	var out: Array = []
	if not radial:
		_part_vs_body(out)
		_body_fold(out)
	_part_vs_part(out)
	_mouth(out)
	if not radial:      # radial bodies: the harness does not place them like the game does (no ground offset), so the ground test is not validated there
		_ground(out, ground, planted)
	if opts.get("rim", false) and not radial:
		_rim(out)
	return out

func _add(out: Array, cls: String, a: String, b: String, depth: float, at: Vector3) -> void:
	out.append({"cls": cls, "a": a, "b": b, "depth": depth, "at": at})

func _part_vs_body(out: Array) -> void:
	if not body_ok:
		return
	var seen := {}
	for cp: Comp in comps:
		var u: Unit = units[cp.unit]
		if u.embedded:
			continue
		if u.mouth:
			continue      # skull pieces live in the head by design; teeth meet the gum, lip and jaws (see _mouth), not the body mesh
		if not cp.waabb.intersects(b_aabb):
			continue
		var worst := 0.0
		var wat := Vector3.ZERO
		for i in cp.pts.size():
			if cp.root[i] == 1:
				continue
			var p: Vector3 = cp.w * cp.pts[i]
			if not b_aabb.has_point(p):
				continue
			stats.narrow += 1
			if _inside(b_tm, b_faces, b_fsign, p):
				var d := _depth(b_tm, b_faces, p)
				if d > worst:
					worst = d
					wat = p
		if worst > 0.0:
			var key := u.name
			if not seen.has(key) or seen[key][0] < worst:
				seen[key] = [worst, wat]
	for k in seen:
		_add(out, "part-body", k, "body", seen[k][0], seen[k][1])

func _joint_world(l: CreatureLegChain, which: String) -> Vector3:
	var cx: Transform3D = c.global_transform
	match which:
		"hip":
			return cx * l.hip_local()
		"knee":
			return cx * l.knee
		_:
			return cx * l.ankle

func _neighbour(ua: Unit, ub: Unit) -> String:
	if ua.leg == null or ua.leg != ub.leg:
		return ""
	var k := [ua.kind, ub.kind]
	if "leg_hip" in k and "leg_upper" in k:
		return "hip"
	if "leg_upper" in k and "leg_lower" in k:
		return "knee"
	if "leg_lower" in k and "leg_foot" in k:
		return "ankle"
	return ""

func _part_vs_part(out: Array) -> void:
	var nu := units.size()
	var seen := {}
	for i in nu:
		var ua: Unit = units[i]
		if ua.comps.is_empty():
			continue
		for j in range(i + 1, nu):
			var ub: Unit = units[j]
			if ub.comps.is_empty() or not ua.waabb.intersects(ub.waabb):
				continue
			if ua.embedded and ub.embedded:
				continue
			if radial and (ua.kind == "other" or ub.kind == "other"):
				continue      # a radial body's own mesh is not a skinned body here: it lands in 'other' and every dome/disc sits in it by design
			var nb := _neighbour(ua, ub)
			if nb != "":
				continue      # consecutive segments of one limb (thigh/shin/foot with its tendon sheaths) are one declared contact: the joint overlaps by design
			var jr := 0.0
			var jp := Vector3.ZERO
			# A stalk that stands on a beaked head (creature.gd `on_skull`): its base may sit in the skull, as every part's base may sit in the body.
			# Only a ball of SKULL_SEAT base radii around the mount is declared; the rest of the stalk and the eye still count.
			for su: Unit in [ua, ub]:
				if su.type in ["tallo", "eye_stalk"] and su.node.has_meta("on_skull") and "pico" in [ua.type, ub.type]:
					jp = _unit_world(su).origin
					for sc: Comp in su.comps:
						jr = maxf(jr, SKULL_SEAT * minf(sc.base_r, 0.06))
			var worst := 0.0
			var wat := Vector3.ZERO
			for ca: Comp in ua.comps:
				for cb: Comp in ub.comps:
					if not ca.waabb.intersects(cb.waabb):
						continue
					# a vs b and b vs a, whichever target is a closed solid
					for dir in 2:
						var s: Comp = ca if dir == 0 else cb
						var t: Comp = cb if dir == 0 else ca
						if not t.closed:
							continue
						var tb: AABB = t.waabb
						for k in s.pts.size():
							var p: Vector3 = s.w * s.pts[k]
							if not tb.has_point(p):
								continue
							if jr > 0.0 and p.distance_to(jp) <= jr:
								continue
							var q: Vector3 = t.wi * p
							stats.narrow += 1
							if _inside(t.tm, t.faces, t.fsign, q):
								if body_ok and not radial and b_aabb.has_point(p) and _inside(b_tm, b_faces, b_fsign, p):
									continue      # the overlap is inside the body: nobody can see it (the owner's rule is about what shows)
								var d := _depth(t.tm, t.faces, q)
								if d > worst:
									worst = d
									wat = p
			if worst > 0.0:
				_add(out, "part-part", ua.name, ub.name, worst, wat)

## The mouth: a tooth against the other components of its own unit (skull, jaws, lips), edge crossing (open meshes).
func _mouth(out: Array) -> void:
	for u: Unit in units:
		if u.kind != "part":
			continue
		var has_tooth := false
		for cp: Comp in u.comps:
			if cp.tooth:
				has_tooth = true
				break
		if not has_tooth:
			continue
		for ct: Comp in u.comps:
			if not ct.tooth:
				continue
			var worst := 0.0
			var wat := Vector3.ZERO
			var wname := ""
			for cs: Comp in u.comps:
				if cs.tooth or not ct.waabb.intersects(cs.waabb):
					continue
				var depth := _tooth_vs(ct, cs)
				if depth[0] > worst:
					worst = depth[0]
					wat = depth[1]
					wname = cs.name
			if worst > 0.0:
				_add(out, "mouth", "%s/%s" % [u.name, ct.name], "%s/%s" % [u.name, wname], worst, wat)

## Edges of the tooth (in the target's frame) against the target's triangles: how far the crossing edge sticks through on its
## SHORTER side (same definition as tri_intersect.py of branch art/mouth-teeth), counting only the part above the root zone.
func _tooth_vs(ct: Comp, cs: Comp) -> Array:
	var best := 0.0
	var at := Vector3.ZERO
	var xf: Transform3D = cs.wi * ct.w
	var zl := MOUTH_ROOT_FRAC * ct.smax
	var f := ct.faces
	var step := maxi(1, f.size() / 3 / 60)
	for t in range(0, f.size() / 3, step):
		for e in 3:
			var a: Vector3 = f[t * 3 + e]
			var b: Vector3 = f[t * 3 + (e + 1) % 3]
			var sa := (a - ct.root_pt).dot(ct.axis)
			var sb := (b - ct.root_pt).dot(ct.axis)
			if sa <= zl and sb <= zl:
				continue
			var wa := xf * a
			var wb := xf * b
			var r := cs.tm.intersect_segment(wa, wb)
			if r.is_empty():
				continue
			var hit_s := ((ct.wi * (cs.w * (r.position as Vector3))) - ct.root_pt).dot(ct.axis)
			if hit_s <= zl:
				continue
			var fi: int = r.face_index
			var v0 := cs.faces[fi * 3]
			var n := (cs.faces[fi * 3 + 1] - v0).cross(cs.faces[fi * 3 + 2] - v0).normalized()
			var da := absf((wa - v0).dot(n))
			var db := absf((wb - v0).dot(n))
			var d := minf(da, db)
			if d > best:
				best = d
				at = cs.w * (r.position as Vector3)
	return [best, at]

func _body_fold(out: Array) -> void:
	if not body_ok:
		return
	var ns: int = Creature.NS
	var worst := 0.0
	var wat := Vector3.ZERO
	var wi := -1
	var wj := -1
	for i in ns - 1:
		var a0 := ring_c[i]
		var a1 := ring_c[i + 1]
		var ra := maxf(ring_r[i], ring_r[i + 1])
		for j in range(i + 2, ns - 1):
			var rb := maxf(ring_r[j], ring_r[j + 1])
			if ring_arc[j] - ring_arc[i + 1] < SPINE_ARC_K * (ra + rb):
				continue
			var b0 := ring_c[j]
			var b1 := ring_c[j + 1]
			var mid := (a0 + a1) * 0.5
			var mid2 := (b0 + b1) * 0.5
			if mid.distance_to(mid2) > ((a1 - a0).length() + (b1 - b0).length()) * 0.5 + ra + rb:
				continue
			var cl := Geometry3D.get_closest_points_between_segments(a0, a1, b0, b1)
			var pen := ra + rb - cl[0].distance_to(cl[1])
			if pen > worst:
				worst = pen
				wat = (cl[0] + cl[1]) * 0.5
				wi = i
				wj = j
	if worst > 0.0:
		_add(out, "body-body", "spine_%d" % wi, "spine_%d" % wj, worst, wat)
	# skin pinch: between two neighbouring rings the inner side of a bend runs backwards (quads flipped)
	var rn: int = Creature.RN
	var wp := 0.0
	var wpi := -1
	for i in range(Creature.NC, ns - 1 - Creature.NC):
		var ax := (ring_c[i + 1] - ring_c[i])
		if ax.length() < 1e-6:
			continue
		ax = ax.normalized()
		var mn := 1e9
		for j in rn:
			var d := (b_pos[(i + 1) * rn + j] - b_pos[i * rn + j]).dot(ax)
			mn = minf(mn, d)
		if mn < 0.0 and -mn > wp:
			wp = -mn
			wpi = i
	if wpi >= 0:
		_add(out, "body-body", "spine_%d" % wpi, "skin-pinch", wp, ring_c[wpi])

func _ground(out: Array, ground: Callable, planted: Array) -> void:
	if body_ok:
		var worst := 0.0
		var wat := Vector3.ZERO
		if b_aabb.position.y < _gmax(b_aabb):
			for v in b_pos:
				var d: float = float(ground.call(v.x, v.z)) - v.y
				if d > worst:
					worst = d
					wat = v
		if worst > 0.0:
			_add(out, "ground", "body", "ground", worst, wat)
	for u: Unit in units:
		if u.comps.is_empty():
			continue
		var is_foot: bool = u.kind == "leg_foot" and u.leg_id in planted
		if u.waabb.position.y > _gmax(u.waabb) + 0.05 and not is_foot:
			continue
		var worst := 0.0
		var wat := Vector3.ZERO
		var lowest := INF
		for cp: Comp in u.comps:
			if cp.waabb.position.y > _gmax(cp.waabb) + 0.05 and not is_foot:
				continue
			for v in cp.pts:
				var p: Vector3 = cp.w * v
				var d: float = float(ground.call(p.x, p.z)) - p.y
				if d > worst:
					worst = d
					wat = p
				lowest = minf(lowest, -d)
		if worst > 0.0:
			_add(out, "ground", u.name, "ground", worst, wat)
		if is_foot and lowest < INF and lowest > 0.0:
			_add(out, "foot-float", u.name, "ground", lowest, wat)

func _gmax(bb: AABB) -> float:
	var m := -INF
	for k in [0, 1, 2, 3]:
		var q := bb.get_endpoint(k * 2 if k < 2 else (k * 2 + 1) % 8)
		m = maxf(m, float(_ground_fn.call(q.x, q.z)))
	return m

var _ground_fn := Callable()

## Owner rule: the root of a part stays inside the skin. Root-cap points that are OUTSIDE the body surface, and by how far.
func _rim(out: Array) -> void:
	var seen := {}
	for cp: Comp in comps:
		var u: Unit = units[cp.unit]
		if u.kind != "part" or cp.tooth or cp.slab.is_empty():
			continue
		var worst := 0.0
		var wat := Vector3.ZERO
		var near := 0
		for q in cp.slab:
			var p: Vector3 = cp.w * q
			if not b_aabb.grow(0.3 * L).has_point(p):
				continue
			if _inside(b_tm, b_faces, b_fsign, p):
				near += 1
				continue
			var g := _gap(b_tm, b_faces, p)
			if g > worst and g < 0.5 * L:
				worst = g
				wat = p
		if worst > 0.0 and near > 0:
			if not seen.has(u.name) or seen[u.name][0] < worst:
				seen[u.name] = [worst, wat]
	for k in seen:
		_add(out, "root-gap", k, "body", seen[k][0], seen[k][1])
