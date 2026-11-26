extends Node3D
# FL1: visual-only compositions from the existing flora prop mesher. No C ids,
# collision or nest HP until FL2. Height is the 2.5m placement-test marker (A158).
const Generator := preload("res://game/island/flora_mesh.gd")
var markers := {}

func geometry(kind: String) -> ArrayMesh:
	var gen := Generator.new()
	gen.begin(0)
	var colour := Color("8b9d62").srgb_to_linear() if kind == "grazer" else Color("b59b85").srgb_to_linear()
	gen.lump(Vector3(0, 0.4, 0), Vector3(2.2, 0.7, 2.2), colour, 12)
	for k in 12:
		var angle := k * TAU / 12.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		if kind == "grazer":
			var base := radial * 1.8
			gen.rod(base, base + Vector3.UP * 2.5, 0.055, 0.025, colour, 5)
			gen.rod(base + Vector3.UP * 2.1, base + Vector3.UP * 2.5, 0.13, 0.1, colour.lightened(0.15), 5)
		else:
			var a := radial * 0.6 + Vector3.UP * 0.7
			var b := radial * 2.1 + Vector3.UP * 0.25
			gen.rod(a, b, 0.12, 0.12, colour.lightened(0.2), 6)
			gen.lump(b, Vector3.ONE * 0.2, colour.lightened(0.2), 6)
			gen.rod(radial * 1.0 + Vector3.UP * 0.6, radial * 1.3 + Vector3.UP * 2.5, 0.2, 0.0, colour.darkened(0.15), 6)
	return gen.finish()

func build(data, sites: Dictionary) -> void:
	for kind in ["grazer", "raider"]:
		if not sites.has(kind):
			continue
		var p: Vector2 = sites[kind].pos
		var node := MeshInstance3D.new()
		node.name = kind.capitalize() + "Nest"
		node.mesh = geometry(kind)
		node.position = Vector3(p.x, data.ground(p.x, p.y), p.y)
		add_child(node)
		markers[kind] = node
