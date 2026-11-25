extends SceneTree
## Bakes tex/galaxy_haze.png (1024x1024, RGB, additive): gaussian core, two log-spiral arms of blue-white haze, dust lanes on the arms' inner edge, a faint disc.
## Spec docs/briefs/start-page-spec.md s4. The quad is 2.2 units wide, the galaxy radius is 1.0 (texture coordinate 0.5 +- 0.4545).
##   nice -n 10 godot --headless --path godot --script res://game/menu/bake_galaxy.gd
const N := 1024
const HALF := 1.1

func _initialize() -> void:
	var data := PackedByteArray()
	data.resize(N * N * 3)
	var core_c := Vector3(1.0, 0.84, 0.60)
	var arm_c := Vector3(0.55, 0.70, 1.0)
	for y in N:
		for x in N:
			var px := (float(x) + 0.5) / N * 2.0 * HALF - HALF
			var py := (float(y) + 0.5) / N * 2.0 * HALF - HALF
			var r := sqrt(px * px + py * py)
			var th := atan2(py, px)
			var core := exp(-r * r / (2.0 * 0.13 * 0.13))
			var edge := 1.0 - smoothstep(0.80, 1.0, r)
			var arm := 0.0
			var lane := 0.0
			for k in 2:
				var a := 2.7 * log(1.0 + 2.2 * minf(r, 1.0)) + float(k) * PI
				var d := wrapf(th - a, -PI, PI) * r
				var w := 0.06 + 0.09 * r
				arm += exp(-0.5 * (d / w) * (d / w))
				var dl := (d + w * 1.0) / (w * 0.4)
				lane += exp(-0.5 * dl * dl)
			arm = minf(arm, 1.0) * edge * smoothstep(0.02, 0.18, r)
			var dust := 1.0 - 0.55 * minf(lane, 1.0) * smoothstep(0.06, 0.3, r) * edge
			var disc := 0.06 * edge * (1.0 - 0.4 * r)
			var c := (core_c * core + arm_c * (arm * 0.35) + Vector3(0.5, 0.6, 0.9) * disc) * dust
			var i := (y * N + x) * 3
			data[i] = int(clampf(pow(c.x, 0.8), 0.0, 1.0) * 255.0)
			data[i + 1] = int(clampf(pow(c.y, 0.8), 0.0, 1.0) * 255.0)
			data[i + 2] = int(clampf(pow(c.z, 0.8), 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, data)
	img.save_png("res://game/menu/tex/galaxy_haze.png")
	print("galaxy_haze.png written")
	quit(0)
