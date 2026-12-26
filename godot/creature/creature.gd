class_name Creature
extends Node3D
## A creature built from a cpore.creature/4 genome (port of the anatomy in
## web/creature/rig.js). This node is the WORLD PLACEMENT: put its origin on
## the ground; the creature faces local +Z, +Y is up (same frame as rig.js).
##
## Node layout after build():
##   Creature (this)            world placement, origin on the ground
##   ├ BodyRoot                 y = ground_offset; bob/lean the body here
##   │  └ Skeleton3D            spine bones (tail -> head), skinned body tube
##   │     ├ Body               skinned MeshInstance3D
##   │     └ Bone_<name>        BoneAttachment3D carrying parts, growth, hips
##   └ Limbs                    leg segments (upper/lower/foot) per CreatureLegChain
##
## Public API: see docs/godot/CREATURE.md.

signal built

const LongTail := preload("res://creature/long_tail.gd")
const ColourZones := preload("res://creature/colour_zones.gd")
const NSP := 60          ## spine samples between the first and last node
const NC := 6            ## rounded end-cap rings at each end
const NS := NSP + 2 * NC ## rings along the body (72)
const RN := 22           ## vertices per ring
const BONE_STRIDE := 4   ## rings per spine bone
const Craneo := preload("res://creature/craneo.gd")
const X0 := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const ZA := Vector3(0, 0, 1)

@export var asset_dir := CreatureParts.DEFAULT_ASSET_DIR

var genome: Dictionary = {}
var warnings: Array = []
var bio: Dictionary = {}              ## CreatureBio.derive: actuation, toxic, diet, seed, graded palette
var materials: CreatureMaterials
var maker: CreatureParts

var body_root: Node3D
var skeleton: Skeleton3D
var body_mesh: MeshInstance3D
var limbs: Node3D

## Spine rest data (body space = BodyRoot/Skeleton space).
var rest: Array = []                   ## NS Vector3 ring centres
var rad := PackedFloat32Array()        ## NS ring radii
var frames: Array = []                 ## NS {s, u, t, dr} ring frames
var ground_offset := 0.0               ## rig.js `off`: BodyRoot height above the ground
var stride_hint := 1.0                 ## rig.js `stride`: suggested step length

## Rig.
var bone_ring := PackedInt32Array()    ## ring index of each bone head
var spine_bones := PackedInt32Array()  ## all spine bones, tail tip -> head tip
var tail_bones := PackedInt32Array()   ## t < .35, tail tip first
var torso_bones := PackedInt32Array()
var neck_bones := PackedInt32Array()   ## .68 <= t, below the head bone
var head_bone := -1
var jaw_bone := -1                     ## mouth v3 only (craneo.gd): the lower jaw's bone, child of the head bone, NOT a spine bone (not in spine_bones)
var root_bone := -1                    ## bone at the widest ring (chain root)
var legs: Array = []                   ## CreatureLegChain
var parts: Array = []                  ## see part_entries in CREATURE.md
var native: Array = []                 ## eyes the species is born with (eye_looks.gd NATIVE): drawn and animated, but no part of the genome, so not in `parts`
var growth: Array = []                 ## {region_id, side, node}
var stats: Dictionary = {}

## Body plan (A24). "bilateral" (the default) or "radial": see creature_radial.gd. `radial` is null for bilateral.
var plan_kind := "bilateral"
var radial: CreatureRadial = null
var _attachments := {}
var _body_geo: CreatureGeo           ## kept so a welded mouth can append its strip to the body mesh
var _body_bones := PackedInt32Array()
var _body_weights := PackedFloat32Array()
var _weld_half := 0                 ## columns on either side of the crown in the actual body mesh
var _weld_part := -1                 ## index of the mouth part welded into the head, or -1


func _init(dir := CreatureParts.DEFAULT_ASSET_DIR) -> void:
	asset_dir = dir


## Parse + validate (+ migrate /1 /2 /3) a genome. Same contract as genome.js.
static func parse_genome(input, asset_dir_ := CreatureParts.DEFAULT_ASSET_DIR) -> Dictionary:
	var lib := CreatureParts.library(asset_dir_)
	return CreatureGenome.parse(input, lib["types"])


## Seed creatures from rig.js SEEDS.
static func seeds() -> Dictionary:
	var s := {
		"Merodeador": {"name": "Merodeador", "nodes": [{"y": 1.6, "z": -3.3, "r": .06}, {"y": 1.7, "z": -2.4, "r": .2}, {"y": 1.85, "z": -1.5, "r": .4}, {"y": 2.0, "z": -.6, "r": .7}, {"y": 2.05, "z": .4, "r": .78}, {"y": 2.15, "z": 1.3, "r": .62}, {"y": 2.5, "z": 2, "r": .46}, {"y": 2.75, "z": 2.7, "r": .56}],
			"parts": [{"type": "fauces", "t": 1, "ang": 0, "size": 1.15}, {"type": "ojo", "t": .9, "ang": .95, "size": 1}, {"type": "cuerno", "t": .87, "ang": .4, "size": 1, "len": .9, "curve": .6}, {"type": "pata", "t": .44, "ang": 2.1, "w": .23, "k": [.3, -.55, .4], "f": [.4, -1.35, -.05]}, {"type": "pata", "t": .7, "ang": 2.1, "w": .2, "k": [.25, -.7, -.3], "f": [.35, -1.45, .05]}, {"type": "pua", "t": .5, "ang": 0, "size": 1, "len": .5}, {"type": "pua", "t": .58, "ang": 0, "size": 1, "len": .6}, {"type": "pua", "t": .66, "ang": 0, "size": 1, "len": .5}],
			"skin": {"pat": 1, "cA": "#9a3b28", "cB": "#2a1414", "cC": "#e6cfa0", "wet": .3, "scale": 7}},
		"Zancuda": {"name": "Zancuda", "nodes": [{"y": 2.8, "z": -1.9, "r": .08}, {"y": 2.9, "z": -1.1, "r": .35}, {"y": 2.9, "z": -.2, "r": .72}, {"y": 3.0, "z": .6, "r": .6}, {"y": 3.6, "z": 1.1, "r": .3}, {"y": 4.4, "z": 1.25, "r": .24}, {"y": 5.1, "z": 1.5, "r": .26}, {"y": 5.35, "z": 2, "r": .36}],
			"parts": [{"type": "pico", "t": 1, "ang": 0, "size": 1}, {"type": "ojo", "t": .92, "ang": 1.1, "size": 1.25}, {"type": "zanca", "t": .4, "ang": 2.2, "w": .14, "k": [.1, -1.05, .45], "f": [.18, -2.2, .05]}, {"type": "aleta", "t": .42, "ang": 0, "size": 1.3}, {"type": "antena", "t": .9, "ang": .35, "size": 1, "len": .9}, {"type": "cresta", "t": .93, "ang": 0, "size": .9}],
			"skin": {"pat": 3, "cA": "#3d5fa8", "cB": "#8a4fb0", "cC": "#f0e6c8", "wet": .45, "scale": 9}},
		"Babosa": {"name": "Babosa", "nodes": [{"y": .5, "z": -2, "r": .15}, {"y": .6, "z": -1.1, "r": .5}, {"y": .7, "z": -.1, "r": .72}, {"y": .8, "z": .9, "r": .66}, {"y": 1.2, "z": 1.6, "r": .5}, {"y": 1.5, "z": 2.1, "r": .5}],
			"parts": [{"type": "romo", "t": 1, "ang": 0, "size": 1.2}, {"type": "tallo", "t": .88, "ang": .5, "size": 1.2, "len": .8}, {"type": "maza", "t": 0, "ang": 0, "size": .9}, {"type": "placa", "t": .4, "ang": 0, "size": 1}, {"type": "placa", "t": .55, "ang": 0, "size": 1.1}],
			"skin": {"pat": 2, "cA": "#5d8a3a", "cB": "#203818", "cC": "#e9e2a8", "wet": .7, "scale": 11}}}
	for k in s:
		s[k]["schema"] = "cpore.creature/4"
		s[k]["regions"] = []
	return s


## Parse and build in one call. Returns the parse result; on failure the
## creature is left unchanged.
func load_genome(input) -> Dictionary:
	var res := parse_genome(input, asset_dir)
	if res["ok"]:
		build(res["genome"])
		warnings = res["warnings"]
	return res


## Build from an already validated /4 genome (use load_genome for raw input).
func build(g: Dictionary) -> void:
	genome = g.duplicate(true)
	_clear()
	if materials == null:
		materials = CreatureMaterials.new()
	maker = CreatureParts.new(materials, asset_dir)
	var plan := CreatureGenome.plan_of(genome)
	if plan["sym"] == "radial":
		plan_kind = "radial"
		radial = CreatureRadial.new(self)
		radial.build(plan)
		built.emit()
		return
	_sample_spine()
	bio = CreatureBio.derive(genome, maker.is_leg, maker.lib["entries"])
	materials.configure(bio, genome["skin"])
	var body_geo := CreatureGeo.alloc_tube(NS, RN)
	frames = []
	frames.resize(NS)
	body_geo.fill_tube(rest, Array(rad), RN, null, true, frames)
	body_geo.skin.resize(NS * RN * 4)
	for i in NS:
		for j in RN:
			var k := i * RN + j
			var p := body_geo.pos[k]
			body_geo.skin[k * 4] = p.x
			body_geo.skin[k * 4 + 1] = p.y
			body_geo.skin[k * 4 + 2] = p.z
			body_geo.skin[k * 4 + 3] = cos(float(j) / RN * 6.28318)
	# Tube UVs for the Turing pattern, in metres: arc along the spine, arc from the dorsal midline (mirrored, so the
	# pattern is bilaterally symmetric). UV2: ring radius and spine parameter, read by the thickness and actuation code.
	body_geo.uv.resize(NS * RN)
	body_geo.uv2.resize(NS * RN)
	var arc := 0.0
	for i in NS:
		if i > 0:
			arc += rest[i].distance_to(rest[i - 1])
		for j in RN:
			var sym := acos(clampf(cos(float(j) / RN * 6.28318), -1.0, 1.0))
			body_geo.uv[i * RN + j] = Vector2(arc, sym * rad[i])
			body_geo.uv2[i * RN + j] = Vector2(rad[i], float(i) / (NS - 1))
	_body_geo = body_geo
	_weld_part = _weldable_mouth()
	var has_leg := false
	for p in genome["parts"]:
		if maker.is_leg(p["type"]):
			has_leg = true
	var bottom := 1e9
	for i in NS:
		bottom = min(bottom, rest[i].y - rad[i])
	# With legs the spine sets the body height and each leg reaches the floor;
	# without legs the body rests on the ground.
	ground_offset = max(0.0, .03 - bottom) if has_leg else .03 - bottom

	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	body_root.position.y = ground_offset
	add_child(body_root)
	limbs = Node3D.new()
	limbs.name = "Limbs"
	add_child(limbs)
	_build_skeleton(body_geo)
	_build_parts()
	_layout_legs()
	ColourZones.apply(self)
	_build_growth()
	_compute_stats()
	_setup_actuation()
	CreatureParts.finalize(self)
	built.emit()


func _clear() -> void:
	_live = {}
	_weld_half = 0
	jaw_bone = -1
	if has_meta("v3_grown"):
		remove_meta("v3_grown")
	_cap_hidden = false
	plan_kind = "bilateral"
	radial = null
	for c in get_children():
		remove_child(c)
		c.free()
	legs = []
	parts = []
	native = []
	growth = []
	_attachments = {}
	bone_ring = PackedInt32Array()
	spine_bones = PackedInt32Array()
	tail_bones = PackedInt32Array()
	torso_bones = PackedInt32Array()
	neck_bones = PackedInt32Array()


# ================================================================ spine

func _sample_spine() -> void:
	var nodes: Array = genome["nodes"]
	var cpts := []
	for n in nodes:
		cpts.append(Vector3(n["r"], n["y"], n["z"]))
	rest = []
	rest.resize(NS)
	rad = PackedFloat32Array()
	rad.resize(NS)
	for i in NSP:
		var p := CreatureGeo.catmull_point(cpts, float(i) / (NSP - 1), false, "catmullrom", .5)
		rad[NC + i] = max(.03, p.x)
		rest[NC + i] = Vector3(0, p.y, p.z)
	for ad in [[NC, -1], [NC + NSP - 1, 1]]:
		var a: int = ad[0]
		var d: int = ad[1]
		var out: Vector3 = (rest[a] - rest[a - d]).normalized()
		var r0 := rad[a]
		for k in range(1, NC + 1):
			var ph := float(k) / NC * PI / 2
			rest[a + d * k] = rest[a] + out * r0 * sin(ph)
			rad[a + d * k] = max(.004, r0 * cos(ph))


## rig.js anchor(): point on the body surface at spine parameter t and angle
## ang around the spine (0 = dorsal, +pi/2 = +X flank, pi = belly).
## Returns {p, n, t, u} in body space.
func anchor(t: float, ang: float, pts = null) -> Dictionary:
	if radial != null:
		return radial.anchor(t, ang)
	if _weld_half > 0 and pts == null and t >= HEAD_T and absf(ang) <= _weld_half * TAU / RN:
		return _weld_anchor(t, ang)
	var arr: Array = rest if pts == null else pts
	var f := clampf(t, 0, 1) * (NS - 1)
	var i: int = min(int(f), NS - 2)
	var k := f - i
	var fr: Dictionary = frames[int(round(f))]
	var r := lerpf(rad[i], rad[i + 1], k)
	var sa := sin(ang)
	var ca := cos(ang)
	var wy := .9 if ca < 0 else 1.06
	var p: Vector3 = arr[i].lerp(arr[i + 1], k) + fr["s"] * sa * r + fr["u"] * ca * wy * r
	var n: Vector3 = (fr["s"] * sa + fr["u"] * ca - fr["t"] * fr["dr"]).normalized()
	return {"p": p, "n": n, "t": fr["t"], "u": fr["u"]}


# The welded strip uses the cap's parameter interval, including the extra
# stations beyond the original pole. Sample the very triangles built by
# alloc_tube and _weld_mouth, both split across the same diagonal.
const HEAD_RING := NS - 1 - NC
const HEAD_T := float(HEAD_RING) / (NS - 1)

func _weld_steps() -> int:
	return NC + (_body_geo.pos.size() - NS * RN) / (2 * _weld_half + 1)

func _weld_anchor(t: float, ang: float) -> Dictionary:
	var steps := _weld_steps()
	var row := inverse_lerp(HEAD_T, 1.0, minf(t, 1.0)) * steps
	var col := ang * RN / TAU
	var i := mini(floori(row), steps - 1)
	var j := mini(floori(col), _weld_half - 1)
	var x := col - j
	var y := row - i
	var cell := (HEAD_RING + i) * RN + posmod(j, RN) if i < NC else \
		(NS - 1) * RN + (i - NC) * 2 * _weld_half + j + _weld_half
	var second := x + y > 1.0
	var weights := Vector3(1.0 - x - y, y, x) if not second else Vector3(1.0 - y, 1.0 - x, x + y - 1.0)
	var offset := cell * 6 + (3 if second else 0)
	var p := Vector3.ZERO
	var n := Vector3.ZERO
	for k in 3:
		var v := _body_geo.idx[offset + k]
		p += _body_geo.pos[v] * weights[k]
		n += _body_geo.nrm[v] * weights[k]
	var fr: Dictionary = frames[HEAD_RING]
	return {"p": p, "n": n.normalized(), "t": fr.t, "u": fr.u}


## Invert the ray's actual body triangle. Outside the strip keep the old spine projection.
func weld_pick(face: int, point: Vector3) -> Dictionary:
	if jaw_bone >= 0:
		return _v3_pick(point)
	if _weld_half == 0 or face < HEAD_RING * RN * 2:
		return {}
	var cell := face / 2
	var row := cell / RN - HEAD_RING
	var col := cell % RN
	if row < NC:
		if col > RN / 2:
			col -= RN
		if col < -_weld_half or col >= _weld_half:
			return {}
	else:
		var extra := cell - (NS - 1) * RN
		row = NC + extra / (2 * _weld_half)
		col = extra % (2 * _weld_half) - _weld_half
	var idx := _body_geo.idx
	var pos := _body_geo.pos
	var k := face * 3
	var w := Geometry3D.get_triangle_barycentric_coords(point, pos[idx[k]], pos[idx[k + 1]], pos[idx[k + 2]])
	var x := w.z if face % 2 == 0 else 1.0 - w.y
	var y := w.y if face % 2 == 0 else 1.0 - w.x
	return {"t": lerpf(HEAD_T, 1.0, (row + clampf(y, 0, 1)) / _weld_steps()),
		"ang": (col + clampf(x, 0, 1)) * TAU / RN, "point": point}


## Mouth v3 (craneo.gd): the head's skin is the skull's, but parts still mount on the anchor surface (eyes and horns must not move). A click on
## the head maps to the NEAREST point of that mount surface: a coarse grid over (t, ang), then two finer passes. Off the head: {} (the
## caller's spine mapping). The snout itself is not a mount surface; its distance to the mount surface is the head growth (A251.1).
func _v3_pick(point: Vector3) -> Dictionary:
	var t0 := HEAD_T - .14
	var best := INF
	var bt := 0.0
	var ba := 0.0
	for i in 25:
		var t := lerpf(t0, 1.0, i / 24.0)
		for j in 32:
			var a := -PI + TAU * j / 32.0
			var d: float = (anchor(t, a)["p"] as Vector3).distance_squared_to(point)
			if d < best:
				best = d
				bt = t
				ba = a
	if bt <= t0 + .001:
		return {}
	var st := (1.0 - t0) / 24.0
	var sa := TAU / 32.0
	for _refine in 2:
		var ct := bt
		var ca := ba
		for i in range(-4, 5):
			var t := clampf(ct + st * i / 4.0, t0, 1.0)
			for j in range(-4, 5):
				var a := ca + sa * j / 4.0
				var d: float = (anchor(t, a)["p"] as Vector3).distance_squared_to(point)
				if d < best:
					best = d
					bt = t
					ba = a
		st /= 4.0
		sa /= 4.0
	return {"t": bt, "ang": wrapf(ba, -PI, PI), "point": point}


## Radius of the anatomical spine at t (end caps excluded).
func mount_radius(t: float) -> float:
	var f := clampf(t * (NS - 1), NC, NC + NSP - 1)
	var i: int = min(int(f), NC + NSP - 2)
	return lerpf(rad[i], rad[i + 1], f - i)


## rig.js orient(): surface frame for a radial mount (+Z out of the skin).
func orient(A: Dictionary, sink: float, rot: float, tilt: float) -> Transform3D:
	var n: Vector3 = A["n"]
	var u: Vector3 = A["u"]
	var b: Vector3 = u - n * n.dot(u) + A["t"] * n.dot(u)
	b -= n * b.dot(n)
	if b.length_squared() < 1e-4:
		b = A["t"]
	b = b.normalized()
	var a := b.cross(n)
	var q := Basis(a, b, n).orthonormalized().get_rotation_quaternion()
	if rot != 0.0:
		q = q * Quaternion(ZA, rot)
	if tilt != 0.0:
		q = q * Quaternion(X0, tilt)
	return Transform3D(Basis(q), A["p"] - n * sink)


func _shoulder_t(a := .2) -> float:
	var nodes: Array = genome["nodes"]
	var i := 1
	for j in range(2, nodes.size() - 2):
		if nodes[j]["r"] > nodes[i]["r"]:
			i = j
	return clampf((NC + float(i) / (nodes.size() - 1) * (NSP - 1)) / (NS - 1) + a, .3, .8)


## rig.js defaults(type): placement for a newly added part (studio use).
func default_part(type: String) -> Dictionary:
	var m: Dictionary = maker.meta(type) if maker else CreatureParts.library(asset_dir)["entries"].get(type, {})
	var leg: bool = m.get("leg", false) or m.get("fitted_leg", false)
	var t := .62
	if m.get("category") == "mouths": t = 1
	elif type.begins_with("tail_"): t = .12
	elif type == "eye_triad": t = .92
	elif type == "sac_spitter" or type == "fire_gland": t = 1
	elif type.begins_with("arm_"): t = _shoulder_t()
	elif type in ["wing_glider", "wing_insect", "wing_vane", "wing_flap"]: t = _shoulder_t(.14)
	elif leg: t = .5
	var ang := 0.0
	if m.get("category") == "mouths" or type == "eye_triad": ang = 0
	elif leg: ang = 2.1
	elif m.get("category") == "wings": ang = 1.3
	elif type.begins_with("arm_"): ang = .95
	var p := {"type": type, "t": t, "ang": ang}
	if m.get("leg", false):
		p["w"] = m["w"]
		p["k"] = m["k"].duplicate()
		p["f"] = m["f"].duplicate()
	else:
		p["size"] = 1
	if m.has("len"):
		p["len"] = m["len"]
	if type == "cuerno":
		p["curve"] = .5
	return p


# ================================================================ skeleton

func _build_skeleton(body_geo: CreatureGeo) -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	body_root.add_child(skeleton)
	var rings: Array = []
	for i in range(0, NS - 1, BONE_STRIDE):
		rings.append(i)
	if rings[-1] != NS - 1:
		rings.append(NS - 1)
	# Root = bone head nearest the widest anatomical ring.
	var widest := NC
	for i in range(NC, NC + NSP):
		if rad[i] > rad[widest]:
			widest = i
	var root_k := 0
	for k in rings.size():
		if abs(rings[k] - widest) < abs(rings[root_k] - widest):
			root_k = k
	var globals: Array = []
	for k in rings.size():
		var fr: Dictionary = frames[rings[k]]
		globals.append(Transform3D(Basis(fr["s"], fr["u"], fr["t"]).orthonormalized(), rest[rings[k]]))
	var head_ring := NC + NSP - 1
	var head_k := 0
	for k in rings.size():
		skeleton.add_bone("spine_%02d" % k)
		bone_ring.append(rings[k])
		if abs(rings[k] - head_ring) < abs(rings[head_k] - head_ring):
			head_k = k
	for k in rings.size():
		var parent := -1
		if k > root_k:
			parent = k - 1
		elif k < root_k:
			parent = k + 1
		skeleton.set_bone_parent(k, parent)
		var local: Transform3D = globals[k] if parent < 0 else (globals[parent] as Transform3D).affine_inverse() * globals[k]
		skeleton.set_bone_rest(k, local)
		skeleton.set_bone_pose(k, local)
	root_bone = root_k
	head_bone = head_k
	if _weld_part >= 0 and Craneo.applies(bio):
		# Mouth v3: the lower jaw is a bone under the head bone, hinged at the condyle (craneo.gd). Appended last: no spine bone index moves.
		var cr = Craneo.new(maker)
		cr.prepare(self)   # grows the head to the skull first (owner A251.1): the hinge is planned on the grown outline
		var jb := skeleton.get_bone_count()
		skeleton.add_bone("jaw")
		bone_ring.append(bone_ring[head_k])
		skeleton.set_bone_parent(jb, head_k)
		var jl: Transform3D = (globals[head_k] as Transform3D).affine_inverse() * cr.hinge_transform()
		skeleton.set_bone_rest(jb, jl)
		skeleton.set_bone_pose(jb, jl)
		jaw_bone = jb
	for k in rings.size():
		spine_bones.append(k)
		var t := float(rings[k]) / (NS - 1)
		if k == head_k:
			pass
		elif t < .35 and k < root_k:
			tail_bones.append(k)
		elif t >= .68 and k < head_k:
			neck_bones.append(k)
		elif k < head_k:
			torso_bones.append(k)
	# Body skin weights: linear blend between the two bone heads around a ring.
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in NS:
		var k := 0
		while k < rings.size() - 2 and rings[k + 1] <= i:
			k += 1
		var f := float(i - rings[k]) / float(rings[k + 1] - rings[k])
		for j in RN:
			bones.append_array([k, k + 1, 0, 0])
			weights.append_array([1.0 - f, f, 0.0, 0.0])
	_body_bones = bones
	_body_weights = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_geo.to_arrays(bones, weights), [], {}, CreatureGeo.SURFACE_FLAGS)
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	body_mesh.mesh = mesh
	body_mesh.material_override = materials.skin_body
	skeleton.add_child(body_mesh)
	body_mesh.skeleton = NodePath("..")
	body_mesh.skin = skeleton.create_skin_from_rest_transforms()
	body_mesh.set_meta("material_region", "skin")


## Bone whose head ring is nearest spine parameter t.
func bone_for_t(t: float) -> int:
	var ring := int(round(clampf(t, 0, 1) * (NS - 1)))
	var best := 0
	for k in bone_ring.size():
		if abs(bone_ring[k] - ring) < abs(bone_ring[best] - ring):
			best = k
	return best


func bone_rest_global(bone: int) -> Transform3D:
	return skeleton.get_bone_global_rest(bone)


func _attachment(bone: int) -> BoneAttachment3D:
	if _attachments.has(bone):
		return _attachments[bone]
	var att := BoneAttachment3D.new()
	att.name = "Bone_" + skeleton.get_bone_name(bone)
	att.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(att)
	att.bone_idx = bone
	att.transform = skeleton.get_bone_global_rest(bone)
	_attachments[bone] = att
	return att


## Parents `node` (whose transform is in body space) to the bone nearest t.
func _attach(node: Node3D, t: float) -> int:
	var bone := bone_for_t(t)
	if jaw_bone >= 0:                 # a skull's skin is all on the head bone (craneo.gd): teeth, tongue and nostrils on the cap bones ahead of it left the lips when the head turned
		bone = mini(bone, head_bone)
	var att := _attachment(bone)
	node.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * node.transform
	att.add_child(node)
	return bone


# ================================================================ parts

func _centered(p: Dictionary) -> bool:
	return not maker.is_leg(p["type"]) and abs(sin(float(p["ang"]))) < .14


## Instances of one part type on this creature (each non-centred part is built on both sides, `sides` = 2; radial bodies pass their
## fold). Many copies of a part (a porcupine's quills) are built at the low-detail level, so the whole animal stays light.
func _crowd(plist: Array, type: String, copies: int) -> int:
	var n := 0
	for q in plist:
		if q["type"] == type:
			n += 1 if _centered(q) or int(q.get("single", 0)) != 0 else copies
	return n


## Distance on the skin from part `pi` to the nearest other part of its type (not its own mirror), INF when alone. For the spacing rule of spines and plates.
func _spacing(plist: Array, pi: int) -> float:
	var p: Dictionary = plist[pi]
	var here: Vector3 = anchor(float(p["t"]), float(p["ang"]))["p"]
	var best := INF
	for qi in plist.size():
		if qi != pi and plist[qi]["type"] == p["type"]:
			best = minf(best, here.distance_to(anchor(float(plist[qi]["t"]), float(plist[qi]["ang"]))["p"]))
			best = minf(best, here.distance_to(anchor(float(plist[qi]["t"]), -float(plist[qi]["ang"]))["p"]))
	return best


## Where an ear sits (t, ang): the gene's place, moved up the head and then back until it clears every eye, horn and crest by the size of
## their roots and the other ear by its own root (look only; ear_looks.gd gives the root size). The head's own girth sets every size.
func _ear_place(plist: Array, pi: int) -> Vector2:
	var p: Dictionary = plist[pi]
	var Looks := preload("res://creature/ear_looks.gd")
	var rb_k: float = float(Looks.params(Looks.look_for(p, str(genome.get("name", ""))))["base"]) * .5
	var t := minf(float(p["t"]), .895)   # behind the head's rounded end (HEAD_T .915), where a cylinder of the head ring radius is the head
	var ang := minf(float(p["ang"]), .9)   # the upper part of the skull
	for it in 14:
		var r := mount_radius(t)
		var here: Vector3 = anchor(t, ang)["p"]
		var ok := true
		var need_ears := 1.3 * rb_k * r * 2.0
		if here.distance_to(anchor(t, -ang)["p"]) < need_ears:
			ok = false
		for qi in plist.size():
			var q: Dictionary = plist[qi]
			var qt: String = q["type"]
			var qr := 0.0
			if qt == "ojo":
				qr = preload("res://creature/part_proportions.gd").eye_radius(mount_radius(float(q["t"])), float(q.get("size", .5))) * 1.15
			elif qt in ["cuerno", "asta"]:
				qr = .3 * mount_radius(float(q["t"])) * clampf(float(q.get("size", 1.0)), .3, 1.2)
			elif qt == "cresta":
				qr = .4 * mount_radius(float(q["t"]))
			else:
				continue
			for sg in [1.0, -1.0]:
				if here.distance_to(anchor(float(q["t"]), sg * float(q["ang"]))["p"]) < qr + rb_k * r * 2.0 * .7:
					ok = false
		if ok:
			break
		if it < 4:
			t = maxf(t - .012, .5)
		else:
			ang = maxf(ang - .07, .45)
	return Vector2(t, ang)


func _build_parts() -> void:
	var nodes: Array = genome["nodes"]
	var max_r := 0.0
	for n in nodes:
		max_r = max(max_r, float(n["r"]))
	var plist: Array = genome["parts"].duplicate()
	var own := plist.size()
	if radial == null:
		plist.append_array(preload("res://creature/eye_looks.gd").native_of(genome))
	var mounts := []
	for part in plist:
		if maker.is_leg(part.type) and not float(part.t) in mounts:
			mounts.append(float(part.t))
	mounts.sort()
	# Build the skull on the original cap before mounting anything on its surface,
	# even when an imported genome lists an eye before the mouth.
	var eye_surface: TriangleMesh
	var order := range(plist.size())
	if _weld_part > 0:
		order.erase(_weld_part)
		order.push_front(_weld_part)
	var beaked := radial == null and BeakProposals.form_of(str(genome.get("name", ""))) != "" and plist.any(func(q): return q["type"] == "pico" and _centered(q))
	for pi in order:
		var p: Dictionary = plist[pi]
		var m: Dictionary = maker.meta(p["type"])
		var sides := [1] if _centered(p) else [1, -1]
		if int(p.get("single", 0)) != 0 and not maker.is_leg(p["type"]) and not _centered(p):
			sides = [int(p["single"])]    # one giant claw, one eye: the creator made this part single (A24)
		var pt := float(p["t"])
		var pang := float(p["ang"])
		if p["type"] == "oreja" and CreatureJoints.level > 0 and radial == null and preload("res://creature/oreja.gd").is_new(str(genome.get("name", ""))):
			var ep := _ear_place(plist, pi)    # look only: the ear clears the eyes, horns and crest and the other ear (the gene's t and ang stay as they are)
			pt = ep.x
			pang = ep.y
		for sg in sides:
			var A := anchor(pt, sg * pang)
			var o: Vector3 = A["p"]
			if maker.is_leg(p["type"]):
				_make_leg(pi, p, sg, A, mounts.find(pt) >= mounts.size() / 2.0)
				continue
			if p["type"] == "ojo" and jaw_bone >= 0 and _weld_part >= 0 and _weld_part < pi:   # a v3 skull may say where its eyes sit (look only: `parts` keeps the genes)
				var ea := _skull_eye(sg)
				if not ea.is_empty():
					A = ea
					o = A["p"]
			if p["type"] in ["tallo", "eye_stalk"] and beaked:   # a beaked head carries its eye stalks on the skull, not on the neck behind it (look only)
				var sa := BeakProposals.stalk_anchor(BeakProposals.form_of(str(genome.get("name", ""))), rest[NC + NSP - 1], rad[NC + NSP - 1], atan2((frames[NC + NSP - 1]["t"] as Vector3).y, (frames[NC + NSP - 1]["t"] as Vector3).z), sg)
				if not sa.is_empty():
					A = sa
					o = A["p"]
					pt = HEAD_T
			var ctx := {"head": float(nodes[-1]["r"]), "body": max_r, "height": o.y + ground_offset, "mouthHeight": float(nodes[-1]["y"]) + ground_offset}
			var sink := 0.0 if String(p["type"]).begins_with("tail_") else .015
			var rot := float(p.get("rot", 0.0))
			var tilt := float(p.get("tilt", 0.0))
			var xf := orient(A, sink, rot * sg, tilt)
			var mount: String = m.get("mount", "")
			if mount in ["body", "upright"]:
				var upright := mount == "upright"
				var fr: Dictionary = frames[int(round(float(p["t"]) * (NS - 1)))]
				var q := Basis(X0 if upright else fr["s"], Y if upright else A["u"], ZA if upright else A["t"]).orthonormalized().get_rotation_quaternion()
				if rot != 0.0:
					q = q * Quaternion(ZA, rot * sg)
				if tilt != 0.0:
					q = q * Quaternion(X0, tilt)
				xf.basis = Basis(q) * Basis.from_scale(Vector3(sg, 1, 1))
			var pp := p
			var new_ear: bool = p["type"] == "oreja" and CreatureJoints.level > 0 and preload("res://creature/oreja.gd").is_new(str(genome.get("name", "")))
			if _centered(p) and p["type"] in CHIRAL:    # a midline horn or quill is built symmetric (owner 2026-12-22)
				pp = pp.duplicate()
				pp["_mid"] = true
			if new_ear:   # the ear is built with x = forward: tell it which way the part frame's x runs on this side (look only)
				pp = p.duplicate()
				pp["_up"] = xf.basis.inverse() * (A["u"] as Vector3)
				pp["_fv"] = xf.basis.inverse() * (A["t"] as Vector3)
			if p["type"] in ["romo", "jaw_nipper"] and float(p["t"]) >= .95 and _centered(p) and CreatureJoints.level > 0 and CreatureParts.Exemplars.HEAD_JOIN and _weld_part < 0:
				pp = p.duplicate()
				_hide_head_cap()
				pp["_join"] = _head_join(xf)
			# Head parts keep their drawn height inside a share of the head (part_proportions.gd). Look only: `parts` below keeps the gene's size.
			var fitted: float = preload("res://creature/part_proportions.gd").clamp_size(str(p["type"]), float(p.get("size", 1.0)))
			if not is_equal_approx(fitted, float(p.get("size", 1.0))):
				if pp == p:
					pp = p.duplicate()
				pp["size"] = fitted
			var stalked: bool = p["type"] == "lure_lantern" and radial == null and CreatureParts.LureStalk.wears(str(genome.get("name", "")))
			if stalked:
				pp = pp.duplicate()
				pp["_stalk"] = [str(genome.get("name", "")), xf.basis]
			maker.crowd = _crowd(plist, p["type"], 2)
			if p.type in ["ojo", "tallo", "eye_stalk"] and CreatureJoints.level > 0:
				ctx.merge(preload("res://creature/eye_looks.gd").frame(self, p, pi, sg, xf))
				if p.type == "ojo" and radial == null:
					if eye_surface == null:
						eye_surface = TriangleMesh.new()
						eye_surface.create_from_faces(body_mesh.mesh.get_faces())
					ctx.triangles = eye_surface
			if p["type"] == "pico" and BeakProposals.form_of(str(genome.get("name", ""))) != "" and radial == null and _centered(p):    # a beaked head (beak.gd WEARS), or a proposal in the review tools
				maker.crowd = 1
				var hg := _proposal_head(plist)
				hg.name = "%s_%d" % [p["type"], pi]
				_project_skin(hg, Transform3D.IDENTITY)
				var hbone := _attach(hg, HEAD_T)    # the head ring's bone: the cap-tip bone curls on its own
				parts.append({"index": pi, "type": p["type"], "category": m.get("category", ""), "side": sg, "node": hg,
					"t": float(p["t"]), "ang": float(p["ang"]), "size": float(p.get("size", 1.0)), "bone": hbone, "mount": "radial",
					"mount_radius": mount_radius(p["t"]), "hooks": _hooks(hg)})
				continue
			maker.welded = pi == _weld_part
			var g := maker.make(pp, o, mount_radius(pt), ctx)
			maker.welded = true
			maker.crowd = 1
			if sides.size() == 2 and p["type"] in CHIRAL and sg == (1 if p["type"] == "cuerno" else -1):
				_mirror_x(g)    # the two sides of a pair are mirror images. Horns take the -1 side's shape (it splays outward, the intended V, and clears the eyes)
			g.name = "%s_%d%s" % [p["type"], pi, "" if sg > 0 else "_mirror"]
			if CreatureJoints.level > 0 and radial == null and not new_ear and not stalked:   # every other family stays inside its share of the girth it sits on (round 3, look only)
				var fit_s: Vector3 = preload("res://creature/part_proportions.gd").fit(str(p["type"]), g, {"D": mount_radius(p["t"]) * 2.0, "B": max_r * 2.0,
					"L": body_span(), "spacing": _spacing(plist, pi)})
				if fit_s != Vector3.ONE:
					xf.basis = xf.basis * Basis.from_scale(fit_s)
			g.transform = xf
			if beaked and p["type"] in ["tallo", "eye_stalk"]:
				g.set_meta("on_skull", true)    # collide_check.gd: its base sits in the head as other parts' bases sit in the body
			if pi == _weld_part:
				_weld_mouth(g, xf, bone_for_t(p["t"]))
			if (p.type in ["ojo", "tallo", "eye_stalk", "cuerno", "pua", "tail_spike", "placa", "cresta", "romo", "jaw_nipper", "tail_hammer"] or new_ear or (p.type == "fauces" and Craneo.new_mouth(bio) and (pi == _weld_part or not Craneo.applies(bio)))) and CreatureJoints.level > 0:
				_project_skin(g, Transform3D.IDENTITY)
			# A v3 mouth's lips ride the head bone and its jaw bone: teeth, tongue and nose must ride the head bone too. On the snout-tip bone (t 1) they
			# slid against the lips whenever the head aimed, and Garfio's canine came out through its upper lip (alpha-art A1; eval_pierce3.py poses it).
			var bone := _attach(g, HEAD_T if g.has_meta("v3_lining") else pt)
			(parts if pi < own else native).append({"index": pi, "type": p["type"], "category": m.get("category", ""), "side": sg, "node": g,
				"t": float(p["t"]), "ang": float(p["ang"]), "size": float(p.get("size", 1.0)), "bone": bone,
				"mount": mount if mount != "" else "radial", "mount_radius": mount_radius(p["t"]), "hooks": _hooks(g)})


## The proposed head/beak (beak.gd) with the places it needs: the head's last ring, a brow over each eye and the two ear fins.
func _proposal_head(plist: Array) -> Node3D:
	var last := NC + NSP - 1
	var R := rad[last]
	var axis: Vector3 = frames[last]["t"]
	var brows := []
	var fins := []
	for p in plist:
		if p["type"] == "ojo":
			for sg in [1.0, -1.0]:
				var line := []
				for k in 5:
					var u := k / 4.0
					var A := anchor(float(p["t"]) + lerpf(-.045, .05, u), sg * (float(p["ang"]) - .42 - .06 * sin(u * PI)))
					line.append((A["p"] as Vector3) + (A["n"] as Vector3) * R * (.04 + .24 * sin(u * PI)))
				brows.append(line)
	for sg in [1.0, -1.0]:
		var A := anchor(.872, sg * .62)
		var out: Vector3 = A["n"]
		fins.append([(A["p"] as Vector3) - out * R * .05, (A["p"] as Vector3) - (A["t"] as Vector3) * R * 2.7 + out * R * .55, out])
	var which := BeakProposals.form_of(str(genome.get("name", "")))
	if BeakProposals.FORMS[which].face:
		_hide_head_cap()
		set_meta("long_beak", true)     # loco_rig_adapter.gd: the neck curls down less in an action
	return BeakProposals.build(maker, {"form": which, "centre": rest[last], "R": R, "pitch": atan2(axis.y, axis.z), "sides": RN, "brows": brows, "fins": fins})


## Parts whose shape is not its own mirror image (a horn's splay and lean, a quill's side quills and yaw).
const CHIRAL := ["cuerno", "pua"]

## Mirrors a freshly built part across its own x = 0 (geometry and child transforms; `orient` then makes side -1 the exact mirror of side +1).
func _mirror_x(n: Node3D) -> void:
	var M := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	for ch in n.get_children():
		if ch is Node3D:
			ch.transform = M * ch.transform * M
			_mirror_x(ch)
	if n is MeshInstance3D and n.has_meta("geo"):
		var geo: CreatureGeo = n.get_meta("geo")
		geo.apply_transform(M)    # flips the winding back


func _skull_eye(sg: int) -> Dictionary:
	var cr = Craneo.new(maker)
	cr.setup(self)
	return cr.eye_anchor(float(sg))


## The head's last real ring (every vertex, position and normal) in the frame of a head-end part, for a skin dome that starts exactly
## on it (romo, jaw_nipper: Exemplars.head_dome). Look-only.
func _head_join(xf: Transform3D) -> Dictionary:
	var last := NC + NSP - 1
	var inv := xf.affine_inverse()
	var ring := PackedVector3Array()
	var nrm := PackedVector3Array()
	for j in RN:
		ring.append(inv * _body_geo.pos[last * RN + j])
		nrm.append((inv.basis * _body_geo.nrm[last * RN + j]).normalized())
	if OS.get_environment("DOME_DEBUG") != "":
		for q in range(last - 5, last + NC + 1):
			var cc := Vector3.ZERO
			for j in RN:
				cc += _body_geo.pos[q * RN + j]
			cc /= RN
			print("RING ", q, " centre ", cc, " radius ", _body_geo.pos[q * RN].distance_to(cc))
	# How fast the head's radius was changing going into the join (metres per metre), so the dome leaves it with the same slope.
	var r1 := 0.0
	var r0 := 0.0
	var c1 := Vector3.ZERO
	var c0 := Vector3.ZERO
	for j in RN:
		c1 += _body_geo.pos[last * RN + j]
		c0 += _body_geo.pos[(last - 1) * RN + j]
	c1 /= RN
	c0 /= RN
	for j in RN:
		r1 += _body_geo.pos[last * RN + j].distance_to(c1)
		r0 += _body_geo.pos[(last - 1) * RN + j].distance_to(c0)
	var prev := PackedVector3Array()
	for j in RN:
		prev.append(inv * _body_geo.pos[(last - 1) * RN + j])
	return {"ring": ring, "nrm": nrm, "prev": prev, "slope": clampf((r1 - r0) / RN / maxf(c1.distance_to(c0), 1e-4), -1.0, 1.0)}


## A head-end skin dome (_head_join) replaces the head's rounded end: collapse the cap rings into the head's last ring so the old cap cannot
## poke through the dome where the spine bends. Look-only, once.
var _cap_hidden := false

func _hide_head_cap() -> void:
	if _cap_hidden:
		return
	_cap_hidden = true
	var geo := _body_geo
	var last := NC + NSP - 1
	var centre := Vector3.ZERO
	for j in RN:
		centre += geo.pos[last * RN + j]
	centre /= RN
	for m in range(1, NC + 1):
		var k := 1.0 - float(m) / NC
		for j in RN:
			geo.pos[(last + m) * RN + j] = centre + (geo.pos[last * RN + j] - centre) * k * .9
	# Re-shade the last rings from the surface itself (backward differences along the spine): the head's own normals deviate from it by a few
	# degrees, which would show as a line where the dome continues them.
	for m in range(0, 3):
		var i := last - m
		var w := 1.0 - float(m) / 3.0
		for j in RN:
			var along: Vector3 = geo.pos[i * RN + j] - geo.pos[(i - 1) * RN + j]
			var around: Vector3 = geo.pos[i * RN + (j + 1) % RN] - geo.pos[i * RN + (j + RN - 1) % RN]
			var n := around.cross(along).normalized()
			if n.dot(geo.nrm[i * RN + j]) < 0.0:
				n = -n
			geo.nrm[i * RN + j] = geo.nrm[i * RN + j].lerp(n, w).normalized()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geo.to_arrays(_body_bones, _body_weights), [], {}, CreatureGeo.SURFACE_FLAGS)
	body_mesh.mesh = mesh


## The mouth part (index) that is welded into the head: new mouths only, one centred at the head tip.
func _weldable_mouth() -> int:
	if not (Craneo.new_mouth(bio) and CreatureParts.Exemplars.WELD and CreatureJoints.level > 0):
		return -1
	var plist: Array = genome["parts"]
	for pi in plist.size():
		var p: Dictionary = plist[pi]
		if p["type"] == "fauces" and float(p["t"]) >= .95 and _centered(p):
			return pi
		# mouth v3: Pastor's romo becomes the horse grazer (craneo.gd V3_BY_NAME); every other romo keeps its boss
		if p["type"] == "romo" and float(p["t"]) >= .95 and _centered(p) and Craneo.takes_romo(bio):
			return pi
	return -1


## A point of body ring i at fractional vertex index f (wrapping), with every per-vertex attribute.
func _ring_sample(i: int, f: float) -> Dictionary:
	var geo := _body_geo
	var j0 := int(floorf(f)) % RN
	var j1 := (j0 + 1) % RN
	var k: float = f - floorf(f)
	var a := i * RN + j0
	var b := i * RN + j1
	var sk := Vector4(geo.skin[a * 4], geo.skin[a * 4 + 1], geo.skin[a * 4 + 2], geo.skin[a * 4 + 3]).lerp(
		Vector4(geo.skin[b * 4], geo.skin[b * 4 + 1], geo.skin[b * 4 + 2], geo.skin[b * 4 + 3]), k)
	return {"pos": geo.pos[a].lerp(geo.pos[b], k), "nrm": geo.nrm[a].lerp(geo.nrm[b], k).normalized(),
		"uv": geo.uv[a].lerp(geo.uv[b], k), "uv2": geo.uv2[a].lerp(geo.uv2[b], k), "skin": sk}


## Looks the muzzle's top-arc section up at a fractional station and a signed angle psi (linear along the ring).
func _muzzle_point(stations: Array, psi: PackedFloat32Array, full: Transform3D, kf: float, ps: float) -> Vector3:
	var k0 := clampi(int(floorf(kf)), 0, stations.size() - 1)
	var k1 := mini(k0 + 1, stations.size() - 1)
	var kk := kf - float(k0)
	var e := 0
	while e < psi.size() - 2 and psi[e + 1] < ps:
		e += 1
	var u := clampf((ps - psi[e]) / maxf(psi[e + 1] - psi[e], 1e-5), 0.0, 1.0)
	var r0: PackedVector3Array = stations[k0]
	var r1: PackedVector3Array = stations[k1]
	var a := r0[e].lerp(r0[e + 1], u)
	var b := r1[e].lerp(r1[e + 1], u)
	return full * a.lerp(b, kk)


## Welds the mouth's outer skin into the head: the body's own end-cap rings (and the rings appended after them) are
## morphed, over the cap, into the skull-derived muzzle sections, so the muzzle is the head's own surface: same
## vertices, bone weights, pattern coordinates and (at the join ring) normals. The morph weight starts with zero
## slope, so the surface leaves the last real ring exactly as the head does. Columns below the lip line stay the
## head's own dome (the chin and cheek), which the lip margin peels away from.
func _weld_mouth(g: Node3D, xf: Transform3D, attach_bone: int) -> void:
	if g.has_meta("v3") and jaw_bone >= 0:
		var cr = g.get_meta("v3_craneo")
		cr.weld(self, g, xf)
		cr.furnish(g, xf)
		return
	var spec: Dictionary = g.get_meta("weld", {})
	if spec.is_empty():
		return
	var geo := _body_geo
	var last := NC + NSP - 1
	# The muzzle sits inside the older-mouth wrapper node ("inner"): compose the transforms up to the part root.
	var mz := g.find_child("Muzzle", true, false) as Node3D
	var local := mz.transform
	var par := mz.get_parent() as Node3D
	while par != null and par != g:
		local = par.transform * local
		par = par.get_parent() as Node3D
	var full: Transform3D = xf * local
	if OS.get_environment("WELD_DEBUG") != "":
		print("WELD xf ", xf, " muzzle ", spec["xf"], " rest ", rest[last], " sx basis.x ", full.basis.x, " s ", frames[last]["s"], " psi ", spec["psi"])
		var sk := (spec["rings"] as Array)[(spec["rings"] as Array).size() - 1] as PackedVector3Array
		print("WELD last station local ", sk)
	var stations: Array = spec["rings"]
	var psi: PackedFloat32Array = spec["psi"]
	var steps := stations.size() - 1
	var fr: Dictionary = frames[last]
	var sx := 1.0 if (full.basis.x as Vector3).dot(fr["s"]) >= 0.0 else -1.0
	var half := int(OS.get_environment("WELD_COLS")) if OS.get_environment("WELD_COLS") != "" else 6
	var theta_e := float(half) / RN * TAU
	var psi_max := maxf(absf(psi[0]), absf(psi[psi.size() - 1]))
	var cols := PackedInt32Array()
	for j in range(RN - half, RN):
		cols.append(j)
	for j in range(0, half + 1):
		cols.append(j)
	var nc := cols.size()
	var th := PackedFloat32Array()
	var ps := PackedFloat32Array()
	for j in cols:
		var t := float(j) / RN * TAU
		t = t - TAU if t > PI + .001 else t
		th.append(t)
		ps.append(-sx * t / theta_e * psi_max)
	var kb := maxf(1.0, round(float(steps) * .4))
	var cap_rings := NC
	var apex := last + cap_rings
	var original: PackedVector3Array = geo.pos.duplicate()
	var arc := (geo.uv[last * RN] as Vector2).x
	var arc_m := PackedFloat32Array([arc])
	var ring_pts: Array = []
	# 1. Morph the cap rings.
	var prev_mean := Vector3.ZERO
	for m in range(0, cap_rings + 1):
		var i := last + m
		var w := smoothstep(0.0, 1.0, float(m) / cap_rings)
		var kf := kb * float(m) / cap_rings
		var pts := PackedVector3Array()
		for c in nc:
			var j := cols[c]
			var P := _muzzle_point(stations, psi, full, kf, ps[c])
			var q: Vector3 = original[i * RN + j].lerp(P, w)
			pts.append(q)
			if m > 0:
				geo.pos[i * RN + j] = q
		ring_pts.append(pts)
	# 2. Rings appended after the cap, one per remaining muzzle station.
	var base := geo.pos.size()
	var extra := int(steps - kb)
	for e in extra:
		var kf := kb + float(e + 1)
		var pts := PackedVector3Array()
		for c in nc:
			pts.append(_muzzle_point(stations, psi, full, kf, ps[c]))
		ring_pts.append(pts)
	# Pattern coordinates, bone weights and attributes for the moved and the new vertices.
	var theta_span := 2.0 * theta_e
	_weld_half = half
	var total_rings := ring_pts.size()
	var path := 0.0
	for m in total_rings:
		var pts: PackedVector3Array = ring_pts[m]
		var mean := Vector3.ZERO
		for q in pts:
			mean += q
		mean /= nc
		if m > 0:
			path += mean.distance_to(prev_mean)
		if OS.get_environment("WELD_DEBUG") != "":
			print("WELD ring ", m, " top ", pts[nc / 2], " edge0 ", pts[0], " edge1 ", pts[nc - 1])
		var ring_len := 0.0
		for c in nc - 1:
			ring_len += pts[c].distance_to(pts[c + 1])
		var r_eff := lerpf(rad[last], ring_len / theta_span, smoothstep(0.0, 1.0, float(m) / 2.0))
		var uv_arc: float = arc + path
		for c in nc:
			var j := cols[c]
			var uvv := Vector2(uv_arc, absf(th[c]) * r_eff)
			var uv2v := Vector2(r_eff, minf(1.0, float(last + m) / (NS - 1)))
			var vi: int
			if m <= cap_rings:
				vi = (last + m) * RN + j
				if m > 0:
					geo.uv[vi] = uvv
					geo.uv2[vi] = uv2v
					geo.skin[vi * 4] = pts[c].x
					geo.skin[vi * 4 + 1] = pts[c].y
					geo.skin[vi * 4 + 2] = pts[c].z
			else:
				vi = geo.pos.size()
				geo.pos.append(pts[c])
				geo.nrm.append(Vector3.UP)
				geo.uv.append(uvv)
				geo.uv2.append(uv2v)
				geo.skin.append_array([pts[c].x, pts[c].y, pts[c].z, cos(th[c])])
				_body_bones.append_array([_body_bones[(NS - 1) * RN * 4], _body_bones[(NS - 1) * RN * 4 + 1], attach_bone, 0])
				_body_weights.append_array([0.0, 1.0, 0.0, 0.0])
		prev_mean = mean
	# Faces of the appended rings (same winding as the body tube).
	for e in extra:
		for c in nc - 1:
			var a0: int = (apex * RN + cols[c]) if e == 0 else base + (e - 1) * nc + c
			var b0: int = (apex * RN + cols[c + 1]) if e == 0 else base + (e - 1) * nc + c + 1
			var c0 := base + e * nc + c
			var d0 := c0 + 1
			geo.idx.append_array([a0, c0, b0, b0, c0, d0])
	# Normals: the join ring keeps the head's own; the others follow the new surface, fading in over two rings.
	var touched := {}
	for m in range(1, cap_rings + 1):
		for c in nc:
			touched[(last + m) * RN + cols[c]] = m
		touched[(last + m) * RN + (cols[0] + RN - 1) % RN] = m
		touched[(last + m) * RN + (cols[nc - 1] + 1) % RN] = m
	for e in extra:
		for c in nc:
			touched[base + e * nc + c] = cap_rings + 1 + e
	var acc := {}
	for q in range(0, geo.idx.size(), 3):
		var ia := geo.idx[q]
		var ib := geo.idx[q + 1]
		var ic := geo.idx[q + 2]
		if not (touched.has(ia) or touched.has(ib) or touched.has(ic)):
			continue
		var fn := (geo.pos[ic] - geo.pos[ib]).cross(geo.pos[ia] - geo.pos[ib])
		for v in [ia, ib, ic]:
			acc[v] = (acc[v] if acc.has(v) else Vector3.ZERO) + fn
	for v in touched:
		var gn: Vector3 = (acc[v] as Vector3).normalized() if acc.has(v) and (acc[v] as Vector3).length_squared() > 1e-14 else (geo.nrm[v] if v < base else Vector3.UP)
		var mm: int = touched[v]
		var old: Vector3 = geo.nrm[v] if v < base else gn
		geo.nrm[v] = old.lerp(gn, smoothstep(0.0, 1.0, float(mm) / 2.0)).normalized()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geo.to_arrays(_body_bones, _body_weights), [], {}, CreatureGeo.SURFACE_FLAGS)
	body_mesh.mesh = mesh


## Sample the same rest-space pattern and countershading as the body at the socket.
func _project_skin(node: Node3D, parent_xf: Transform3D) -> void:
	var xf := parent_xf * node.transform
	if node is MeshInstance3D and node.material_override == materials.skin:
		var geo: CreatureGeo = node.get_meta("geo")
		geo.skin.resize(geo.pos.size() * 4)
		for i in geo.pos.size():
			var point := xf * geo.pos[i]
			var coords := _part_coords(point, xf.basis * geo.nrm[i]) if node.get_meta("smooth_skin", false) else _body_coords(point)
			geo.skin[i * 4] = point.x
			geo.skin[i * 4 + 1] = point.y
			geo.skin[i * 4 + 2] = point.z
			geo.skin[i * 4 + 3] = coords.dd
			geo.uv.append(coords.uv)
			geo.uv2.append(coords.uv2)
		if node.has_meta("orbit_samples"):
			var samples: Dictionary = node.get_meta("orbit_samples")
			for i in samples:
				var sample: Dictionary = samples[i]
				geo.uv[i] = geo.uv[i].lerp(sample.uv, sample.weight)
				geo.uv2[i] = geo.uv2[i].lerp(sample.uv2, sample.weight)
				geo.skin[i*4+3] = lerpf(geo.skin[i*4+3], sample.dd, sample.weight)
			node.remove_meta("orbit_samples")
		node.material_override = materials.lid_skin if node.has_meta("lid_segments") else materials.skin_body
	for child in node.get_children():
		_project_skin(child, xf)


func _hooks(g: Node3D) -> Dictionary:
	var h := {}
	for k in ["jaw", "lid", "gaze", "sway", "ear", "pinch", "wing", "arm", "tail", "sacs"]:
		if g.has_meta(k):
			h[k] = g.get_meta(k)
	return h


## rig.js fittedPose(): IK pose for G48 fitted legs (never written to genomes).
func _fitted_pose(p: Dictionary, height: float, r: float) -> Dictionary:
	var s: float = p.get("size", 1.0) * r / .6
	var w := .16 * s
	var rot := float(p.get("rot", 0.0))
	var tilt := float(p.get("tilt", 0.0))
	var k := Vector3(.32 * s, -height * .48, .34 * s + tilt * .3 * s).rotated(Y, rot)
	var f := Vector3(.35 * s, -height + w * .6, .12 * s).rotated(Y, rot)
	var out := p.duplicate(true)
	out["w"] = w
	out["k"] = [k.x, k.y, k.z]
	out["f"] = [f.x, f.y, f.z]
	return out


## Tip to tip of the body itself: a tail of extra spine nodes (long_tail.gd) does not count, so feet and parts keep their size.
func body_span() -> float:
	var i := LongTail.first_ring(LongTail.nodes_of(genome), NS, NC)
	return rest[i].distance_to(rest[NS - 1]) + (rad[i] if i > 0 else 0.0)


## Cube root of the body volume each leg carries (metres), for the foot size (part_proportions.gd `foot_scale`). Look only.
func _load_per_leg() -> float:
	var max_r := 0.0
	for n in genome["nodes"]:
		max_r = maxf(max_r, float(n["r"]))
	var vol: float = .785 * pow(max_r * 2.0, 2) * body_span()
	return pow(vol / maxf(float(bio.get("legs", 4)), 1.0), 1.0 / 3.0)


func _make_leg(pi: int, p: Dictionary, sg: int, A: Dictionary, front: bool) -> void:
	var m := maker.meta(p["type"])
	var fitted: bool = m.get("fitted_leg", false)
	var pose: Dictionary
	if fitted:
		pose = _fitted_pose(p, A["p"].y + ground_offset, mount_radius(p["t"]))
	else:
		pose = p.duplicate(true)
	pose["f"] = pose["f"].duplicate()
	pose["k"] = pose["k"].duplicate()
	pose["front"] = front
	var w_before := float(pose["w"])
	pose["f"][1] = -(A["p"].y + ground_offset) + w_before * .6
	pose["k"][1] = max(float(pose["k"][1]), float(pose["f"][1]) + .12)
	if CreatureJoints.level > 0 and radial == null:   # leg thickness against the torso it hangs from (round 3, look only)
		pose["w"] = preload("res://creature/part_proportions.gd").leg_width(float(pose["w"]), mount_radius(float(p["t"])) * 2.0)
		# COLL-1: the sole sits width * .6 under the ankle. A leg made THICKER by the proportion rule rested its sole 1-3 cm under the ground
		# (zanca: godot-creature-test, 114 "foot on the ground at rest" failures); the ankle goes up by the difference. A leg made thinner is left
		# as it was (its sole floats a little: the gait scorecards were set with it).
		if float(pose["w"]) > w_before:
			pose["f"][1] = -(A["p"].y + ground_offset) + float(pose["w"]) * .6
			pose["k"][1] = max(float(pose["k"][1]), float(pose["f"][1]) + .12)
	var kv := Vector3(pose["k"][0], pose["k"][1], pose["k"][2])
	var fv := Vector3(pose["f"][0], pose["f"][1], pose["f"][2])
	var a: float = max(.12, kv.length())
	var b: float = max(.12, (fv - kv).length())
	# Root direction: from the hip on the skin towards the body axis, in the limb's own space at rest (owner e165fe / 72aad0).
	var kd := Vector3(kv.x * sg, kv.y, kv.z).normalized()
	var inward_local := Quaternion(Vector3.DOWN, kd).inverse() * (-(A["n"] as Vector3))
	if fitted and sg < 0:
		inward_local.x = -inward_local.x
	var mode := float(bio["limbs"][pi]["mode"]) if bio.get("limbs", {}).has(pi) else 1.0
	if CreatureParts.KnuckleHand.wears(str(genome.get("name", "")), p):
		pose["_hand"] = sg
	var segs := maker.make_leg(p["type"], pose, A["p"], a, b, inward_local if CreatureJoints.level > 0 else Vector3.ZERO, mode, clampf(cos(float(p["ang"])) + CreatureParts.SHADE_SHIFT, -1.0, 1.0), _torso_radius_at(A) if radial == null else 0.0, CreatureParts.root_colour_gap(genome["skin"], clampf(cos(float(p["ang"])) + CreatureParts.SHADE_SHIFT, -1.0, 1.0)), _load_per_leg())   # `today` = the old straight-up root
	if CreatureJoints.level > 0 and radial == null and segs["ridge"]:
		segs["grip"] = p.type in ["pata", "leg_sprinter"]
		_add_haunch(A, float(segs["hip_r"]), segs, kd)
	var leg := CreatureLegChain.new()
	leg.upper_mat = _limb_skin(segs["up"], 1, a, mode)
	leg.lower_mat = _limb_skin(segs["lo"], 2, b, mode)
	leg.creature = self
	leg.part = p
	leg.part_index = pi
	leg.type = p["type"]
	leg.side = sg
	leg.upper = segs["up"]
	leg.lower = segs["lo"]
	leg.foot = segs["ft"]
	if float(segs.get("reach", 0.0)) > 0.0:   # the running foot: toes forward, never splayed, toe tip kept off the ground in heel-off
		leg.toe_out = .05
		leg.toe_reach = float(segs["reach"])
	leg.upper_length = a
	leg.lower_length = b
	leg.width = pose["w"]
	leg.mirrored_mesh = fitted
	var tag := "%s_%d%s" % [p["type"], pi, "" if sg > 0 else "_mirror"]
	leg.upper.name = tag + "_upper"
	leg.lower.name = tag + "_lower"
	leg.foot.name = tag + "_foot"
	for n in [leg.upper, leg.lower, leg.foot]:
		limbs.add_child(n)
	var hip := Node3D.new()
	hip.name = tag + "_hip"
	hip.transform = Transform3D(Basis(), A["p"])
	leg.hip_bone = _attach(hip, p["t"])
	leg.hip_marker = hip
	if segs.get("haunch") is CreatureGeo:
		var hm := maker._mesh(segs["haunch"], "skin", hip)
		hm.name = "haunch"
	leg.rest_knee = Vector3(kv.x * sg, kv.y, kv.z)
	leg.rest_foot = Vector3(fv.x * sg, fv.y, fv.z)
	legs.append(leg)


## Body-fixed haunch / shoulder mass for one leg (round 3), a child of the hip marker; returned in `segs["haunch"]` for the caller.
func _add_haunch(A: Dictionary, r: float, segs: Dictionary, leg_dir: Vector3) -> void:
	var n: Vector3 = A["n"]
	var u: Vector3 = A["u"]
	# The ridge continues the thigh backwards (away from the knee) along the flank: the thigh's own axis, projected on the skin.
	var up := -leg_dir - n * (-leg_dir).dot(n)
	if up.length_squared() < .04:
		up = u - n * u.dot(n)
	up = up.normalized() if up.length_squared() > .04 else A["t"]
	var t: Vector3 = A["t"]
	var g := CreatureParts.haunch_ridge(r, t, n, up, _torso_radius_at(A))
	var hip_pos: Vector3 = A["p"]
	if segs.get("grip", false):
		g = CreatureParts.Exemplars.resample(g, 7 if CreatureParts.Exemplars.low_detail() else 10, 7 if CreatureParts.Exemplars.low_detail() else 14)
	var n_v := g.pos.size()
	g.skin.resize(n_v * 4)
	for i in n_v:
		var bp := hip_pos + g.pos[i]
		var b := _body_coords(bp)
		g.skin[i * 4] = bp.x
		g.skin[i * 4 + 1] = bp.y
		g.skin[i * 4 + 2] = bp.z
		g.skin[i * 4 + 3] = clampf(b["dd"] + CreatureParts.SHADE_SHIFT, -1.0, 1.0)
	segs["haunch"] = g


## Distance from the spine to the hip anchor along the surface normal (the torso radius the haunch ridge follows).
func _torso_radius_at(A: Dictionary) -> float:
	var best := 1e9
	var bi := 0
	for i in NS:
		var d: float = (A["p"] as Vector3).distance_squared_to(rest[i])
		if d < best:
			best = d
			bi = i
	return maxf(((A["p"] as Vector3) - rest[bi]).dot(A["n"]), .02)


## The body tube's own skin coordinates at a point beside it (back/belly weight, UV, UV2 exactly as the body vertices get them in build()),
## so a mesh given them with the body material takes the body's colour, pattern and thickness shading and is displaced like the body.
func _body_coords(p: Vector3) -> Dictionary:
	var best := 1e9
	var bi := 0
	for i in NS:
		var d := p.distance_squared_to(rest[i])
		if d < best:
			best = d
			bi = i
	var fr: Dictionary = frames[bi]
	var v: Vector3 = p - rest[bi]
	v -= fr["t"] * v.dot(fr["t"])
	var dd := 0.0
	if v.length_squared() > 1e-8:
		dd = clampf(v.normalized().dot(fr["u"]), -1.0, 1.0)
	var arc := 0.0
	for i in range(1, bi + 1):
		arc += rest[i].distance_to(rest[i - 1])
	return {"dd": dd, "uv": Vector2(arc, acos(dd) * rad[bi]), "uv2": Vector2(rad[bi], float(bi) / (NS - 1))}


## Pattern coordinates for a part that runs on past the head (a muzzle). Continuous along the spine (no jump between
## nearest rings), the arc keeps growing ahead of the last ring, and the countershading follows the surface normal
## (as on the body tube) instead of the offset from the axis, which flips on a muzzle that lies along it.
func _part_coords(p: Vector3, n: Vector3) -> Dictionary:
	var last := NC + NSP - 1
	var best := 1e18
	var bi := NC
	var bk := 0.0
	for i in range(NC, last):
		var a: Vector3 = rest[i]
		var ab: Vector3 = rest[i + 1] - a
		var l2 := ab.length_squared()
		var k := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-12 else 0.0
		var d := p.distance_squared_to(a + ab * k)
		if d < best:
			best = d
			bi = i
			bk = k
	var arc_last := 0.0
	var arc_i := 0.0
	for i in range(1, last + 1):
		arc_last += (rest[i] as Vector3).distance_to(rest[i - 1])
		if i == bi:
			arc_i = arc_last
	var arc: float
	var r: float
	var tail: Vector3 = frames[last]["t"]
	var ahead: float = (p - (rest[last] as Vector3)).dot(tail)
	if bi == last - 1 and bk >= 1.0 and ahead > 0.0:
		arc = arc_last + ahead
		r = rad[last]
	else:
		arc = arc_i + bk * (rest[bi] as Vector3).distance_to(rest[bi + 1])
		r = lerpf(rad[bi], rad[bi + 1], bk)
	var fr: Dictionary = frames[bi + 1 if bk > .5 else bi]
	var angle := acos(clampf(n.normalized().dot(fr["u"]), -1.0, 1.0))
	# Where the point is well off the axis, the angle round the ring is better read from its position (a flat top
	# has one normal but many positions, which would stretch the pattern into a band).
	var axis_pt: Vector3 = (rest[bi] as Vector3).lerp(rest[bi + 1], clampf(bk, 0.0, 1.0)) if arc != arc_last + ahead else rest[last]
	var off: Vector3 = p - axis_pt
	off -= (fr["t"] as Vector3) * off.dot(fr["t"])
	var w := smoothstep(.3 * r, .8 * r, off.length())
	var angle_pos := atan2(absf(off.dot(fr["s"])), off.dot(fr["u"]))
	angle = lerpf(angle, angle_pos, w)
	var dd := cos(angle)
	return {"dd": dd, "uv": Vector2(arc, angle * r), "uv2": Vector2(r, float(bi) / (NS - 1))}


## Gives the skin meshes of one limb segment their own copy of the skin material (the flex uniform is per segment).
func _limb_skin(seg: Node3D, part: int, seg_len: float, mode: float) -> ShaderMaterial:
	var m := materials.limb_material(part, seg_len, mode)
	for c in seg.get_children():
		if c is MeshInstance3D and c.material_override == materials.skin:
			c.material_override = m
	return m


## Muscle masses at the hips and shoulders, and the wet radius around the snout (body rest space), for the body shader.
func _setup_actuation() -> void:
	var mounts: Array = []
	for l in legs:
		var A := anchor(l.part["t"], l.side * l.part["ang"])
		var pos: Vector3 = A["p"]
		var r := mount_radius(l.part["t"]) * .8
		var dup := false
		for m in mounts:
			if Vector3(m.x, m.y, m.z).distance_to(pos) < .05:
				dup = true
		if not dup and mounts.size() < 6:
			mounts.append(Vector4(pos.x, pos.y, pos.z, r))
	var packed: Array = []
	for i in 6:
		packed.append(mounts[i] if i < mounts.size() else Vector4())
	var head: Vector3 = rest[NS - 1]
	var head_r: float = rad[NS - 1]
	for m in materials.skin_materials():
		m.set_shader_parameter("mounts", packed)
		m.set_shader_parameter("n_mounts", mounts.size())
		m.set_shader_parameter("snout", Vector4(head.x, head.y, head.z, maxf(head_r * 2.2, .25)))


## rig.js layout(): rest knee/foot, pole, home, hang, stride and leg groups.
func _layout_legs() -> void:
	var st := 1e9
	for l in legs:
		var A := anchor(l.part["t"], l.side * l.part["ang"])
		var hp: Vector3 = A["p"]
		var sole: float = hp.y + l.rest_foot.y - l.width * .6
		var fd: Vector3 = l.rest_foot.normalized()
		var pole: Vector3 = l.rest_knee - fd * l.rest_knee.dot(fd)
		if pole.length() < .03:
			pole = Vector3(0, 0, 1)
		l.pole = pole.normalized()
		l.hinge = fd.cross(l.pole).normalized() if pole.length() >= .03 and fd.length() > 1e-4 else Vector3()
		l.home = Vector3(hp.x + l.rest_foot.x, 0, hp.z + l.rest_foot.z)
		l.hang = max(0.0, sole + ground_offset)
		var L: float = l.total_length()
		var hh: float = hp.y + ground_offset - l.width * .6 - l.hang
		var mh := sqrt(maxf(L * L - hh * hh, 0.0))
		if l.hang < .08:
			st = min(st, min(1.25 * L, 2.9 * mh))
	stride_hint = max(.25, st) if st < 1e8 else 1.0
	var ts := []
	for l in legs:
		if not (float(l.part["t"]) in ts):
			ts.append(float(l.part["t"]))
	ts.sort()
	for l in legs:
		var k := ts.find(float(l.part["t"]))
		l.pair_index = k
		l.front = ts.size() > 1 and k >= ts.size() / 2.0
		l.pose_rest()


## Puts every leg back in its rest pose (knee/ankle at authored offsets).
func pose_legs_rest() -> void:
	for l in legs:
		l.pose_rest()


## The legs know each other (`peers`): untied here, or the legs and their materials of every body that left stay in memory (creator_solid_test reloads).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for l in legs:
			l.peers = []

## Solves every leg towards its foot_target (see CreatureLegChain).
func solve_legs() -> void:
	# COLL-1: the body's capsule chain for the knees (CreatureLegChain._lift_knee), once per frame
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	if skeleton != null and not legs.is_empty():
		for b in skeleton.get_bone_count():
			pts.append((skeleton.get_bone_global_pose(b) as Transform3D).origin + Vector3(0, ground_offset, 0))
			rads.append(float(rad[bone_ring[b]]))
	for l in legs:
		l.body_pts = pts
		l.body_rad = rads
		l.peers = legs
		l.solve()


# ================================================================ growth

static func region_range(surface: String) -> Vector2:
	if surface == "tail":
		return Vector2(.08, .35)
	if surface == "neck":
		return Vector2(.75, .96)
	return Vector2(.35, .75)


func _build_growth() -> void:
	for r in genome["regions"]:
		var gen := CreatureGrowth.generate(r)
		if not gen["ok"]:
			continue
		var rr := region_range(r["surface"])
		for piece in gen["pieces"]:
			for side in [1, -1]:
				if not (side == 1 or (r["mirror"] and abs(float(r["angle"])) > .04)):
					continue
				var along: float = (1 - r["coverage"]) * r["position"] + r["coverage"] * (piece["offset"] + .5)
				var t := lerpf(rr.x, rr.y, along)
				var A := anchor(t, float(r["angle"]) * side)
				var geo := CreatureGeo.new()
				geo.pos = piece["positions"]
				geo.nrm = piece["normals"]
				geo.idx = piece["indices"]
				# Stable body-relative skin coordinates.
				geo.skinify(A["p"], cos(float(r["angle"])))
				var root := Node3D.new()
				root.name = "growth_%s_%d" % [r["id"], growth.size()]
				var xf := orient(A, .01, 0, 0)
				xf.basis = xf.basis * Basis(X0, PI / 2) * Basis.from_scale(Vector3(side, 1, 1))
				root.transform = xf
				var mi := MeshInstance3D.new()
				mi.set_meta("geo", geo)
				mi.set_meta("material_region", "skin" if r["family"] == "tendrils" else "keratin")
				mi.material_override = materials.skin if r["family"] == "tendrils" else materials.bone
				root.add_child(mi)
				var bone := _attach(root, t)
				growth.append({"region_id": r["id"], "family": r["family"], "side": side, "node": root, "t": t, "bone": bone})


# ================================================================ data

## rig.js computeStats(): dna, vel, bite, sing, hp (1..5) and warnings.
func _compute_stats() -> void:
	var P: Array = genome["parts"]
	var lib: Dictionary = maker.lib["entries"]
	var mouths := P.filter(func(p): return lib[p["type"]].get("category") == "mouths")
	var lg := P.filter(func(p): return maker.is_leg(p["type"]))
	var vol := body_volume()
	var avg := 0.0
	if not legs.is_empty():
		for l in legs:
			avg += l.total_length()
		avg = avg / legs.size() * .95
	var sum := func(k: String) -> float:
		var s := 0.0
		for p in P:
			if lib[p["type"]].get("category") != "mouths":
				s += float(lib[p["type"]].get(k, 0))
		return s
	var mx := func(k: String) -> float:
		var s := 0.0
		for p in mouths:
			s = max(s, float(lib[p["type"]].get(k, 0)))
		return s
	var dna := 0
	for p in P:
		dna += int(lib[p["type"]]["cost"])
	dna += max(0, genome["nodes"].size() - 6) * 5
	var has := func(t: String) -> bool: return P.any(func(p): return p["type"] == t)
	var warn := []
	if mouths.is_empty(): warn.append("Sin boca no puede comer ni cantar")
	if not has.call("ojo") and not has.call("tallo") and native.is_empty(): warn.append("Sin ojos va a ciegas")
	if lg.is_empty(): warn.append("Sin patas se arrastra")
	var vel := 1
	if not lg.is_empty():
		vel = clampi(roundi(1.4 + avg * .95 + (.5 if lg.size() == 1 else 0.0) - max(0.0, vol - 7) * .12), 1, 5)
	stats = {"dna": dna, "vel": vel,
		"bite": clampi(roundi(mx.call("bite") + sum.call("bite")), 0, 5),
		"sing": clampi(roundi(mx.call("sing") + sum.call("sing")), 0, 5),
		"hp": clampi(roundi(1 + vol * .3 + sum.call("hp")), 1, 5),
		"warn": warn,
		"speed": 1 + vel * .55 if not lg.is_empty() else .7}


## rig.js body volume proxy (sum of r^2 * segment length * 3.14).
func body_volume() -> float:
	var vol := 0.0
	for i in range(NC, NC + NSP - 1):
		vol += rad[i] * rad[i] * rest[i].distance_to(rest[i + 1]) * 3.14
	if radial != null:
		vol += radial.arm_volume()
	return vol


## Mass-relevant data for physics/locomotion. Everything in body space
## (add ground_offset in y for Creature space).
## {segments:[{t, center, radius, length}], volume, length,
##  parts:[{type, category, side, size, t, cost}], legs:[{upper, lower, width, side, t}]}
func mass_data() -> Dictionary:
	var segs := []
	for i in NS - 1:
		segs.append({"t": (i + .5) / (NS - 1), "center": (rest[i] + rest[i + 1]) * .5,
			"radius": (rad[i] + rad[i + 1]) * .5, "length": rest[i].distance_to(rest[i + 1])})
	var plist := []
	for e in parts:
		plist.append({"type": e["type"], "category": e["category"], "side": e["side"], "size": e["size"], "t": e["t"],
			"cost": maker.meta(e["type"]).get("cost", 0)})
	var llist := []
	for l in legs:
		plist.append({"type": l.type, "category": "legs", "side": l.side, "size": l.part.get("size", l.width), "t": float(l.part["t"]),
			"cost": maker.meta(l.type).get("cost", 0)})
		llist.append({"upper": l.upper_length, "lower": l.lower_length, "width": l.width, "side": l.side, "t": float(l.part["t"])})
	var out := {"segments": segs, "volume": body_volume(), "length": rest[NS - 1].distance_to(rest[0]),
		"parts": plist, "legs": llist}
	if radial != null:
		out["arms"] = radial.arm_data()
	return out


## Animation hooks of the attached parts: [{index, type, side, hooks:{jaw, lid,
## sway, pinch, wing, arm, tail, sacs}}] (only parts that have hooks).
func animation_hooks() -> Array:
	var out := []
	for e in parts + native:
		if not e["hooks"].is_empty():
			out.append({"index": e["index"], "type": e["type"], "side": e["side"], "hooks": e["hooks"]})
	return out


## Live skin palette change without rebuilding geometry.
func set_skin(skin: Dictionary) -> void:
	genome["skin"] = skin.duplicate()
	materials.set_skin(skin)


func set_sun_direction(dir: Vector3) -> void:
	materials.set_sun_direction(dir)


## Resets every spine bone to its rest pose.
func reset_spine_pose() -> void:
	for b in skeleton.get_bone_count():
		skeleton.set_bone_pose(b, skeleton.get_bone_rest(b))   # (the mouth v3 jaw bone is reset too: the closed jaw is its rest pose)


## Body-space AABB of all meshes (rest pose), for framing and tests. Without the look-only eyes (`native`): the game takes a body's height from here, and the camera
## and the mouse follow it, so eyes that are no part would move a click (first_steps_test seed 1 ended in another fight).
func rest_aabb() -> AABB:
	var box := AABB()
	var first := true
	var own := _meshes(self)
	for e in native:
		for mi in _meshes(e.node):
			own.erase(mi)
	for mi in own:
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n and n != self:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func mesh_instances() -> Array:
	return _meshes(self)


# ================================================================ live edit: one held part (docs/briefs/creator-live-drag.md)
## While the editor's hand holds a part only that part (and its mirror) moves; everything else stays as the last build() left it. The editor
## calls build() again on release, so what is approximate here (the size between two places is a scale of the drawn meshes, the skin
## coordinates of its collar, the neighbours' spacing) lasts as long as the hand holds.
var _live := {}              ## the held part: {index, key (its shape), ear, unit (its size law when drawn), ext: {side: size before the fit}}; empty = none


## Parts that can move alone. A mouth may weld into the head, a leg brings its haunch and the muscle masses of the skin, a radial body
## repeats a part round its fold, a beaked head carries its stalks: those need build().
func live_ok(p: Dictionary) -> bool:
	if radial != null or maker == null or body_mesh == null or maker.is_leg(p["type"]) or maker.meta(p["type"]).get("category", "") == "mouths":
		return false
	var who := str(genome.get("name", ""))
	return not (p["type"] in ["tallo", "eye_stalk"] and BeakProposals.form_of(who) != "") and not (p["type"] == "lure_lantern" and CreatureParts.LureStalk.wears(who))


## The held part `pi` as genome `g` has it (validated; the rest of `g` is the genome of the last build). Moves the drawn pair, or draws it when
## the part is new or turns from a pair into one middle part and back. `skin_tris`: the body's own triangles, if the caller has them.
func live_place(pi: int, g: Dictionary, skin_tris: TriangleMesh = null) -> void:
	var old: Dictionary = genome["parts"][pi] if pi < genome["parts"].size() else {}
	genome = g.duplicate(true)
	var p: Dictionary = genome["parts"][pi]
	var key := _live_key(p)
	if int(_live.get("index", -1)) != pi:
		_live_take(pi, old)
	if _live["key"] != key:
		_live_make(pi, p, key, skin_tris)
	var fit_part := preload("res://creature/part_proportions.gd")
	var type: String = p["type"]
	var grow := _live_unit(p) / (_live["unit"] as Vector3)
	for e in parts:
		if e["index"] != pi:
			continue
		var sg: int = e["side"]
		var at := _live_frame(pi, p, sg)
		var xf: Transform3D = at["xf"]
		var s := grow
		if CreatureJoints.level > 0 and not _live["ear"]:
			var probe := Node3D.new()      # fit() measures a part by this mark when it has one
			probe.set_meta("fit_extents", (_live["ext"][sg] as Vector3) * grow)
			s *= fit_part.fit(type, probe, {"D": mount_radius(p["t"]) * 2.0, "B": _widest() * 2.0, "L": body_span(), "spacing": _spacing(genome["parts"], pi)})
			probe.free()
		xf.basis = xf.basis * Basis.from_scale(s)
		var node: Node3D = e["node"]
		var bone := bone_for_t(at["t"])
		var att := _attachment(bone)
		if node.get_parent() != att:
			node.get_parent().remove_child(node)
			att.add_child(node)
		node.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * xf
		if type in ["ojo", "tallo", "eye_stalk"] and CreatureJoints.level > 0:      # the eye keeps looking ahead while its mount turns
			(node.get_child(0) as Node3D).basis = preload("res://creature/eye_looks.gd").frame(self, p, pi, sg, at["xf"])["view"]
		e["t"] = float(p["t"])
		e["ang"] = float(p["ang"])
		e["size"] = float(p.get("size", 1.0))
		e["bone"] = bone
		e["mount_radius"] = mount_radius(p["t"])


## Takes the held part off (the hand left the body): `g` is the genome without it.
func live_drop(pi: int, g: Dictionary) -> void:
	_live_free(pi)
	_live = {}
	genome = g.duplicate(true)
	_compute_stats()


func _widest() -> float:
	var r := 0.0
	for n in genome["nodes"]:
		r = maxf(r, float(n["r"]))
	return r


## What gives a part another shape, not only another place, turn or size.
func _live_key(p: Dictionary) -> String:
	var rest_of := p.duplicate()
	for k in ["t", "ang", "rot", "tilt", "size", "len"]:
		rest_of.erase(k)
	return "%s|%s" % [_live_sides(p), rest_of]


func _live_sides(p: Dictionary) -> Array:
	if _centered(p):
		return [1]
	return [1, -1] if int(p.get("single", 0)) == 0 else [int(p["single"])]


## The drawn size of a part before the fit, across and along, up to a constant: the same laws the builders use (exemplars.gd horn, pua.gd,
## placa.gd, cresta.gd, oreja.gd, eye_looks.gd, CreatureParts._make_creator; the older parts are drawn at `size` metres).
func _live_unit(p: Dictionary) -> Vector3:
	var fit_part := preload("res://creature/part_proportions.gd")
	var type: String = p["type"]
	var r := mount_radius(p["t"])
	var size: float = fit_part.clamp_size(type, float(p.get("size", 1.0)))
	var length := float(p.get("len", 1.0))
	var m: Dictionary = maker.meta(type)
	if CreatureJoints.level > 0:
		match type:
			"cuerno", "pua":
				var along := (minf(r * 4.45, 1.35) if type == "cuerno" else minf(5.4 * r, 1.18)) * length
				var across := minf((.39 if type == "cuerno" else .31) * r * pow(size, .72), along * (.24 if type == "cuerno" else .22))
				return Vector3(across, across, along)
			"placa", "cresta":
				return Vector3.ONE * r * pow(size, .72)
			"ojo":
				return Vector3.ONE * fit_part.eye_radius(r, size)
			"tallo", "eye_stalk":
				return Vector3.ONE * fit_part.stalk_eye_radius(r, size)
			"oreja":
				if _live_new_ear(p):
					return Vector3.ONE * r * (.3 + clampf((size - .1) / .8, 0.0, 1.0))
	if m.get("responsive", false) and not m.get("glb", false):
		if preload("res://creature/creature_wing.gd").params(type, p).span > 0.0:
			return Vector3.ONE * size
		return Vector3.ONE * size * maxf(r, _widest() * float(m.get("body_minimum", 0.0)))
	return Vector3(size, size, length if type in ["asta", "antena"] else size)


func _live_new_ear(p: Dictionary) -> bool:
	return p["type"] == "oreja" and CreatureJoints.level > 0 and preload("res://creature/oreja.gd").is_new(str(genome.get("name", "")))


## Where one side of a part sits: {xf (body space, no scale), a (its anchor), t (the place whose bone carries it)}. The rules of _build_parts;
## test_live_drag.gd holds the two together.
func _live_frame(pi: int, p: Dictionary, sg: int) -> Dictionary:
	var pt := float(p["t"])
	var pang := float(p["ang"])
	if _live_new_ear(p):
		var ep := _ear_place(genome["parts"], pi)
		pt = ep.x
		pang = ep.y
	var A := anchor(pt, sg * pang)
	if p["type"] == "ojo" and jaw_bone >= 0 and _weld_part >= 0 and _weld_part < pi:
		var ea := _skull_eye(sg)
		if not ea.is_empty():
			A = ea
	var rot := float(p.get("rot", 0.0)) * sg
	var tilt := float(p.get("tilt", 0.0))
	var xf := orient(A, 0.0 if String(p["type"]).begins_with("tail_") else .015, rot, tilt)
	var mount: String = maker.meta(p["type"]).get("mount", "")
	if mount in ["body", "upright"]:
		var fr: Dictionary = frames[int(round(float(p["t"]) * (NS - 1)))]
		var q := (Basis(X0, Y, ZA) if mount == "upright" else Basis(fr["s"], A["u"], A["t"])).orthonormalized().get_rotation_quaternion()
		xf.basis = Basis(q * Quaternion(ZA, rot) * Quaternion(X0, tilt)) * Basis.from_scale(Vector3(sg, 1, 1))
	return {"xf": xf, "a": A, "t": pt}


## The held part changes hands: `old` is the part as it is drawn now ({} = not drawn yet, or not known).
func _live_take(pi: int, old: Dictionary) -> void:
	_live = {"index": pi, "key": "", "ear": _live_new_ear(genome["parts"][pi])}
	var ext := {}
	for e in parts:
		if e["index"] == pi:
			ext[e["side"]] = preload("res://creature/part_proportions.gd").extents(e["node"])
	if not old.is_empty() and not ext.is_empty():
		_live.merge({"unit": _live_unit(old), "ext": ext, "key": _live_key(old)}, true)


func _live_free(pi: int) -> int:
	var at := -1
	for i in range(parts.size() - 1, -1, -1):
		if parts[i]["index"] == pi:
			at = i
			(parts[i]["node"] as Node).free()
			parts.remove_at(i)
	return at if at >= 0 else parts.size()


## Draws the held pair alone, by the steps of _build_parts for a part that is not welded.
func _live_make(pi: int, p: Dictionary, key: String, skin_tris: TriangleMesh) -> void:
	var fresh: bool = not parts.any(func(e): return e["index"] == pi)
	var at := _live_free(pi)
	var type: String = p["type"]
	var m: Dictionary = maker.meta(type)
	var ext := {}
	var sides := _live_sides(p)
	var fitted: float = preload("res://creature/part_proportions.gd").clamp_size(type, float(p.get("size", 1.0)))
	var coords := _live_rings()
	for k in sides.size():
		var sg: int = sides[k]
		var f := _live_frame(pi, p, sg)
		var A: Dictionary = f["a"]
		var xf: Transform3D = f["xf"]
		var pp := p.duplicate()
		if p.has("size"):
			pp["size"] = fitted
		if _centered(p) and type in CHIRAL:
			pp["_mid"] = true
		if _live["ear"]:
			pp["_up"] = xf.basis.inverse() * (A["u"] as Vector3)
			pp["_fv"] = xf.basis.inverse() * (A["t"] as Vector3)
		var ctx := {"head": float(genome["nodes"][-1]["r"]), "body": _widest(), "height": (A["p"] as Vector3).y + ground_offset,
			"mouthHeight": float(genome["nodes"][-1]["y"]) + ground_offset}
		if type in ["ojo", "tallo", "eye_stalk"] and CreatureJoints.level > 0:
			ctx.merge(preload("res://creature/eye_looks.gd").frame(self, p, pi, sg, xf))
			if type == "ojo":
				if skin_tris == null:
					skin_tris = TriangleMesh.new()
					skin_tris.create_from_faces(body_mesh.mesh.get_faces())
				ctx["triangles"] = skin_tris
		maker.crowd = _crowd(genome["parts"], type, 2)
		maker.welded = false
		var node := maker.make(pp, A["p"], mount_radius(f["t"]), ctx)
		maker.welded = true
		maker.crowd = 1
		if sides.size() == 2 and type in CHIRAL and sg == (1 if type == "cuerno" else -1):
			_mirror_x(node)
		node.name = "%s_%d%s" % [type, pi, "" if sg > 0 else "_mirror"]
		ext[sg] = preload("res://creature/part_proportions.gd").extents(node)
		if (type in ["ojo", "tallo", "eye_stalk", "cuerno", "pua", "tail_spike", "placa", "cresta", "tail_hammer"] or _live["ear"]) and CreatureJoints.level > 0:
			node.transform = xf
			_live_skin(node, Transform3D.IDENTITY, coords)
		CreatureParts.finalize(node)
		var bone := bone_for_t(f["t"])
		_attachment(bone).add_child(node)
		var mount: String = m.get("mount", "")
		parts.insert(at + k, {"index": pi, "type": type, "category": m.get("category", ""), "side": sg, "node": node, "t": float(p["t"]),
			"ang": float(p["ang"]), "size": float(p.get("size", 1.0)), "bone": bone, "mount": mount if mount != "" else "radial",
			"mount_radius": mount_radius(p["t"]), "hooks": _hooks(node)})
	_live.merge({"key": key, "unit": _live_unit(p), "ext": ext}, true)
	if fresh:
		_compute_stats()


## The spine as packed rings with the length run so far, for _live_skin.
func _live_rings() -> Dictionary:
	var at := PackedVector3Array()
	var arc := PackedFloat32Array()
	at.resize(NS)
	arc.resize(NS)
	for i in NS:
		at[i] = rest[i]
		arc[i] = arc[i - 1] + at[i].distance_to(at[i - 1]) if i > 0 else 0.0
	return {"at": at, "arc": arc}


## _project_skin for a part in the hand: each vertex starts its search for the nearest ring where the last one ended, instead of trying all
## of them (an arm: 20 ms a side with the full search, docs/briefs/creator-live-drag-result.md). The build on release uses the full one.
func _live_skin(node: Node3D, parent_xf: Transform3D, rings: Dictionary) -> void:
	var xf := parent_xf * node.transform
	if node is MeshInstance3D and node.material_override == materials.skin and node.has_meta("geo"):
		var geo: CreatureGeo = node.get_meta("geo")
		var at: PackedVector3Array = rings["at"]
		var arc: PackedFloat32Array = rings["arc"]
		var n := geo.pos.size()
		var skin := PackedFloat32Array()
		skin.resize(n * 4)
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		uv.resize(n)
		uv2.resize(n)
		var b := 0
		var first := true
		for i in n:
			var q := xf * geo.pos[i]
			var best := q.distance_squared_to(at[b])
			if first:
				first = false
				for j in NS:
					var d := q.distance_squared_to(at[j])
					if d < best:
						best = d
						b = j
			while b + 1 < NS and q.distance_squared_to(at[b + 1]) < best:
				b += 1
				best = q.distance_squared_to(at[b])
			while b > 0 and q.distance_squared_to(at[b - 1]) < best:
				b -= 1
				best = q.distance_squared_to(at[b])
			var fr: Dictionary = frames[b]
			var v := q - at[b]
			v -= (fr["t"] as Vector3) * v.dot(fr["t"])
			var dd := clampf(v.normalized().dot(fr["u"]), -1.0, 1.0) if v.length_squared() > 1e-8 else 0.0
			skin[i * 4] = q.x
			skin[i * 4 + 1] = q.y
			skin[i * 4 + 2] = q.z
			skin[i * 4 + 3] = dd
			uv[i] = Vector2(arc[b], acos(dd) * rad[b])
			uv2[i] = Vector2(rad[b], float(b) / (NS - 1))
		geo.skin = skin
		geo.uv = uv
		geo.uv2 = uv2
		node.remove_meta("orbit_samples")
		node.material_override = materials.lid_skin if node.has_meta("lid_segments") else materials.skin_body
	for child in node.get_children():
		_live_skin(child, xf, rings)
