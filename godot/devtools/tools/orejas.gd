extends SceneTree
## Ear pictures, one creature at a time, on the game's preview stage (sun, sky, ground, shadows). Software GL only, look only.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/orejas.gd -- <job.json>
## Normally run by tools/media/orejas.py (it writes the jobs, encodes the videos and builds the page).
##
## job.json
##   out        directory for frames (<out>/0000.jpg ...) or stills (<out>/<name>.jpg)
##   id         "rondo" | "starters/a_grazer" (res://game/data/<id>.json) | "canon/atalaya" (res://data/creatures/canon/atalaya.json)
##              | "family" (the neutral head used for the family sheet: the starter body with an eye and two ears)
##   views      (stills) optional list of names to render; default all
##   segment    "turn"    the ears close-up, one full turn, the idle flick running
##              "stills"  front, side, back, top, three_quarter close-ups and the whole animal at game distance
##              "states"  fixed three-quarter close-up, four states of two seconds: idle, running, alert, hurt
##   old        true: the old flat ear (before). Default false.
##   named_old  true: honour Oreja.OLD_NAMES as the game does. Default false (a "new" picture is the new ear).
##   look       "" or a look name forced on every ear (EarLooks.look_override)
##   frames, size [w, h]
##   new_mouth  default true (the skull mouths on for this run only)
const Exemplars := preload("res://creature/exemplars.gd")
const Oreja := preload("res://creature/oreja.gd")
const EarLooks := preload("res://creature/ear_looks.gd")
const ActionRig := preload("res://actions/action_rig.gd")
const FPS := 30.0

var job: Dictionary
var stage: CreaturePreview
var c: Creature
var size: Vector2i

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	size = Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(job.out)
	stage = CreaturePreview.new(self, size)
	Oreja.NEW = not bool(job.get("old", false))
	Oreja.OLD_FOR_NAMED = bool(job.get("named_old", false))   # the game keeps the old ear on Atalaya/Zanco; pictures of "new" show the new ear
	EarLooks.look_override = str(job.get("look", ""))
	Exemplars.NEW_MOUTH = bool(job.get("new_mouth", true))
	_build()
	for i in 6:
		await process_frame
	match str(job.segment):
		"turn":
			await _turn()
		"stills":
			await _stills()
		"states":
			await _states()
	quit()

func _genome() -> Dictionary:
	var id := str(job.id)
	if id == "family":
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/a_grazer.json"))
		var keep := []
		for p in g.parts:
			if p.type == "ojo":
				keep.append(p)
		g.parts = keep
		if keep.is_empty():
			g.parts.append({"type": "ojo", "t": .9, "ang": 1.0, "size": .5})
		g.parts.append({"type": "oreja", "t": .86, "ang": .55, "size": float(job.get("ear_size", .5))})
		g.name = "Family"
		return g
	var path := "res://game/data/%s.json" % id
	if id.begins_with("canon/"):
		path = "res://data/creatures/%s.json" % id
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _build() -> void:
	c = Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(_genome())
	if c.has_method("pose_legs_rest"):
		c.pose_legs_rest()

func _ears() -> Array:
	return c.parts.filter(func(e): return str(e.type) == "oreja")

func _idle(t: float, still := 1.0, display := 0.0, tremble := 0.0) -> void:
	ActionRig.apply_parts(c, {"parts": {"jaw": 0.0, "tremble": tremble, "lids": 0.0, "sacs": 0.0, "display": display, "arms": 0.0, "inflate": 0.0, "time": t, "still": still}})

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.viewport.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [job.out, name], .93)

func _done(name: String) -> bool:
	return FileAccess.file_exists("%s/%s.jpg" % [job.out, name])

## Box round every ear mesh (world), and the point between the two ear roots.
func _ear_box() -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for e in _ears():
		for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			for k in 8:
				lo = lo.min(box.get_endpoint(k))
				hi = hi.max(box.get_endpoint(k))
	return AABB(lo, hi - lo)

func _head_ring() -> float:
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		return c.rad[Creature.NS - 1 - Creature.NC]
	return .15

func _framing() -> Dictionary:
	var box := _ear_box()
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var hr := _head_ring()
	var centre := box.get_center()
	var rad := maxf(maxf(box.size.x, box.size.y), box.size.z) * .5
	# the head is part of the picture: include a ring-radius sphere round the head's top
	centre = (centre * 2.0 + head + Vector3(0, hr * .3, 0)) / 3.0
	rad = maxf(rad * 1.15, hr * 2.4)
	if str(job.id) == "family":
		centre = box.get_center() * .55 + (head + Vector3(0, hr * .2, 0)) * .45
		rad = maxf(maxf(box.size.x, box.size.y), box.size.z) * .5 + hr * 1.3
	var fov := 30.0
	var d := rad / tan(deg_to_rad(fov) * .5) * 1.05 / minf(1.0, float(size.x) / size.y)
	return {"centre": centre, "dist": d, "fov": fov, "head": head, "hr": hr}

func _spin(a: float, pivot: Vector3, base: Transform3D) -> void:
	var b := Basis(Vector3.UP, a)
	var pv := Vector3(pivot.x, 0, pivot.z)
	c.transform = Transform3D(b, pv - b * pv) * base

func _turn() -> void:
	var fr := _framing()
	var n := int(job.frames)
	var base := c.transform
	stage.orbit(fr.centre, 0.0, .28, fr.dist, fr.fov)
	for k in 3:
		await RenderingServer.frame_post_draw
	for f in n:
		if _done("%04d" % f):
			continue
		_idle(float(f) / FPS + float(job.get("t0", 0.0)))
		_spin(TAU * f / n, fr.centre, base)
		await _save("%04d" % f)

func _stills() -> void:
	var fr := _framing()
	_idle(float(job.get("t0", 2.3)))
	for k in 3:
		await RenderingServer.frame_post_draw
	var views := {"front": [0.0, .22], "side": [PI * .5, .1], "back": [PI, .22], "top": [PI * .5, 1.3], "three_quarter": [PI * .27, .3]}
	var want: Array = job.get("views", views.keys() + ["game", "game_head"])
	for name in views:
		if not want.has(name):
			continue
		stage.orbit(fr.centre, views[name][0], views[name][1], fr.dist, fr.fov)
		await _save(name)
	# the whole animal as the game sees it (11.8 m), full frame; the page crops the head out of it
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			lo = lo.min(box.get_endpoint(k))
			hi = hi.max(box.get_endpoint(k))
	if want.has("game"):
		stage.orbit((lo + hi) * .5, PI * .3, .3, 11.8, 30.0)
		await _save("game")
	if want.has("game_head"):
		var head: Vector3 = fr.head
		stage.orbit(head, PI * .3, .3, 11.8, 30.0)
		await _save("game_head")

func _states() -> void:
	var fr := _framing()
	stage.orbit(fr.centre, PI * .27, .28, fr.dist, fr.fov)
	for k in 3:
		await RenderingServer.frame_post_draw
	var states := [[1.0, 0.0, 0.0], [0.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 0.0, .7]]
	var per := int(job.frames) / states.size()
	var f := 0
	for s in states:
		for i in per:
			if not _done("%04d" % f):
				_idle(float(f) / FPS + 3.0, s[0], s[1], s[2])
				await _save("%04d" % f)
			f += 1
