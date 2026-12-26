extends SceneTree
## Mouth v3 evidence: Merodeador's head in three versions (old = main's mouth, v2 = the patched skull mouth, v3 = craneo.gd), stills and video frames,
## software GL only. Look only.
##   CPORE_NEW_MOUTH=1 [MOUTH_V3=1] xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://creature/tools/v3_shots.gd -- JOB.json
## job: {out, id, mode: "old"|"v2"|"v3", segment: "stills"|"video"|"strip"|"game", frames, size [w,h], tier "high"|"low"}
const Exemplars := preload("res://creature/exemplars.gd")
const ActionRig := preload("res://actions/action_rig.gd")
var job: Dictionary
var stage: CreaturePreview
var c: Creature
var size: Vector2i
var tgt := Vector3.ZERO
var d0 := 2.3

func _initialize() -> void:
	_run.call_deferred()

func _jaw(v: float) -> void:
	ActionRig.apply_parts(c, {"parts": {"jaw": v, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.viewport.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [job.out, name], .93)

func _floor(on: bool) -> void:
	for n in stage.world_root.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).mesh is PlaneMesh:
			n.visible = on

func _cam(yaw: float, pitch: float, mult := 1.0, fov := 34.0) -> void:
	pitch += float(job.get("pitch_add", 0.0))   # a head held low (Garfio) is seen from lower down
	var cp := cos(pitch)
	stage.camera.fov = fov
	stage.camera.look_at_from_position(tgt + Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * d0 * mult, tgt)

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	size = Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(job.out)
	root.get_node("Game").settings.quality = str(job.get("tier", "high"))
	stage = CreaturePreview.new(self, size)
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(job.id) if str(job.id).begins_with("res://") else "res://game/data/%s.json" % job.id))
	Exemplars.NEW_MOUTH = str(job.mode) != "old"
	if str(job.get("look", "")) != "":
		preload("res://creature/fauces.gd").look_override = str(job.look)
	c = Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(g)
	c.pose_legs_rest()
	for i in 8:
		await process_frame
	if OS.get_environment("V3_NOSHADOW") != "":   # debug: is a stepped bright patch the sun's shadow map or the mesh?
		for l in root.find_children("*", "DirectionalLight3D", true, false):
			l.shadow_enabled = false
	var hide := OS.get_environment("V3_HIDE")   # debug: hide meshes whose name begins with this
	if hide != "":
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name).begins_with(hide) or (hide == "parts" and str(mi.name) != "Body"):
				mi.visible = false
	var last := Creature.NC + Creature.NSP - 1
	var fr: Dictionary = c.frames[last]
	var O: Vector3 = c.rest[last] + Vector3(0, c.ground_offset, 0)
	tgt = c.global_transform * (O + (fr.t as Vector3) * float(job.get("tgt_dz", .1)) + (fr.u as Vector3) * float(job.get("tgt_dy", -.2)))
	if c.head_bone >= 0 and c.skeleton != null:
		# the posed head: main's spine posture bends the neck, so the rest frame is not where the head is drawn.
		# Skin the head tip rigidly with the head bone; offsets in head radii (forward, up in the world).
		var sk := c.skeleton
		var m: Transform3D = sk.global_transform * sk.get_bone_global_pose(c.head_bone) * sk.get_bone_global_rest(c.head_bone).affine_inverse()
		var ns: int = c.rest.size()
		var tip: Vector3 = m * (c.rest[ns - 1] as Vector3)
		var hr: float = c.rad[ns - 1 - Creature.NC] if ns > Creature.NC else .2
		var fwd: Vector3 = m.basis * (c.frames[ns - 1].t as Vector3)
		fwd.y = 0.0
		fwd = fwd.normalized()
		tgt = tip + fwd * hr * float(job.get("tgt_dz", -.6)) + Vector3.UP * hr * float(job.get("tgt_dy", -.3))
		d0 = hr * float(job.get("dist_r", 9.0))
		print("V3SHOT tip ", tip, " hr ", hr)
	if not job.has("dist_r") or c.head_bone < 0:
		d0 = float(job.get("dist", 2.3))
	match str(job.segment):
		"stills":
			await _stills()
		"video":
			await _video()
		"strip":
			await _strip()
		"game":
			await _game()
		"sil":
			await _sil()
		"lips":
			await _lips()
		"ground":
			await _ground()
		"grey":
			await _grey()
	quit()

const OPEN := .8

func _stills() -> void:
	var views := {
		"front": [0.0, .06, 0.0, true], "side": [PI * .5, .04, 0.0, true], "quarter": [PI * .27, .18, 0.0, true],
		"open_front": [0.0, .08, OPEN, true], "open_side": [PI * .5, .04, OPEN, true], "open_quarter": [PI * .27, .14, OPEN, true],
		"below": [PI * .22, -.9, 0.0, false], "below_open": [PI * .22, -.9, OPEN, false],
		"low_side": [PI * .5, -.3, 0.0, true], "low_side_open": [PI * .5, -.3, OPEN, true]}
	for name in views:
		var v: Array = views[name]
		_floor(bool(v[3]))
		_jaw(float(v[2]))
		_cam(float(v[0]), float(v[1]))
		await _save(name)

func _video() -> void:
	var n := int(job.frames)
	_floor(true)
	for f in n:
		var u := float(f) / n
		var yaw := 0.0
		var open := 0.0
		if u < .4:
			yaw = deg_to_rad(75.0) * sin(TAU * u / .4)
		else:
			var w := (u - .4) / .6
			yaw = deg_to_rad(38.0) + deg_to_rad(20.0) * sin(TAU * w)
			# two slow openings, then a bite (open, snap shut)
			if w < .6:
				open = OPEN * (.5 - .5 * cos(TAU * w / .6 * 2.0))
			else:
				var b := (w - .6) / .4
				open = OPEN * (smoothstep(0.0, .45, b) * (1.0 - smoothstep(.5, .6, b)))
		_jaw(open)
		_cam(yaw, .14 if u >= .4 else .16)
		await _save("%04d" % f)

## Close on the lips and nose: closed, half open, open.
func _lips() -> void:
	_floor(true)
	for n in c.find_children("*", "Node3D", true, false):
		if n.has_meta("v3_craneo"):
			var cr = n.get_meta("v3_craneo")
			if cr.c == null:
				continue
			var sk := c.skeleton
			var m: Transform3D = sk.global_transform * sk.get_bone_global_pose(c.head_bone) * sk.get_bone_global_rest(c.head_bone).affine_inverse()
			tgt = m * cr.hb(Vector3(0, cr.yl(cr.zn) + .02 * cr.L, .8 * cr.zn))
			d0 = 1.25 * cr.L
	for q in [["closed", 0.0], ["half", .4], ["open", OPEN]]:
		_jaw(float(q[1]))
		_cam(PI * .27, .1)
		await _save("lips_" + str(q[0]))

## What a player sees: eye height 1.7 m, five metres from the feet under the head, looking up at it.
func _ground() -> void:
	_floor(true)
	_jaw(0.0)
	stage.camera.fov = 50.0
	stage.camera.look_at_from_position(Vector3(tgt.x + 4.0, 1.7, tgt.z + 4.5), tgt + Vector3(0, -.9, 0))
	await _save("ground")

func _strip() -> void:
	# the cheek stretches: the same side view at five gapes
	_floor(true)
	var k := 0
	for v in [0.0, .2, .4, .6, .8]:
		_jaw(v)
		_cam(PI * .5, .02, .85)
		await _save("strip%d" % k)
		k += 1

func _game() -> void:
	_jaw(0.0)
	for pair in [["game_quarter", PI * .27], ["game_side", PI * .5]]:
		stage.camera.fov = 48.0
		var cp := cos(.25)
		stage.camera.look_at_from_position(tgt + Vector3(sin(float(pair[1])) * cp, sin(.25), cos(float(pair[1])) * cp) * 11.87, tgt)
		await RenderingServer.frame_post_draw
		var img: Image = stage.viewport.get_texture().get_image()
		var w := 240
		var h := 135
		var crop := img.get_region(Rect2i(size.x / 2 - w / 2, size.y / 2 - h / 2, w, h))
		crop.resize(w * 4, h * 4, Image.INTERPOLATE_NEAREST)
		crop.save_jpg("%s/%s.jpg" % [job.out, pair[0]], .93)

## Closed muzzle, side view at game distance (the gameplay camera's 11.87 m and 48 deg), a 160 x 90 crop around the snout: the silhouette for the
## `distinct` rule (bg.png = the same frame without the creature).
func _sil() -> void:
	_jaw(0.0)
	_floor(false)
	stage.camera.fov = 48.0
	stage.camera.look_at_from_position(tgt + Vector3(1, .04, 0).normalized() * 11.87, tgt)
	var w := 160
	var h := 90
	for pass_ in ["bg", "sil"]:
		c.visible = pass_ == "sil"
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = stage.viewport.get_texture().get_image()
		img.get_region(Rect2i(size.x / 2 - w / 2, size.y / 2 - h / 2, w, h)).save_png("%s/%s.png" % [job.out, pass_])

## The skull row ("cada cabeza, su calavera"): the closed head in plain grey on its own body, orthographic, job.span head radii high for every
## creature (one scale: the heads differ 7x in metres), side, front and top. Eyes, horns and ears stay, everything the same grey: only the shape tells the heads apart.
func _grey() -> void:
	_jaw(0.0)
	_floor(false)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.52, .52, .52)
	m.roughness = .9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
	stage.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.camera.size = d0 / float(job.get("dist_r", 9.0)) * float(job.get("span", 8.0))
	for w in root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (w as WorldEnvironment).environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(.93, .92, .89)
	for v in [["side", Vector3(1, .02, 0)], ["front", Vector3(0, .02, 1)], ["quarter", Vector3(.75, .35, 1)]]:
		stage.camera.look_at_from_position(tgt + (v[1] as Vector3).normalized() * 6.0, tgt)
		await _save("grey_" + str(v[0]))
