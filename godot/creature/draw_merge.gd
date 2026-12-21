extends RefCounted
## Draw-call cut (look-only). The parts of one creature are many small MeshInstance3D pieces (a quill is five, an eye fourteen).
## After the creature is built and its meshes finalized, every group of rigid pieces that share a frame (a bone attachment,
## a leg's foot, or an animated hook node such as a jaw or a blinking lid) and a material becomes ONE mesh in that frame:
## vertices are baked into the frame, so the picture is the same and the draw calls fall to one per frame and material.
##
## Not merged: transparent materials (they sort per object), pieces under another frame (animated hooks stay separate),
## invisible pieces. Materials are grouped by identity (shader materials: the creature's own shared ones, whose uniforms the
## skin code keeps changing) or by value (plain StandardMaterial3D parts such as a pad or a catchlight, never changed after build).
## Used for the game's creature cache (`CreatureCache`); the studio, the part editor and the measuring tools keep every part as built.

const FLAG := "draw_merged"


## Returns {"before": meshes, "after": meshes}; idempotent.
static func merge(c: Creature) -> Dictionary:
	var stats := {"before": 0, "after": 0}
	if c.has_meta(FLAG):
		return stats
	c.set_meta(FLAG, true)
	var frames := {}
	for att in c._attachments.values():
		frames[att] = true
	for leg in c.legs:
		if leg.foot != null:
			frames[leg.foot] = true
	var dyn := {}
	_dynamic(c, dyn)
	for n in dyn:
		if n is Node3D and not (n is MeshInstance3D) and c.is_ancestor_of(n):
			frames[n] = true
	# Animated meshes (a lid piece is itself a hook) are never baked into a frame.
	var skip := {}
	for n in dyn:
		skip[n] = true
	for f in frames.keys():
		_merge_frame(f, frames, skip, stats)
	return stats


static func _dynamic(n: Node, out: Dictionary) -> void:
	for key in n.get_meta_list():
		_collect_nodes(n.get_meta(key), out)
	for ch in n.get_children():
		_dynamic(ch, out)


static func _collect_nodes(v: Variant, out: Dictionary) -> void:
	if v is Node:
		out[v] = true
	elif v is Array:
		for x in v:
			_collect_nodes(x, out)
	elif v is Dictionary:
		for k in v:
			_collect_nodes(v[k], out)


static func _walk(node: Node, rel: Transform3D, frames: Dictionary, skip: Dictionary, out: Array) -> void:
	for ch in node.get_children():
		if not (ch is Node3D) or frames.has(ch):
			continue
		var x := ch as Node3D
		if not x.visible:
			continue
		var r := rel * x.transform
		if x is MeshInstance3D and not skip.has(x):
			out.append([x, r])
		_walk(x, r, frames, skip, out)


static func _is_transparent(m: Material) -> bool:
	if m is ShaderMaterial:
		var path: String = m.shader.resource_path
		return path.contains("membrane") or path.contains("gel")
	if m is BaseMaterial3D:
		return m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	return true


static func _key(mi: MeshInstance3D, geo: CreatureGeo) -> String:
	var m := mi.material_override
	var s := ""
	if m is ShaderMaterial:
		s = "S%d" % m.get_instance_id()
	else:
		s = "B" + m.get_class()
		for pr in m.get_property_list():
			if pr.usage & PROPERTY_USAGE_STORAGE and pr.name != "resource_path" and pr.name != "resource_name":
				s += "|%s=%s" % [pr.name, var_to_str(m.get(pr.name)) if not (m.get(pr.name) is Object) else str(m.get(pr.name))]
	return "%s#%d#%d#%d#%d" % [s, mi.cast_shadow, mi.layers, 1 if geo.uv.size() == geo.pos.size() else 0, 1 if geo.uv2.size() == geo.pos.size() else 0]


static func _merge_frame(frame: Node3D, frames: Dictionary, skip: Dictionary, stats: Dictionary) -> void:
	var found := []
	_walk(frame, Transform3D.IDENTITY, frames, skip, found)
	var groups := {}
	for e in found:
		var mi: MeshInstance3D = e[0]
		if mi.get_child_count() > 0 or mi.mesh == null or not mi.has_meta("geo") or mi.material_override == null or mi.material_overlay != null:
			continue
		var geo: CreatureGeo = mi.get_meta("geo")
		if geo.idx.is_empty() or _is_transparent(mi.material_override):
			continue
		stats["before"] += 1
		var k := _key(mi, geo)
		if not groups.has(k):
			groups[k] = []
		groups[k].append(e)
	var n := 0
	for k in groups:
		var list: Array = groups[k]
		if list.size() < 2:
			stats["after"] += 1
			continue
		var first: MeshInstance3D = list[0][0]
		var merged := CreatureGeo.new()
		var with_uv := (first.get_meta("geo") as CreatureGeo).uv.size() == (first.get_meta("geo") as CreatureGeo).pos.size()
		var with_uv2 := (first.get_meta("geo") as CreatureGeo).uv2.size() == (first.get_meta("geo") as CreatureGeo).pos.size()
		for e in list:
			var geo := (e[0].get_meta("geo") as CreatureGeo).clone()
			# The shader's pattern coordinate belongs to the mesh as built: fix it before the vertices move.
			if geo.skin.size() != geo.pos.size() * 4:
				geo.skin.resize(geo.pos.size() * 4)
				for i in geo.pos.size():
					geo.skin[i * 4] = geo.pos[i].x
					geo.skin[i * 4 + 1] = geo.pos[i].y
					geo.skin[i * 4 + 2] = geo.pos[i].z
					geo.skin[i * 4 + 3] = geo.nrm[i].y * .9
			geo.apply_transform(e[1])
			merged.append(geo)
		var mi := MeshInstance3D.new()
		mi.name = "Merged%d" % n
		n += 1
		mi.material_override = first.material_override
		mi.cast_shadow = first.cast_shadow
		mi.layers = first.layers
		mi.set_meta("geo", merged)
		mi.set_meta("merged_from", list.size())
		if first.has_meta("material_region"):
			mi.set_meta("material_region", first.get_meta("material_region"))
		mi.mesh = merged.to_mesh()
		frame.add_child(mi)
		stats["after"] += 1
		for e in list:
			var old: MeshInstance3D = e[0]
			old.get_parent().remove_child(old)
			old.free()
	# Parts whose every piece moved out are left as empty groups: the creature still lists them and the cache clones the tree as is.
