extends SceneTree
## Blender cast export: builds creatures exactly as the game does (Creature.load_genome, high tier, legs at rest) and writes one GLB each.
## The procedural shaders (skin, keratin, iris, lids, inner ear, membranes) cannot be exported, so their ALBEDO is BAKED into textures:
## every shader is rewritten into an unshaded one that draws the mesh into its own texture coordinates (a bake atlas), rendered by the
## engine itself (software GL). Body tube: one texture of its own (its UV is already unique). Every other part: unwrapped
## (ArrayMesh.lightmap_unwrap) into a cell of one atlas per creature. Look only, no game data is touched.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot \
##       --script res://devtools/tools/blender_cast_export.gd -- <outdir> <suffix> <genome res path>...
## Writes <outdir>/<Name><suffix>.glb and <outdir>/<Name><suffix>.json (name, aabb, mesh counts). CPORE_NEW_MOUTH=1 turns the skull mouths on.
## Not baked (differences from the game): vertex-shader swelling (muscle masses, breathing, leg flex), lighting terms
## (subsurface, rim, wetness gloss, moon), normal-map style detail (scales, pores, wrinkles in the normal).

var _shader_cache := {}
var _out := ""
var _suffix := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[0]
	_suffix = a[1]
	DirAccess.make_dir_recursive_absolute(_out)
	for i in range(2, a.size()):
		await _export(a[i])
	quit()

# ---------------------------------------------------------------- bake shader rewrite

static func _inline(code: String) -> String:
	var rx := RegEx.create_from_string("#include\\s+\"([^\"]+)\"")
	while true:
		var m := rx.search(code)
		if m == null:
			break
		code = code.substr(0, m.get_start()) + FileAccess.get_file_as_string(m.get_string(1)) + code.substr(m.get_end())
	return code

## Index just after the "{" of `void <name>() {` and of its matching "}", or [-1, -1].
static func _body(code: String, fn: String) -> Vector2i:
	var rx := RegEx.create_from_string("void\\s+" + fn + "\\s*\\(\\s*\\)\\s*\\{")
	var m := rx.search(code)
	if m == null:
		return Vector2i(-1, -1)
	var depth := 1
	var i := m.get_end()
	while i < code.length() and depth > 0:
		var ch := code[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
		i += 1
	return Vector2i(m.get_end(), i - 1)

func _bake_shader(src: Shader) -> Shader:
	if _shader_cache.has(src):
		return _shader_cache[src]
	var code := _inline(src.code)
	code = RegEx.create_from_string("render_mode[^;]*;").sub(code, "render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;")
	var f := _body(code, "fragment")
	code = code.substr(0, f.y) + "\n\tEMISSION = vec3(0.0); ALPHA = 1.0;\n" + code.substr(f.y)
	var pos := "\n\tPOSITION = vec4(CUSTOM3.x * 2.0 - 1.0 + bake_ofs.x, CUSTOM3.y * 2.0 - 1.0 + bake_ofs.y, 0.5, 1.0);\n"
	var v := _body(code, "vertex")
	if v.x < 0:
		code = code.replace("void fragment()", "void vertex() {" + pos + "}\nvoid fragment()")
	else:
		code = code.substr(0, v.y) + pos + code.substr(v.y)
	code = code.replace("shader_type spatial;", "shader_type spatial;\nuniform vec2 bake_ofs = vec2(0.0);")
	var s := Shader.new()
	s.code = code
	_shader_cache[src] = s
	return s

# ---------------------------------------------------------------- one creature

func _export(path: String) -> void:
	root.get_node("Game").settings.quality = "high"
	var text := FileAccess.get_file_as_string(path)
	var c := Creature.new()
	root.add_child(c)
	var r: Dictionary = c.load_genome(text)
	if not r.get("ok", false):
		printerr("BUILD FAILED ", path, " ", r)
		c.queue_free()
		return
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()
	for k in 4:
		await process_frame
	var nm: String = str(JSON.parse_string(text).get("name", path.get_file().get_basename()))
	var stem := path.get_file().get_basename() + _suffix
	# Hidden meshes are not part of the creature as seen.
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			mi.get_parent().remove_child(mi)
			mi.free()
	# ---- collect the units to bake: (mesh instance, surface)
	var units: Array = []
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not (mi.mesh is ArrayMesh):
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			units.append({"mi": mi, "s": s, "mat": mat, "shader": mat is ShaderMaterial})
	var n_cell := 0
	for u in units:
		if u.shader and not _own_texture(u.mat, u.mi):
			n_cell += 1
	var g := maxi(1, ceili(sqrt(float(n_cell))))
	var cell := clampi(int(4096 / g), 96, 512)
	var atlas_px := g * cell
	var atlas_img := await _bake_group(units, c, false, g, cell, atlas_px, stem)
	if OS.get_environment("BAKE_DEBUG") != "":
		for u in units:
			if u.has("bake_uv") and not _own_texture(u.mat, u.mi) and atlas_img != null:
				var gr := 0
				for p: Vector2 in u.bake_uv:
					var px := atlas_img.get_pixel(clampi(int(p.x * atlas_px), 0, atlas_px - 1), clampi(int(p.y * atlas_px), 0, atlas_px - 1))
					if absf(px.r - .5) < .01 and absf(px.g - .5) < .01:
						gr += 1
				print("DBG ", u.mi.name, " ", u.mat.shader.resource_path.get_file(), " v=", u.bake_uv.size(), " grey=", gr)
	var report := {"name": nm, "units": units.size(), "cells": n_cell, "atlas_px": atlas_px, "bodies": 0}
	# Materials after the bake.
	var tex_cache := {}
	var finals: Array = []   # [mi, new mesh]
	var by_mi := {}
	for u in units:
		if not by_mi.has(u.mi):
			by_mi[u.mi] = []
		by_mi[u.mi].append(u)
	for mi in by_mi:
		var us: Array = by_mi[mi]
		var nm_mesh := await _final_mesh(mi, us, atlas_img, tex_cache, stem)
		finals.append([mi, nm_mesh])
	for f in finals:
		var mi: MeshInstance3D = f[0]
		mi.material_override = null
		mi.mesh = f[1]
	# bounds for the report
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var n_mesh := 0
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		n_mesh += 1
		var box: AABB = c.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			lo = lo.min(box.get_endpoint(k))
			hi = hi.max(box.get_endpoint(k))
	report["aabb_lo"] = [lo.x, lo.y, lo.z]
	report["aabb_hi"] = [hi.x, hi.y, hi.z]
	report["meshes"] = n_mesh
	report["ground_offset"] = c.ground_offset
	# ---- glTF
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(c, st)
	if err == OK:
		err = doc.write_to_filesystem(st, "%s/%s.glb" % [_out, stem])
	report["gltf_err"] = err
	var jf := FileAccess.open("%s/%s.json" % [_out, stem], FileAccess.WRITE)
	jf.store_string(JSON.stringify(report, " "))
	jf.close()
	print("EXPORT ", stem, " ", JSON.stringify(report))
	c.queue_free()
	await process_frame

func _own_texture(mat: Material, mi: MeshInstance3D) -> bool:
	if mi.skin == null:
		return false
	if not (mat is ShaderMaterial):
		return false
	var v = mat.get_shader_parameter("use_uv")
	return v != null and float(v) > .5

## The unit's arrays after unwrapping (cell units) or with the body UV normalised (own-texture units); also stores the bake mesh.
func _bake_group(units: Array, c: Creature, _unused: bool, g: int, cell: int, atlas_px: int, stem: String) -> Image:
	# prepare bake meshes
	var idx := 0
	for u in units:
		if not u.shader:
			continue
		var am: ArrayMesh = u.mi.mesh
		var own := _own_texture(u.mat, u.mi)
		var arrays := am.surface_get_arrays(u.s)
		var fmt := am.surface_get_format(u.s)
		if not own:
			# unwrap a one-surface copy so UV2 becomes an atlas coordinate
			var copy := ArrayMesh.new()
			copy.add_surface_from_arrays(am.surface_get_primitive_type(u.s), arrays, [], {}, _flags(fmt))
			var e := copy.lightmap_unwrap(Transform3D.IDENTITY, 0.06)
			if e != OK or copy.surface_get_array_len(0) == 0:
				printerr("UNWRAP FAILED ", u.mi.name, " ", e)
				u["fail"] = true
				continue
			var orig_arrays := arrays
			arrays = copy.surface_get_arrays(0)
			_restore_custom(orig_arrays, arrays)
			fmt = copy.surface_get_format(0) | _flags(am.surface_get_format(u.s))
			var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			if OS.get_environment("BAKE_DEBUG") != "":
				var lo2 := Vector2(INF, INF)
				var hi2 := -lo2
				for q in uv2:
					lo2 = lo2.min(q)
					hi2 = hi2.max(q)
				print("UV2 ", u.mi.name, " n=", uv2.size(), " ", lo2, hi2, " orig n=", am.surface_get_array_len(u.s))
			var cx := idx % g
			var cy := idx / g
			idx += 1
			var pad := 3.0 / cell   # in cell fractions
			var b := PackedVector2Array()
			b.resize(uv2.size())
			for i in uv2.size():
				var p := uv2[i]
				b[i] = Vector2((cx + pad + p.x * (1.0 - 2.0 * pad)) * cell, (cy + pad + p.y * (1.0 - 2.0 * pad)) * cell) / float(atlas_px)
			u["bake_uv"] = b
		else:
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var lo := Vector2(INF, INF)
			var hi := -lo
			for p in uv:
				lo = lo.min(p)
				hi = hi.max(p)
			var sz := (hi - lo).max(Vector2(1e-4, 1e-4))
			var b := PackedVector2Array()
			b.resize(uv.size())
			for i in uv.size():
				b[i] = Vector2(0.01, 0.01) + (uv[i] - lo) / sz * 0.98
			u["bake_uv"] = b
		u["arrays"] = arrays
		u["fmt"] = fmt
		if OS.get_environment("BAKE_DEBUG") != "":
			var sz := []
			for k in arrays.size():
				sz.append(arrays[k].size() if arrays[k] != null else -1)
			print("ARR ", u.mi.name, " fmt=%x " % fmt, sz)
	# render: one pass per own-texture unit, one for all cell units
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.5, 0.5)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(0, 0, 5)
	vp.add_child(cam)
	root.add_child(vp)
	var atlas_img: Image = null
	var passes: Array = [[]]
	for u in units:
		if not u.shader or u.get("fail", false):
			continue
		if OS.get_environment("BAKE_ONLY") != "" and not (str(u.mi.name) in OS.get_environment("BAKE_ONLY").split(",")):
			continue
		if _own_texture(u.mat, u.mi):
			passes.append([u])
		else:
			passes[0].append(u)
	for pi in passes.size():
		var group: Array = passes[pi]
		if group.is_empty():
			continue
		var px := atlas_px if pi == 0 else 2048
		vp.size = Vector2i(px, px)
		var holders: Array = []
		for u in group:
			var bm := _bake_mesh(u)
			var base: ShaderMaterial = u.mat
			var bs := _bake_shader(base.shader)
			# dilation: ring of shifted copies drawn first, the exact one last
			var rings := [[10.0, -4], [5.0, -3], [2.5, -2], [1.0, -1]]   # px, draw order (bigger first)
			var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
			var variants: Array = [[Vector2.ZERO, 0]]
			for ring in rings:
				for d: Vector2 in dirs:
					variants.append([d * float(ring[0]) * 2.0 / px, ring[1]])
			for vv in variants:
				var m := base.duplicate() as ShaderMaterial
				m.shader = bs
				m.set_shader_parameter("bake_ofs", vv[0])
				m.render_priority = vv[1]
				var inst := MeshInstance3D.new()
				inst.mesh = bm
				inst.material_override = m
				inst.extra_cull_margin = 16384.0
				vp.add_child(inst)
				holders.append(inst)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if pi == 0:
			atlas_img = img
		else:
			group[0]["own_img"] = img
		for h in holders:
			h.queue_free()
		await process_frame
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.queue_free()
	return atlas_img

## lightmap_unwrap drops the custom channels (the skin shader's pattern coordinates live in CUSTOM0): copy them back by matching
## each new vertex to the original one with the same position, normal and UV.
static func _restore_custom(orig: Array, arrays: Array) -> void:
	var ov: PackedVector3Array = orig[Mesh.ARRAY_VERTEX]
	var on: PackedVector3Array = orig[Mesh.ARRAY_NORMAL]
	var ou: PackedVector2Array = orig[Mesh.ARRAY_TEX_UV] if orig[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var nv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var nu: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var map := {}
	var pmap := {}
	for i in ov.size():
		map[_key(ov[i], on[i], ou[i] if i < ou.size() else Vector2.ZERO)] = i
		pmap[_key(ov[i], Vector3.ZERO, Vector2.ZERO)] = i
	for k in 4:
		var ci := Mesh.ARRAY_CUSTOM0 + k
		var src = orig[ci]
		if src == null or not (src is PackedFloat32Array) or (src as PackedFloat32Array).is_empty():
			continue
		var comps: int = (src as PackedFloat32Array).size() / ov.size()
		var dst := PackedFloat32Array()
		dst.resize(nv.size() * comps)
		var miss := 0
		for i in nv.size():
			var j: int = map.get(_key(nv[i], nn[i], nu[i] if i < nu.size() else Vector2.ZERO), -1)
			if j < 0:
				j = pmap.get(_key(nv[i], Vector3.ZERO, Vector2.ZERO), -1)
			if j < 0:
				miss += 1
				j = 0
			for c in comps:
				dst[i * comps + c] = src[j * comps + c]
		if miss > 0:
			printerr("CUSTOM RESTORE: ", miss, " of ", nv.size(), " vertices unmatched")
		arrays[ci] = dst

static func _key(v: Vector3, n: Vector3, uv: Vector2) -> String:
	return "%d,%d,%d|%d,%d,%d|%d,%d" % [roundi(v.x * 20000), roundi(v.y * 20000), roundi(v.z * 20000), roundi(n.x * 500), roundi(n.y * 500), roundi(n.z * 500), roundi(uv.x * 2000), roundi(uv.y * 2000)]

static func _flags(fmt: int) -> int:
	var fl := 0
	for k in 4:
		var sh: int = [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT][k]
		fl |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
	fl |= fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	return fl

func _bake_mesh(u: Dictionary) -> ArrayMesh:
	var arrays: Array = (u.arrays as Array).duplicate()
	var b: PackedVector2Array = u.bake_uv
	var f := PackedFloat32Array()
	f.resize(b.size() * 2)
	for i in b.size():
		f[i * 2] = b[i].x
		f[i * 2 + 1] = b[i].y
	arrays[Mesh.ARRAY_CUSTOM3] = f
	var fl := _flags(int(u.fmt)) & ~(Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
	fl |= Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
	# bones are not needed for the bake
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	fl &= ~Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fl)
	return m

# ---------------------------------------------------------------- final mesh and materials

func _final_mesh(mi: MeshInstance3D, us: Array, atlas_img: Image, tex_cache: Dictionary, stem: String) -> ArrayMesh:
	var old: ArrayMesh = mi.mesh
	var out := ArrayMesh.new()
	# Blend shapes (blink / alert lids) are dropped: the mesh as it stands at rest is exported (the vertex arrays are the open lids).
	for u in us:
		var s: int = u.s
		var arrays: Array
		var fmt: int
		var prim := old.surface_get_primitive_type(s)
		var bs := []
		if u.shader and not u.get("fail", false):
			arrays = (u.arrays as Array).duplicate()
			fmt = u.fmt
			arrays[Mesh.ARRAY_TEX_UV] = u.bake_uv
			arrays[Mesh.ARRAY_TEX_UV2] = null
			arrays[Mesh.ARRAY_CUSTOM0] = null
			arrays[Mesh.ARRAY_CUSTOM1] = null
			arrays[Mesh.ARRAY_CUSTOM2] = null
			arrays[Mesh.ARRAY_CUSTOM3] = null
		else:
			arrays = old.surface_get_arrays(s)
			fmt = old.surface_get_format(s)
			arrays[Mesh.ARRAY_CUSTOM0] = null
			arrays[Mesh.ARRAY_CUSTOM1] = null
			arrays[Mesh.ARRAY_CUSTOM2] = null
			arrays[Mesh.ARRAY_CUSTOM3] = null
		var fl := int(fmt) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(prim, arrays, bs, {}, fl)
		var mat: Material = u.mat
		if mat is ShaderMaterial:
			var tex: Texture2D
			if _own_texture(mat, mi) and u.has("own_img"):
				tex = _png_tex(u.own_img)
			elif u.has("bake_uv") and atlas_img != null:
				tex = tex_cache.get("atlas")
				if tex == null:
					tex = _png_tex(atlas_img)
					tex_cache["atlas"] = tex
			out.surface_set_material(out.get_surface_count() - 1, _std_from(mat, tex))
		else:
			out.surface_set_material(out.get_surface_count() - 1, mat)
		out.surface_set_name(out.get_surface_count() - 1, str(mi.name) + "_" + str(s))
	return out

func _png_tex(img: Image) -> Texture2D:
	return ImageTexture.create_from_image(img)

func _std_from(mat: ShaderMaterial, tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var path := mat.shader.resource_path.get_file() if mat.shader else ""
	m.resource_name = path.get_basename()
	m.albedo_texture = tex
	m.albedo_color = Color.WHITE
	m.metallic = 0.0
	m.roughness = 0.7
	match path:
		"skin.gdshader", "skin_double.gdshader", "skin_gel.gdshader", "eye_lid.gdshader":
			m.roughness = lerpf(0.9, 0.58, float(mat.get_shader_parameter("uWet")) if mat.get_shader_parameter("uWet") != null else 0.3)
		"eye_iris.gdshader":
			m.roughness = 0.25
		"keratin.gdshader":
			m.roughness = 0.5
		"membrane.gdshader", "membrane_glider.gdshader", "membrane_insect.gdshader", "membrane_sac.gdshader":
			m.roughness = 0.8
			var op = mat.get_shader_parameter("opacity")
			var o := float(op) if op != null else 1.0
			if o < 0.99:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(1, 1, 1, o)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if path == "skin_double.gdshader":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
