extends RefCounted
## Controls for the checker: bodies that obviously self-collide (positive) and plain clean bodies (negative).
## make(name) -> {genome, post: Callable(c, h) or absent, motions_only: [names]}. A "static" motion samples the pose as left by `post`
## (no harness frames, so the pose the control made is not solved away).

static func _skin() -> Dictionary:
	return {"pat": 1, "cA": "#8a6a3a", "cB": "#2a1a10", "cC": "#e6cfa0", "wet": .3, "scale": 7}

static func _g(nodes: Array, parts: Array) -> Dictionary:
	return {"schema": "cpore.creature/4", "name": "control", "nodes": nodes, "parts": parts, "regions": [], "skin": _skin()}

static func _table(cross := false) -> Dictionary:
	var nodes := [{"y": .8, "z": -.9, "r": .09}, {"y": .85, "z": -.45, "r": .3}, {"y": .85, "z": 0.0, "r": .4}, {"y": .85, "z": .5, "r": .34}, {"y": .9, "z": .95, "r": .24}, {"y": .95, "z": 1.3, "r": .2}]
	var fx := -.5 if cross else .3
	var parts := [{"type": "ojo", "t": .94, "ang": .95, "size": 1},
		{"type": "pata", "t": .38, "ang": 2.1, "w": .12, "k": [.18, -.4, .12], "f": [fx, -.8, 0.0]},
		{"type": "pata", "t": .66, "ang": 2.1, "w": .12, "k": [.18, -.4, -.12], "f": [fx, -.8, 0.0]}]
	return _g(nodes, parts)

static func _blob() -> Dictionary:
	var nodes := [{"y": .45, "z": -.5, "r": .3}, {"y": .5, "z": -.1, "r": .45}, {"y": .5, "z": .35, "r": .42}, {"y": .5, "z": .7, "r": .28}]
	return _g(nodes, [{"type": "ojo", "t": .85, "ang": .95, "size": 1}])

static func _snake() -> Dictionary:
	var nodes := [{"y": .12, "z": -1.8, "r": .04}, {"y": .14, "z": -1.0, "r": .13}, {"y": .16, "z": -.1, "r": .17}, {"y": .16, "z": .8, "r": .15}, {"y": .2, "z": 1.5, "r": .11}]
	return _g(nodes, [{"type": "ojo", "t": .92, "ang": .95, "size": 1}])

static func _longneck() -> Dictionary:
	var nodes := [{"y": .9, "z": -1.0, "r": .08}, {"y": .95, "z": -.5, "r": .3}, {"y": 1.0, "z": 0.0, "r": .42}, {"y": 1.1, "z": .5, "r": .3}, {"y": 1.6, "z": .8, "r": .14}, {"y": 2.1, "z": 1.0, "r": .12}, {"y": 2.4, "z": 1.2, "r": .16}]
	var parts := [{"type": "ojo", "t": .94, "ang": .95, "size": 1},
		{"type": "pata", "t": .38, "ang": 2.1, "w": .12, "k": [.18, -.45, .12], "f": [.3, -.9, 0.0]},
		{"type": "pata", "t": .6, "ang": 2.1, "w": .12, "k": [.18, -.45, -.12], "f": [.3, -.9, 0.0]}]
	return _g(nodes, parts)

static func _horned() -> Dictionary:
	var g := _table(false)
	g.parts.append({"type": "cuerno", "t": .9, "ang": .5, "size": 1, "len": .9, "curve": .5})
	return g

static func _tail_bones(c: Creature, deg_total: float, axis: Vector3) -> void:
	var n := c.tail_bones.size()
	for b in c.tail_bones:
		var q: Quaternion = c.skeleton.get_bone_pose_rotation(b)
		c.skeleton.set_bone_pose_rotation(b, Quaternion(axis, deg_to_rad(deg_total) / n) * q)

static func make(name: String) -> Dictionary:
	match name:
		"clean_blob":
			return {"genome": _blob(), "motions_only": ["static", "idle"]}
		"clean_snake":
			return {"genome": _snake(), "motions_only": ["static", "idle", "walk", "run", "back"]}
		"clean_table":
			return {"genome": _table(false), "motions_only": ["static", "idle"]}
		"legs_cross":
			return {"genome": _table(true), "motions_only": ["static"]}
		"tail_through_body":
			return {"genome": _table(false), "motions_only": ["static"], "post": func(c, _h): _tail_bones(c, -330.0, Vector3.RIGHT)}
		"horn_in_body":
			return {"genome": _horned(), "motions_only": ["static"], "post": func(c, _h):
				for e in c.parts:
					if e.type == "cuerno" and e.side > 0:
						var n: Node3D = e.node
						n.transform = Transform3D(n.transform.basis * Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(.6, .6, .6)), n.transform.origin)}
		"canine_long":
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/merodeador.json"))
			return {"genome": g, "look": "cat", "motions_only": ["static"], "post": func(c, _h):
				for mi in c.find_children("*", "MeshInstance3D", true, false):
					if mi.has_meta("tooth") and str(mi.get_meta("kind", "")) == "canine":
						mi.transform = Transform3D(mi.transform.basis * Basis(Vector3.RIGHT, -1.5708) * Basis.from_scale(Vector3(1.6, 3.0, 1.6)), mi.transform.origin)}
		"neck_180":
			return {"genome": _longneck(), "motions_only": ["static"], "post": func(c, _h):
				var n: int = c.neck_bones.size()
				for b in c.neck_bones:
					var q: Quaternion = c.skeleton.get_bone_pose_rotation(b)
					c.skeleton.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, deg_to_rad(200.0) / n) * q)}
		"foot_under_ground":
			return {"genome": _table(false), "motions_only": ["static"], "post": func(c, _h):
				var l: CreatureLegChain = c.legs[0]
				l.foot_target.y -= .25
				c.solve_legs()}
		"leg_through_belly":
			return {"genome": _table(false), "motions_only": ["static"], "post": func(c, _h):
				var l: CreatureLegChain = c.legs[0]
				l.foot_target = c.global_transform * Vector3(0.0, .85, 0.2)
				c.solve_legs()}
	return {}

static func names() -> Array:
	return ["clean_blob", "clean_snake", "clean_table", "legs_cross", "tail_through_body", "horn_in_body", "canine_long", "neck_180", "foot_under_ground", "leg_through_belly"]
