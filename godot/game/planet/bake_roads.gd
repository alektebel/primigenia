extends RefCounted
## Least-cost trunk routes over the baked terrain (round 3, item 3): A* on a 1024 x 512 grid whose cost rises with the slope and the height,
## falls along coasts and in river valleys, and is solid over water. The seam of the grid sits at longitude +10 degrees (open ocean), so no route
## has to cross it. Paths are smoothed (Chaikin) in grid space and splatted into a float raster of the 2048 x 1024 texture with a width per class.
const W := 2048
const H := 1024
const GW := 1024
const GH := 512
const SEAM_LON := 10.0
const COAST_RANGE := 64.0
const RIVER_RANGE := 8.0

var _astar := AStarGrid2D.new()
var _off := 0.0   # texel offset of the grid's x = 0 in the 2048 texture

func setup(gd: PackedByteArray) -> void:
	_off = (SEAM_LON + 180.0) / 360.0 * float(W)
	_astar.region = Rect2i(0, 0, GW, GH)
	_astar.cell_size = Vector2(1, 1)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()
	var alt := PackedFloat32Array()
	alt.resize(GW * GH)
	var cdv := PackedFloat32Array()
	cdv.resize(GW * GH)
	var rdv := PackedFloat32Array()
	rdv.resize(GW * GH)
	for y in GH:
		for x in GW:
			var i := _texel_index(x, y)
			alt[y * GW + x] = float(gd[i * 4]) / 255.0
			cdv[y * GW + x] = (float(gd[i * 4 + 2]) / 255.0 - 0.5) * COAST_RANGE
			rdv[y * GW + x] = float(gd[i * 4 + 3]) / 255.0 * RIVER_RANGE
	for y in GH:
		for x in GW:
			var k := y * GW + x
			var p := Vector2i(x, y)
			if cdv[k] < 1.5 or y < 12 or y > GH - 13:
				_astar.set_point_solid(p, true)
				continue
			var gx := (alt[y * GW + (x + 1) % GW] - alt[y * GW + (x + GW - 1) % GW]) * 0.5
			var gy := (alt[mini(y + 1, GH - 1) * GW + x] - alt[maxi(y - 1, 0) * GW + x]) * 0.5
			var slope := sqrt(gx * gx + gy * gy)
			var wgt := 1.0 + 55.0 * slope + 4.0 * smoothstep(0.55, 0.9, alt[k])
			wgt *= 0.62 + 0.38 * smoothstep(0.0, 14.0, cdv[k])   # cheaper along the coast
			wgt *= 0.70 + 0.30 * smoothstep(0.0, 2.5, rdv[k])    # and in river valleys
			_astar.set_point_weight_scale(p, maxf(wgt, 0.5))

func _texel_index(gx: int, gy: int) -> int:
	var tx := int(fposmod(float(gx * 2) + 1.0 + _off, float(W)))
	return clampi(gy * 2 + 1, 0, H - 1) * W + tx

func grid_of(dv: Vector3) -> Vector2i:
	var lon := rad_to_deg(atan2(dv.x, dv.z))
	var lat := rad_to_deg(asin(clampf(dv.y, -1.0, 1.0)))
	var gx := int(fposmod((lon - SEAM_LON) / 360.0, 1.0) * float(GW))
	var gy := clampi(int((90.0 - lat) / 180.0 * float(GH)), 0, GH - 1)
	return Vector2i(gx, gy)

## Smoothed route in grid coordinates, empty if the two places are not joined by land.
func route(a: Vector3, b: Vector3) -> PackedVector2Array:
	var pa := grid_of(a)
	var pb := grid_of(b)
	_astar.set_point_solid(pa, false)
	_astar.set_point_solid(pb, false)
	var ids := _astar.get_id_path(pa, pb)
	var out := PackedVector2Array()
	if ids.size() < 2:
		return out
	var pts: Array = []
	for i in range(0, ids.size(), 3):
		pts.append(Vector2(ids[i]) + Vector2(0.5, 0.5))
	pts.append(Vector2(ids[ids.size() - 1]) + Vector2(0.5, 0.5))
	for _it in 3:
		var nx: Array = [pts[0]]
		for i in pts.size() - 1:
			nx.append(pts[i] * 0.75 + pts[i + 1] * 0.25)
			nx.append(pts[i] * 0.25 + pts[i + 1] * 0.75)
		nx.append(pts[pts.size() - 1])
		pts = nx
	for p in pts:
		out.append(p)
	return out

func length_deg(path: PackedVector2Array) -> float:
	var s := 0.0
	for i in path.size() - 1:
		s += (path[i + 1] - path[i]).length()
	return s * 360.0 / float(GW)

## Splat a polyline into the float raster (W x H), max-combined, gaussian profile of the given sigma in texels.
func draw(raster: PackedFloat32Array, path: PackedVector2Array, sigma: float, amp: float) -> void:
	var rad := int(ceil(sigma * 3.0))
	for i in path.size() - 1:
		var a := path[i] * 2.0
		var b := path[i + 1] * 2.0
		var n := maxi(1, int(ceil((b - a).length() / 0.4)))
		for k in n + 1:
			var p := a.lerp(b, float(k) / float(n))
			var tx := p.x + _off
			var ty := p.y
			var ix := int(floor(tx))
			var iy := int(floor(ty))
			for dy in range(-rad, rad + 1):
				var yy := iy + dy
				if yy < 0 or yy >= H:
					continue
				for dx in range(-rad, rad + 1):
					var xx := int(fposmod(float(ix + dx), float(W)))
					var ddx := (float(ix + dx) + 0.5) - tx
					var ddy := (float(yy) + 0.5) - ty
					var v := amp * exp(-(ddx * ddx + ddy * ddy) / (2.0 * sigma * sigma))
					var idx := yy * W + xx
					if v > raster[idx]:
						raster[idx] = v
