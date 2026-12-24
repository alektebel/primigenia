extends "res://game/tests/goals_test.gd"
# Nothing floats, nothing is buried (owner notes 2026-12-19 dfd5ec and 2026-12-24 fa00b5: "make a validation so that this cant happen without we knowing it").
# Every plant and rock the island places (island_props.gd), every painted tree and bush (paint_forest.gd) and every stand-in (valley_props.gd) of the booted island is
# taken where it is drawn: the base (grounding.gd) against the drawn ground under each of them.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/props_ground_test.gd -- seed=1
const Forest := preload("res://game/island/paint_forest.gd")
const Grounding := preload("res://game/island/grounding.gd")
const TOUCH := 0.05           # m: the nearest base point may stand this far over the ground (5 cm, under a grass blade; STARTING VALUE)
const FILM := 0.1             # m: a moss or an ash film thinner than this lies on the ground; only its gap counts
var _bases := {}
var worst := {}               # id -> [touch, hang, share above, count, faults, where]

func _judge(id: String, mesh: ArrayMesh, at: Transform3D) -> void:
	if not _bases.has(mesh):
		_bases[mesh] = Grounding.base_of(mesh)
	var gap: Vector2 = Grounding.gaps(game.data, at, _bases[mesh])
	var share: float = Grounding.shown(game.data, at, mesh)
	var r: Array = worst.get(id, [-INF, -INF, INF, 0, 0, Vector3.ZERO])
	var bad := gap.x > TOUCH or gap.y > Grounding.HANG or (share < Grounding.SHOW and (at.basis * Vector3(0, mesh.get_aabb().size.y, 0)).y > FILM)
	if bad:
		r[5] = at.origin
	worst[id] = [maxf(r[0], gap.x), maxf(r[1], gap.y), minf(r[2], share), int(r[3]) + 1, int(r[4]) + int(bad), r[5]]

func _play() -> void:
	game.stage.paused = true
	var props = island.props
	for item in props.records:
		_judge(item.id, props.geometry(item.id, item.variant, true), props.placed(item, props.geometry(item.id, item.variant, true)))
	var kit := {}
	var plan: Dictionary = Forest.plan(game.data, seed_n, island._nest)
	for chunk in plan:
		for key in plan[chunk]:
			if key in ["ymin", "ymax"]:
				continue
			var arch: String = key.get_slice(":", 0)
			var b: PackedFloat32Array = plan[chunk][key]
			var mesh = PaintTree.mesh(arch, int(key.get_slice(":", 1)), PaintTree.HI, 2, kit)
			for i in range(0, b.size(), 16):
				_judge("forest " + arch, mesh, Transform3D(Basis(Vector3(b[i], b[i + 4], b[i + 8]), Vector3(b[i + 1], b[i + 5], b[i + 9]), Vector3(b[i + 2], b[i + 6], b[i + 10])), Vector3(b[i + 3], b[i + 7], b[i + 11])))
	for node in island.valley_props.get_children():
		if String(node.name).begins_with("LedgeBoulder") or node.name == "PassGuardSilhouette":
			_judge(String(node.name).rstrip("0123456789"), node.mesh, node.global_transform)
	var ids := worst.keys()
	ids.sort()
	var total := 0
	for id in ids:
		var r: Array = worst[id]
		total += int(r[3])
		check(int(r[4]) == 0, "%s x%d: %d wrong; nearest base point %.2f m over the ground, farthest %.2f m, %.0f%% above it %s" % [id, r[3], r[4], r[0], r[1], r[2] * 100.0, r[5] if int(r[4]) > 0 else ""])
	check(total > 500, "%d things looked at, seed %d" % [total, seed_n])

func _report() -> void:
	pass
