extends RefCounted
## Numbers the grey test and the capture script share (spec 2.1 and 2.4). Grey = 0.299 R + 0.587 G + 0.114 B on the final 8-bit image.
const Geom = preload("res://game/planet/planet_geom.gd")

## Per-epoch signature of a rendered frame. `img` is the full frame (planet only, no UI).
static func analyze(img: Image, e: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var cx := Geom.CENTER_FRAC.x * w
	var cy := Geom.CENTER_FRAC.y * h
	var rad := Geom.RADIUS_FRAC * h
	var sun := Geom.sun_view(e)
	var total := 0
	var night := 0
	var lit := 0
	var night_sum := 0.0
	var day := 0
	var day_sum := 0.0
	var day_sq := 0.0
	var white := 0
	for y in h:
		for x in w:
			var px := (float(x) + 0.5 - cx) / rad
			var py := (cy - (float(y) + 0.5)) / rad
			var r2 := px * px + py * py
			if r2 >= 0.99:
				continue
			total += 1
			var l := Vector3(px, py, sqrt(1.0 - r2)).dot(sun)
			var c := img.get_pixel(x, y)
			var g := (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0
			if l < -0.10:
				night += 1
				night_sum += g
				if g > 100.0:
					lit += 1
			elif l > 0.28:
				day += 1
				day_sum += g
				day_sq += g * g
				if g > 200.0:
					white += 1
	var mean := day_sum / maxf(day, 1.0)
	return {
		"night_share": float(night) / maxf(total, 1.0),
		"night_mean": night_sum / maxf(night, 1.0),
		"lit_fraction": float(lit) / maxf(night, 1.0),
		"day_mean": mean,
		"day_std": sqrt(maxf(day_sq / maxf(day, 1.0) - mean * mean, 0.0)),
		"day_white": float(white) / maxf(day, 1.0),
	}

## Grey picture of the planet's bounding box, reduced to 200 px wide with Lanczos (an L8-like float grid).
static func grey_small(img: Image, width := 200) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var cx := Geom.CENTER_FRAC.x * w
	var cy := Geom.CENTER_FRAC.y * h
	var rad := Geom.RADIUS_FRAC * h
	var x0 := maxi(0, int(cx - rad))
	var y0 := maxi(0, int(cy - rad))
	var x1 := mini(w, int(cx + rad))
	var y1 := mini(h, int(cy + rad))
	var box := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
	var sc := float(width) / float(w)
	box.resize(maxi(1, int(round(box.get_width() * sc))), maxi(1, int(round(box.get_height() * sc))), Image.INTERPOLATE_LANCZOS)
	return box

static func mean_abs_diff(a: Image, b: Image) -> float:
	var s := 0.0
	var n := a.get_width() * a.get_height()
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			s += absf((0.299 * ca.r + 0.587 * ca.g + 0.114 * ca.b) - (0.299 * cb.r + 0.587 * cb.g + 0.114 * cb.b)) * 255.0
	return s / float(n)

static func to_grey_image(img: Image) -> Image:
	var o := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var g := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			o.set_pixel(x, y, Color(g, g, g))
	return o
