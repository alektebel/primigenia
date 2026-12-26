extends SceneTree
## One creature at a time, on the game's preview stage (sun, sky, ground, shadows). Software GL only, look only.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/criaturas.gd -- <job.json>
## Normally run by tools/media/criaturas.py (it writes the jobs, encodes the videos, builds the contact sheets and the page).
##
## job.json
##   out        directory for the frames (<out>/0000.jpg ...) or stills (<out>/<name>.jpg)
##   id         "rondo" | "starters/a_grazer" ... (res://game/data/<id>.json)
##   segment    "turn"  whole body, one full turn (frames)
##              "walk"  walking along a short line, side view, camera follows
##              "head"  head close-up, one turn with the jaw closed, then one with it open
##              "pair"  head close-up, one turn, the jaw opening and closing twice (the half of a side-by-side)
##              "stills" six stills: front, side, three_quarter, top, head_closed, head_open
##   frames, size [w, h]
##   swap       "" or a mouth look name (starter wolf cat croc horse boar rodent bear beak): the creature's own mouth part
##              (pico / romo / jaw_nipper) is replaced by a `fauces` with that look. A preview only: no data file is touched.
##   new_mouth  default true: the skull mouths (Exemplars.NEW_MOUTH) are ON for this run only (the committed constant stays false).
##   head_dist  optional camera distance for the head views, metres
const Exemplars := preload("res://creature/exemplars.gd")
const Fauces := preload("res://creature/fauces.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const Morph := preload("res://locomotion/loco_morphology.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const MOUTH_PARTS := ["pico", "romo", "jaw_nipper"]
const HEAD_PARTS := ["fauces", "pico", "romo", "jaw_nipper", "ojo", "cuerno", "asta", "pinzas", "trompa", "oreja", "tallo", "eye_stalk", "antena"]
const GAIT_FROUDE := 0.22      ## a plain walk (the gait ladder's first rung is .15)
const WALK_WARMUP := 1.5       ## seconds walked before the first frame, so the gait is settled
const OPEN := 0.8              ## ActionRig jaw value for "open" (jaw angle .06 + .75 x .8 = .66 rad)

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
		"turn":
			await _turn()
		"walk":
			await _walk()
		"head":
			await _head(false)
		"pair":
			await _head(true)
		"stills":
			await _stills()
		"dientes":
			await _dientes()
		"dientes_stills":
			await _dientes_stills()
		"game":
			await _game()
	quit()

# ---------------------------------------------------------------- the creature

func _build() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(job.id) if str(job.id).begins_with("res://") else "res://game/data/%s.json" % job.id))
	Exemplars.NEW_MOUTH = bool(job.get("new_mouth", true))
	var swap := str(job.get("swap", ""))
	if swap != "":
		var done := false
		for i in g.parts.size():
			if g.parts[i].type in MOUTH_PARTS:
				var old: Dictionary = g.parts[i]
				g.parts[i] = {"type": "fauces", "t": old.t, "ang": old.get("ang", 0.0), "size": float(job.get("swap_size", .5))}
				done = true
				break
		if not done:   # no mouth part at all (the slug): the skull is added at the head end
			g.parts.append({"type": "fauces", "t": 1.0, "ang": 0.0, "size": float(job.get("swap_size", .5))})
		Fauces.look_override = swap
	c = Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(g)
	Fauces.look_override = ""
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()

func _jaw(open: float) -> void:
	ActionRig.apply_parts(c, {"parts": {"jaw": open, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.viewport.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [job.out, name], .93)

func _done(name: String) -> bool:
	return FileAccess.file_exists("%s/%s.jpg" % [job.out, name])

# ---------------------------------------------------------------- framing

func _points() -> Array:
	var pts: Array = []
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			pts.append(box.get_endpoint(k))
	return pts

## Body and head views decided once from the standing creature.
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
	var d := maxf(r / (t * aspect) * 1.18, r * .9 + hv * 1.3 / t)   # the whole turn stays in frame
	var mid := Vector3(px, (lo.y + hi.y) * .5, pz)
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var hr := .15
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		hr = c.rad[Creature.NS - 1 - Creature.NC]   # head ring radius
	# The head box: every part of the head family at the front end, as drawn now (skull, eyes, horns, ears, crest).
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
		hrad = maxf(maxf(ext.x, ext.y), ext.z) * .5   # the box is of the parts' own meshes, so a sphere round its longest side is enough
		hrad = maxf(hrad, hr * 1.6)
		hctr.y -= hrad * .14   # the open jaw drops below the box of the closed one
	var hd := float(job.get("head_dist", hrad / tan(deg_to_rad(34.0) * .5) * 1.15 / minf(1.0, float(size.x) / size.y)))
	var blen: float = c.rest[0].distance_to(c.rest[Creature.NS - 1])
	var hpitch := .2
	if c.plan_kind == "radial":   # no head: the "head" view looks down on the centre disc (spines, mouth side), as the species stage does
		hctr = Vector3(px, lo.y + hv * .9, pz)
		hd = r * 1.5
		hpitch = .6
	return {"hpitch": hpitch, "px": px, "pz": pz, "mid": mid, "dist": d, "fov": fov, "head": head, "hctr": hctr, "hr": hr, "hd": hd, "len": blen, "lo": lo, "hi": hi}

# ---------------------------------------------------------------- segments

func _spin(a: float, pivot_x: float, pivot_z: float, base: Transform3D) -> void:
	var b := Basis(Vector3.UP, a)
	var pv := Vector3(pivot_x, 0, pivot_z)
	c.transform = Transform3D(b, pv - b * pv) * base

func _turn() -> void:
	var n := int(job.frames)
	var base := c.transform
	stage.orbit(fr.mid, 0.0, .3, fr.dist, fr.fov)
	_jaw(0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	for f in n:
		if _done("%04d" % f):
			continue
		_spin(TAU * f / n, fr.px, fr.pz, base)
		await _save("%04d" % f)

func _head_target() -> Vector3:
	return fr.hctr

func _head(pair: bool) -> void:
	var n := int(job.frames)
	var base := c.transform
	stage.orbit(_head_target(), 0.0, fr.hpitch, fr.hd * (1.6 if pair else 1.0), 34.0)   # the half-width frame of the side-by-side is narrow: more room
	for k in 3:
		await RenderingServer.frame_post_draw
	for f in n:
		if _done("%04d" % f):
			continue
		var u := float(f) / n
		var open := 0.0
		var a := 0.0
		if pair:   # one turn, the jaw opens and closes twice (smooth)
			a = TAU * u
			open = OPEN * (.5 - .5 * cos(TAU * u * 2.0))
		else:      # first half closed, one turn; second half open, one turn
			a = TAU * fposmod(u * 2.0, 1.0)
			open = 0.0 if u < .5 else OPEN * smoothstep(.5, .56, u)
		_jaw(open)
		_spin(a, fr.hctr.x, fr.hctr.z, base)
		await _save("%04d" % f)

func _walk() -> void:
	var n := int(job.frames)
	var desc := Adapter.loco_describe(c, 1.0)
	var morph = Morph.analyse(desc)
	var ctl = Ctl.new(morph, func(_x, _z): return 0.0)
	ctl.reset(Vector3.ZERO, 0.0)
	var speed := sqrt(GAIT_FROUDE * 9.81 * maxf(morph.hip_height, .1))
	var pos := Vector3.ZERO
	_ground_marks(speed * (n / 30.0 + WALK_WARMUP) + 6.0)
	var dt := 1.0 / 90.0
	var steps := int(WALK_WARMUP / dt)
	var blen: float = fr.len
	var height: float = fr.hi.y - fr.lo.y
	var t := tan(deg_to_rad(30.0) * .5)
	var aspect := float(size.x) / size.y
	var dist := maxf(blen * 1.35 / (2.0 * t * aspect), height * 2.2 / (2.0 * t))
	_jaw(0.0)
	var f := -1
	var total := steps + n * 3
	for s in total:
		var v := Vector3(0, 0, speed * minf(1.0, float(s) / 45.0))   # eases in over half a second
		pos += v * dt
		ctl.step(dt, Vector3(pos.x, 0.0, pos.z), 0.0, v)
		Adapter.loco_apply(c, ctl.pose, desc)
		if s >= steps and (s - steps) % 3 == 0:
			f += 1
			if _done("%04d" % f):
				continue
			stage.orbit(Vector3(pos.x, maxf(height * .45, .15), pos.z), PI * .5, .1, dist, 30.0)
			await _save("%04d" % f)

## Light stripes across the ground, so a walk in a plain field reads as moving.
func _ground_marks(length: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#6b8a45")
	m.roughness = 1.0
	var k := -4.0
	while k < length:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(40.0, .004, .12)
		mi.mesh = box
		mi.material_override = m
		mi.position = Vector3(0, .002, k)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.world_root.add_child(mi)
		k += 1.0

func _stills() -> void:
	_jaw(0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	var body := {"front": [0.0, .22], "side": [PI * .5, .08], "three_quarter": [PI * .25, .3], "top": [PI * .5, 1.35]}
	for name in body:
		stage.orbit(fr.mid, body[name][0], body[name][1], fr.dist * .8, fr.fov)
		await _save(name)
	stage.orbit(_head_target(), PI * .28, fr.hpitch, fr.hd, 34.0)
	await _save("head_closed")
	_jaw(OPEN)
	if c.plan_kind == "radial":   # nothing opens: show the disc from the other side instead
		stage.orbit(_head_target(), PI * 1.28, fr.hpitch, fr.hd, 34.0)
	await _save("head_open")


# ---------------------------------------------------------------- teeth review (look only)

## Free camera round the head (no floor clamp), yaw 0 = from the front. The floor is hidden for views from below.
func _cam(yaw: float, pitch: float, mult := 1.0, fov := 34.0) -> void:
	var cp := cos(pitch)
	var d: float = fr.hd * mult
	var pos: Vector3 = fr.hctr + Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * d
	stage.camera.fov = fov
	stage.camera.look_at_from_position(pos, fr.hctr)

func _floor(on: bool) -> void:
	for n in stage.world_root.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).mesh is PlaneMesh:
			n.visible = on

## 10 s: the head swings left and right with the jaw closed, then the jaw opens and closes slowly (twice) from a three-quarter view.
func _dientes() -> void:
	var n := int(job.frames)
	_cam(0.0, .2, float(job.get("cam", .8)))
	for k in 3:
		await RenderingServer.frame_post_draw
	for f in n:
		if _done("%04d" % f):
			continue
		var u := float(f) / n
		var yaw := 0.0
		var open := 0.0
		if u < .5:
			yaw = deg_to_rad(75.0) * sin(TAU * u / .5)
		else:
			var w := (u - .5) / .5
			yaw = deg_to_rad(38.0)
			open = OPEN * (.5 - .5 * cos(TAU * w * 2.0))
		_jaw(open)
		_cam(yaw, .2 if u < .5 else .12, float(job.get("cam", .8)))
		await _save("%04d" % f)

## Screen rectangle [x0, y0, x1, y1] of the mouth (every mesh of the fauces part, jaw included) with the camera as it is now.
func _mouth_rect() -> Array:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for e in c.parts:
		if str(e.type) != "fauces" or int(e.side) != 1:
			continue
		for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
			var nm := str(mi.name)
			if not (nm.begins_with("Tooth") or nm.begins_with("Lip") or nm.begins_with("Tongue") or nm.begins_with("Pharynx") or nm.begins_with("Enamel")):
				continue
			var geo: CreatureGeo = mi.get_meta("geo")
			for v in geo.pos:
				var w: Vector3 = mi.global_transform * v
				if stage.camera.is_position_behind(w):
					continue
				var q := stage.camera.unproject_position(w)
				lo = lo.min(q)
				hi = hi.max(q)
	return [lo.x, lo.y, hi.x, hi.y]

var regions := {}

## Teeth mask: every mesh black and unshaded, teeth white, sky black; the same camera. Saved as <name>_mask.jpg (the validator counts tooth pixels in it).
func _mask(name: String, crop = null) -> void:
	var saved := {}
	var env: Environment = null
	for n in stage.world_root.find_children("*", "WorldEnvironment", true, false):
		env = (n as WorldEnvironment).environment
	var old_bg := env.background_mode
	var old_col := env.background_color
	var old_tm := env.tonemap_mode
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color.WHITE
	for mi in stage.world_root.find_children("*", "MeshInstance3D", true, false):
		saved[mi] = [mi.material_override, mi.cast_shadow]
		mi.material_override = white if mi.has_meta("tooth") else black
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = stage.viewport.get_texture().get_image()
	if crop != null:
		img = img.get_region(crop[0])
		img.resize(int(crop[1]), int(crop[2]), Image.INTERPOLATE_NEAREST)
	img.save_jpg("%s/%s_mask.jpg" % [job.out, name], .95)
	for mi in saved:
		mi.material_override = saved[mi][0]
		mi.cast_shadow = saved[mi][1]
	env.background_mode = old_bg
	env.background_color = old_col
	env.tonemap_mode = old_tm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	await RenderingServer.frame_post_draw

func _dientes_stills() -> void:
	_jaw(0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	var views := {
		"front": [0.0, .08, 0.0, true], "side": [PI * .5, .05, 0.0, true], "quarter": [PI * .27, .2, 0.0, true],
		"open_front": [0.0, .1, OPEN, true], "open_quarter": [PI * .27, .15, OPEN, true],
		"low_side": [PI * .5, -.28, 0.0, true], "low_side_open": [PI * .5, -.28, OPEN, true],
		"below": [PI * .22, -.95, 0.0, false], "below_open": [PI * .22, -.95, OPEN, false]}
	for name in views:
		var v: Array = views[name]
		_floor(bool(v[3]))
		_jaw(float(v[2]))
		_cam(float(v[0]), float(v[1]), float(job.get("cam", .62)))
		await _save(name)
		regions[name] = _mouth_rect()
		await _mask(name)
	_floor(true)
	var f := FileAccess.open("%s/regions.json" % job.out, FileAccess.WRITE)
	f.store_string(JSON.stringify(regions))

## Game distance: the valley camera (fov 48, 11.87 m), the head centred; saves the 1920x1080 frame and a 4x crop of the head.
func _game() -> void:
	_jaw(0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	for pair in [["game_quarter", PI * .27], ["game_side", PI * .5]]:
		stage.camera.fov = 48.0
		var cp := cos(.25)
		stage.camera.look_at_from_position(fr.hctr + Vector3(sin(float(pair[1])) * cp, sin(.25), cos(float(pair[1])) * cp) * 11.87, fr.hctr)
		await RenderingServer.frame_post_draw
		var img: Image = stage.viewport.get_texture().get_image()
		var w := 240
		var h := 135
		var x0 := size.x / 2 - w / 2
		var y0 := size.y / 2 - h / 2
		var crop := img.get_region(Rect2i(x0, y0, w, h))
		crop.resize(w * 4, h * 4, Image.INTERPOLATE_NEAREST)
		crop.save_jpg("%s/%s.jpg" % [job.out, pair[0]], .93)
		await _mask(str(pair[0]), [Rect2i(x0, y0, w, h), w * 4, h * 4])
		var rc := _mouth_rect()
		regions[pair[0]] = [(rc[0] - x0) * 4, (rc[1] - y0) * 4, (rc[2] - x0) * 4, (rc[3] - y0) * 4]
	var f := FileAccess.open("%s/regions.json" % job.out, FileAccess.WRITE)
	f.store_string(JSON.stringify(regions))
