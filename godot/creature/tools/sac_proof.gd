extends SceneTree
## Stills of the singing sac on the starter: -- out=<dir>. Each look at rest and in full voice, from the side and from the front below.
const DB := preload("res://studio/parts_db.gd")
var camera := Camera3D.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(640, 480)
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(camera)
	camera.near = .01
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("9fb0b8")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fff5eb")
	camera.environment.ambient_light_energy = .6
	for rot in [Vector3(-42, 34, 0), Vector3(-15, -140, 0)]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.rotation_degrees = rot
		light.light_energy = 1.15 if rot.y > 0 else .6
	await process_frame
	if OS.get_cmdline_user_args().has("film"):
		await film(out)
		quit()
		return
	for look in 3:
		for voice in [0.0, .5, 1.0]:
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
			var p: Dictionary = DB.new().defaults("throat_sac")
			p.merge({"t": .84, "ang": PI, "size": 1.0, "look": look}, true)
			g.parts.append(p)
			for k in 4:
				g.parts.append({"type": "pua", "t": .34 + .1 * k, "ang": 0.0, "size": .45, "len": .36, "level": 1, "tier": 0})
			var c := Creature.new()
			root.add_child(c)
			c.build(g)
			c.pose_legs_rest()
			for e in c.parts:
				for s in e.node.get_meta("sacs", []):
					s.scale = Vector3.ONE * (1.0 + float(s.get_meta("swell")) * voice)
					s.get_meta("tissue").set_shader_parameter("full", voice)
			for view in 3:
				var at := Vector3(0, .62, .42) if view < 2 else Vector3(0, .5, .1)
				camera.fov = 22 if view < 2 else 30
				camera.position = at + ([Vector3(2, .1, .3), Vector3(1.0, -.25, 1.7), Vector3(2.2, 1.1, 1.8)][view] as Vector3)
				camera.look_at(at)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%d-%02d-%d.jpg" % [out, look, int(voice * 10), view], .94)
			c.free()
	quit()

## A short song on looks A and C, 30 pictures a second: one note for each sac, then all together.
func film(out: String) -> void:
	var rig := preload("res://actions/action_rig.gd")
	var song := [[.3, 0], [.9, 1], [1.5, 2], [2.1, 1], [2.5, 2], [3.1, 3]]      # s, which (3 = all)
	for look in [0, 2]:
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
		var p: Dictionary = DB.new().defaults("throat_sac")
		p.merge({"t": .84, "ang": PI, "size": 1.0, "look": look}, true)
		g.parts.append(p)
		for k in 4:
			g.parts.append({"type": "pua", "t": .34 + .1 * k, "ang": 0.0, "size": .45, "len": .36, "level": 1, "tier": 0})
		var c := Creature.new()
		root.add_child(c)
		c.build(g)
		c.pose_legs_rest()
		var air := [0.0, 0.0, 0.0]
		for n in 144:
			var t := n / 30.0
			var goal := [0.0, 0.0, 0.0]
			var loud := 0.0
			for q in song:
				if t >= q[0] and t < q[0] + (.95 if q[1] == 3 else .42):
					loud = 1.0
					for i in 3:
						if q[1] == 3 or q[1] == i or (look == 2 and q[1] == 2):
							goal[i] = 1.0
			for i in 3:
				air[i] = lerpf(air[i], goal[i], .42 if goal[i] > air[i] else .2)
			var most: float = maxf(air[0], maxf(air[1], air[2]))
			rig.apply_parts(c, {"parts": {"jaw": .55 * most * loud, "tremble": 0.0, "lids": 0.35 * most, "sacs": 0.0, "sac_each": air, "display": 0.0, "arms": 0.0, "inflate": .03 * most, "time": t, "still": .5}})
			var at := Vector3(0, .62 + .012 * most, .36)
			camera.fov = 25
			camera.position = at + Vector3(1.5, .02, 1.5)
			camera.look_at(at)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f%d-%03d.jpg" % [out, look, n], .94)
		c.free()
