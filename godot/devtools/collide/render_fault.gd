extends SceneTree
## Renders the worst frame of a fault (two angles) or a short clip of it, the two parts highlighted. Software GL.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/collide/render_fault.gd -- <job.json>
## job: {body, new_mouth, motion, a, b, at:[x,y,z], out, size:[w,h], frames:[sample indexes], angles:[yaw...], pitch, dist, name}
## Frames are rendered as <out>/<name>_<angleindex>_<frame>.jpg (the clip is the frames of one angle in order).
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
const Motions := preload("res://devtools/collide/collide_motions.gd")
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const Preview := preload("res://creature/tools/creature_preview.gd")

var job: Dictionary
var stage
var h
var chk
var markers: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _isbody(n: String) -> bool:
	return n == "body" or n.begins_with("spine_") or n == "skin-pinch"

func _mat(col: Color, lit := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	if not lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _highlight(name: String, col: Color, body_alpha := 1.0) -> AABB:
	if name.begins_with("spine_") or name == "skin-pinch":
		name = "body"
	var box := AABB()
	var first := true
	if name == "body":
		var bm := _mat(Color(col.r * 0.8 + 0.1, col.g * 0.8 + 0.1, col.b * 0.8 + 0.1, body_alpha))
		chk.c.body_mesh.material_override = bm
		chk.c.body_mesh.visible = true
		return chk.b_aabb
	if name == "ground":
		return AABB()
	var m := _mat(col)
	var want_comp := name.contains("/")
	var uname := name.get_slice("/", 0)
	var cname := name.get_slice("/", 1) if want_comp else ""
	for u in chk.units:
		if u.name != uname:
			continue
		for cp in u.comps:
			if want_comp and cp.name != cname:
				continue
			cp.mi.material_override = m
			cp.mi.visible = true
			box = cp.waabb if first else box.merge(cp.waabb)
			first = false
	return box

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var size := Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(job.out)
	stage = Preview.new(self, size)
	if str(job.a) == "ground" or str(job.b) == "ground" or str(job.get("a", "")) == "foot-float":
		for n in stage.world_root.get_children():       # see-through ground: a part below it shows as a part, not as a missing one
			if n is MeshInstance3D and (n as MeshInstance3D).mesh is PlaneMesh:
				var gm := (n as MeshInstance3D).material_override as StandardMaterial3D
				gm.albedo_color = Color(0.23, 0.33, 0.15, 0.32)
				gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Exemplars.NEW_MOUTH = bool(job.get("new_mouth", true))
	var raw := H.load_raw()
	if job.has("range"):
		await _clip(raw)
	else:
		for fi in job.frames:
			await _frame(int(fi), raw)
	quit()

func _frame(k: int, raw: Dictionary) -> void:
	var bg := Probe.body_genome(str(job.body))
	h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(stage.world_root, str(job.body), raw)
	Fauces.look_override = ""
	var c: Creature = h.c
	c.pose_legs_rest()
	if bg.has("post"):
		(bg.post as Callable).call(c, h)
	chk = Check.new()
	chk.build(c)
	var mot := Motions.new(h)
	var cb := func(i: int, _t: float, _inf: Dictionary) -> bool: return i < k
	await mot.play(str(job.motion), cb)
	chk.update()
	if not bool(job.get("show_all", false)):
		for cp in chk.comps:
			cp.mi.visible = false
		if not _isbody(str(job.a)) and not _isbody(str(job.b)):
			chk.c.body_mesh.visible = false
	var ba := _highlight(str(job.a), Color(0.95, 0.12, 0.08))
	var bb := _highlight(str(job.b), Color(0.1, 0.4, 1.0))
	var at := Vector3(job.at[0], job.at[1], job.at[2])
	var focus := at
	var ext := 0.5
	if ba.size != Vector3.ZERO and bb.size != Vector3.ZERO:
		var u := ba.merge(bb)
		focus = u.get_center()
		ext = maxf(u.size.length() * 0.5, 0.25)
	elif ba.size != Vector3.ZERO:
		focus = ba.get_center()
		ext = maxf(ba.size.length() * 0.5, 0.25)
	if job.has("dist"):
		ext = float(job.dist)
		focus = at
	var mk := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.012 * ext * 4.0
	sp.height = sp.radius * 2.0
	mk.mesh = sp
	mk.material_override = _mat(Color(1, 0.95, 0.1, 1), false)
	mk.position = at
	stage.world_root.add_child(mk)
	for ai in job.angles.size():
		var ang: Array = job.angles[ai] if job.angles[ai] is Array else [job.angles[ai], 1.0]
		if _isbody(str(job.a)) or _isbody(str(job.b)):
			for cp in chk.comps:
				cp.mi.visible = false
			ba = _highlight(str(job.a), Color(0.95, 0.12, 0.08), float(ang[1]))
			bb = _highlight(str(job.b), Color(0.1, 0.4, 1.0), float(ang[1]))
		stage.orbit(focus, float(ang[0]), float(job.get("pitch", 0.25)), ext * 2.6, 34.0)
		for z in 3:
			await RenderingServer.frame_post_draw
		var img: Image = stage.viewport.get_texture().get_image()
		img.save_jpg("%s/%s_%d_%03d.jpg" % [job.out, job.name, ai, k], .9)
	h.c.queue_free()
	mk.queue_free()
	await process_frame

## A clip: one build, the motion played once, a frame saved for every sample in range [k0, k1] (forced draw, no awaiting), camera fixed on the
## pair's centre at the worst sample so the motion reads against a still view.
func _clip(raw: Dictionary) -> void:
	var bg := Probe.body_genome(str(job.body))
	h = H.new()
	h.genome_override = bg.genome
	Fauces.look_override = str(bg.get("look", ""))
	h.build(stage.world_root, str(job.body), raw)
	Fauces.look_override = ""
	var c: Creature = h.c
	c.pose_legs_rest()
	if bg.has("post"):
		(bg.post as Callable).call(c, h)
	chk = Check.new()
	chk.build(c)
	var mot := Motions.new(h)
	var k0 := int(job.range[0])
	var k1 := int(job.range[1])
	var kw := int(job.frames[0])
	var st := {"fixed": false}
	var ang: Array = job.angles[0] if job.angles[0] is Array else [job.angles[0], 1.0]
	var hl := {"ba": AABB(), "bb": AABB(), "done": false}
	var mk := MeshInstance3D.new()
	var sp := SphereMesh.new()
	mk.mesh = sp
	mk.material_override = _mat(Color(1, 0.95, 0.1, 1), false)
	stage.world_root.add_child(mk)
	var cb := func(i: int, _t: float, _inf: Dictionary) -> bool:
		if i < k0:
			return true
		chk.update()
		if not hl.done:
			for cp in chk.comps:
				cp.mi.visible = false
			if not _isbody(str(job.a)) and not _isbody(str(job.b)):
				c.body_mesh.visible = false
			hl.ba = _highlight(str(job.a), Color(0.95, 0.12, 0.08), float(ang[1]))
			hl.bb = _highlight(str(job.b), Color(0.1, 0.4, 1.0), float(ang[1]))
			hl.done = true
		# the box of the pair now (the follow camera keeps the parts in frame)
		var box := AABB()
		var first := true
		for nm: String in [str(job.a), str(job.b)]:
			var un: String = nm.get_slice("/", 0)
			if un == "body":
				continue
			for u in chk.units:
				if u.name == un:
					box = u.waabb if first else box.merge(u.waabb)
					first = false
		var at := Vector3(job.at[0], job.at[1], job.at[2])
		var focus: Vector3 = at if (first or job.has("dist")) else box.get_center()
		var ext: float = float(job.dist) if job.has("dist") else maxf(box.size.length() * 0.5, 0.25)
		if i == kw or not st.fixed:
			pass
		mk.position = at
		sp.radius = 0.012 * ext * 4.0
		sp.height = sp.radius * 2.0
		mk.visible = absf(i - kw) <= 1
		stage.orbit(focus, float(ang[0]), float(job.get("pitch", 0.25)), ext * 2.6, 34.0)
		for z in 2:
			await RenderingServer.frame_post_draw
		var img: Image = stage.viewport.get_texture().get_image()
		img.save_jpg("%s/%s_c_%03d.jpg" % [job.out, job.name, i], .88)
		return i < k1
	await mot.play(str(job.motion), cb)
