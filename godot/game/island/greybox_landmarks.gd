extends RefCounted
# Presentation metadata from the shipped ISL1 blob, never a second authored map.
# Layout: core/include/cpore/island.h; feature/mark coordinates use design scale.
const BLOB := "res://game/data/islands/greybox.isl"
## 40 m from the giant at (5, -174) (owner 2026-12-23). The island file still says (0, -103), 71 m: its bytes are part of the field hash, so a new mark there would make the
## game refuse every save of the first loop, for a point the sim never reads. Put it in the file the next time the land itself changes.
const OVERLOOK := Vector2(2.0, -134.0)

static func read() -> Dictionary:
	var b := FileAccess.get_file_as_bytes(BLOB)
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
		features[name] = {"points": pts, "kind": b.decode_s32(o)}      # CP_ISL_* (core/include/cpore/island.h)
	var offset: int = point_start + counts[1] * 16 + counts[2] * 24 + counts[3] * 8 + counts[4] * 80 + counts[5] * 8
	var marks := {}
	for i in int(counts[6]):
		var o := offset + i * 56
		marks[_string(b, o + 8, 32)] = Vector2(b.decode_s32(o) * 0.1 * scale, b.decode_s32(o + 4) * 0.1 * scale)
	if marks.has("Overlook"):
		marks["Overlook"] = OVERLOOK
	return {"marks": marks, "features": features}

const RANGE := 2
const CHANNEL := 7

## The walked lines of the valley, world metres: nest to each place, the stream up to the herd and down past the mound, the overlook and the pass.
## Nothing taller than a shin stands on them (flora_placement.gd, paint_forest.gd; checked by test_first_loop_valley.gd).
static func routes(meta: Dictionary) -> Array:
	var m: Dictionary = meta.get("marks", {})
	var out: Array = []
	for r in [["", "Grazer hollow"], ["", "Raider hollow"], ["", "Overlook", "Pass guard", "Pass out"], ["Pass guard", "Sinkhole"], ["Grazer hollow", "Overlook"], ["Raider hollow", "Overlook"]]:
		var line := PackedVector2Array()
		for n in r:
			if n == "" or m.has(n):
				line.append(Vector2.ZERO if n == "" else m[n])
		if line.size() > 1:
			out.append(line)
	return out

static func seg_dist(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, line.size()):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])))
	return best

static func _string(b: PackedByteArray, offset: int, size: int) -> String:
	var end := offset
	while end < offset + size and b[end] != 0:
		end += 1
	return b.slice(offset, end).get_string_from_ascii()
