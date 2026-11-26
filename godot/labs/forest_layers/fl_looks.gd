extends RefCounted
## The three looks: world light, sky, haze, placement config and the shot list. All numbers are starting values to be checked against the
## reference frames (docs/evidence/forest-layers/metrics.json).

static func spec(look: String, layers: bool) -> Dictionary:
	match look:
		"meadow":
			return _meadow(layers)
		"air":
			return _air(layers)
		"night":
			return _night(layers)
	return {}

static func _dir(az_deg: float, el_deg: float) -> Vector3:
	var az := deg_to_rad(az_deg)
	var el := deg_to_rad(el_deg)
	return Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az)).normalized()

static func _meadow(layers: bool) -> Dictionary:
	return {
		"cfg": {"look": "meadow", "layers": layers, "conifer_share": 0.9, "crown_broad": 0.0, "tint_red": 0.03, "shadow_m": 90.0,
			"lone_firs": [[9.0, 12.0, 11.5], [-12.0, 7.0, 8.0], [20.0, -6.0, 9.5], [-4.0, -22.0, 12.0]],
			"grass_h": 0.62},
		"world": {"fl_sun_dir": _dir(-35.0, 40.0), "fl_sun_color": Vector3(1.08, 1.02, 0.9), "fl_sun_vis": 1.0, "fl_amb": Vector3(0.0, 0.0, 0.0),
			"fl_fog": Vector3(0.66, 0.70, 0.86), "fl_haze": Vector4(0.0016, 25.0, 260.0, 0.0)},
		"sky": {"zenith": Vector3(0.16, 0.18, 0.40), "mid": Vector3(0.36, 0.40, 0.62), "horizon": Vector3(0.74, 0.74, 0.84), "glow": Vector3(1.0, 0.8, 0.5),
			"glow_k": 0.25, "cover": 0.78, "cloud_lit": Vector3(1.0, 0.98, 0.95), "cloud_shade": Vector3(0.26, 0.27, 0.45), "cloud_streak": 0.5, "cloud_alt": 1500.0, "stars": 0.0},
		"fov": 74.0,
		"shots": [
			{"id": "eye08_a", "pos": Vector3(-12, 0, -8), "eye": 0.8, "target": Vector3(12, 1.1, 6)},
			{"id": "eye08_b", "pos": Vector3(4, 0, 18), "eye": 0.8, "target": Vector3(-10, 1.6, -24)},
			{"id": "eye3_a", "pos": Vector3(-12, 0, -8), "eye": 3.0, "target": Vector3(12, 1.0, 6)},
			{"id": "floor", "pos": Vector3(-62, 0, -30), "eye": 1.7, "target": Vector3(-90, 1.5, -45)},
			{"id": "eye3_wall", "pos": Vector3(10, 0, 8), "eye": 3.0, "target": Vector3(-40, 5, -10)},
		],
	}

static func _air(layers: bool) -> Dictionary:
	return {
		"cfg": {"look": "air", "layers": layers, "conifer_share": 0.12, "crown_broad": 1.0, "tint_red": 0.05, "shadow_m": 160.0, "grass": true, "mass": Vector2(120.0, 330.0), "leaf_k": 1.0},
		"world": {"fl_sun_dir": _dir(-50.0, 48.0), "fl_sun_color": Vector3(1.05, 1.0, 0.93), "fl_sun_vis": 1.0, "fl_amb": Vector3(0.0, 0.0, 0.0),
			"fl_fog": Vector3(0.56, 0.70, 0.88), "fl_haze": Vector4(0.0011, 80.0, 220.0, 0.0)},
		"sky": {"zenith": Vector3(0.22, 0.46, 0.86), "mid": Vector3(0.56, 0.72, 0.92), "horizon": Vector3(0.86, 0.91, 0.96), "glow": Vector3(1.0, 0.85, 0.6),
			"glow_k": 0.15, "cover": 0.5, "cloud_lit": Vector3(1.0, 1.0, 1.0), "cloud_shade": Vector3(0.62, 0.70, 0.84), "cloud_streak": 0.0, "cloud_alt": 2200.0, "stars": 0.0},
		"fov": 70.0,
		"shots": [
			{"id": "alt150", "pos": Vector3(-30, 0, 200), "eye": 150.0, "target": Vector3(20, 40, -400)},
			{"id": "alt220", "pos": Vector3(-30, 0, 260), "eye": 220.0, "target": Vector3(20, 20, -400)},
			{"id": "alt300", "pos": Vector3(-30, 0, 300), "eye": 300.0, "target": Vector3(20, 10, -500)},
		],
	}

static func _night(layers: bool) -> Dictionary:
	return {
		"cfg": {"look": "night", "layers": layers, "conifer_share": 0.5, "crown_broad": 1.0, "tint_red": 0.0, "shadow_m": 60.0, "mass": Vector2(120.0, 330.0), "night": true, "grass": false, "flowers": false, "trees": true, "tree_half": 400.0},
		"world": {"fl_sun_dir": _dir(-75.0, 2.0), "fl_sun_color": Vector3(0.20, 0.30, 0.55), "fl_sun_vis": 0.0, "fl_amb": Vector3(0.0012, 0.0022, 0.0055),
			"fl_fog": Vector3(0.07, 0.11, 0.21), "fl_haze": Vector4(0.0016, 30.0, 140.0, 0.0)},
		"sky": {"zenith": Vector3(0.012, 0.018, 0.04), "mid": Vector3(0.03, 0.055, 0.13), "horizon": Vector3(0.10, 0.17, 0.32), "glow": Vector3(0.18, 0.22, 0.10),
			"glow_k": 0.55, "cover": 0.0, "stars": 0.5},
		"fov": 66.0,
		"shots": [
			{"id": "ridge", "pos": Vector3(0, 0, 330), "eye": 60.0, "target": Vector3(0, 120, -2000)},
		],
	}

static func apply(sc, s: Dictionary) -> void:
	sc.set_world_light(s.world)
	sc.point_sun(s.world.fl_sun_dir)
	if s.cfg.get("night", false):
		sc.ground_mat.set_shader_parameter("night_rim", Vector3(470.0, 50.0, 3.0))
	var d: Dictionary = s.sky
	for k in d:
		var v = d[k]
		sc.sky_mat.set_shader_parameter(k, v)
