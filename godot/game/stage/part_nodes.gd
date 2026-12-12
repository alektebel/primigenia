extends Node3D
## Surface finds. E inspects a nearby node; the 20-tick completion and loot stay in C.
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
	# Seat the matrix across the local slope while the label keeps its upright frame.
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
		var label := Label3D.new()
		label.text = _label(node)
		label.position.y = 1.05   # just above the find (mound 0.1 m, spined fossil tips 0.9 m)
		label.font_size = 22
		label.pixel_size = 0.005   # 0.11 m of type (was 32 px = 0.16 m)
		label.outline_size = 8
		label.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		mesh.add_child(label)
		markers[int(node.id)] = {"mesh": mesh, "label": label}
	stage.ticked.connect(_tick)
func _label(node: Dictionary) -> String:
	var key: String = str(node.get("clue", ""))
	if bool(node.get("edible", false)):
		key = "eat_bones"
	elif int(node.id) >= 4000:
		key = "stones"
	elif key == "":
		key = "fossil" if int(node.get("kind", -1)) == 3 else "bones"
	return Strings.t("act_" + key) if Strings.TABLE.has("act_" + key) else Strings.t("act_bones")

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
	var player: Dictionary = state.entities[0]
	var nodes: Array = _nodes(state)
	for node in nodes:
		if not markers.has(int(node.id)):
			continue
		var marker: Dictionary = markers[int(node.id)]
		marker.label.text = _label(node)
		marker.mesh.visible = not bool(node.get("inspected", int(node.get("units", 0)) <= 0))
		marker.label.visible = Vector2(player.x - node.x, player.z - node.z).length() < 8.0
func _unhandled_key_input(event: InputEvent) -> void:
	if stage == null or stage.paused or not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_E:
		return
	var state: Dictionary = stage.world.state()
	var player: Dictionary = state.entities[0]
	var nodes: Array = _nodes(state)
	for node in nodes:
		if not bool(node.get("inspected", int(node.get("units", 0)) <= 0)) and Vector2(player.x - node.x, player.z - node.z).length() <= 2.5:
			stage.queue_order({"verb": 15 if int(node.id) >= 4000 or bool(node.get("edible", false)) else 16, "target": int(node.id)})
			get_viewport().set_input_as_handled()
			return
