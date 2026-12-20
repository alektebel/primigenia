extends RefCounted
# Presentation metadata from the shipped ISL1 blob, never a second authored map.
# Layout: core/include/cpore/island.h; feature/mark coordinates use design scale.
const BLOB := "res://game/data/islands/greybox.isl"

static func read(blob_path: String = BLOB) -> Dictionary:     # ISL-B: any packed island (the probe reads the draft's marks the same way)
	var b := FileAccess.get_file_as_bytes(blob_path)
	if CporeTerrain.island_info(b).get("error", -1) != 0:
		return {}
	var scale := b.decode_s32(28) / 1000.0
	var counts := []
	for i in 8:
		counts.append(b.decode_s32(136 + i * 4))
	var point_start: int = 168 + counts[0] * 72
	var features := {}
	for i in int(counts[0]):
		var o := 168 + i * 72
		var name := _string(b, o + 40, 32)
		var pts := []
		for j in b.decode_s32(o + 32):
			var p := point_start + (b.decode_s32(o + 28) + j) * 16
			pts.append(Vector3(b.decode_s32(p) * 0.1 * scale, b.decode_s32(p + 12) * 0.01, b.decode_s32(p + 4) * 0.1 * scale))
		features[name] = {"points": pts}
	var offset: int = point_start + counts[1] * 16 + counts[2] * 24 + counts[3] * 8 + counts[4] * 80 + counts[5] * 8
	var marks := {}
	for i in int(counts[6]):
		var o := offset + i * 56
		marks[_string(b, o + 8, 32)] = Vector2(b.decode_s32(o) * 0.1 * scale, b.decode_s32(o + 4) * 0.1 * scale)
	return {"marks": marks, "features": features}

static func _string(b: PackedByteArray, offset: int, size: int) -> String:
	var end := offset
	while end < offset + size and b[end] != 0:
		end += 1
	return b.slice(offset, end).get_string_from_ascii()
