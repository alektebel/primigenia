class_name BLData
extends FRData
## Lab-local 1 m coordinates, world origin retained for generator-aligned strata.
var crop := ""
var origin := Vector2.ZERO
var rules: ImageTexture
var rule_image: Image
var phase: PackedFloat32Array
var sim: PackedFloat32Array

func _load_gz(name: String) -> PackedByteArray:
	var raw := FileAccess.get_file_as_bytes("res://data/crops/%s/%s.gz" % [crop, name])
	return raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)

func load_crop(which: String) -> bool:
	crop = which
	_hb = _load_gz("height.r32")
	if _hb.size() != N * N * 4:
		push_error("Missing crop: run tools/forest_real/make_crops.sh")
		return false
	heights = _hb.to_float32_array()
	sim = _load_gz("sim.r32").to_float32_array()
	control = _load_gz("control.u32").to_int32_array()
	color_bytes = _load_gz("color.rgba8")
	moisture = _load_gz("flow.r8")
	phase = _load_gz("strata.r32").to_float32_array()
	rule_image = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _load_gz("rules.rgba8"))
	rules = ImageTexture.create_from_image(rule_image)
	for line in FileAccess.get_file_as_string("res://data/crops/%s/meta.txt" % crop).split("\n"):
		if line.begins_with("local_center "):
			var a := line.split(" ")
			origin = Vector2(float(a[1]), float(a[2]))
	return true

func local(world_xz: Vector2) -> Vector2:
	return world_xz - origin

func rule(x: float, z: float) -> Color:
	return rule_image.get_pixel(clampi(int(x + HALF), 0, N - 1), clampi(int(z + HALF), 0, N - 1))
