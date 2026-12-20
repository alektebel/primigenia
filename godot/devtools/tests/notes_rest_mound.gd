extends SceneTree
# ALPHA-6 evidence (note 154955 "what is this?"): the raider mound without and with its name. Layout only (plain ground, software GL).
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 960x540 --script res://devtools/tests/notes_rest_mound.gd -- <out dir>
const NestMarkers := preload("res://game/island/nest_markers.gd")

class Flat extends RefCounted:
	func ground(_x: float, _z: float) -> float:
		return 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/notes-rest"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(960, 540)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.45, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	root.add_child(env)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.33, 0.2)
	ground.material_override = gm
	root.add_child(ground)
	var markers = NestMarkers.new()
	root.add_child(markers)
	markers.build(Flat.new(), {"raider": {"pos": Vector2(0, 0)}})
	markers.apply_state([{"kind": "raider", "state": "alive", "hp": 190.0, "hp_max": 190.0, "food_id": 3300, "food_x": 40.0, "food_z": 40.0, "food_left": 0}])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(4.5, 3.0, 6.0)
	cam.look_at(Vector3(0, 1.8, 0))
	cam.current = true
	markers.names.raider.visible = false
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("mound-before.jpg"), 0.9)
	markers.names.raider.visible = true
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("mound-after.jpg"), 0.9)
	quit(0)
