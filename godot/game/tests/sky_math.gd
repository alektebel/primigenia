extends RefCounted
# CPU copy of look.gdshaderinc tm() and srgb_encode() for the sky tests.

func aces_rrt(v: Vector3) -> Vector3:
	var a := v * (v + Vector3.ONE * 0.0245786) - Vector3.ONE * 0.000090537
	var b := v * (v * 0.983729 + Vector3.ONE * 0.4329510) + Vector3.ONE * 0.238081
	return Vector3(a.x / b.x, a.y / b.y, a.z / b.z)

func tm(c: Vector3) -> Vector3:
	var IN := [Vector3(0.59719, 0.35458, 0.04823), Vector3(0.076, 0.90834, 0.01566), Vector3(0.0284, 0.13383, 0.83777)]
	var OUT := [Vector3(1.60475, -0.53108, -0.07367), Vector3(-0.10208, 1.10813, -0.00605), Vector3(-0.00327, -0.07276, 1.07602)]
	var x: Vector3 = c / 0.6
	var y := Vector3(IN[0].dot(x), IN[1].dot(x), IN[2].dot(x))
	var z := aces_rrt(y)
	return Vector3(clampf(OUT[0].dot(z), 0, 1), clampf(OUT[1].dot(z), 0, 1), clampf(OUT[2].dot(z), 0, 1))

func enc(c: float) -> float:
	c = clampf(c, 0.0, 1.0)
	return c * 12.92 if c < 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055

func disp(L: Vector3, ev: float, sat := 1.0) -> Vector3:
	var t := tm(L * ev)
	var l := 0.2126 * t.x + 0.7152 * t.y + 0.0722 * t.z
	return Vector3(enc(maxf(l + sat * (t.x - l), 0.0)), enc(maxf(l + sat * (t.y - l), 0.0)), enc(maxf(l + sat * (t.z - l), 0.0)))

func lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

func lum_lin(d: Vector3) -> float:
	return 0.2126 * lin(d.x) + 0.7152 * lin(d.y) + 0.0722 * lin(d.z)

func hue(c: Vector3) -> float:
	return Color(c.x, c.y, c.z).h * 360.0
