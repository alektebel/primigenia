extends SceneTree
## Offline canon-card stills. Run with software GL + xvfb; not a headless renderer.
## Command and output contract: docs/creatures/canon-builds.md.
const Creature := preload("res://creature/creature.gd")
const MANIFEST := "res://data/creatures/canon_builds.json"
const BUILD_DIR := "res://data/creatures/canon/"
const IMAGE_SIZE := Vector2i(1280, 960)

func _initialize() -> void:
	call_deferred("_render_all")

func _render_all() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Canon renders need software GL with xvfb; use --check-only for headless validation.")
		quit(2)
		return
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not manifest is Dictionary or not manifest.get("creatures") is Array:
		printerr("Cannot load canon manifest")
		quit(1)
		return
	var output := ProjectSettings.globalize_path("res://").path_join("../docs/evidence/canon-builds").simplify_path()
	var err := DirAccess.make_dir_recursive_absolute(output)
	if err != OK:
		printerr("Cannot create output directory: %s" % error_string(err))
		quit(1)
		return
	for row in manifest.creatures:
		if not await _render_one(row, output):
			quit(1)
			return
	print("Canon renders: %d JPGs saved to %s" % [manifest.creatures.size(), output])
	quit(0)

func _render_one(row: Dictionary, output: String) -> bool:
	var viewport := SubViewport.new()
	viewport.size = IMAGE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	var c := Creature.new()
	stage.add_child(c)
	var result: Dictionary = c.load_genome(FileAccess.get_file_as_string(BUILD_DIR + row.id + ".json"))
	if not result.ok:
		printerr("%s: genome build failed: %s" % [row.id, result.get("error", "")])
		viewport.free()
		return false
	# Full geometry bounds include all limbs and tendrils, unlike the body radius test.
	var bounds := c.rest_aabb()
	var center := bounds.get_center()
	var extent := maxf(.5, bounds.size.length())
	if row.id == "globo":
		c.position.y = extent * .12
		center.y += c.position.y
	var ground_colour := Color(row.habitat)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = ground_colour.lightened(.18)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#dbe2e2")
	environment.environment.ambient_light_energy = .65
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(environment)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * extent * 12.0
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = ground_colour
	floor_mat.roughness = 1.0
	floor_mesh.material_override = floor_mat
	floor_mesh.position = Vector3(center.x, minf(0.0, bounds.position.y) - .02, center.z)
	stage.add_child(floor_mesh)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_color = Color("#fff0d6")
	key.light_energy = 1.5
	key.shadow_enabled = true
	stage.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 145, 0)
	fill.light_color = Color("#b9d1e5")
	fill.light_energy = .55
	stage.add_child(fill)
	c.set_sun_direction(-key.global_basis.z)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.position = center + Vector3(1.3, .65, 1.55).normalized() * extent * 2.5
	camera.look_at(center, Vector3.UP)
	# Fit all eight corners in camera space, with 15% breathing room on each side.
	var half_x := 0.0
	var half_y := 0.0
	var inverse := camera.global_transform.affine_inverse()
	for i in 8:
		var corner := bounds.position + Vector3(bounds.size.x if i & 1 else 0.0, bounds.size.y if i & 2 else 0.0, bounds.size.z if i & 4 else 0.0) + c.position
		var projected := inverse * corner
		half_x = maxf(half_x, absf(projected.x))
		half_y = maxf(half_y, absf(projected.y))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = maxf(half_y, half_x / (float(IMAGE_SIZE.x) / IMAGE_SIZE.y)) * 2.6
	camera.near = .01
	camera.far = extent * 8.0
	camera.current = true
	# Wait for skeleton/material uploads and a completed draw before reading the texture.
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	var path := output.path_join(str(row.id) + ".jpg")
	var error := picture.save_jpg(path, .94)
	viewport.free()
	if error != OK:
		printerr("%s: JPG write failed: %s" % [row.id, error_string(error)])
		return false
	print("Saved " + path)
	return true
