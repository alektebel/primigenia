class_name BLTerrain
extends Node3D
## Reuses Terrain3D geometry/imports. The override keeps the shipped MIT vertex path;
## the portable material include receives world position, normal and lab masks only.
var terrain: Terrain3D
var context: BLContext
const SETS := ["strata", "talus", "sand", "dry_soil", "gravel"]

func build(data: BLData, camera: Camera3D) -> void:
	terrain = Terrain3D.new()
	terrain.name = "StarCrop"
	var assets := Terrain3DAssets.new()
	# Override owns its samplers; one asset satisfies Terrain3D's geometry/debug setup.
	var asset := Terrain3DTextureAsset.new()
	asset.id = 0
	asset.albedo_texture = load("res://assets/biome/strata_ah.webp")
	asset.normal_texture = load("res://assets/biome/strata_nr.webp")
	assets.set_texture_asset(0, asset)
	terrain.assets = assets
	var mat := Terrain3DMaterial.new()
	mat.world_background = 0
	mat.show_checkered = false
	mat.auto_shader_enabled = false
	var source := FileAccess.get_file_as_string("res://addons/terrain_3d/extras/shaders/lightweight.gdshader")
	var shader := Shader.new()
	shader.code = source.substr(0, source.find("void fragment()")) + FileAccess.get_file_as_string("res://shaders/bl_fragment.gdshaderinc")
	mat.shader_override = shader
	mat.shader_override_enabled = true
	terrain.material = mat
	terrain.vertex_spacing = 1.0
	terrain.mesh_lods = 7
	terrain.mesh_size = 48
	terrain.collision_mode = 0
	terrain.set_camera(camera)
	add_child(terrain)
	var images: Array[Image] = [data.height_image(), data.control_image(), data.color_image()]
	terrain.data.import_images(images, Vector3(-512, 0, -512), 0.0, 1.0)
	mat.set_shader_param("bl_origin", data.origin)
	mat.set_shader_param("bl_rules", data.rules)
	for i in SETS.size():
		var dir := "pbr" if i == 3 else "biome"
		mat.set_shader_param("bl_" + SETS[i], load("res://assets/%s/%s_ah.webp" % [dir, SETS[i]]))
	mat.set_shader_param("bl_rock_nr", load("res://assets/biome/strata_nr.webp"))
	mat.set_shader_param("bl_sand_nr", load("res://assets/biome/sand_nr.webp"))
	mat.set_shader_param("bl_clay_nr", load("res://assets/pbr/dry_soil_nr.webp"))
	print("BL texel density: strata 409.6; talus/sand/gravel 409.6 effective (512 source at 0.8/m); dry soil 409.6 px/m")

	context = BLContext.new()
	add_child(context)
	context.build(data)
