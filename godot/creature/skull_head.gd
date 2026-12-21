extends "res://creature/exemplars.gd"
## Heads from real skull meshes (TRIAL, tools/skulls/convert.py). Look only: no sim number, part id or genome key.
## A look is named `sk_<animal>_<bone|skin>` (animals: cougar coyote beaver caribou bighorn bear hyena smilodon wolf); it is picked like any mouth look
## (genome part key "look", the mouth_look biology key, or Fauces.look_override in tools) and only exists behind Exemplars.NEW_MOUTH.
## The meshes are derived from "Lowpoly animal skulls - 1" by Loic Norgeot, CC BY 4.0 (credit in tools/ship/CREDITS.txt, provenance next to each file).
## bone: the bare skull worn as the head (a skin collar buries its back end). skin: a skin shell over the skull, welded into the head
## like the generated mouths, teeth and the jaw edge left bare. Same frame, jaw hook, meta and sizing as fauces.gd.
const DIR := "res://creature/assets/skulls/"
const ANIMALS := ["cougar", "coyote", "beaver", "caribou", "bighorn", "bear", "hyena", "smilodon", "wolf"]
const COLLAR_RADII := Vector3(.76, .64, .62)
const COLLAR_CENTER := Vector3(0, .15, -.29)
const BONE_SHADER := "shader_type spatial;\nrender_mode cull_disabled;\nuniform vec3 bone : source_color = vec3(.80,.74,.60);\nuniform vec3 enamel : source_color = vec3(.95,.92,.82);\nvarying vec2 tag;\nvoid vertex(){ tag = vec2(CUSTOM0.x, CUSTOM0.w); }\nvoid fragment(){ vec3 c = mix(bone, enamel, tag.x); ALBEDO = c * mix(.28, 1.0, tag.y); ROUGHNESS = .85; SPECULAR = .12; }\n"
## Look-only tuning per animal.
const TUNE := {"beaver": {"enamel": "e0912c"}, "bighorn": {"jaw": "horse", "hinge_y": .12}, "wolf": {"jaw": "wolf"}, "smilodon": {"jaw": "cat"}}

static var _cache := {}
var weld := false

## "sk_cougar_skin" -> {"id": "cougar", "skin": true}; {} for any other name.
static func look_info(name: String) -> Dictionary:
	if not name.begins_with("sk_"):
		return {}
	var parts := name.split("_")
	if parts.size() != 3 or not (parts[1] in ANIMALS) or not (parts[2] in ["bone", "skin"]):
		return {}
	return {"id": parts[1], "skin": parts[2] == "skin"}

static func raw_look(p: Dictionary, bio: Dictionary) -> String:
	var F = load("res://creature/fauces.gd")
	var n := str(F.look_override)
	if n == "":
		n = str(p.get("look", ""))
	if n == "":
		n = str(bio.get("mouth", ""))
	return n

static func data(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + ".skull.json"))
	d["raw"] = Marshalls.base64_to_raw(d["blob"])
	d.erase("blob")
	_cache[id] = d
	return d

static func arr(d: Dictionary, key: String):
	var a: Array = d["arrays"][key]
	var raw: PackedByteArray = d["raw"]
	var off := int(a[1])
	var n := int(a[2])
	return raw.slice(off, off + n * 4).to_float32_array() if a[0] == "f32" else raw.slice(off, off + n * 4).to_int32_array()

func _geo(d: Dictionary, key: String, r: float, shift := Vector3.ZERO) -> CreatureGeo:
	var g := CreatureGeo.new()
	var pa: PackedFloat32Array = arr(d, key + ".pos")
	var na: PackedFloat32Array = arr(d, key + ".nrm")
	var ca: PackedFloat32Array = arr(d, key + ".cus")
	for i in pa.size() / 3:
		g.pos.append(Vector3(pa[i * 3], pa[i * 3 + 1], pa[i * 3 + 2]) * r - shift)
		g.nrm.append(Vector3(na[i * 3], na[i * 3 + 1], na[i * 3 + 2]))
	g.skin = ca
	g.idx = arr(d, key + ".idx")
	return g

## Rings (S+1 x NPSI points) of a shell as a closed-ended tube mesh. `outward`: +1 when ring order gives outward faces for a plain loop.
func _shell_geo(rings: Array, r: float, shift: Vector3, cap_front: bool, cap_back: bool, strip: bool) -> CreatureGeo:
	var g := CreatureGeo.new()
	var S := rings.size()
	var n: int = (rings[0] as Array).size()
	for ring in rings:
		for q in ring:
			g.pos.append(q * r - shift)
			g.nrm.append(Vector3.UP)
	if strip:
		for i in S - 1:
			for j in n - 1:
				var a := i * n + j
				g.idx.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
	var center := Vector3.ZERO
	for q in rings[S - 1]:
		center += q
	center = center / n * r - shift
	if cap_front:
		var apex := g.pos.size()
		g.pos.append(center + Vector3(0, 0, .03 * r))
		g.nrm.append(Vector3.BACK)
		for j in n - 1:
			var a := (S - 1) * n + j
			g.idx.append_array([apex, a + 1, a])
	if cap_back:
		var c0 := Vector3.ZERO
		for q in rings[0]:
			c0 += q
		var apex := g.pos.size()
		g.pos.append(c0 / n * r - shift - Vector3(0, 0, .1 * r))
		g.nrm.append(Vector3.FORWARD)
		for j in n - 1:
			g.idx.append_array([apex, j, j + 1])
	return g

func _outward(g: CreatureGeo, pivot: Vector3) -> CreatureGeo:
	# Make the faces point away from the shell's own axis (the triangle winding depends on the ring order).
	var votes := 0.0
	for t in range(0, g.idx.size(), 3):
		var a := g.pos[g.idx[t]]
		var b := g.pos[g.idx[t + 1]]
		var c := g.pos[g.idx[t + 2]]
		var fn := (b - a).cross(c - a)
		var cen := (a + b + c) / 3.0 - pivot
		cen.z = 0
		votes += fn.dot(cen)
	if votes < 0.0:
		g.flip_winding()
	return g.compute_vertex_normals()

func _bone_mat(id: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = BONE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var t: Dictionary = TUNE.get(id, {})
	if t.has("enamel"):
		m.set_shader_parameter("enamel", Color(str(t.enamel)))
	return m

func head(p: Dictionary, radius: float, info: Dictionary) -> Node3D:
	var id: String = info.id
	var skinned: bool = info.skin
	var d := data(id)
	var tier := "lo" if low else "hi"
	var T: Dictionary = d.tiers[tier]
	var inf: Dictionary = d.info
	var root := Node3D.new()
	weld = skinned and WELD and float(p.get("t", 0.0)) >= .95 and absf(sin(float(p.get("ang", 0.0)))) < .14
	var muzzle: Node3D = maker._group(root, "Muzzle")
	# `skull_scale` (a part key, 1 = the usual muzzle width): a skull that is the head's centrepiece, e.g. Garfio's, may be larger than a generated mouth
	var r: float = preload("res://creature/part_proportions.gd").mouth_r(radius, float(p.size), 1.0 / maxf(float(p.get("skull_scale", 1.0)), .3))
	muzzle.position.z = .3 * float(p.size)
	muzzle.rotation.x = .69
	var jaw: Node3D = maker._group(muzzle, "jaw")
	var hv: Array = inf.hinge
	var hinge := Vector3(0, float(TUNE.get(id, {}).get("hinge_y", hv[1])), hv[2])
	jaw.position = hinge * r
	root.set_meta("jaw", jaw)
	root.set_meta("look", "sk_%s_%s" % [id, "skin" if skinned else "bone"])
	root.set_meta("open", .55)
	var bone := _bone_mat(id)
	var has_jaw: bool = T.meshes.has("lower")
	var tris := 0
	# ---- upper skull
	var ukey: String = T.meshes["under" if skinned else "upper"]
	piece(muzzle, "Skull", _geo(d, ukey, r), bone)
	tris += int(T.tris["under" if skinned else "upper"])
	# ---- lower jaw
	if has_jaw:
		piece(jaw, "Mandible", _geo(d, T.meshes.lower, r, hinge * r), bone)
		tris += int(T.tris.lower)
	else:
		tris += _generated_jaw(jaw, d, r, hinge, skinned, bone, p, id)
	# ---- skin
	if skinned:
		var up: Array = _rings(d, T.shell_up)
		var sh := _shell_geo(up, r, Vector3.ZERO, true, not weld, not weld)
		if weld:
			var stations := []
			for ring in up:
				var pv := PackedVector3Array()
				for q in ring:
					pv.append(q * r)
				stations.append(pv)
			var psi := PackedFloat32Array()
			for j in up[0].size():
				psi.append(lerpf(-float(d.psi_max), float(d.psi_max), float(j) / (up[0].size() - 1)))
			root.set_meta("weld", {"rings": stations, "psi": psi, "xf": muzzle.transform})
			var st := up.size() - 1
			tris += maxi(st - int(roundf(st * .4)), 0) * 24
		_outward(sh, Vector3(0, float(inf.top_y) * .4 * r, 0))
		piece(muzzle, "SkullSkin", sh, mats.skin).set_meta("smooth_skin", true)
		tris += sh.idx.size() / 3
		if T.has("shell_lo"):
			var lo: Array = _rings(d, T.shell_lo)
			var lg := _shell_geo(lo, r, hinge * r, true, true, true)
			_outward(lg, Vector3(0, -.05 * r, 0))
			piece(jaw, "MandibleSkin", lg, mats.skin).set_meta("smooth_skin", true)
			tris += lg.idx.size() / 3
	if not weld:
		piece(muzzle, "Collar", ell(COLLAR_RADII * r, COLLAR_CENTER * r, 6 if low else 10, 4 if low else 5), mats.skin).set_meta("smooth_skin", true)
		tris += 24 if low else 80
	root.set_meta("tris", tris)
	return root

func _rings(d: Dictionary, spec: Array) -> Array:
	var a: PackedFloat32Array = arr(d, spec[0])
	var S: int = spec[1]
	var n: int = spec[2]
	var out := []
	for i in S:
		var ring := []
		for j in n:
			var k := (i * n + j) * 3
			ring.append(Vector3(a[k], a[k + 1], a[k + 2]))
		out.append(ring)
	return out

## The source file has no lower jaw: our own generated jaw (fauces.gd, look "horse") is built, scaled to this skull and parented to the jaw hook.
func _generated_jaw(jaw: Node3D, d: Dictionary, r: float, hinge: Vector3, skinned: bool, bone: Material, p: Dictionary, id: String) -> int:
	var F = load("res://creature/fauces.gd")
	var saved: String = F.look_override
	F.look_override = ""
	var q := {"look": str(TUNE.get(id, {}).get("jaw", "horse")), "size": float(p.size), "t": 0.0, "ang": 1.0}
	var gen = F.new(maker)
	gen.low = true   # the generated jaw only fills a gap: its low-detail teeth and skin
	var old: Node3D = gen.mouth(q, 1.0)
	F.look_override = saved
	var ojaw: Node3D = old.get_meta("jaw")
	var Scan = load("res://creature/assets/parts/papio_sections.gd")
	var r_old: float = ojaw.position.y / (Scan.CONDYLE.x * .012)
	var front := 0.0
	for mi in ojaw.get_children():
		if mi is MeshInstance3D and mi.has_meta("geo"):
			for v in (mi.get_meta("geo") as CreatureGeo).pos:
				front = maxf(front, (mi.transform * v).z)
	var s := ((float(d.info.nose_z) - hinge.z) * .98 * r) / maxf(front, 1e-4)
	var tris := 0
	var teeth := CreatureGeo.new()
	for mi in ojaw.get_children():
		if not (mi is MeshInstance3D) or not mi.has_meta("geo"):
			continue
		var nm := str(mi.name)
		if nm.begins_with("Tooth"):
			var tg: CreatureGeo = (mi.get_meta("geo") as CreatureGeo).clone()
			tg.apply_transform(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO) * mi.transform)
			tg.skin = PackedFloat32Array()
			teeth.append(tg)
			continue
		if nm != "MandibleSkin":
			continue
		var g: CreatureGeo = (mi.get_meta("geo") as CreatureGeo).clone()
		g.apply_transform(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO) * mi.transform)
		g.compute_vertex_normals()
		var mat = mi.material_override
		if nm == "MandibleSkin" and not skinned:
			mat = bone
		var np := piece(jaw, nm, g, mat)
		np.set_meta("smooth_skin", false)
		tris += g.idx.size() / 3
	if not teeth.idx.is_empty():
		teeth.compute_vertex_normals()
		piece(jaw, "Teeth", teeth, CreatureMaterials.phys("f3ecd8", .4, 0))
		tris += teeth.idx.size() / 3
	old.free()
	return tris
