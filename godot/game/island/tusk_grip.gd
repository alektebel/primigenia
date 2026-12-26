extends RefCounted
## The stolen egg in the thief's mouth, in play (A263.1) and in the films (game/stage/cine/cine_puppet.gd). How an egg sits between two tusks (creature/jaw_nipper.gd, the Espinodo): worked out once from the meshes of this body at this size, not from a number somebody typed. The
## tusks go under the widest part, as a cup holds an egg; it leans back against the mouth, and both close until they touch. Look only.

const H := 0.36 / 0.5                # half thickness over half height of the game's egg (game/island/egg.gd)
const UNDER := 0.145                 # m the tusks are under the egg's middle: a third of the way down its lower half they carry it. STARTING VALUE
const LEAN := -0.2                   # rad its top leans back to the face. STARTING VALUE
const PRESS := 0.006                 # m the shell goes into the soft mouth behind it, and the tusks into the shell: a touch with no light in it. STARTING VALUE
const OPEN_MAX := -1.0               # rad a tusk turns out, most

var ok := false
var ang := 0.0                       # rad of both tusks when they hold it (action_rig.gd writes 0.25 - 1.1 jaw)
var centre := Transform3D()          # of the egg, in the frame of the face
var left_gap := 0.0                  # m between shell and each tusk as solved (tests)
var _body
var _face: Node3D
var _pivots: Array = []
var _bone: Node3D
var _bone_id := -1

static func find(body):
	for e in body.parts:
		if e.hooks.has("pinch") and e.node.find_child("Clypeus", true, false) != null:
			return e
	return null

## `size` of the body drawn, `h` height of the egg in metres.
func setup(body, size: float, h: float) -> void:
	_body = body
	var e = find(body)
	if e == null:
		return
	_face = e.node.find_child("Clypeus", true, false)
	_pivots = e.hooks.pinch
	_bone = e.node
	while _bone != null and not _bone is BoneAttachment3D:
		_bone = _bone.get_parent() as Node3D
	if _bone == null:
		return
	_bone_id = body.skeleton.find_bone((_bone as BoneAttachment3D).bone_name)
	var tall := h / size
	var inv := _face.global_transform.affine_inverse()
	var mouth := PackedVector3Array()
	for n in e.node.find_children("*", "MeshInstance3D", true, false):
		if String(n.name) in ["Adductors", "Labrum"]:
			_points(n, inv, mouth)
	var turn := Basis(Vector3.RIGHT, LEAN)
	var y := UNDER / size
	var a := 0.0
	var b := 2.0 * tall
	for i in 24:
		var m := (a + b) * 0.5
		if _least(mouth, Transform3D(turn, Vector3(0, y, m)), tall) < 0.0:
			a = m
		else:
			b = m
	centre = Transform3D(turn, Vector3(0, y, b - PRESS / size))
	var was: float = _pivots[0].rotation.y
	a = OPEN_MAX
	b = 0.25
	var blade := PackedVector3Array()        # of one tusk, in its own frame: both are the same, turned over
	for n in _pivots[0].get_children():
		_points(n, _pivots[0].global_transform.affine_inverse(), blade)
	for i in 24:
		var m := (a + b) * 0.5
		if _least(_turned(blade, m), centre, tall) * size > -PRESS * 0.5:
			a = m
		else:
			b = m
	ang = a
	left_gap = _least(_turned(blade, a), centre, tall) * size
	_pivots[0].rotation.y = was
	ok = true

func _turned(p: PackedVector3Array, m: float) -> PackedVector3Array:
	var q: Node3D = _pivots[0]
	return Transform3D(Basis(Vector3.UP, float(q.get_meta("sx", 1.0)) * m), q.position) * p

static func _points(n: Node, to: Transform3D, out: PackedVector3Array) -> void:
	if n is MeshInstance3D:
		out.append_array((to * (n as MeshInstance3D).global_transform) * (n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array))

## m (of the unscaled body) between the shell and the nearest of these points; under 0 they are in it.
static func _least(p: PackedVector3Array, at: Transform3D, tall: float) -> float:
	var q := at.affine_inverse() * p
	var a := tall * 0.5
	var b := a * H
	var out := INF
	for v in q:
		var r := v.x * v.x + v.z * v.z
		var k0 := sqrt(r / (b * b) + v.y * v.y / (a * a))
		var k1 := sqrt(r / (b * b * b * b) + v.y * v.y / (a * a * a * a))
		out = minf(out, k0 * (k0 - 1.0) / maxf(k1, 0.0001))
	return out

## The egg's frame (y its long axis, z out of the mouth) in the frame of the head's bone, as the skeleton is posed now.
func from_head() -> Transform3D:
	var sk: Skeleton3D = _body.skeleton
	return sk.get_bone_global_pose(_body.head_bone).affine_inverse() * sk.get_bone_global_pose(_bone_id) * (_bone.global_transform.affine_inverse() * _face.global_transform) * centre

## The way the tusks point, in the same frame (the films).
func face_from_head() -> Basis:
	return from_head().basis * centre.basis.inverse()

func now() -> float:
	return _pivots[0].rotation.y / float(_pivots[0].get_meta("sx", 1.0))

func put(a: float) -> void:
	for q in _pivots:
		q.rotation.y = float(q.get_meta("sx", 1.0)) * a

## m between the shell and each tusk with the meshes as they are drawn (tests).
func measure(egg: Transform3D, size: float, h: float) -> Array:
	var out := []
	for q in _pivots:
		var p := PackedVector3Array()
		for n in q.get_children():
			_points(n, Transform3D(), p)
		out.append(_least(p, Transform3D(egg.basis.orthonormalized(), egg.origin), h))
	return out

## Called after the body moved this frame (its rig opens and closes the tusks by itself): closes them on the egg and gives the egg's place, `h` metres tall.
func carry(h: float) -> Transform3D:
	put(ang)
	var sk: Skeleton3D = _body.skeleton
	var t: Transform3D = (sk.global_transform * sk.get_bone_global_pose(_body.head_bone) * from_head()).orthonormalized()
	return Transform3D(t.basis * h, t.origin)
