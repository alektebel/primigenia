extends SceneTree
## Balance probe (SP-1b, decision A254.3): centre of mass from the posed skin volume and the support points of the planted feet.
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/collide/balance_probe.gd -- <job.json>
## job.json: {out, bodies: [spec...] (same specs as collide_probe.gd), motions: ["static","walk","run"], neck_density: float}
## Every closed mesh (body tube, legs, closed parts) is integrated by the divergence theorem at density 1; open meshes (fans, feathers, tubes)
## have no volume and are skipped (their share is nil). `neck_density` scales the mass of the body tube ahead of spine t .68 (neck and head),
## for the lighter-neck sensitivity run. Parts overlap the body a little, which is counted twice (small, same for before and after).
## Run by tools/eval/eval_balance.py.

const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Motions := preload("res://devtools/collide/collide_motions.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
const Fauces := preload("res://creature/fauces.gd")
const CONTACT_M := 0.03     ## a sole vertex within 3 cm of that foot's lowest point touches the ground (starting value)

var job: Dictionary
var raw: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	raw = H.load_raw()
	var out: Array = []
	for spec in job.bodies:
		out.append(await _body(str(spec)))
	var f := FileAccess.open(str(job.out), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()

## Adds the volume and first moment of one CLOSED triangle soup (times `k`) to acc = [V, moment].
static func _integrate(faces: PackedVector3Array, xf: Transform3D, _sign: float, acc: Array, k := 1.0) -> void:
	var o := xf * Vector3.ZERO
	var v := 0.0
	var m := Vector3.ZERO
	for t in faces.size() / 3:
		var a := xf * faces[t * 3] - o
		var b := xf * faces[t * 3 + 1] - o
		var c := xf * faces[t * 3 + 2] - o
		var dv := a.dot(b.cross(c)) / 6.0
		v += dv
		m += (a + b + c) * 0.25 * dv
	# orientation: the mesh is one closed shell, so its total volume must be positive
	var s := 1.0 if v >= 0.0 else -1.0
	v *= s
	m *= s
	acc[0] += v * k
	acc[1] += (m + o * v) * k

## The body tube's triangles ahead of spine t .68 (neck and head), closed by a fan over their open edges: rest-pose triangle list.
static func _neck_tris(chk) -> PackedInt32Array:
	var uv2: PackedVector2Array = chk.c.body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var out := PackedInt32Array()
	for t in chk.b_idx.size() / 3:
		if uv2[chk.b_idx[t * 3]].y >= 0.68:
			for e in 3:
				out.append(chk.b_idx[t * 3 + e])
	return out

static func _capped(chk, tris: PackedInt32Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var edges := {}
	for t in tris.size() / 3:
		for e in 3:
			var a := tris[t * 3 + e]
			var b := tris[t * 3 + (e + 1) % 3]
			faces.append(chk.b_pos[a])
			if edges.has(Vector2i(b, a)):
				edges.erase(Vector2i(b, a))
			else:
				edges[Vector2i(a, b)] = true
	var mid := Vector3.ZERO
	for k: Vector2i in edges:
		mid += chk.b_pos[k.x]
	mid /= maxi(edges.size(), 1)
	for k: Vector2i in edges:
		faces.append_array([chk.b_pos[k.y], chk.b_pos[k.x], mid])
	return faces

func _body(spec: String) -> Dictionary:
	var bg: Dictionary = {"genome": JSON.parse_string(FileAccess.get_file_as_string(spec.substr(5)))} if spec.begins_with("file:") else Probe.body_genome(spec)
	if bg.is_empty() or bg.genome == null:
		return {"body": spec, "error": "no genome"}
	var h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(root, spec, raw)
	Fauces.look_override = ""
	var c: Creature = h.c
	c.pose_legs_rest()
	var chk := Check.new()
	chk.build(c)
	var leg_len := 0.0
	for l in c.legs:
		leg_len += l.total_length()
	leg_len = leg_len / c.legs.size() if not c.legs.is_empty() else chk.L * 0.5
	var nd := float(job.get("neck_density", 1.0))
	var neck := _neck_tris(chk) if nd != 1.0 and chk.body_ok else PackedInt32Array()
	var res := {"body": spec, "name": str(c.genome.get("name", spec)), "legs": c.legs.size(), "leg_len": leg_len, "plan": c.plan_kind, "motions": {}}
	var mot := Motions.new(h)
	for m in job.motions:
		var samples: Array = []
		var cb := func(i: int, _t: float, inf: Dictionary) -> bool:
			chk.update()
			samples.append(_sample(chk, inf, str(m), neck, nd))
			return i + 1 < 120 and not (str(m) == "static")
		await mot.play(str(m), cb)
		res.motions[m] = samples
	c.queue_free()
	return res

func _sample(chk, inf: Dictionary, motion: String, neck: PackedInt32Array, nd: float) -> Dictionary:
	var acc := [0.0, Vector3.ZERO]
	if chk.body_ok:
		_integrate(chk.b_faces, Transform3D.IDENTITY, chk.b_fsign, acc)
	if not neck.is_empty():
		_integrate(_capped(chk, neck), Transform3D.IDENTITY, 1.0, acc, nd - 1.0)
	for cp in chk.comps:
		if cp.closed and chk.units[cp.unit].kind != "leg_hip":
			_integrate(cp.faces, cp.w, cp.fsign, acc)
	var com: Vector3 = acc[1] / maxf(acc[0], 1e-9)
	var planted: Array = inf.planted
	if motion == "static":
		planted = range(chk.c.legs.size())
	var pts: Array = []
	for u in chk.units:
		if u.kind != "leg_foot" or not (u.leg_id in planted):
			continue
		var all := PackedVector3Array()
		for cp in u.comps:
			for v in cp.verts:
				all.append(cp.w * v)
		var lo := INF
		for p in all:
			lo = minf(lo, p.y)
		for p in all:
			if p.y <= lo + CONTACT_M:
				pts.append([p.x, p.z])
	if chk.c.legs.is_empty():    # legless: whatever touches the ground holds it up
		var all2 := PackedVector3Array()
		if chk.body_ok:
			all2.append_array(chk.b_pos)
		for cp in chk.comps:
			for v in cp.verts:
				all2.append(cp.w * v)
		var lo2 := INF
		for p in all2:
			lo2 = minf(lo2, p.y)
		for p in all2:
			if p.y <= lo2 + CONTACT_M:
				pts.append([p.x, p.z])
	return {"com": [com.x, com.y, com.z], "vol": acc[0], "feet": pts, "pos": [inf.pos.x, inf.pos.z], "planted": planted.size(), "soles": planted.map(func(j): var q: Vector3 = chk.c.legs[j].foot.global_position; return [j, q.x, q.y, q.z])}
