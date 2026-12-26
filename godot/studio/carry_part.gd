extends Node3D
## The part in the hand while it is off the body: the real 3D part in the creator's scene, with its shadow on the ground (plan creator-smooth, row 6).
## Looks only: it is no part of the document or of the creature. The flank it would land on is lit by a small lamp, and the part is washed red when
## letting go there means "no". Built once per kind and shape, so the first frame of a drag shows it (`warm` on the hover of the tile).

const PROPORTIONS := "res://creature/part_proportions.gd"      # loaded at run time: the studio also opens as a project of its own, without the creature module
const RED := Color(.93, .27, .2, .42)      # wash of a part over a wrong place. Starting value (creator_hand_shots)
const LAMP := 1.6                          # energy of the lamp on the nearest flank. Starting value (creator_hand_shots)
var creature: Node3D
var _built := {}                           # shape -> {node, size}
var _shown := ""
var _lamp := OmniLight3D.new()
var _red := StandardMaterial3D.new()
var _is_red := false

func _init(creature_: Node3D) -> void:
	name = "CarryPart"
	creature = creature_
	_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_red.albedo_color = RED
	_lamp.light_color = Color("ffd68a")
	_lamp.light_energy = LAMP
	_lamp.shadow_enabled = false
	_lamp.visible = false
	add_child(_lamp)

## Everything that changes the drawing, except where the part is, how it is turned and how big: the same drawing serves all of those.
func _shape(p: Dictionary) -> String:
	var q := p.duplicate()
	for k in ["t", "ang", "rot", "tilt", "level", "tier", "size"]:
		q.erase(k)
	if q.has("k"):                             # a leg grows with its reach; its thickness is left as first drawn
		var reach := maxf(_reach(p), 1e-3)
		for k in ["k", "f"]:
			q[k] = (q[k] as Array).map(func(v): return snappedf(float(v) / reach, .02))
		q.erase("w")
	if q.has("len") and p.has("size"):
		q.len = snappedf(float(p.len) / maxf(float(p.size), 1e-3), .01)      # a fitted part grows in length and size together
	return JSON.stringify(q)

func _reach(p: Dictionary) -> float:
	return Vector3(p.f[0], p.f[1], p.f[2]).length()

func _size(p: Dictionary) -> float:
	return _reach(p) if p.has("f") else float(p.get("size", 1.0))

## Builds the drawing of a part if it is not there yet. Returns its key.
func warm(p: Dictionary) -> String:
	var key := _shape(p)
	if _built.has(key):
		return key
	var maker = creature.maker
	var root := Node3D.new()
	var type := str(p.type)
	if maker.is_leg(type):
		var q := p.duplicate(true)
		if not q.has("k"):                       # fitted legs keep no joints: the pose of the palette's picture (thumb_baker.gd model_for), at the size of the part
			var s := float(q.get("size", 1.0))
			q.w = .16 * s
			q.k = [.32 * s, -.96 * s, .34 * s]
			q.f = [.35 * s, -1.904 * s, .12 * s]
		var K := Vector3(q.k[0], q.k[1], q.k[2])
		var F := Vector3(q.f[0], q.f[1], q.f[2])
		var segs: Dictionary = maker.make_leg(type, q, Vector3.ZERO, K.length(), (F - K).length())
		segs.up.basis = Basis(_turn(K))
		segs.lo.position = K
		segs.lo.basis = Basis(_turn(F - K))
		segs.ft.position = Vector3(F.x, F.y - float(q.w) * .6, F.z)
		for k in ["up", "lo", "ft"]:
			root.add_child(segs[k])
	else:
		var was: bool = maker.welded             # a mouth in the hand is the loose kind: the one of the head is skin of the head and comes out empty here
		maker.welded = false
		var g: Node3D = maker.make(p, Vector3(0, 1, 0))
		maker.welded = was
		var widest := 0.0
		for n in creature.genome.nodes:
			widest = maxf(widest, float(n.r))
		g.scale = load(PROPORTIONS).fit(type, g, {"D": creature.mount_radius(float(p.t)) * 2.0, "B": widest * 2.0, "L": creature.body_span(), "spacing": INF})
		root.add_child(g)
	maker.finalize(root)
	root.visible = false
	add_child(root)
	_built[key] = {"node": root, "size": _size(p)}
	return key

func _turn(to: Vector3) -> Quaternion:
	var n := to.normalized()
	return Quaternion(Vector3.RIGHT, PI) if n.dot(Vector3.DOWN) < -.9999 else Quaternion(Vector3.DOWN, n)

## Shows part `p` with its base at `at`, turned as it would sit on the skin at (t, ang): it lands without a jump. `lit`: the point of the skin nearest to it.
func hold(p: Dictionary, at: Vector3, t: float, ang: float, wrong: bool, lit: Dictionary) -> void:
	var key := warm(p)
	if key != _shown:
		let_go()
		_shown = key
	var e: Dictionary = _built[key]
	var node: Node3D = e.node
	var side := -1.0 if ang < 0.0 else 1.0
	var A: Dictionary = creature.anchor(t, ang)
	var turn: Basis = creature.orient(A, 0.0, float(p.get("rot", 0.0)) * side, float(p.get("tilt", 0.0))).basis
	if creature.maker.is_leg(str(p.type)):
		turn = Basis.from_scale(Vector3(side, 1, 1))
	elif creature.maker.meta(str(p.type)).get("mount", "") in ["body", "upright"]:
		turn = Basis.from_scale(Vector3(side, 1, 1))
	node.transform = Transform3D(turn * Basis.from_scale(Vector3.ONE * _size(p) / maxf(e.size, 1e-3)), at)
	node.visible = true
	if wrong != _is_red:
		_wash(node, wrong)
	_lamp.visible = lit.has("point")
	if _lamp.visible:
		var r: float = maxf(creature.mount_radius(t), .02)
		var n: Vector3 = A.n
		_lamp.position = (lit.point as Vector3) + n * r
		_lamp.omni_range = r * 3.0

func _wash(n: Node, on: bool) -> void:
	_is_red = on
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _red if on else null

func let_go() -> void:
	if _built.has(_shown):
		if _is_red:
			_wash(_built[_shown].node, false)
		_built[_shown].node.visible = false
	_shown = ""
	_lamp.visible = false

func holding() -> bool:
	return _shown != ""

func red() -> bool:
	return holding() and _is_red

## The node in the hand (tests and pictures).
func shown_node() -> Node3D:
	return _built[_shown].node if holding() else null
