extends SceneTree
## Eye review renders: the head close-up (turn, blink, alert), stills, game-distance crop, and the family strip.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/ojos.gd -- <job.json>
## Run by tools/media/ojos.py; the same script runs on the "before" and "after" trees. Software GL only.
##   id        res://game/data/<id>.json   (or "strip": the family strip tile, see kind / pupil)
##   segment   "video" (head close-up: one slow turn with blinks and an alert) | "stills" | "tile"
##   out, frames, size [w, h], kind (ojo|tallo|eye_stalk), pupil (round|slit|bar|w)
const Exemplars := preload("res://creature/exemplars.gd")
const HEAD_PARTS := ["fauces", "pico", "romo", "jaw_nipper", "ojo", "cuerno", "asta", "pinzas", "trompa", "oreja", "tallo", "eye_stalk", "antena"]
const EYES := ["ojo", "tallo", "eye_stalk"]
const ActionRig := preload("res://actions/action_rig.gd")

var job: Dictionary
var stage: CreaturePreview
var c: Creature
var size: Vector2i
var fr: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	size = Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(job.out)
	stage = CreaturePreview.new(self, size)
	_build()
	for i in 6:
		await process_frame
	fr = _framing()
	match str(job.segment):
		"video":
			await _video()
		"stills":
			await _stills()
		"tile":
			await _tile()
		"round2":
			await _round2()
	quit()

func _build() -> void:
	var gid := str(job.id)
	var g: Dictionary
	if str(job.segment) == "tile":
		g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/hatchling.json"))
		for p in g.parts:
			if p.type == "ojo":
				p.type = str(job.kind)
				p.size = .7 if p.type != "ojo" else .5
				if p.type == "tallo":
					p.len = .5
				p.ang = .9
				p.pupil = str(job.pupil) if str(job.pupil) in ["round", "slit", "bar"] else "round"
	else:
		g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % gid))
		if gid == "starters/e_first":   # ships without eyes: the review copy gets the same pair in both builds
			g.parts.append({"type": "ojo", "t": .90, "ang": 1.0, "size": .30})
	Exemplars.NEW_MOUTH = true
	c = Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(g)
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()
	if str(job.segment) == "tile" and str(job.pupil) == "w":
		_patch_pupil_w()

## The genome cannot ask for the W pupil (only auto/round/slit/bar), so the tile sets the shader parameters the W kind uses.
func _patch_pupil_w() -> void:
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m is ShaderMaterial and m.shader.resource_path.ends_with("eye_iris.gdshader"):
			m = m.duplicate()
			m.set_shader_parameter("pupil_kind", 3.0)
			m.set_shader_parameter("pupil_axes", Vector2(.7, .12))
			mi.material_override = m

func _lids(blink: float, alert: float) -> void:
	ActionRig.apply_parts(c, {"parts": {"jaw": 0.0, "tremble": 0.0, "lids": blink, "alert": alert, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

func _save(name: String, crop = null) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.viewport.get_texture().get_image()
	if crop != null:
		img = img.get_region(crop)
	img.save_jpg("%s/%s.jpg" % [job.out, name], .93)

func _points() -> Array:
	var pts: Array = []
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			pts.append(box.get_endpoint(k))
	return pts

## Same framing rules as devtools/tools/criaturas.gd, with the head box built from the head family plus the eyes.
func _framing() -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var pts := _points()
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var px := (lo.x + hi.x) * .5
	var pz := (lo.z + hi.z) * .5
	var r := 0.0
	for p in pts:
		r = maxf(r, Vector2(p.x - px, p.z - pz).length())
	var hv := (hi.y - lo.y) * .5
	var fov := 30.0
	var t := tan(deg_to_rad(fov) * .5)
	var aspect := float(size.x) / size.y
	var d := maxf(r / (t * aspect) * 1.18, r * .9 + hv * 1.3 / t)
	var mid := Vector3(px, (lo.y + hi.y) * .5, pz)
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var hr := .15
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		hr = c.rad[Creature.NS - 1 - Creature.NC]
	var hlo := Vector3(INF, INF, INF)
	var hhi := -hlo
	for e in c.parts:
		if str(e.type) in HEAD_PARTS and float(e.t) >= .75:
			for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				if mi.mesh == null:
					continue
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				for k in 8:
					hlo = hlo.min(box.get_endpoint(k))
					hhi = hhi.max(box.get_endpoint(k))
	var hctr := head + Vector3(0, hr * .5, hr * 1.2)
	var hrad := hr * 3.0
	if hlo.x < INF:
		hctr = (hlo + hhi) * .5
		var ext := hhi - hlo
		hrad = maxf(maxf(ext.x, ext.y), ext.z) * .5
		hrad = maxf(hrad, hr * 1.6)
	var hd := hrad / tan(deg_to_rad(34.0) * .5) * 1.15 / minf(1.0, float(size.x) / size.y)
	# The eyes' own box, for the tile close-up.
	var elo := Vector3(INF, INF, INF)
	var ehi := -elo
	for e in c.parts:
		if str(e.type) in EYES:
			for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				if mi.mesh == null:
					continue
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				for k in 8:
					elo = elo.min(box.get_endpoint(k))
					ehi = ehi.max(box.get_endpoint(k))
	return {"hpitch": .12, "px": px, "pz": pz, "mid": mid, "dist": d, "fov": fov, "head": head, "hctr": hctr, "hr": hr, "hd": hd, "lo": lo, "hi": hi, "elo": elo, "ehi": ehi}

func _spin(a: float, pivot: Vector3, base: Transform3D) -> void:
	var b := Basis(Vector3.UP, a)
	var pv := Vector3(pivot.x, 0, pivot.z)
	c.transform = Transform3D(b, pv - b * pv) * base

## One slow turn of the head. Three blinks, then the eyes widen (listen / observe) while the head comes round to the front again.
func _video() -> void:
	var n := int(job.frames)
	var base := c.transform
	stage.orbit(fr.hctr, 0.0, fr.hpitch, fr.hd * 1.15, 34.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	for f in n:
		var u := float(f) / n
		var blink := 0.0
		for s: float in [.12, .38, .62]:
			var q: float = (u - s) / .045
			if q >= 0.0 and q <= 1.0:
				blink = maxf(blink, sin(q * PI))
		var alert := smoothstep(.76, .82, u) * (1.0 - smoothstep(.93, .98, u))
		_lids(blink, alert)
		_spin(TAU * u, fr.hctr, base)
		await _save("%04d" % f)

func _metrics() -> void:
	var rows := []
	for e in c.parts:
		if str(e.type) in EYES:
			var globe := (e.node as Node3D).find_child("Globe", true, false) as MeshInstance3D
			var r := -1.0
			if globe != null and globe.has_meta("eye_radius"):
				r = float(globe.get_meta("eye_radius")) * globe.global_basis.x.length()
			var mr := float(e.get("mount_radius", -1.0))
			rows.append({"type": str(e.type), "globe_r": r, "mount_radius": mr, "ratio": r / mr if r > 0 and mr > 0 else -1.0})
	var calls := 0
	var tris := 0
	for m in c.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.visible:
			calls += m.mesh.get_surface_count()
	FileAccess.open("%s/metrics.json" % job.out, FileAccess.WRITE).store_string(JSON.stringify({"eyes": rows, "surfaces": calls}))

func _stills() -> void:
	_metrics()
	_lids(0.0, 0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	var view := {"front": [0.0, .1], "side": [PI * .5, .05], "three_quarter": [PI * .25, .12]}
	for name in view:
		stage.orbit(fr.hctr, view[name][0], view[name][1], fr.hd * .8, 34.0)
		await _save(name)
	# What the player sees: the whole creature at body-fit distance, cropped round the head.
	stage.orbit(fr.mid, PI * .2, .3, fr.dist, fr.fov)
	for k in 2:
		await RenderingServer.frame_post_draw
	var cam: Camera3D = stage.camera
	var p := cam.unproject_position(fr.hctr)
	var w := 640
	var h := 400
	var x := clampi(int(p.x) - w / 2, 0, size.x - w)
	var y := clampi(int(p.y) - h / 2, 0, size.y - h)
	await _save("game", Rect2i(x, y, w, h))

func _tile() -> void:
	_lids(0.0, 0.0)
	var globe: MeshInstance3D
	for e in c.parts:
		if str(e.type) in EYES:
			var g := (e.node as Node3D).find_child("Globe", true, false) as MeshInstance3D
			if g != null and (globe == null or g.global_position.x > globe.global_position.x):
				globe = g
	var r := float(globe.get_meta("eye_radius")) * globe.global_basis.x.length()
	var ctr := globe.global_position
	var dist := r * (6.5 if str(job.kind) == "ojo" else 11.0)
	stage.orbit(ctr, .8, .05, dist, 24.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	await _save("tile")

## Second round: head close-ups at rest and alert, from the front and three-quarters.
func _round2() -> void:
	_metrics()
	for k in 3:
		await RenderingServer.frame_post_draw
	var view := {"front": [0.0, .1], "tq": [PI * .25, .12]}
	for name in view:
		stage.orbit(fr.hctr, view[name][0], view[name][1], fr.hd * .8, 34.0)
		for st in ["rest", "alert", "blink"]:   # blink (batch-2): lids closed
			_lids(1.0 if st == "blink" else 0.0, 1.0 if st == "alert" else 0.0)
			for k in 2:
				await RenderingServer.frame_post_draw
			await _save("%s_%s" % [name, st])
