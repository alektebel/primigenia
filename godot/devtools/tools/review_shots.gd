extends SceneTree
## Stills and clips for the review follow-ups (lure, Espinodo tail, Nudillos): the game's preview stage, the same cameras for before / after.
## Software GL only.  xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/review_shots.gd -- <job.json>
## job: {out, size:[w,h], panels:[{name, genome: path, lure_off, lure_bulb, hand_off, night, views:[...], cam:{target:[x,y,z], dist, gdist},
##       walk: frames, walk_view, pose: action id, pose_at: s}]}
## Views: side, q3 (three-quarter), front, game (the game's distance and lens), closeups use cam.target / cam.dist.
const H := preload("res://actions/test/harness.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const LureStalk := preload("res://creature/lure_stalk.gd")
const KnuckleHand := preload("res://creature/knuckle_hand.gd")

const VIEWS := {"side": [PI / 2, .08, 30.0], "q3": [.72, .24, 30.0], "front": [0.0, .1, 30.0], "rear": [2.45, .28, 30.0],
	"game": [.9, .62, 48.0], "low": [1.2, .02, 30.0]}

var job: Dictionary
var raw: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	raw = H.load_raw()
	DirAccess.make_dir_recursive_absolute(job.out)
	var size := Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for spec in job.panels:
		await _panel(spec, size)
	quit()

func _panel(spec: Dictionary, size: Vector2i) -> void:
	LureStalk.off = bool(spec.get("lure_off", false))
	LureStalk.bulb_override = float(spec.get("lure_bulb", 0.0))
	KnuckleHand.off = bool(spec.get("hand_off", false))
	var stage := CreaturePreview.new(self, size)
	var h = H.new()
	h.genome_override = JSON.parse_string(FileAccess.get_file_as_string(spec.genome))
	h.build(stage.world_root, "shot", raw)
	var c: Creature = h.c
	c.set_sun_direction(CreaturePreview.SUN.normalized())
	if bool(spec.get("night", false)):
		_night(stage)
	for i in 3:
		await process_frame
	h.layer.idle_on = false
	if not spec.has("pose") and not spec.has("walk"):
		c.pose_legs_rest()
	if spec.has("pose"):
		h.sf.end_fight()
		h.run(.3)
		h.layer.clear()
		h.layer.trigger(str(spec.pose))
		h.run(float(spec.get("pose_at", .5)))
	var cam: Dictionary = spec.cam
	var target := Vector3(cam.target[0], cam.target[1], cam.target[2])
	for v in spec.get("views", []):
		var k: Array = VIEWS[v]
		var d: float = float(cam.get("gdist", 9.0)) if v == "game" else float(cam.dist)
		stage.orbit(target, float(k[0]), float(k[1]), d, float(k[2]))
		var img: Image = await stage.capture(self)
		img.save_jpg("%s/%s_%s.jpg" % [job.out, spec.name, v], .9)
	if spec.has("walk"):
		var frames := int(spec.walk)
		var speed := sqrt(float(spec.get("fr", .22)) * 9.81 * maxf(h.morph.hip_height, .1))
		var dt := 1.0 / 60.0
		var step := func() -> void:
			h.vel = Vector3(0, 0, speed)
			h.pos += h.vel * dt
			c.position = h.pos      # before the frame: the feet are placed in world space
			h.frame(dt)
		for i in 90:
			step.call()
		var dir := "%s/%s_walk" % [job.out, spec.name]
		DirAccess.make_dir_recursive_absolute(dir)
		var k: Array = VIEWS[spec.get("walk_view", "q3")]
		for f in frames:
			step.call()
			step.call()      # 30 pictures per second of 60 Hz motion
			stage.orbit(target + Vector3(0, 0, h.pos.z), float(k[0]), float(k[1]), float(cam.get("wdist", cam.dist)), float(k[2]))
			await process_frame
			await RenderingServer.frame_post_draw
			stage.viewport.get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, f], .9)
	stage.viewport.queue_free()
	await process_frame

## Dusk turned to night: the sun becomes a dim moon and the sky goes dark, so only the glow carries.
func _night(stage: CreaturePreview) -> void:
	stage.sun.light_color = Color("#8fa8ff")
	stage.sun.light_energy = .25
	for n in stage.world_root.get_children():
		if n is WorldEnvironment:
			var e: Environment = n.environment
			e.background_mode = Environment.BG_COLOR
			e.background_color = Color("#0a1020")
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color("#33415f")
			e.ambient_light_energy = .5
			e.glow_enabled = true
			e.glow_intensity = .6
