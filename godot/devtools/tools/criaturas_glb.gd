extends SceneTree
## Writes each creature, as the game draws it now (size heuristic, skull mouths ON, high detail, rest pose, standing), to a GLB.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/tools/criaturas_glb.gd -- <job.json>
## job.json: {"out": dir, "items": [{"id": "rondo", "swap": "", "file": "01-rondo-como"}, ...]}
## Normally run by tools/blender-mcp/criaturas_export.py. Materials are flat base colours (see _std). Look only.
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const MOUTH_PARTS := ["pico", "romo", "jaw_nipper"]
const ES := {"romo": "romo", "ojo": "ojo", "cresta": "cresta", "oreja": "oreja", "pata": "pata", "zanca": "zanca", "tallo": "tallo ojo", "pico": "pico",
	"cuerno": "cuerno", "pua": "púa", "fauces": "cráneo", "jaw_nipper": "pinza-mandíbula", "tail_spike": "pincho de cola", "tail_hammer": "maza de cola",
	"aleta": "aleta", "antena": "antena", "maza": "maza", "placa": "placa", "arm": "brazo", "pinzas": "pinzas", "lure": "linterna", "eye_stalk": "ojo de tallo"}
const SUB := {"Palm": "palma", "Pad": "almohadilla", "Hook": "garra", "FlexorAndSheath": "tendón", "Tooth": "diente", "Jaw": "mandíbula", "Skull": "cráneo"}
var cache := {}
var used := {}
var warned := {}
var rx := RegEx.new()

func _initialize() -> void:
	rx.compile("^([a-z_]+?)_(\\d+)(_mirror)?(_hip|_upper|_lower|_foot)?$")
	_run.call_deferred()

func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	DirAccess.make_dir_recursive_absolute(job.out)
	for it in job["items"]:
		_export(it, job.out)
	quit()

func _export(it: Dictionary, out: String) -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % it.id))
	Exemplars.NEW_MOUTH = true
	var swap := str(it.get("swap", ""))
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
		Fauces.look_override = swap
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	Fauces.look_override = ""
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()
	used.clear()
	var dst := Node3D.new()
	dst.name = str(it.file)
	var made: Array = []   # [mesh instance, name]
	var inv := c.global_transform.affine_inverse()
	var lo_y := INF
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = inv * mi.global_transform
		var m := _static_mesh(mi.mesh)
		var n := MeshInstance3D.new()
		n.mesh = m
		n.transform = xf
		for s in m.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override else mi.get_active_material(s)
			m.surface_set_material(s, _std(mat))
		var nm := _name(mi, c, dst).replace("MeshInstance3D_", "").replace("MeshInstance3D", "").strip_edges().trim_suffix("·").strip_edges()
		used[nm] = int(used.get(nm, 0)) + 1
		n.name = nm if used[nm] == 1 else "%s %d" % [nm, used[nm]]   # unique here, so Godot never turns it into @name@N
		dst.add_child(n)
		made.append(n)
		var box: AABB = xf * mi.mesh.get_aabb()
		for k in 8:
			lo_y = minf(lo_y, box.get_endpoint(k).y)
	for n in made:   # stand on y = 0
		n.position.y -= lo_y
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(dst, st)
	if err == OK:
		err = doc.write_to_filesystem(st, out.path_join(str(it.file) + ".glb"))
	print("EXPORT ", it.file, " meshes=", made.size(), " err=", err, " lift=", snappedf(-lo_y, .001))
	dst.free()
	c.queue_free()

func _static_mesh(src: Mesh) -> ArrayMesh:
	var m := ArrayMesh.new()
	for s in src.get_surface_count():
		var a: Array = src.surface_get_arrays(s)
		for k in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			a[k] = null   # shader-only data and the skin: a static mesh at rest needs neither
		m.add_surface_from_arrays(src.surface_get_primitive_type(s), a)
	return m

func _name(mi: Node, c: Node, dst: Node) -> String:
	var sub := ""
	var n: Node = mi
	var part := ""
	var chain: Array = []
	while n != null and n != c:
		chain.append(n.name)
		var r := rx.search(str(n.name))
		if r != null and part == "":
			var t := r.get_string(1)
			var mirror := r.get_string(3) != ""
			part = str(ES.get(t, t)) + (" espejo" if mirror else "")
			var seg := r.get_string(4).trim_prefix("_")
			if seg != "":
				part += " " + {"hip": "cadera", "upper": "muslo", "lower": "pierna", "foot": "pie"}[seg]
			chain.pop_back()   # what remains is the sub-part path
			break
		n = n.get_parent()
	if part == "":
		part = "cuerpo" if str(mi.name) == "Body" else str(chain[0]).trim_prefix("@").get_slice("@", 0)
		chain = [] if str(mi.name) == "Body" else chain
	chain.reverse()
	var subs: Array = []
	for s in chain:
		var key := str(s).trim_prefix("@")
		key = key.rstrip("0123456789")
		subs.append(str(SUB.get(key, key)).strip_edges())
	var nm := part
	var tail := " ".join(subs.filter(func(x): return x != "" and x != "MeshInstance3D"))
	if tail != "":
		nm += " · " + tail
	return nm

## A flat base colour per material: the procedural skin / keratin / iris shaders cannot travel (see the note).
func _std(src: Material) -> Material:
	if src == null:
		return _flat(Color(.7, .7, .7), 1.0, "sin material")
	var key := src.get_instance_id()
	if cache.has(key):
		return cache[key]
	var m: Material
	if src is StandardMaterial3D:
		var s: StandardMaterial3D = src
		m = _flat(s.albedo_color, s.roughness, "std")
		var sm: StandardMaterial3D = m
		sm.metallic = s.metallic
		if s.emission_enabled:
			sm.emission_enabled = true
			sm.emission = s.emission
			sm.emission_energy_multiplier = s.emission_energy_multiplier
		if s.albedo_color.a < .99:
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif src is ShaderMaterial:
		var sh: ShaderMaterial = src
		var names := []
		for u in sh.shader.get_shader_uniform_list():
			names.append(u.name)
		if "cA" in names:
			m = _flat(sh.get_shader_parameter("cA"), .6, "piel")
		elif "root_col" in names and "tip_col" in names:
			var kind := float(sh.get_shader_parameter("kind")) if "kind" in names else 0.0
			var col: Color = sh.get_shader_parameter("flat_col") if (kind < .5 and "flat_col" in names) else (sh.get_shader_parameter("root_col") as Color).lerp(sh.get_shader_parameter("tip_col"), .6)
			m = _flat(col, .5, "queratina")
		elif "col_in" in names:
			m = _flat((sh.get_shader_parameter("col_in") as Color), .2, "iris")
		else:
			if not warned.has(sh.shader.resource_path):
				warned[sh.shader.resource_path] = true
				print("WARN unmapped shader ", sh.shader.resource_path, " ", names)
			m = _flat(Color(.7, .7, .7), .8, "otro")
	else:
		m = _flat(Color(.7, .7, .7), .8, "otro")
	cache[key] = m
	return m

func _flat(col: Color, rough: float, label: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.resource_name = label
	return m
