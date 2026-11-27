class_name BLScatter
extends Node3D
## Forest lab model: stable coordinate-seeded 64 m MultiMesh chunks, queued near-camera.
## Sparse arid recipe, three distance bands: pebbles 25-35, plants 90-120, blocks 180-230 m.
var data: BLData
var cam: Camera3D
var stats := {"blocks": 0, "wash_boulders": 0, "pebbles": 0, "shrubs": 0, "tussocks": 0, "snags": 0}
var chunks := {}
var pending: Array[Vector2i] = []
var center := Vector2i(999, 999)
var meshes := {}
var mats := {}

func build(d: BLData, c: Camera3D) -> void:
	data = d
	cam = c
	meshes["blocks"] = FRMeshes.pebble(731)
	meshes["wash_boulders"] = FRMeshes.pebble(312)
	meshes["pebbles"] = FRMeshes.pebble(19)
	meshes["shrubs"] = FRMeshes.seed_grass(11, 0.65, 93)
	meshes["tussocks"] = FRMeshes.grass_tuft(15, 0.3, 0.016, 0.2, 73)
	meshes["snags"] = _snag()
	for key in meshes:
		var mat := ShaderMaterial.new()
		if key in ["blocks", "wash_boulders", "pebbles"]:
			mat.shader = load("res://shaders/bl_block.gdshader")
			mat.set_shader_parameter("rock_tex", load("res://assets/biome/strata_ah.webp"))
			mat.set_shader_parameter("world_origin", data.origin)
			if key == "pebbles":
				mat.set_shader_parameter("fade_start", 25.0)
				mat.set_shader_parameter("fade_end", 35.0)
		else:
			mat.shader = load("res://shaders/fr_plant.gdshader")
			mat.set_shader_parameter("base_color", Vector3(.12, .10, .055))
			mat.set_shader_parameter("tip_color", Vector3(.43, .36, .18) if data.crop == "canyon" else Vector3(.32, .34, .17))
			mat.set_shader_parameter("head_color", Vector3(.38, .30, .17))
			mat.set_shader_parameter("plant_height", 2.4 if key == "snags" else .65)
			mat.set_shader_parameter("wind_strength", 0.0 if key == "snags" else .06)
			mat.set_shader_parameter("fade_start", 90.0)
			mat.set_shader_parameter("fade_end", 120.0)
		mats[key] = mat

func _snag() -> ArrayMesh:
	var b := FRMeshes.MB.new()
	for branch in [Vector3(0, 2.4, 0), Vector3(.7, 1.9, .2), Vector3(-.5, 1.6, -.3)]:
		var root := Vector3(0, 0 if branch.x == 0 else .9, 0)
		var direction: Vector3 = (branch - root).normalized()
		var axis: Vector3 = direction.cross(Vector3.RIGHT).normalized()
		var side: Vector3 = direction.cross(axis).normalized()
		for i in 6:
			var a := i * TAU / 6.0
			var c := (i + 1) * TAU / 6.0
			var n: Vector3 = axis * cos(a) + side * sin(a)
			var nn: Vector3 = axis * cos(c) + side * sin(c)
			var q := b.vert(root + n * .065, n, Color.WHITE)
			var r := b.vert(root + nn * .065, nn, Color.WHITE)
			var s := b.vert(branch + nn * .012, nn, Color.WHITE)
			var t := b.vert(branch + n * .012, n, Color.WHITE)
			b.quad(q, r, s, t)
	return b.mesh()

func _process(_dt: float) -> void:
	var c := Vector2i(floori(cam.position.x / 64), floori(cam.position.z / 64))
	if c != center:
		center = c
		pending.clear()
		for old in chunks.keys():
			if absi(old.x-c.x)>4 or absi(old.y-c.y)>4:
				var entry: Dictionary = chunks[old]
				for key in stats:
					stats[key] -= entry["counts"].get(key, 0)
				entry["node"].queue_free()
				chunks.erase(old)
		for z in range(c.y-4, c.y+5):
			for x in range(c.x-4, c.x+5):
				var id := Vector2i(x, z)
				if not chunks.has(id) and x>=-8 and x<8 and z>=-8 and z<8:
					pending.append(id)
		pending.sort_custom(func(a, b): return (a-c).length_squared() > (b-c).length_squared())
	if not pending.is_empty():
		_chunk(pending.pop_back())

func is_settled() -> bool:
	return pending.is_empty()

func _chunk(id: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 172 + id.x * 73856093 + id.y * 19349663
	var lists := {}
	for key in meshes:
		lists[key] = []
	for _i in 320:
		var x := id.x * 64.0 + rng.randf()*64
		var z := id.y * 64.0 + rng.randf()*64
		var y := data.h(x, z)
		var slope := data.slope_deg(x, z)
		if slope > 39 or y < 1:
			continue
		var rule := data.rule(x, z)
		var key := ""
		var size := .1
		var roll := rng.randf()
		if rule.r>.18 and roll<.24:
			key="blocks"
			size=rng.randf_range(.5,4.0)
		elif rule.g>.18 and roll<.10:
			key="wash_boulders"
			size=rng.randf_range(.3,1.5)
		elif roll<.27:
			key="pebbles"
			size=rng.randf_range(.06,.22)
		elif slope<30 and roll<(.32 + rule.g*.08):
			key="tussocks" if data.crop=="mesa" or rng.randf()<.5 else "shrubs"
			size=rng.randf_range(.6,1.4)
		elif roll>.997 and slope<22:
			key="snags"
			size=rng.randf_range(.65,1.2)
		if key.is_empty():
			continue
		var basis_ := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(size,size*(1.5 if key=="blocks" else 1.0),size))
		var sink := size*.10 if key in ["blocks","wash_boulders","pebbles"] else .015
		lists[key].append([Transform3D(basis_,Vector3(x,y-sink,z)),Color(rng.randf_range(.8,1.15),rng.randf_range(.85,1.1),rng.randf_range(.85,1.1),rng.randf())])
	var node := Node3D.new()
	add_child(node)
	var counts := {}
	for key in meshes:
		var list: Array = lists[key]
		counts[key]=list.size()
		stats[key]+=list.size()
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=meshes[key]
		mm.instance_count=list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i][0])
			mm.set_instance_custom_data(i,list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh=mm
		mi.material_override=mats[key]
		node.add_child(mi)
	chunks[id]={"node":node,"counts":counts}
