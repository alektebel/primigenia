extends SceneTree
## Round 4 (A110): solves the sun azimuth key of each epoch so the LIT share of the visible disc (L > 0) hits the brief (about two thirds in
## Creature, Band, Realm; Industry half; Space 40 %), and prints the resulting night share (L < -0.10) that test_start_epochs.gd now uses.
const Geom = preload("res://game/planet/planet_geom.gd")
const TARGET := [0.47, 0.70, 0.62, 0.64, 0.50, 0.40]   # lit share, L > 0
func share(az: float, thr := 0.0) -> float:
	var el := deg_to_rad(Geom.SUN_ELEVATION)
	var s := Vector3(sin(deg_to_rad(az)) * cos(el), sin(el), cos(deg_to_rad(az)) * cos(el))
	var n_total := 0
	var n_night := 0
	for yy in range(0, 720, 4):
		for xx in range(0, 1280, 4):
			var px := (float(xx) - 1024.0) / 533.0
			var py := (432.0 - float(yy)) / 533.0
			var r2 := px * px + py * py
			if r2 >= 1.0:
				continue
			n_total += 1
			if Vector3(px, py, sqrt(1.0 - r2)).dot(s) > thr:
				n_night += 1
	return float(n_night) / float(n_total)
func _initialize() -> void:
	var keys := []
	for e in 6:
		var lo := 0.0
		var hi := 180.0
		for _i in 30:
			var mid := (lo + hi) * 0.5
			if share(mid) > TARGET[e]:   # lit share falls as the azimuth grows
				lo = mid
			else:
				hi = mid
		keys.append(snappedf(lo, 0.1))
		print("epoch ", e, " lit target ", TARGET[e], " az ", snappedf(lo, 0.1), " lit ", snappedf(share(lo), 0.001), " night(L<-0.10) ", snappedf(1.0 - share(lo, -0.10), 0.001))
	print(keys)
	quit()
