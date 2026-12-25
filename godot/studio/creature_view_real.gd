extends "creature_view.gd"
## The creature_view.gd interface backed by godot/creature (the real rig) instead of the placeholder.
## View space equals genome space (+Y up, +Z along the spine, x = 0 on the spine): the Creature node sits at
## y = -ground_offset so its BodyRoot space is the genome's. Parts off the midline and all legs are mirrored
## by the builder itself. Test mode walks the creature in a circle with godot/locomotion.
##
## Everything from res://creature and res://locomotion is loaded at run time (no class names), so this file
## compiles in a project that does not contain them; `make_default()` then returns the placeholder.

const CREATURE := "res://creature/creature.gd"
const LOCO := ["res://locomotion/loco_controller.gd", "res://locomotion/loco_morphology.gd", "res://locomotion/loco_rig_adapter.gd"]
const JOINTS := "res://creature/creature_joints.gd"   # F10 option `joints`, loaded at run time like the rest of the module
const Placeholder := preload("placeholder/placeholder_view.gd")

var creature: Node3D = null
var genome: Dictionary = {}          # last parsed /4 genome
var node_count := 0
var _doc_key := ""
var _selected := -1
var _spine_on := true
var _playing := false
var _handles: Node3D                  # vertebrae + cords (spine overlay)
const Column := preload("vertebrae.gd")
var column := Column.new()
var growing_tail := false
var _bones := MultiMesh.new()
var _hot := -1
var _cord := MeshInstance3D.new()
var _cord_mat: StandardMaterial3D
var _vert_mat: StandardMaterial3D
var _spine_alpha := 0.0
var _hover_node := -1
var _active_node := -1
var _hover_part := -1
var _hover_mat: StandardMaterial3D
var _sel_group: Node3D                # selection rings, rotation bead, leg handles
var _rings: Array = []
var _rot_bead: MeshInstance3D
var _bead_hot := false
const BEAD_PX := 9.0                  # radius on screen; starting value, 1.4 x stays inside HANDLE_PX (creator_solid_test bead)
const JOINT_PX := 9.0                 # the blue knee and foot balls, radius on screen: the bead's size (starting value); studio.gd HANDLE_PX (14) answers round them (test_live_drag.gd joints)
signal handle_shown(kind: String, fade_ms: float)
signal head_target_changed(part: int)
const BREATH_PERIOD := 3.4            # s per breath
const LOOK_DELAY := .3                # s between a part landing and the head starting to turn (the reference shows ~0.33 s)
const LOOK_HOLD := 2.6                # s the head stays on the part before it relaxes
const POSE_GAP := 3.0                 # one-shot pose at most once per 3 s
const YAW_MAX := .6                   # rad, head turn clamp
var _alive_t := 0.0
var _look_part := -1
var _look_wait := -1.0                # >=0 while waiting LOOK_DELAY
var _look_hold := 0.0
var _yaw := 0.0
var _yaw_goal := 0.0
var _pose_t := -1.0                   # >=0 while the one-shot pose plays (0..POSE_LEN)
var _last_pose := -100.0
const POSE_LEN := .55
const HANDLE_FADE := .12              # s, handles reach full opacity in 120 ms (linear: it is only an opacity ramp)
const TUBE_SIDES := 10
const TUBE_STEPS := Column.STEPS
var _ring_green: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_alpha := 0.0
var _ring_part := -1
var _leg_group: Node3D
var _hover_leg := -1
var _hidden_part := -1
var _pulses := {}                     # part index -> seconds left
var _sel_time := 0.0
var _tri := {}                        # MeshInstance3D instance id -> TriangleMesh (cleared on rebuild)
var _ctl = null
var _adapter = null
var _desc := {}
var _time := 0.0
var _actions := {}
var _run := false

## The real view when the creature module is present, else the placeholder.
static func make_default(db: RefCounted = null) -> Node3D:
	if ResourceLoader.exists(CREATURE) and ResourceLoader.exists("res://studio/creature_view_real.gd"):
		return load("res://studio/creature_view_real.gd").new(db)
	return Placeholder.new(db)

func _init(_db: RefCounted = null) -> void:
	creature = (load(CREATURE) as GDScript).new()
	creature.name = "Creature"
	add_child(creature)
	_handles = Node3D.new()
	_handles.name = "SpineHandles"
	add_child(_handles)
	_hover_mat = StandardMaterial3D.new()
	_hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_mat.albedo_color = Color(1.0, 0.85, 0.5, 0.2)
	_hover_mat.no_depth_test = true
	_vert_mat = StandardMaterial3D.new()
	_vert_mat.emission_enabled = true
	_vert_mat.emission = Color("4a3c24")
	_vert_mat.roughness = .5
	_vert_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vert_mat.no_depth_test = true
	_vert_mat.render_priority = 15
	_cord_mat = StandardMaterial3D.new()
	_cord_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cord_mat.albedo_color = Color("ffc04a", 0.0)
	_cord_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cord_mat.no_depth_test = true
	_cord_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cord_mat.render_priority = 14
	_vert_mat.vertex_color_use_as_albedo = true
	_vert_mat.albedo_color = Color.WHITE
	_bones.transform_format = MultiMesh.TRANSFORM_3D
	_bones.use_colors = true
	_bones.mesh = Column.spool()
	var bones := MultiMeshInstance3D.new()
	bones.multimesh = _bones
	bones.material_override = _vert_mat
	bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_handles.add_child(bones)
	_cord.material_override = _cord_mat
	_cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_handles.add_child(_cord)
	_ring_mat = _handle_mat(Color("6fe05a"))
	_ring_green = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = .93
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	_ring_green.mesh = tm
	_ring_green.material_override = _ring_mat
	_ring_green.visible = false
	_ring_green.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_green)
	_sel_group = Node3D.new()
	_sel_group.name = "SelectionHandles"
	add_child(_sel_group)
	_build_sel_nodes()

# ------------------------------------------------------------------ interface
func set_genome(doc: Dictionary) -> void:
	var hand := _hand_down()
	if _live and not hand:
		_doc_key = ""                      # the hand let go: the body is built whole, even from the text it already shows
	var key := JSON.stringify(doc)
	if key == _doc_key and not genome.is_empty():
		return
	if hand and _set_live(doc):
		_doc_key = key
		genome_applied.emit()
		return
	var res: Dictionary = creature.load_genome(doc)
	if not res.get("ok", false):
		push_warning("creature view: genome rejected: %s" % [res.get("error", "?")])
		return
	_doc_key = key
	_raw = doc.duplicate(true)
	_live = false
	if not hand:
		_carried = -1
		_turned = -1
	genome = creature.genome
	node_count = genome.nodes.size()
	_tri.clear()
	_place()
	_build_handles()
	_apply_selection()
	_update_sel_nodes()
	_apply_hidden()
	if _playing:
		_start_loco()
	genome_applied.emit()

## ---- the part in the hand (docs/briefs/creator-live-drag.md). While the left button is down a step that changes one part moves that part only;
## the body is built whole when the button comes up. Without a button (keys, wheel, undo, a script) every change builds whole, at once.
var _live := false                    # what is drawn came from live steps: a full build is owed
var _raw := {}                        # the document of the last accepted step
var _carried := -1                    # part whose place is following the hand: nothing is drawn over it
var _turned := -1                     # part the hand is turning, tilting or sizing: only its bead stays

func _hand_down() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func held_part() -> int:
	return _carried if _carried >= 0 else _turned

## The one part that differs between the last step and `doc`: {part, how: "move" | "shape" | "add" | "drop"}, or {}.
func _one_part(doc: Dictionary) -> Dictionary:
	if _raw.is_empty() or doc.size() != _raw.size():
		return {}
	for k in doc:
		if k != "parts" and (not _raw.has(k) or doc[k] != _raw[k]):
			return {}
	var a: Array = _raw["parts"]
	var b: Array = doc["parts"]
	if absi(a.size() - b.size()) > 1:
		return {}
	var at := -1
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			if at >= 0:
				return {}
			at = i
	if a.size() != b.size():
		return {} if at >= 0 else {"part": mini(a.size(), b.size()), "how": "add" if b.size() > a.size() else "drop"}
	if at < 0 or a[at]["type"] != b[at]["type"]:
		return {}
	return {"part": at, "how": "move" if a[at]["t"] != b[at]["t"] or a[at]["ang"] != b[at]["ang"] else "shape"}

## One step of a drag. False = this step needs the full build (which part the hand holds is noted either way).
func _set_live(doc: Dictionary) -> bool:
	var d := _one_part(doc)
	if d.is_empty() or _playing or genome.is_empty():
		return false
	var i: int = d["part"]
	match d["how"]:
		"move", "add":
			_carried = i
		"drop":
			_carried = -1
		"shape":
			if _carried != i:              # the size that follows the girth under a carried part is still carrying
				_turned = i
	var p: Dictionary = (_raw if d["how"] == "drop" else doc)["parts"][i]
	if not creature.live_ok(p):
		return false
	var res: Dictionary = creature.parse_genome(doc, creature.asset_dir)
	if not res["ok"]:
		return false
	_pulses.erase(i)
	if d["how"] == "drop":
		creature.live_drop(i, res["genome"])
	else:
		creature.live_place(i, res["genome"], _tri.get(creature.body_mesh.get_instance_id()))
	_raw = doc.duplicate(true)
	_live = true
	genome = creature.genome
	_apply_selection()
	_update_sel_nodes()
	_apply_hidden()
	return true

## The full build a live drag still owes.
func _settle() -> void:
	if not _live:
		return
	var doc := _raw
	_live = false
	_carried = -1
	_turned = -1
	_raw = {}                              # nothing to compare with: this one is built whole
	_doc_key = ""
	set_genome(doc)

func get_genome() -> Dictionary:
	return genome.duplicate(true)

func attach_part(type: String, t: float, ang: float, params: Dictionary = {}) -> int:
	var d := genome.duplicate(true)
	var p: Dictionary = creature.default_part(type)
	p["t"] = t
	p["ang"] = ang
	for k in params:
		p[k] = params[k]
	d["parts"].append(p)
	set_genome(d)
	return d["parts"].size() - 1

func remove_part(index: int) -> void:
	if index < 0 or index >= genome.parts.size():
		return
	var d := genome.duplicate(true)
	d["parts"].remove_at(index)
	if _selected == index:
		_selected = -1
	set_genome(d)

func update_part(index: int, fields: Dictionary) -> void:
	if index < 0 or index >= genome.parts.size():
		return
	var d := genome.duplicate(true)
	for k in fields:
		d["parts"][index][k] = fields[k]
	set_genome(d)

func spine_node_positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in genome.get("nodes", []):
		out.append(Vector3(0.0, float(n.y), float(n.z)))
	return out

func hit_body(origin: Vector3, dir: Vector3) -> Dictionary:
	if creature.body_mesh == null:
		return {}
	var h := _ray_mesh(creature.body_mesh, origin, dir)
	if h.is_empty():
		return {}
	var p: Vector3 = to_local(h.point)
	var rest: Array = creature.rest
	var best := INF
	var bt := 0.0
	var bpos := Vector3.ZERO
	for i in rest.size() - 1:
		var a: Vector3 = rest[i]
		var ab: Vector3 = rest[i + 1] - a
		var u := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var c := a + ab * u
		var d := p.distance_squared_to(c)
		if d < best:
			best = d
			bt = (i + u) / float(rest.size() - 1)
			bpos = c
	# A skull (mouth v3) searches its whole mount surface, 3 ms: not for a point whose nearest spine is well behind the head (HEAD_T - .14 is
	# where that search begins; half as much again as margin).
	if creature.jaw_bone < 0 or bt > Creature.HEAD_T - .21:
		var weld: Dictionary = creature.weld_pick(h.face, p)
		if not weld.is_empty():
			return weld
	var fr: Dictionary = creature.frames[int(round(bt * (rest.size() - 1)))]
	var v := p - bpos
	return {"t": bt, "ang": atan2(v.dot(fr.s), v.dot(fr.u)), "point": p}

## Mouth v3 (craneo.gd): the snout's skin is appended to the body mesh (vertices from NS * RN on) and the mouth's lining hangs from the
## skeleton; a ray that hits either belongs to the mouth part. -1 when not v3 or no hit.
var _v3_idx_mesh: Mesh = null
var _v3_idx := PackedInt32Array()

func _v3_mouth_hit(origin: Vector3, dir: Vector3) -> float:
	if creature == null or creature.jaw_bone < 0 or creature._weld_part < 0 or creature.body_mesh == null:
		return -1.0
	var best := -1.0
	var h := _ray_mesh(creature.body_mesh, origin, dir)
	if not h.is_empty():
		if _v3_idx_mesh != creature.body_mesh.mesh:
			_v3_idx_mesh = creature.body_mesh.mesh
			_v3_idx = _v3_idx_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var f: int = h.face * 3
		var first := Creature.NS * Creature.RN
		if f + 2 < _v3_idx.size() and (_v3_idx[f] >= first or _v3_idx[f + 1] >= first or _v3_idx[f + 2] >= first):
			best = h.t
	var lining := creature.find_child("MouthLining", true, false)
	if lining is MeshInstance3D:
		var hl := _ray_mesh(lining, origin, dir)
		if not hl.is_empty() and (best < 0.0 or hl.t < best):
			best = hl.t
	return best

func _part_hit(index: int, nodes: Array, origin: Vector3, dir: Vector3) -> float:
	var hit := _hit_nodes(nodes, origin, dir)
	if index == creature._weld_part and creature.jaw_bone >= 0:
		var hm := _v3_mouth_hit(origin, dir)
		if hm >= 0.0 and (hit < 0.0 or hm < hit):
			hit = hm
	return hit

func hit_part(origin: Vector3, dir: Vector3) -> int:
	var best := -1
	var best_t := INF
	for e in creature.parts:
		var hit := _part_hit(e.index, [e.node], origin, dir)
		if hit >= 0.0 and hit < best_t:
			best_t = hit
			best = e.index
	for l in creature.legs:
		var hit := _hit_nodes([l.upper, l.lower, l.foot], origin, dir)
		if hit >= 0.0 and hit < best_t:
			best_t = hit
			best = l.part_index
	return best

const PICK_MIN_PX := 24.0             # ED-2: every part can be picked from a square at least this wide on screen, at any zoom
const PICK_SMALL_PX := 48.0           # parts whose projected box is smaller than this also get the padded area

## ED-2 picking: the part under the pointer for camera `cam` at stage position `pos`.
## Exact = the ray hits the part's mesh; padded = the pointer is inside the part's projected box grown to PICK_MIN_PX (small parts only).
## Order: exact before padded; then nearest to the camera, and within 5 % of that the smallest on screen first (padded areas: nearest centre first).
## Returns {part, exact, t, area} or {}.
func pick_part(cam: Camera3D, pos: Vector2, min_px := PICK_MIN_PX, skip := -1) -> Dictionary:
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	var cands := []
	# A mirrored pair shares one gene, but the gap between the copies is
	# not part of either target. Measure and pad each visible copy separately.
	var entries := []
	for e in creature.parts:
		if e.get("node") != null:
			entries.append([e.index, [e.node]])
	for l in creature.legs:
		entries.append([l.part_index, [l.upper, l.lower, l.foot]])
	for entry in entries:
		var idx: int = entry[0]
		if idx == _hidden_part or idx == skip:
			continue
		var nodes: Array = entry[1]
		var t := _part_hit(idx, nodes, o, d)
		var rect := _screen_box(cam, nodes)
		if rect.size.x < 0.0:
			continue
		var exact := t >= 0.0
		var padded := false
		if not exact and max(rect.size.x, rect.size.y) < PICK_SMALL_PX:
			var c := rect.get_center()
			var half := Vector2(maxf(rect.size.x, min_px), maxf(rect.size.y, min_px)) / 2.0
			padded = absf(pos.x - c.x) <= half.x and absf(pos.y - c.y) <= half.y
		if not exact and not padded:
			continue
		if not exact:
			t = _nodes_distance(cam, nodes)
		cands.append({"part": idx, "exact": exact, "t": t, "area": rect.size.x * rect.size.y, "cd": rect.get_center().distance_to(pos)})
	if cands.is_empty():
		return {}
	cands.sort_custom(func(a, b):
		if a.exact != b.exact:
			return a.exact
		if not a.exact and absf(a.cd - b.cd) > .5:      # two padded areas overlap: the one whose centre is nearer the pointer
			return a.cd < b.cd
		if absf(a.t - b.t) > .05 * maxf(a.t, b.t):
			return a.t < b.t
		return a.area < b.area)
	return cands[0]

func _nodes_distance(cam: Camera3D, nodes: Array) -> float:
	var best := INF
	for n in nodes:
		if n != null:
			best = minf(best, cam.global_position.distance_to((n as Node3D).global_position))
	return best

## Projected screen box of the meshes under `nodes`; size.x < 0 when nothing is in front of the camera.
func _screen_box(cam: Camera3D, nodes: Array) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for n in nodes:
		if n == null:
			continue
		for mi in _meshes_under(n):
			var m: MeshInstance3D = mi
			if m.mesh == null:
				continue
			var bb := m.mesh.get_aabb()
			for k in 8:
				var corner := bb.position + Vector3(bb.size.x * (k & 1), bb.size.y * ((k >> 1) & 1), bb.size.z * ((k >> 2) & 1))
				var w := m.global_transform * corner
				if cam.is_position_behind(w):
					continue
				var sp := cam.unproject_position(w)
				lo = Vector2(minf(lo.x, sp.x), minf(lo.y, sp.y))
				hi = Vector2(maxf(hi.x, sp.x), maxf(hi.y, sp.y))
	if lo.x == INF:
		return Rect2(Vector2.ZERO, Vector2(-1, -1))
	return Rect2(lo, hi - lo)

## Screen-space reach is independent of the tiny physical size of a spool.
func pick_node(cam: Camera3D, pos: Vector2, px := 24.0) -> int:
	var best := -1
	var bd := px * px
	for i in column.points.size():
		var w := to_global(column.points[i])
		if not cam.is_position_behind(w):
			var dd := cam.unproject_position(w).distance_squared_to(pos)
			if dd <= bd:
				bd = dd
				best = i
	return best

func control_for(i: int) -> int:
	return roundi(column.addresses[i]) if i >= 0 and i < column.points.size() else -1

func hit_node(origin: Vector3, dir: Vector3) -> int:
	var pts := spine_node_positions()
	var o := to_global(origin)
	var d := (global_transform.basis * dir).normalized()
	var best := -1
	var best_d := INF
	for i in pts.size():
		var c := to_global(pts[i])
		var oc := o - c
		var b := oc.dot(d)
		var rr := maxf(.2, _vert_radius(i) + .06) if i < genome.nodes.size() else .2
		var disc := b * b - (oc.dot(oc) - rr * rr)
		if disc < 0.0:
			continue
		var s := -b - sqrt(disc)
		if s >= 0.0 and s < best_d:
			best_d = s
			best = i
	return best

func part_anchor(index: int) -> Dictionary:
	if index < 0 or index >= genome.get("parts", []).size():
		return {}
	var p: Dictionary = genome.parts[index]
	var a: Dictionary = creature.anchor(float(p.t), float(p.ang))
	return {"pos": a.p, "normal": a.n, "up": a.u}

func set_selection(index: int) -> void:
	if _live and index == _selected:
		return                             # every step of a drag says it again
	_selected = index
	_sel_time = 0.0
	_apply_selection()
	_update_sel_nodes()

func set_spine_visible(on: bool) -> void:
	_spine_on = on

func set_playing(on: bool) -> void:
	if on == _playing:
		return
	_playing = on
	if on:
		_start_loco()
	else:
		_ctl = null
		_place()
		creature.reset_spine_pose()
		creature.pose_legs_rest()
	_update_sel_nodes()

# ------------------------------------------------------------------ internals
func _place() -> void:
	creature.transform = Transform3D(Basis(), Vector3(0.0, -creature.ground_offset, 0.0))

## Today's size shrunk to the F10 `joints` level (75 / 55 / 40 % of the excess over `floor_size`); today's size without the module.
func _joint_size(today_size: float, floor_size: float) -> float:
	if not ResourceLoader.exists(JOINTS):
		return today_size
	return load(JOINTS).eased(today_size, floor_size)

func _vert_radius(i: int) -> float:
	return .06 + float(genome.nodes[i].r) * .24

func _handle_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 24
	return m

func _build_handles() -> void:
	column.rebuild(genome.nodes, growing_tail)
	var pts := column.points
	if _bones.instance_count != pts.size():
		_bones.instance_count = pts.size()
	_hot = -1
	var width := _joint_size(.68, .39)
	for i in pts.size():
		_bones.set_instance_transform(i, column.transform_at(i, width))
		_bones.set_instance_color(i, Color("f6e5c4"))
	_cord.mesh = spine_tube_mesh()
	_handles.visible = _spine_alpha > .02 and not _playing

func spine_curve() -> PackedVector3Array:
	return Column.path(genome.nodes)

## Tube radius at curve sample j: thin connecting tissue between spools.
func spine_tube_radius(j: int) -> float:
	var N: Array = genome.get("nodes", [])
	var f := float(j) / TUBE_STEPS
	var i := clampi(int(floor(f)), 0, maxi(N.size() - 2, 0))
	var r0 := float(N[i].r)
	var r1 := float(N[mini(i + 1, N.size() - 1)].r)
	return Column.pitch(lerpf(r0, r1, f - i)) * .16

## One continuous tapered tube along `spine_curve()`.
func spine_tube_mesh() -> ArrayMesh:
	var C := column.curve
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in C.size():
		var tan_v := (C[mini(j + 1, C.size() - 1)] - C[maxi(j - 1, 0)]).normalized()
		if tan_v.length() < .5:
			tan_v = Vector3.UP
		var side := Vector3.RIGHT   # the curve lies in the y,z plane, so X is always across it
		var up := side.cross(tan_v).normalized()
		var rad := spine_tube_radius(j)
		for s in TUBE_SIDES:
			var a := TAU * float(s) / TUBE_SIDES
			var nrm := side * cos(a) + up * sin(a)
			verts.append(C[j] + nrm * rad)
			norms.append(nrm)
	for j in C.size() - 1:
		for s in TUBE_SIDES:
			var s2 := (s + 1) % TUBE_SIDES
			var a0 := j * TUBE_SIDES + s
			var a1 := j * TUBE_SIDES + s2
			var b0 := (j + 1) * TUBE_SIDES + s
			var b1 := (j + 1) * TUBE_SIDES + s2
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if verts.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _part_meshes(index: int) -> Array:
	var out := []
	for e in creature.parts:
		if e.index == index:
			out.append_array(_meshes_under(e.node))
	for l in creature.legs:
		if l.part_index == index:
			for n in [l.upper, l.lower, l.foot]:
				out.append_array(_meshes_under(n))
	return out

func _meshes_under(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes_under(c))
	return out

## Only the part under the pointer is tinted. The selected one keeps its own colours (its ring marks it): a yellow wash hid the part just placed.
func _apply_selection() -> void:
	for mi in creature.mesh_instances():
		(mi as MeshInstance3D).material_overlay = null
	if _hover_part >= 0 and _hover_part != _selected and not _covered(_hover_part):
		for mi in _part_meshes(_hover_part):
			(mi as MeshInstance3D).material_overlay = _hover_mat

## Nothing may be drawn over this part: the hand carries it, or it is off the body.
func _covered(i: int) -> bool:
	return i >= 0 and (i == _carried or i == _hidden_part)

func _tri_for(mi: MeshInstance3D) -> TriangleMesh:
	var id := mi.get_instance_id()
	if not _tri.has(id):
		_tri[id] = mi.mesh.generate_triangle_mesh() if mi.mesh != null else null
	return _tri[id]

# Ray in view space against one mesh. Returns {t (distance along dir), point (global)} or {}.
func _ray_mesh(mi: MeshInstance3D, origin: Vector3, dir: Vector3) -> Dictionary:
	var tm := _tri_for(mi)
	if tm == null:
		return {}
	var to_mesh := mi.global_transform.affine_inverse()
	var o := to_global(origin)
	var d := (global_transform.basis * dir).normalized()
	var lo: Vector3 = to_mesh * o
	var ld: Vector3 = (to_mesh.basis * d)
	var scale_len := ld.length()
	if scale_len < 1e-9:
		return {}
	var h: Dictionary = tm.intersect_ray(lo, ld / scale_len)
	if h.is_empty():
		return {}
	var gp: Vector3 = mi.global_transform * h.position
	return {"t": o.distance_to(gp), "point": gp, "face": h.face_index}

func _hit_nodes(nodes: Array, origin: Vector3, dir: Vector3) -> float:
	var best := -1.0
	for n in nodes:
		if n == null:
			continue
		for mi in _meshes_under(n):
			var h := _ray_mesh(mi, origin, dir)
			if not h.is_empty() and (best < 0.0 or h.t < best):
				best = h.t
	return best

# ------------------------------------------------------------------ test mode (locomotion)
func _start_loco() -> void:
	_ctl = null
	for p in LOCO:
		if not ResourceLoader.exists(p):
			return
	var morph = load(LOCO[1])
	_adapter = load(LOCO[2])
	_desc = _adapter.loco_describe(creature, 1.0)
	_ctl = load(LOCO[0]).new(morph.analyse(_desc), func(_x: float, _z: float) -> float: return -creature.ground_offset)
	_time = 0.0
	_loco_step(0.0)
	_ctl.reset(Vector3(PATH_C.x + PATH_R, -creature.ground_offset, 0.0), 0.0)

const PATH_C := Vector2(-7.0, 0.0)
const PATH_R := 7.0

func _loco_step(dt: float) -> void:
	_time += dt
	var speed := clampf(float(_ctl.morph.hip_height) * 1.4, 0.6, 4.0) if _ctl.morph.legs.size() > 0 else 0.8
	if _run:
		speed *= 1.8
	var w := speed / PATH_R
	var a := _time * w
	var pos := Vector3(PATH_C.x + cos(a) * PATH_R, -creature.ground_offset, PATH_C.y + sin(a) * PATH_R)
	var vel := Vector3(-sin(a) * PATH_R * w, 0.0, cos(a) * PATH_R * w)
	_ctl.step(maxf(dt, 1e-4), pos, atan2(vel.x, vel.z), vel)
	_adapter.loco_apply(creature, _ctl.pose, _desc)
	_tick_actions(dt)

## Bite swings the jaw hooks, sing pulses the sacs (hooks from creature.animation_hooks()).
func _tick_actions(dt: float) -> void:
	for k in _actions.keys():
		_actions[k] -= dt
		if _actions[k] <= 0.0:
			_actions.erase(k)
	var bite: float = sin(clampf(float(_actions.get("bite", 0.0)) / 1.2, 0.0, 1.0) * PI) * .6
	var sing: float = sin(clampf(float(_actions.get("sing", 0.0)) / 1.2, 0.0, 1.0) * PI)
	for e in creature.animation_hooks():
		for hk in e.hooks:
			var node = e.hooks[hk] if e.hooks is Dictionary else null
			if node is Node3D:
				if hk == "jaw":
					(node as Node3D).rotation.x = bite
				elif hk == "sacs":
					(node as Node3D).scale = Vector3.ONE * (1.0 + .35 * sing)

func action_active(a: String) -> bool:
	return _actions.has(a)

func _process(dt: float) -> void:
	if not _hand_down():
		if _live:
			_settle()
		elif _carried >= 0 or _turned >= 0:   # a leg or a mouth was in the hand: already whole, its marks come back
			_carried = -1
			_turned = -1
			_apply_selection()
			_update_sel_nodes()
	if _playing and _ctl != null:
		_loco_step(minf(dt, 0.1))
	_tick_spine(dt)
	_tick_handles(dt)
	_tick_alive(dt)
	_tick_selection(dt)
	_tick_pulses(dt)

# ------------------------------------------------------------------ spine overlay (fade, hover)
func set_hover_node(i: int) -> void:
	_hover_node = i

func set_active_node(i: int) -> void:
	_active_node = i
	if i < 0 and _hand_down():
		_settle()                          # the same for a turn or a tilt

func _tick_spine(dt: float) -> void:
	var want := 1.0 if (_spine_on and not _playing) or _active_node >= 0 else 0.0
	if want > 0 and _spine_alpha == 0 and _carried < 0:
		handle_shown.emit("vertebra_sphere", HANDLE_FADE * 1000.0)
	_spine_alpha = move_toward(_spine_alpha, want, dt / HANDLE_FADE)
	if _carried >= 0:                      # the chain (and the studio's arrows, which follow this) is drawn through the body, over the part
		_spine_alpha = 0.0
	var alpha := 1.0 - pow(1.0 - _spine_alpha, 2)
	_vert_mat.albedo_color.a = alpha * .97
	_cord_mat.albedo_color.a = alpha * .85
	_handles.visible = alpha > .02 and not _playing
	var hot := _active_node if _active_node >= 0 else _hover_node
	if hot != _hot:
		if _hot >= 0 and _hot < _bones.instance_count:
			_bones.set_instance_color(_hot, Color("f6e5c4"))
		if hot >= 0 and hot < _bones.instance_count:
			_bones.set_instance_color(hot, Color("ffac12"))
		_hot = hot

func _tick_handles(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var rp := _hover_part if _hover_part >= 0 else _selected
	if _carried >= 0 or _turned >= 0 or _covered(rp):
		rp = -1
		_ring_alpha = 0.0                  # gone at once: a fading ring would stay behind the part
	var want_ring := 1.0 if (rp >= 0 and rp < genome.get("parts", []).size() and not _playing) else 0.0
	if want_ring > 0.0 and _ring_alpha <= .01:
		handle_shown.emit("part_ring", HANDLE_FADE * 1000.0)
	_ring_alpha = move_toward(_ring_alpha, want_ring, dt / HANDLE_FADE)
	_ring_mat.albedo_color.a = _ring_alpha * .95
	if want_ring > 0.0:
		_ring_part = rp
	_ring_green.visible = _ring_alpha > .01 and _ring_part >= 0 and _ring_part < genome.get("parts", []).size()
	if _ring_green.visible and cam != null:
		var ax := surface_axes(_ring_part, _near_side(_ring_part, cam))
		if ax.is_empty():
			_ring_green.visible = false
		else:
			var p: Dictionary = genome.parts[_ring_part]
			var rad: float = float(p.get("w", .2)) * 2.6 if _is_leg(p.type) else .42 * float(p.get("size", 1.0))
			var pos: Vector3 = ax.p + ax.n * .03
			var toc: Vector3 = (cam.global_position - to_global(pos)).normalized()
			var b := Basis.looking_at(-toc, Vector3.UP)   # torus lies in XZ: rotate so its axis faces the camera
			b = b * Basis(Vector3.RIGHT, PI / 2)
			_ring_green.transform = Transform3D(b.scaled(Vector3.ONE * rad), pos)

## The side of a pair that faces the camera (1 or -1): the far one would be drawn through the body.
func _near_side(i: int, cam: Camera3D) -> int:
	var p: Dictionary = genome.parts[i]
	if int(p.get("single", 0)) != 0 and not _is_leg(p.type):
		return int(p.single)
	var one: Vector3 = to_global(creature.anchor(float(p.t), float(p.ang)).p)
	var two: Vector3 = to_global(creature.anchor(float(p.t), -float(p.ang)).p)
	return 1 if cam.global_position.distance_squared_to(one) <= cam.global_position.distance_squared_to(two) else -1

## The head turns to the part that was just placed (after a short reaction delay) and the creature flexes once.
func look_at_part(i: int) -> void:
	_look_part = i
	_look_wait = LOOK_DELAY

## Idle breathing, head turn and one-shot pose. Visual only (bone poses on the editor skeleton); the sim never sees it.
func _tick_alive(dt: float) -> void:
	if creature == null or _playing:
		_yaw = 0.0
		return
	_alive_t += dt
	var br := sin(TAU * _alive_t / BREATH_PERIOD)
	creature.scale = Vector3(1.0 + .004 * br, 1.0 + .009 * br, 1.0 + .004 * br)
	if _look_wait >= 0.0:
		_look_wait -= dt
		if _look_wait < 0.0:
			_look_hold = LOOK_HOLD
			var goal := _look_goal()
			_yaw_goal = goal
			head_target_changed.emit(_look_part)
			if _alive_t - _last_pose >= POSE_GAP:
				_pose_t = 0.0
				_last_pose = _alive_t
	elif _look_hold > 0.0:
		_look_hold -= dt
		if _look_hold <= 0.0:
			_yaw_goal = 0.0
	_yaw = lerpf(_yaw, _yaw_goal, 1.0 - exp(-dt / .09))
	var pitch := 0.0
	if _pose_t >= 0.0:
		_pose_t += dt
		if _pose_t >= POSE_LEN:
			_pose_t = -1.0
		else:
			pitch = -.28 * sin(PI * _pose_t / POSE_LEN)
	var sk: Skeleton3D = creature.get("skeleton")
	var hb: int = int(creature.get("head_bone")) if creature.get("head_bone") != null else -1
	var neck = creature.get("neck_bones")
	if sk == null or hb < 0 or hb >= sk.get_bone_count() or neck == null:
		return
	var chain: Array = []
	for b in neck:
		chain.append(int(b))
	chain.append(hb)
	var share := 1.0 / float(chain.size())
	for b in chain:
		if b < 0 or b >= sk.get_bone_count():
			continue
		var rest := sk.get_bone_rest(b)
		var q := Basis(Vector3.UP, _yaw * share) * Basis(Vector3.RIGHT, pitch * share)
		sk.set_bone_pose(b, Transform3D(rest.basis * q, rest.origin))

## Yaw (clamped) from the head's rest direction to the part, in the head bone's own frame.
func _look_goal() -> float:
	var sk: Skeleton3D = creature.get("skeleton")
	var hb: int = int(creature.get("head_bone")) if creature.get("head_bone") != null else -1
	if sk == null or hb < 0 or _look_part < 0 or _look_part >= genome.get("parts", []).size():
		return 0.0
	var ax := surface_axes(_look_part)
	if ax.is_empty():
		return 0.0
	var gr := sk.get_bone_global_rest(hb)
	var dir: Vector3 = gr.basis.inverse() * ((ax.p as Vector3) - gr.origin)
	return clampf(atan2(dir.x, dir.z), -YAW_MAX, YAW_MAX)

## Probe for the scorecard.
func sphere_count() -> int:
	return _bones.instance_count if _spine_alpha > .5 else 0

func ring_visible() -> bool:
	return _ring_green.visible and _ring_alpha > .5

func spine_alpha() -> float:
	return _spine_alpha

func hovered_node() -> int:
	return _hover_node

# ------------------------------------------------------------------ hover highlight, drag helpers
func set_hover_part(i: int) -> void:
	if i == _hover_part:
		return
	_hover_part = i
	_apply_selection()

## Hide (true) or show a part while it is dragged off the body.
func hide_part(i: int, hidden: bool) -> void:
	var was := _hidden_part
	_hidden_part = i if hidden else -1
	if i < 0 and _hand_down():
		_settle()                          # Esc in the middle of a drag: the hand is empty although the button is down
	_apply_hidden()
	if was != _hidden_part:
		_apply_selection()
		_update_sel_nodes()

func _apply_hidden() -> void:
	for e in creature.parts:
		if e.get("node") != null:
			e.node.visible = e.index != _hidden_part
	for l in creature.legs:
		for n in [l.upper, l.lower, l.foot]:
			n.visible = l.part_index != _hidden_part

func is_part_hidden(i: int) -> bool:
	return _hidden_part == i

## Drop animation: the part pops (scale overshoot) for a moment.
func pulse_part(i: int) -> void:
	if not _hand_down():
		_settle()                          # let go where it was taken: no new document came, and the pop belongs to the whole body
	_pulses[i] = .45

func _tick_pulses(dt: float) -> void:
	for i in _pulses.keys():
		_pulses[i] -= dt
		var k: float = clampf(_pulses[i] / .45, 0.0, 1.0)
		var sc := 1.0 + .28 * sin(k * PI) * k
		for e in creature.parts:
			if e.index == i:
				if not e.node.has_meta("rest_scale"):          # its own size: many parts are fitted by scaling the node, and ONE made them jump a third bigger after a drop
					e.node.set_meta("rest_scale", (e.node as Node3D).scale)
				(e.node as Node3D).scale = e.node.get_meta("rest_scale") * sc
		if _pulses[i] <= 0.0:
			_pulses.erase(i)
			for e in creature.parts:
				if e.index == i:
					(e.node as Node3D).scale = e.node.get_meta("rest_scale", (e.node as Node3D).scale)

func pulsing(i: int) -> bool:
	return _pulses.has(i)

# ------------------------------------------------------------------ selection rings, rotation bead, leg handles
func _build_sel_nodes() -> void:
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color("ffc04a", .95)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.no_depth_test = true
	rm.render_priority = 20
	for k in 2:
		var tm := TorusMesh.new()
		tm.inner_radius = .965
		tm.outer_radius = 1.035
		tm.rings = 40
		tm.ring_segments = 8
		var r := MeshInstance3D.new()
		r.mesh = tm
		r.material_override = rm
		r.visible = false
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sel_group.add_child(r)
		_rings.append(r)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color("9fd45c")
	bm.no_depth_test = true
	bm.render_priority = 22
	var sm := SphereMesh.new()
	sm.radius = .1
	sm.height = .2
	_rot_bead = MeshInstance3D.new()
	_rot_bead.mesh = sm
	_rot_bead.material_override = bm
	_rot_bead.visible = false
	_rot_bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sel_group.add_child(_rot_bead)
	_leg_group = Node3D.new()
	_sel_group.add_child(_leg_group)

func _is_leg(type: String) -> bool:
	return creature.maker != null and creature.maker.is_leg(type)

## Surface frame at a part's anchor (same maths as rig.js orient()): {p, n, x, y}.
func surface_axes(index: int, side := 1) -> Dictionary:
	if index < 0 or index >= genome.get("parts", []).size():
		return {}
	var p: Dictionary = genome.parts[index]
	var A: Dictionary = creature.anchor(float(p.t), side * float(p.ang))
	var n: Vector3 = A.n
	var u: Vector3 = A.u
	var b: Vector3 = u - n * n.dot(u) + A.t * n.dot(u)
	b -= n * b.dot(n)
	if b.length_squared() < 1e-4:
		b = A.t
	b = b.normalized()
	return {"p": A.p, "n": n, "x": b.cross(n), "y": b}

func _update_sel_nodes() -> void:
	for r in _rings:
		(r as Node3D).visible = false
	_rot_bead.visible = false
	for c in _leg_group.get_children():
		c.queue_free()
	if _playing or _carried >= 0:
		return
	var hl := handle_leg()
	if hl >= 0:
		_build_leg_handles(hl)
	if _selected < 0 or _selected >= genome.get("parts", []).size() or _covered(_selected):
		return
	if _turned == _selected:               # only the bead the hand is on
		if not _is_leg(genome.parts[_selected].type):
			_rot_bead.visible = true
			_rot_bead.position = rot_handle_pos(_selected)
		return
	var p: Dictionary = genome.parts[_selected]
	var leg := _is_leg(p.type)
	for i in 2:
		var sg := 1 if i == 0 else -1
		var r: MeshInstance3D = _rings[i]          # shown by _tick_rings
		var ax := surface_axes(_selected, sg)
		var sc: float = float(p.get("w", .2)) * 2.4 if leg else .32 * float(p.get("size", 1.0))
		var yv: Vector3 = ax.n
		var q := Quaternion(Vector3.UP, yv) if yv.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
		r.transform = Transform3D(Basis(q).scaled(Vector3.ONE * sc), ax.p + ax.n * .03)
	if not leg:
		_rot_bead.visible = true
		_rot_bead.position = rot_handle_pos(_selected)

## One ring at most on a part: the gold one marks the selected part only while the green one is on another, and only on the side that is seen.
func _tick_rings() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var on: bool = cam != null and not _playing and _selected >= 0 and _selected < genome.get("parts", []).size() and _hover_part >= 0 \
		and _hover_part != _selected and held_part() < 0 and not _covered(_selected)
	var near := _near_side(_selected, cam) if on else 0
	for i in 2:
		(_rings[i] as Node3D).visible = near == (1 if i == 0 else -1)

## Scale that draws a ball of .1 m as `px` pixels in radius where it stands, at any zoom and on any body.
func _px_scale(ball: Node3D, px: float) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 1.0
	var depth := maxf(-(cam.global_transform.affine_inverse() * ball.global_position).z, .01)
	return px * 2.0 * depth * tan(deg_to_rad(cam.fov) / 2.0) / maxf(get_viewport().get_visible_rect().size.y, 1.0) / .1

func _tick_joints() -> void:
	for n in _leg_group.get_children():
		if n is MeshInstance3D and n.mesh is SphereMesh:
			n.scale = Vector3.ONE * _px_scale(n, JOINT_PX)

func _tick_selection(dt: float) -> void:
	_tick_rings()
	_tick_joints()
	_sel_time += dt
	if _rot_bead.visible:
		# As wide on screen at any zoom (docs/briefs/creator-flow.md C3), inside the 14 px that answer. It was a fixed 0.1 m: a ball over the whole part on a small body.
		var s := (1.4 if _bead_hot else 1.0) * _px_scale(_rot_bead, BEAD_PX)
		_rot_bead.scale = _rot_bead.scale.lerp(Vector3.ONE * s, 1.0 - pow(.001, dt))

func set_bead_hot(on: bool) -> void:
	_bead_hot = on

## View-space position of the green rotation bead for part `index` ({} part => Vector3.ZERO).
func rot_handle_pos(index: int) -> Vector3:
	var ax := surface_axes(index)
	if ax.is_empty():
		return Vector3.ZERO
	var p: Dictionary = genome.parts[index]
	var rr := .32 * float(p.get("size", 1.0))
	var a := float(p.get("rot", 0.0))
	return ax.p + ax.x * (-sin(a) * rr) + ax.y * (cos(a) * rr) + ax.n * .03

## New `rot` for a ray dragged on the part's surface plane (NAN when the ray misses it).
func rot_from_ray(index: int, origin: Vector3, dir: Vector3) -> float:
	var ax := surface_axes(index)
	if ax.is_empty():
		return NAN
	var pl := Plane(ax.n, (ax.p as Vector3).dot(ax.n))
	var hit = pl.intersects_ray(origin, dir)
	if hit == null:
		return NAN
	var w: Vector3 = hit - ax.p
	return atan2(-w.dot(ax.x), w.dot(ax.y))

func _joint_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 17
	return m

## Knee and foot handles of the selected leg, both sides: [{joint: "k"|"f", side, pos, hip}].
var fixed_legs := false                # the alpha's nest: knee and foot follow the leg's length, there is no joint to pull (A261.1)
func leg_handles(index: int) -> Array:
	var out := []
	if fixed_legs or index < 0 or index >= genome.get("parts", []).size() or not genome.parts[index].has("f"):
		return out                         # a fitted leg (sprinter, sucker, spring, hoof, gecko) takes its pose from the body: nothing to pull
	for l in creature.legs:
		if l.part_index != index:
			continue
		var hip: Vector3 = creature.anchor(float(genome.parts[index].t), l.side * float(genome.parts[index].ang)).p
		out.append({"joint": "k", "side": l.side, "pos": hip + l.rest_knee, "hip": hip})
		out.append({"joint": "f", "side": l.side, "pos": hip + l.rest_foot, "hip": hip})
	return out

## Where the foot of a leg stands, on the side the ring of actuators opens on. Every kind of leg has one, with joints to pull or without.
func leg_foot(index: int) -> Vector3:
	for l in creature.legs:
		if l.part_index == index and l.side == 1:
			return creature.anchor(float(genome.parts[index].t), float(genome.parts[index].ang)).p + l.rest_foot
	return part_anchor(index).get("pos", Vector3.ZERO)

## Joint handles belong to the hovered leg, else to the selected leg: any limb can be grabbed without selecting it.
func set_hover_leg(i: int) -> void:
	if i == _hover_leg:
		return
	_hover_leg = i
	_update_sel_nodes()

func handle_leg() -> int:
	if _hover_leg >= 0 and _hover_leg < genome.get("parts", []).size():
		return _hover_leg
	if _selected >= 0 and _selected < genome.get("parts", []).size() and _is_leg(genome.parts[_selected].type):
		return _selected
	return -1

func _build_leg_handles(index: int) -> void:
	var m := _joint_mat(Color("6fd3ff", .95))
	var hs := leg_handles(index)
	var by_side := {}
	for h in hs:
		var sm := SphereMesh.new()
		sm.radius = .1                      # sized on screen by _tick_joints (owner 456212 "joints are too big")
		sm.height = .2
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = m
		mi.position = h.pos
		mi.name = "Joint_%s_%d" % [h.joint, h.side]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leg_group.add_child(mi)
		mi.scale = Vector3.ONE * _px_scale(mi, JOINT_PX)
		by_side[h.side] = by_side.get(h.side, [h.hip])
		by_side[h.side].append(h.pos)
	for side in by_side:
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for pt in by_side[side]:
			im.surface_add_vertex(pt)
		im.surface_end()
		var lm := _joint_mat(Color("6fd3ff", .75))
		var line := MeshInstance3D.new()
		line.mesh = im
		line.material_override = lm
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leg_group.add_child(line)

## Ray drag of a leg joint. Returns {} or {key: "k"|"f", value: [x, y, z]} to store in the part (web joint drag rules).
func leg_drag(index: int, joint: String, side: int, origin: Vector3, dir: Vector3, cam_forward: Vector3) -> Dictionary:
	var hs := leg_handles(index)
	for h in hs:
		if h.joint != joint or h.side != side:
			continue
		var p: Dictionary = genome.parts[index]
		var wp = null
		if joint == "f":
			var plane_y: float = -creature.ground_offset + float(p.get("w", .2)) * .6
			if dir.y < -1e-3:
				wp = Plane(Vector3.UP, plane_y).intersects_ray(origin, dir)
		else:
			wp = Plane(cam_forward, (h.pos as Vector3).dot(cam_forward)).intersects_ray(origin, dir)
		if wp == null:
			return {}
		var r: Vector3 = wp - h.hip
		var v := [r.x * side, r.y, r.z]
		if joint == "k":
			if Vector3(v[0], v[1], v[2]).length() > .15:
				return {"key": "k", "value": v}
		elif Vector2(v[0], v[2]).length() < 6.0:
			return {"key": "f", "value": [v[0], float(p.f[1]), v[2]]}
		return {}
	return {}

# ------------------------------------------------------------------ misc for the shell
func floor_y() -> float:
	return -creature.ground_offset

## Creature body position in view space (it walks along the path in Test mode).
func body_position() -> Vector3:
	if _playing and _ctl != null:
		return creature.position + Vector3(0, creature.ground_offset, 0)
	return Vector3.ZERO

func is_playing() -> bool:
	return _playing

func stats() -> Dictionary:
	return creature.stats

## Test mode actions: bite (jaw), sing (puffing sacs) timers, run toggle.
func trigger(action: String) -> void:
	_actions[action] = 1.2

func set_run(on: bool) -> void:
	_run = on

## View-space surface point at (t, ang): where a part would be placed (also used by tests and evidence).
func part_anchor_at(t: float, ang: float) -> Vector3:
	return creature.anchor(t, ang).p
