extends RefCounted
## The one egg of the game: in the nest, in a scout's mouth, on the grass, inside the raiders' mound. Visual only.
##
## Size: HEIGHT 0.46 m, the size the hatching egg and the carried egg already had (a scout's head can hold it; three fit beside a hatchling's nest). A dropped
## egg used to be drawn 0.84 m tall so that the grass (0.3 to 0.9 m) would not hide it; now it keeps its size and the grass lies flat round it (nest_markers.gd CLEAR_EGG).
const SHADER := preload("res://game/shaders/egg.gdshader")
const HEIGHT := 0.46
const WIDTH := 0.36           # the widest radius, in heights
static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

## Half width of the unit egg at height y (-0.5 the pointed end .. 0.5 the blunt end).
static func profile(y: float) -> float:
	var s := clampf(y * 2.0, -1.0, 1.0)
	return WIDTH * sqrt(maxf(0.0, 1.0 - s * s)) * (1.0 + 0.17 * s) / 1.015

static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	const SIDES := 20
	const ROWS := 13
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in ROWS + 1:
		var y := -0.5 * cos(PI * i / ROWS)
		var slope := (profile(minf(y + 0.004, 0.5)) - profile(maxf(y - 0.004, -0.5))) / 0.008
		for j in SIDES + 1:
			var a := TAU * j / SIDES
			var d := Vector3(cos(a), 0, sin(a))
			v.append(d * profile(y) + Vector3.UP * y)
			n.append(Vector3.DOWN if i == 0 else (Vector3.UP if i == ROWS else (d - Vector3.UP * slope).normalized()))
			if i < ROWS and j < SIDES:
				var k := i * (SIDES + 1) + j
				idx.append_array([k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat

## The shell takes the lineage's own colours: its pale (belly) colour, speckled with its markings.
static func wear(genome: Dictionary) -> void:
	var skin: Dictionary = genome.get("skin", {})
	if not skin.has("cC") or not skin.has("cB"):
		return
	var pale := Color(str(skin.cC))
	pale = Color.from_hsv(pale.h, clampf(pale.s, 0.12, 0.28), clampf(pale.v, 0.54, 0.6))      # always a pale egg: it has to be found in the grass
	var mark := Color(str(skin.cB))
	mark = Color.from_hsv(mark.h, minf(mark.s, 0.6), clampf(mark.v, 0.16, 0.36))
	material().set_shader_parameter("shell", pale)
	material().set_shader_parameter("speck", mark)

## An egg `h` metres tall, its origin in its middle.
static func make(h := HEIGHT) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Egg"
	m.mesh = mesh()
	m.material_override = material()
	m.scale = Vector3.ONE * h
	return m

## Where the middle of an egg goes when it lies `tilt` radians from upright towards `yaw` on ground at `foot`.
static func lying(foot: Vector3, yaw: float, tilt: float, h := HEIGHT) -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var low := 0.0
	for i in 25:                     # its lowest point once tilted
		var y := -0.5 + i / 24.0
		low = minf(low, y * cos(tilt) - profile(y) * absf(sin(tilt)))
	return Transform3D(b.scaled_local(Vector3.ONE * h), foot + Vector3.UP * -low * h)
