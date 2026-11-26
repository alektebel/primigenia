class_name FRData
extends RefCounted
## Terrain data of the forest_real lab: the eroded 1 km heightfield from tools/forest_real/terrain_gen.c,
## its Terrain3D control map, macro colour, moisture (discharge) map and the stream path.
## World coordinates: x,z in -512..512 m, cell (i,j) = world (i-512, j-512), 1 m spacing, N = 1025 samples.

const N := 1025
const HALF := 512.0
const DIR := "res://data/terrain/"

var heights: PackedFloat32Array
var control: PackedInt32Array          # uint32 bit patterns: base<<27 | overlay<<22 | blend<<14
var color_bytes: PackedByteArray       # rgba8 macro tint
var moisture: PackedByteArray          # 0..255 discharge (SimpleHydrology style flow tracking), blurred
var stream: Array[Vector4] = []        # x, z, bed height, half width
var meadow := Vector4(20.0, 70.0, 190.0, 130.0)  # centre x, z, radii x, z (the clearing's ellipse)
var _hb: PackedByteArray

func _load_gz(name: String) -> PackedByteArray:
	var raw := FileAccess.get_file_as_bytes(DIR + name + ".gz")
	return raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)

func load_all() -> bool:
	_hb = _load_gz("height.r32")
	if _hb.size() != N * N * 4:
		push_error("FRData: height.r32 missing or wrong size (%d)" % _hb.size())
		return false
	heights = _hb.to_float32_array()
	control = _load_gz("control.u32").to_int32_array()
	color_bytes = _load_gz("color.rgba8")
	moisture = _load_gz("flow.r8")
	var t := FileAccess.get_file_as_string(DIR + "stream.txt")
	for line in t.split("\n", false):
		var p := line.split(" ")
		if p.size() >= 4:
			stream.append(Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3])))
	return true

## Terrain3D wants 1024 x 1024 images (regions are powers of two): crop the 1025 grid.
func crop_bytes(src: PackedByteArray, bytes_per_px: int) -> PackedByteArray:
	var out := PackedByteArray()
	for y in 1024:
		out.append_array(src.slice(y * N * bytes_per_px, y * N * bytes_per_px + 1024 * bytes_per_px))
	return out

func height_image() -> Image:
	return Image.create_from_data(1024, 1024, false, Image.FORMAT_RF, crop_bytes(_hb, 4))

func control_image() -> Image:
	return Image.create_from_data(1024, 1024, false, Image.FORMAT_RF, crop_bytes(control.to_byte_array(), 4))

func color_image() -> Image:
	return Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, crop_bytes(color_bytes, 4))

# ---- sampling (world metres) ----
func h(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001)
	var fz := clampf(z + HALF, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var u := fx - ix
	var v := fz - iz
	var i := iz * N + ix
	return lerpf(lerpf(heights[i], heights[i + 1], u), lerpf(heights[i + N], heights[i + N + 1], u), v)

func slope_deg(x: float, z: float) -> float:
	var gx := (h(x + 1.0, z) - h(x - 1.0, z)) * 0.5
	var gz := (h(x, z + 1.0) - h(x, z - 1.0)) * 0.5
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))

func normal(x: float, z: float) -> Vector3:
	return Vector3(h(x - 1.0, z) - h(x + 1.0, z), 2.0, h(x, z - 1.0) - h(x, z + 1.0)).normalized()

func moist(x: float, z: float) -> float:
	var ix := clampi(int(x + HALF), 0, N - 1)
	var iz := clampi(int(z + HALF), 0, N - 1)
	return moisture[iz * N + ix] / 255.0

## base texture id under (x, z): 0 grass, 1 forest floor, 2 rock, 3 moss, 4 mud, 5 pebbles
func ctrl_base(x: float, z: float) -> int:
	var ix := clampi(int(x + HALF), 0, N - 1)
	var iz := clampi(int(z + HALF), 0, N - 1)
	return (control[iz * N + ix] >> 27) & 31

func ctrl_overlay(x: float, z: float) -> int:
	var ix := clampi(int(x + HALF), 0, N - 1)
	var iz := clampi(int(z + HALF), 0, N - 1)
	return (control[iz * N + ix] >> 22) & 31

func ctrl_blend(x: float, z: float) -> float:
	var ix := clampi(int(x + HALF), 0, N - 1)
	var iz := clampi(int(z + HALF), 0, N - 1)
	return float((control[iz * N + ix] >> 14) & 255) / 255.0

## 0 inside the clearing, 1 in the forest (same outline as the C tool, without its noise wobble)
func meadow_d(x: float, z: float) -> float:
	var dx := (x - meadow.x) / meadow.z
	var dz := (z - meadow.y) / meadow.w
	return sqrt(dx * dx + dz * dz)

## meadow weight 0..1 from the control map: grass base (less its blend towards forest floor) or forest floor blending to grass
func meadow_w(x: float, z: float) -> float:
	var ix := clampi(int(x + HALF), 0, N - 1)
	var iz := clampi(int(z + HALF), 0, N - 1)
	var c := control[iz * N + ix]
	var b := (c >> 27) & 31
	var ov := (c >> 22) & 31
	var bl := float((c >> 14) & 255) / 255.0
	if b == 0:
		return 1.0 - (bl if ov == 1 else 0.0)
	if b == 1 and ov == 0:
		return bl
	return 0.0

func stream_dist(x: float, z: float) -> float:
	var best := 1e12
	for s in stream:
		var dx := s.x - x
		var dz := s.y - z
		var d := dx * dx + dz * dz
		if d < best:
			best = d
	return sqrt(best)
