extends SceneTree
## P1 EXTENDED (mouth rebuild, stage 0): dumps, for Merodeador's cat mouth (v2 = the patched skull mouth, v3 = craneo.gd; chosen by the MOUTH_V3 env var),
## the teeth and EVERY skin triangle of the head in world space at N jaw openings from closed to FULL gape (jaw parameter 0 .. 1.0; ActionRig maps
## it to the look's gape: 1.0 is the largest opening any action can ask for), for tools/eval/eval_pierce3.py.
## What the old rule (pierce_dump.gd) missed and this one adds: the BODY's own head triangles (the mesh the old cap, the welded strip and in v3 the
## whole face live in, skinned on the CPU with the jaw bone's pose), and a tooth crossing its OWN jaw's skin outside its root seat.
## Every opening is measured in three neck poses (alpha-art A1): the rest pose, and the head aiming down and to the side, with the joints in front of
## the head bone bent to the action layer's own limit. In the rest pose every bone agrees; Garfio's canine only came through its lip once the
## animal moved, because the teeth rode the snout-tip bone and the lips the head bone.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/pierce_dump3.gd -- OUT.json [samples]
const Ex := preload("res://creature/exemplars.gd")
const ActionRig := preload("res://actions/action_rig.gd")

func _initialize() -> void:
	_run.call_deferred()

const BodyMap := preload("res://actions/action_body_map.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const POSES := {"rest": Vector2.ZERO, "aim_down": Vector2(1, 0), "aim_side": Vector2(0, 1)}   # share of the joint limit: pitch, yaw

## Bends the spine joints in front of the head bone as a head aim does (the action layer spreads it over the whole head chain).
func _bend_tip(c: Creature, pose: String) -> void:
	if not c.has_meta("aim_lim"):
		var d := Adapter.loco_describe(c, 1.0)
		var m = BodyMap.from_rig(c, d, Morph.analyse(d))
		var lim := {}
		for i in m.head_chain.size():
			lim[int(m.head_chain[i])] = 1.15 * float(m.head_limit[i])
		c.set_meta("aim_lim", lim)
	var by: Vector2 = POSES[pose]
	var lims: Dictionary = c.get_meta("aim_lim")
	for b in lims:
		if b > c.head_bone and b != c.jaw_bone:
			var q := c.skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
			c.skeleton.set_bone_pose_rotation(b, q * Quaternion(Vector3.UP, by.y * float(lims[b])) * Quaternion(Vector3.RIGHT, by.x * float(lims[b])))
	for att in c.skeleton.find_children("*", "BoneAttachment3D", false, false):      # without a drawn frame the attachments do not follow by themselves
		att.transform = c.skeleton.get_bone_global_pose(att.bone_idx)

func _tri(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3) -> Array:
	var out := []
	for p in [a, b, c]:
		var w: Vector3 = xf * p
		out.append([snappedf(w.x, .00001), snappedf(w.y, .00001), snappedf(w.z, .00001)])
	return out

## The body mesh's triangles of the head region (rings >= from_ring) with the skeleton's CURRENT pose applied (linear blend skinning on the CPU).
func body_head_tris(c: Creature, from_ring: int) -> Array:
	var mesh: ArrayMesh = c.body_mesh.mesh
	var arr: Array = mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var sk := c.skeleton
	var skin := c.body_mesh.skin
	var mats := []
	for b in sk.get_bone_count():
		mats.append(Transform3D.IDENTITY)
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		mats[bi] = sk.get_bone_global_pose(bi) * skin.get_bind_pose(i)
	var xf := c.body_mesh.global_transform
	var first := from_ring * Creature.RN
	var skinned := {}
	var out := []
	for q in range(0, idx.size(), 3):
		var a := idx[q]
		var b := idx[q + 1]
		var d := idx[q + 2]
		if a < first and b < first and d < first:
			continue
		var tri := []
		for v in [a, b, d]:
			var p := Vector3.ZERO
			for s in 4:
				var wgt := wts[v * 4 + s]
				if wgt > 0.0:
					p += (mats[bones[v * 4 + s]] as Transform3D) * pos[v] * wgt
			tri.append(xf * p)
		out.append(_tri(Transform3D.IDENTITY, tri[0], tri[1], tri[2]))
	return out

func _mesh_tris(mi: MeshInstance3D, out: Array, tooth_seat := -1.0, tag := 0) -> void:
	var geo: CreatureGeo = mi.get_meta("geo")
	var xf := mi.global_transform
	var inv := xf.affine_inverse()
	for k in range(0, geo.idx.size(), 3):
		var t := _tri(xf, geo.pos[geo.idx[k]], geo.pos[geo.idx[k + 1]], geo.pos[geo.idx[k + 2]])
		# crown flag: the triangle's centroid is farther from the root than the seat (local +Y of the tooth mesh); tag = which tooth
		var cy := (geo.pos[geo.idx[k]].y + geo.pos[geo.idx[k + 1]].y + geo.pos[geo.idx[k + 2]].y) / 3.0
		t.append(1 if (tooth_seat < 0.0 or cy > tooth_seat) else 0)
		t.append(tag)
		out.append(t)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := 12 if args.size() < 2 else int(args[1])
	var mode := "v3" if OS.get_environment("MOUTH_V3") == "1" else "v2"
	Ex.NEW_MOUTH = true
	var gid := OS.get_environment("V3_ID") if OS.get_environment("V3_ID") != "" else "merodeador"
	if OS.get_environment("V3_LOOK") != "":
		preload("res://creature/fauces.gd").look_override = OS.get_environment("V3_LOOK")
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % gid))
	var items := []
	for tier in ["high", "low"]:
		root.get_node("Game").settings.quality = tier
		var animal := Creature.new()
		root.add_child(animal)
		animal.load_genome(g)
		animal.pose_legs_rest()
		var node: Node3D = null
		for p in animal.parts:
			if (p.type == "fauces" or (p.node as Node3D).has_meta("v3")) and int(p.side) == 1:
				node = p.node
				break
		var jaw: Node3D = node.get_meta("jaw")
		var from_ring := Creature.NC + Creature.NSP - 1 - 9
		var by_pose := {}
		for pose in POSES:
			var samples := []
			for i in n:
				var v := 1.0 * float(i) / float(n - 1)
				ActionRig.apply_parts(animal, {"parts": {"jaw": v, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
				_bend_tip(animal, pose)
				var teeth_up := []
				var teeth_lo := []
				var skin_up := []     # v2: rigid skins of the upper jaw part (maxilla skin, nose pad); the body strip is in `body`
				var skin_lo := []
				for mi in node.find_children("*", "MeshInstance3D", true, false):
					var nm := str(mi.name)
					var lower := jaw.is_ancestor_of(mi)
					if mi.has_meta("teeth"):
						# mouth v3: all teeth of a jaw in one mesh; each tooth's triangle range, root and axis are in the "teeth" meta
						var gg3: CreatureGeo = mi.get_meta("geo")
						var xf3: Transform3D = mi.global_transform
						for t in mi.get_meta("teeth"):
							for q in range(int(t.t0), int(t.t1)):
								var a3 := gg3.pos[gg3.idx[q * 3]]
								var b3 := gg3.pos[gg3.idx[q * 3 + 1]]
								var c3 := gg3.pos[gg3.idx[q * 3 + 2]]
								var tri3 := _tri(xf3, a3, b3, c3)
								var cen3 := (a3 + b3 + c3) / 3.0
								tri3.append(1 if (cen3 - (t.root as Vector3)).dot(t.axis as Vector3) > .004 else 0)
								tri3.append(int(t.id))
								(teeth_lo if lower else teeth_up).append(tri3)
					elif nm.begins_with("Tooth"):
						var seat := -1.0
						if mode == "v2":
							var gg: CreatureGeo = mi.get_meta("geo")
							var unit := (gg.aabb().size.y - float(mi.get_meta("visible_h"))) / .06   # the mouth unit r: place_tooth stores visible_h = height - TOOTH_SINK * r
							seat = (Fauces_sink() + .03) * unit
						_mesh_tris(mi, teeth_lo if lower else teeth_up, seat, int(nm.trim_prefix("Tooth")))
					elif nm.begins_with("MandibleSkin") or nm.begins_with("MaxillaSkin") or nm.begins_with("NosePad") or nm.begins_with("Lip"):
						_mesh_tris(mi, skin_lo if lower else skin_up)
				samples.append({"jaw": v, "angle": snappedf(jaw.rotation.x, .0001), "teeth_up": teeth_up, "teeth_lo": teeth_lo, "skin_up": skin_up, "skin_lo": skin_lo, "body": body_head_tris(animal, from_ring)})
			by_pose[pose] = samples
		var lastr := Creature.NC + Creature.NSP - 1
		var fr: Dictionary = animal.frames[lastr]
		var xfw := animal.body_mesh.global_transform
		var ow: Vector3 = xfw * (animal.rest[lastr] as Vector3)
		var fw := {"o": [ow.x, ow.y, ow.z]}
		for k in ["s", "u", "t"]:
			var a: Vector3 = xfw.basis * (fr[k] as Vector3)
			fw[k] = [a.x, a.y, a.z]
		for pose in POSES:
			items.append({"mode": mode, "tier": tier, "pose": pose, "frame": fw, "samples": by_pose[pose]})
		animal.free()
		await process_frame
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	quit()

func Fauces_sink() -> float:
	return .06
