extends SceneTree
## Look validator, Godot side (tools/eval/eval_looks.py runs it): builds every mouth look on its natural creature plus a thick and a thin head,
## both detail tiers, and prints ONE json object per line ("PROBE {...}") with plain measurements. No judgement here: the rules (ranges, sources) are in
## tools/eval/looks/teeth.json. Look only; the sim reads none of it.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/look_probe.gd -- [looks comma list | all] [tiers high,low]
## Env CPORE_OLDTEETH=1 / MOUTH_OLDTEETH=1 measures the previous teeth (baseline).
const Ex := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Looks := preload("res://creature/mouth_looks.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const MOUTH_PARTS := ["pico", "romo", "jaw_nipper"]
## look -> [genome id, swap]: the natural creature of each look (swap: its own mouth part is replaced by a skull mouth, a preview only).
const NATURAL := {
	"starter": ["starters/e_first", ""], "wolf": ["garfio", ""], "cat": ["merodeador", ""], "boar": ["espinodo", ""],
	"bear": ["rondo", "bear"], "horse": ["zanco", "horse"], "croc": ["acechalunas", "croc"], "rodent": ["hatchling", "rodent"], "omnivore": ["starters/e_first", "omnivore"],
	"hyena": ["res://creature/tools/fixtures/garfio_hump.json", "hyena"], "hyena_heavy": ["res://creature/tools/fixtures/garfio_hump.json", "hyena_heavy"], "hyena_sabre": ["res://creature/tools/fixtures/garfio_hump.json", "hyena_sabre"],
}
const LOOK_ORDER := ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear"]

func _initialize() -> void:
	_run.call_deferred()

func _specimen(body: int) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	return g

func _genome(id: String, swap: String) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(id if id.begins_with("res://") else "res://game/data/%s.json" % id))
	if swap != "":
		var done := false
		for i in g.parts.size():
			if g.parts[i].type in MOUTH_PARTS:
				var old: Dictionary = g.parts[i]
				g.parts[i] = {"type": "fauces", "t": old.t, "ang": old.get("ang", 0.0), "size": .5}
				done = true
				break
		if not done:
			g.parts.append({"type": "fauces", "t": 1.0, "ang": 0.0, "size": .5})
	return g

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var which: Array = LOOK_ORDER if (args.size() == 0 or args[0] == "all") else Array(args[0].split(","))
	var tiers: Array = ["high", "low"] if args.size() < 2 else Array(args[1].split(","))
	Ex.NEW_MOUTH = true
	for look in which:
		for cfg in ["natural", "thick", "thin"]:
			for tier in tiers:
				root.get_node("Game").settings.quality = tier
				var animal := Creature.new()
				root.add_child(animal)
				Fauces.look_override = look
				if cfg == "natural":
					var nat: Array = NATURAL[look]
					animal.load_genome(_genome(nat[0], nat[1]))
				else:
					animal.build(_specimen(1 if cfg == "thick" else 2))
				Fauces.look_override = ""
				animal.pose_legs_rest()
				var res := measure(animal, look, cfg, tier)
				print("PROBE ", JSON.stringify(res))
				animal.free()
				await process_frame
	quit()

# ------------------------------------------------------------------ helpers

func _jaw(animal: Creature, v: float) -> void:
	ActionRig.apply_parts(animal, {"parts": {"jaw": v, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

func _col(c: Color) -> Array:
	return [snappedf(c.r, .001), snappedf(c.g, .001), snappedf(c.b, .001)]

## [tip colour, root colour, emissive] of a material (StandardMaterial3D, or the gradient shader's col_a / col_b).
func _mat_colours(m: Material) -> Dictionary:
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		return {"a": _col(s.albedo_color), "b": _col(s.albedo_color), "emit": s.emission_enabled}
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var a = sm.get_shader_parameter("col_b")
		var b = sm.get_shader_parameter("col_a")
		if a is Color and b is Color:
			return {"a": _col(a), "b": _col(b), "emit": false}
		var s = sm.get_shader_parameter("cA")
		if s is Color:
			return {"a": _col(s), "b": _col(s), "emit": false}
	return {}

func _bounds_of(pts: Array) -> AABB:
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	return box

## All vertices of a mesh node in `space` (a Transform3D that maps world into the frame wanted).
func _verts(mi: MeshInstance3D, space: Transform3D) -> Array:
	var geo: CreatureGeo = mi.get_meta("geo")
	var xf := space * mi.global_transform
	var out := []
	for v in geo.pos:
		out.append(xf * v)
	return out

func _percentile(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return float(s[clampi(int(q * (s.size() - 1)), 0, s.size() - 1)])

# ------------------------------------------------------------------ measurement

func measure(animal: Creature, look: String, cfg: String, tier: String) -> Dictionary:
	var out := {"look": look, "config": cfg, "tier": tier}
	var e: Dictionary = {}
	for p in animal.parts:
		if p.type == "fauces" and int(p.side) == 1:
			e = p
			break
	if e.is_empty():
		out["error"] = "no fauces part"
		return out
	var node: Node3D = e.node
	var jaw: Node3D = node.get_meta("jaw")
	var muzzle: Node3D = node.find_child("Muzzle", true, false)
	var P: Dictionary = Looks.params(look)
	_jaw(animal, 0.0)
	var closed_jaw := jaw.rotation.x
	var inv := muzzle.global_transform.affine_inverse()
	out["tris"] = int(node.get_meta("tris", -1))
	out["jaw_closed_angle"] = snappedf(closed_jaw, .001)
	# --- meshes
	var teeth := {"up": [], "lo": []}
	var by_name := {}
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		var nm := str(mi.name)
		var key := nm.rstrip("0123456789")
		if not by_name.has(key):
			by_name[key] = []
		by_name[key].append(mi)
		if nm.begins_with("Tooth") or key == "EnamelBand":
			(teeth["lo"] if jaw.is_ancestor_of(mi) else teeth["up"]).append(mi)
	# jaw length and muzzle depth (mouth space)
	var upper_skin: MeshInstance3D = _first(by_name, "MaxillaSkin", false, jaw)
	var lower_skin: MeshInstance3D = _first(by_name, "MandibleSkin", true, jaw)
	var uv: Array = _verts(upper_skin, inv)
	var lv: Array = _verts(lower_skin, inv)
	var ub := _bounds_of(uv)
	var jaw_len := ub.size.z
	out["jaw_len"] = snappedf(jaw_len, .0001)
	# depth at the front quarter of the upper skin, measured in the muzzle frame (the muzzle is tilted in the mouth frame)
	var mz_inv := muzzle.global_transform.affine_inverse()
	var uvm: Array = _verts(upper_skin, mz_inv)
	var ubm := _bounds_of(uvm)
	var ys := []
	for v in uvm:
		if v.z > ubm.position.z + ubm.size.z * .75:
			ys.append(v.y)
	var depth_tip: float = (ys.max() - ys.min()) if not ys.is_empty() else 0.0
	out["muzzle_depth"] = snappedf(depth_tip, .0001)
	# --- A. teeth
	var decl_inc := (int(P.incisors) * 2 if float(P.incisor) > 0.0 else 0)
	var decl_can := (2 if float(P.canine) > 0.0 else 0)
	var decl_chk := 2 * int(P.cheek_teeth)
	out["declared_per_jaw"] = decl_inc + decl_can + decl_chk
	if tier == "low":
		out["declared_per_jaw"] = (2 if decl_inc > 0 else 0) + decl_can + (2 * mini(int(P.cheek_teeth), 2))
	var rows := {}
	for jawkey in ["up", "lo"]:
		var list: Array = teeth[jawkey]
		var count := 0
		var longest := 0.0
		var thick_min := 9.0
		var taper_max := 0.0
		var sink_min := 9.0
		var canine_h := 0.0
		var heights := []
		var zs := []
		var thick_bad := 0
		var taper_bad := 0
		var parent_node: Node3D = jaw if jawkey == "lo" else muzzle
		var lipm: MeshInstance3D = null
		for mi in by_name.get("Lip", []):
			if (jaw.is_ancestor_of(mi)) == (jawkey == "lo"):
				lipm = mi
		var lip_geo: CreatureGeo = lipm.get_meta("geo") if lipm else null
		var sy := 1.0 if jawkey == "up" else -1.0
		var bands := 0
		for mi in list:
			var geo: CreatureGeo = mi.get_meta("geo")
			var vs: Array = _verts(mi, inv)
			var bb := _bounds_of(vs)
			var horizontal := maxf(bb.size.x, bb.size.z)
			var is_band := str(mi.name).begins_with("EnamelBand")
			if is_band:
				bands += 1
			else:
				count += 1
			if is_band or str(mi.get_meta("kind", "")) != "canine":
				longest = maxf(longest, horizontal)   # canines and tusks are long on purpose; the band detector is about everything else
			if is_band:
				continue
			var lb := _bounds_of(Array(geo.pos))
			var h := lb.size.y
			var shape := str(mi.get_meta("shape", ""))
			# root section: x extent over z extent in the lowest tenth of the height (curvature is negligible there)
			var rx0 := 1e9
			var rx1 := -1e9
			var rz0 := 1e9
			var rz1 := -1e9
			var lo0 := 1e9
			var lo1 := -1e9
			var hi0 := 1e9
			var hi1 := -1e9
			for v in geo.pos:
				var f := (v.y - lb.position.y) / maxf(h, 1e-6)
				if f < .12:
					rx0 = minf(rx0, v.x)
					rx1 = maxf(rx1, v.x)
					rz0 = minf(rz0, v.z)
					rz1 = maxf(rz1, v.z)
				if f < .34:
					lo0 = minf(lo0, v.x)
					lo1 = maxf(lo1, v.x)
				elif f > .8:
					hi0 = minf(hi0, v.x)
					hi1 = maxf(hi1, v.x)
			var ratio := (rx1 - rx0) / maxf(rz1 - rz0, 1e-6)
			ratio = minf(ratio, 1.0 / maxf(ratio, 1e-6))
			var min_ratio := .22 if shape == "blade" else .28
			if ratio < min_ratio:
				thick_bad += 1
			thick_min = minf(thick_min, ratio)
			var taper := (hi1 - hi0) / maxf(lo1 - lo0, 1e-6)
			taper_max = maxf(taper_max, taper)
			if shape not in ["block", "chisel", "rodent"] and taper > .75:
				taper_bad += 1
			if OS.get_environment("PROBE_DEBUG") != "":
				print("TOOTH ", look, " ", jawkey, " ", mi.name, " shape=", shape, " kind=", mi.get_meta("kind", ""), " h=", snappedf(h, .001), " taper=", snappedf(taper, .01), " ratio=", snappedf(ratio, .01), " ylo=", snappedf(lb.position.y, .001))
			heights.append(h)
			if str(mi.get_meta("kind", "")) == "canine":
				canine_h = maxf(canine_h, float(mi.get_meta("visible_h", h)))
			zs.append((inv * mi.global_transform * Vector3.ZERO).z)
			# root seat: how far above (upper) / below (lower) the lip line the root starts, in the parent frame
			if lip_geo:
				var rp: Vector3 = (mi as Node3D).position
				var best := 1e9
				for q in lip_geo.pos:
					best = minf(best, Vector2(q.x - rp.x, q.z - rp.z).length())
				# the lip tube's outer face near the root: the root must be behind it (above its lowest point for the upper jaw)
				var ly := 1e9 * sy
				for q in lip_geo.pos:
					if Vector2(q.x - rp.x, q.z - rp.z).length() < best + .02:
						ly = minf(ly, q.y) if sy > 0.0 else maxf(ly, q.y)
				sink_min = minf(sink_min, sy * (rp.y - ly))
		var row_len: float = (zs.max() - zs.min()) if zs.size() > 1 else 0.0
		rows[jawkey] = {"count": count, "bands": bands, "longest_share": longest / maxf(jaw_len, 1e-6), "thick_bad": thick_bad,
			"taper_bad": taper_bad, "thick_min": thick_min if thick_min < 9.0 else 0.0, "sink_min": sink_min if sink_min < 9.0 else 0.0,
			"canine_h": canine_h, "row_share": row_len / maxf(jaw_len, 1e-6), "mean_h": (0.0 if heights.is_empty() else _mean(heights))}
	for k in rows:
		for f in rows[k]:
			out["%s_%s" % [k, f]] = snappedf(float(rows[k][f]), .0001)
	out["canine_over_depth"] = snappedf(maxf(rows["up"].canine_h, rows["lo"].canine_h) / maxf(depth_tip, 1e-6), .001)
	out["jaw_len"] = snappedf(jaw_len, .0001)
	# interpenetration with the jaw closed: lower tooth vertices inside the (shrunk) boxes of upper teeth
	# each upper tooth: its own local box (tight: a tooth is nearly straight), shrunk; lower tooth vertices are tested in that frame
	var boxes := []
	for mi in teeth["up"]:
		if str(mi.name).begins_with("EnamelBand"):
			continue
		var lb := _bounds_of(Array((mi.get_meta("geo") as CreatureGeo).pos))
		boxes.append([mi.global_transform.affine_inverse(), lb.grow(-.3 * minf(lb.size.x, minf(lb.size.y, lb.size.z)))])
	var inside := 0
	var total := 0
	for mi in teeth["lo"]:
		if str(mi.name).begins_with("EnamelBand"):
			continue
		var geo: CreatureGeo = mi.get_meta("geo")
		for v in geo.pos:
			total += 1
			var w: Vector3 = mi.global_transform * v
			for b in boxes:
				if (b[1] as AABB).has_point((b[0] as Transform3D) * w):
					inside += 1
					break
	out["teeth_overlap"] = snappedf(float(inside) / maxf(total, 1), .0001)
	# lips meet: upper lip vertices (front 70 % of the mouth) to the nearest lower lip vertex, jaw closed
	var ul := []
	var ll := []
	for mi in by_name.get("Lip", []):
		(ll if jaw.is_ancestor_of(mi) else ul).append_array(_verts(mi, inv))
	var gaps := []
	for v in ul:
		if v.z < ub.position.z + jaw_len * .3:
			continue
		var best := 1e9
		for w in ll:
			best = minf(best, v.distance_to(w))
		gaps.append(best)
	out["lip_gap"] = snappedf(_percentile(gaps, .9) / maxf(jaw_len, 1e-6), .0001)
	# --- B. colours
	var cols := {}
	for pair in [["tooth", "Tooth"], ["lip", "Lip"], ["gum", "MaxillaGum"], ["pharynx", "Pharynx"], ["tongue", "Tongue"], ["nose", "NosePad"]]:
		var lst: Array = by_name.get(pair[1], [])
		if pair[0] == "tooth" and lst.is_empty():
			lst = by_name.get("EnamelBand", [])
		if lst.is_empty():
			continue
		cols[pair[0]] = _mat_colours(lst[0].material_override)
	out["colours"] = cols
	var pal := []
	var skin = animal.maker.mats.skin
	for k in ["cA", "cB", "cC"]:
		var c = skin.get_shader_parameter(k)
		if c is Color:
			pal.append(c)
	pal.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	out["palette"] = pal.map(func(c): return _col(c))
	out["has_nosepad"] = by_name.has("NosePad")
	out["has_nose_part"] = by_name.has("NosePad") or by_name.has("Nose") or by_name.has("Nostril")
	# --- D. motion: hinge position along the mandible, gape, arc
	var jl_min := 1e9
	var jl_max := -1e9
	var jinv := jaw.global_transform.affine_inverse()
	for v in _verts(lower_skin, jinv):
		jl_min = minf(jl_min, v.z)
		jl_max = maxf(jl_max, v.z)
	out["hinge_frac"] = snappedf((0.0 - jl_min) / maxf(jl_max - jl_min, 1e-6), .001)
	var tip_i := _tip_index(lower_skin, inv)
	var tip_closed: Vector3 = _verts(lower_skin, inv)[tip_i]
	var hinge_closed := (inv * jaw.global_transform * Vector3.ZERO)
	_jaw(animal, 1.0)
	var tip_open: Vector3 = _verts(lower_skin, inv)[tip_i]
	var hinge_open := (inv * jaw.global_transform * Vector3.ZERO)
	out["gape_angle"] = snappedf(jaw.rotation.x - closed_jaw, .001)
	out["tip_gap"] = snappedf(tip_closed.distance_to(tip_open) / maxf(jaw_len, 1e-6), .001)
	var r0: float = tip_closed.distance_to(hinge_closed)
	var r1: float = tip_open.distance_to(hinge_open)
	out["arc_error"] = snappedf(absf(r1 - r0) / maxf(r0, 1e-6), .0001)
	# open: a lower tooth vertex above the upper lip line (through the lip) is not tested here; see eval_looks.py notes
	_jaw(animal, 0.0)
	return out

func _tip_index(mi: MeshInstance3D, inv: Transform3D) -> int:
	var best := -1e9
	var bi := 0
	var vs := _verts(mi, inv)
	for i in vs.size():
		if vs[i].z > best:
			best = vs[i].z
			bi = i
	return bi

func _first(by_name: Dictionary, key: String, lower: bool, jaw: Node3D) -> MeshInstance3D:
	for mi in by_name.get(key, []):
		return mi
	return null

func _mean(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(a.size(), 1)
