extends Node3D
## Surface finds, drawn. E and the "!" mark over a find are game/stage/interact.gd and stage_ui.gd (A238); the 20-tick completion and loot stay in C.
const Strings := preload("res://ui/strings.gd")
const Fossils := preload("res://game/stage/fossil_models.gd")
var stage: Node
var markers := {}

func _mat(color: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _find_marker(node: Dictionary, ground: Callable) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(node.x, ground.call(node.x, node.z), node.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(node.id) * 7919 + 13
	root.rotation.y = rng.randf() * TAU
	var fossil := MeshInstance3D.new()
	fossil.mesh = Fossils.mesh_for(node)
	# Seat the matrix across the local slope.
	var dx := float(ground.call(node.x - 0.4, node.z)) - float(ground.call(node.x + 0.4, node.z))
	var dz := float(ground.call(node.x, node.z - 0.4)) - float(ground.call(node.x, node.z + 0.4))
	var normal := root.basis.inverse() * Vector3(dx, 0.8, dz).normalized()
	fossil.basis = Basis(Quaternion(Vector3.UP, normal)) * Basis.from_euler(Vector3(-0.035, 0, 0.045))
	root.add_child(fossil)
	return root

func setup(bridge: Node, ground: Callable) -> void:
	stage = bridge
	var nodes: Array = stage.cur.get("parts", {}).get("nodes", []).duplicate()
	nodes.append_array(stage.cur.get("recipes", {}).get("stones", []))
	for node in nodes:
		var mesh: Node3D
		if int(node.id) >= 4000:
			var stone := SphereMesh.new()
			stone.radius = 0.65
			stone.height = 0.45
			var rock := MeshInstance3D.new()
			rock.mesh = stone
			rock.material_override = _mat(Color("cbb68b"), 1.0)
			rock.position = Vector3(node.x, ground.call(node.x, node.z) + 0.2, node.z)
			mesh = rock
		else:
			mesh = _find_marker(node, ground)
		add_child(mesh)
		markers[int(node.id)] = {"mesh": mesh}
	stage.ticked.connect(_tick)
func _nodes(state: Dictionary) -> Array:
	var nodes: Array = state.get("parts", {}).get("nodes", []).duplicate(true)
	var remains: Array = state.get("recipes", {}).get("old_carcasses", [])
	for node in nodes:
		if bool(node.get("inspected", false)):
			for old in remains:
				if int(old.id) == int(node.id) and int(old.units) > 0:
					node.inspected = false
					node.edible = true
	nodes.append_array(state.get("recipes", {}).get("stones", []))
	return nodes

func _tick(state: Dictionary) -> void:
	var nodes: Array = _nodes(state)
	for node in nodes:
		if not markers.has(int(node.id)):
			continue
		var marker: Dictionary = markers[int(node.id)]
		marker.mesh.visible = not bool(node.get("inspected", int(node.get("units", 0)) <= 0))
