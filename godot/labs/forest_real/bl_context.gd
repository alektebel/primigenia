class_name BLContext
extends Node3D
## Real 4 km Star crop outside Terrain3D; 16 m backdrop mesh, no invented far mountains.
## Unrefined context is for the silhouette. The detailed crop remains the checked surface.
var built := false
var heights: PackedFloat32Array
var n := 0
var cell := 1.0
var origin := Vector2.ZERO

func _height(x: float,z: float) -> float:
	var u := clampf((x-origin.x)/cell,0,n-1.001)
	var v := clampf((z-origin.y)/cell,0,n-1.001)
	var i := int(u)
	var j := int(v)
	var k := j*n+i
	return lerpf(lerpf(heights[k],heights[k+1],u-i),lerpf(heights[k+n],heights[k+n+1],u-i),v-j)

func build(data: BLData) -> void:
	var bytes := FileAccess.get_file_as_bytes("res://data/crops/%s/context.crop.gz" % data.crop).decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
	if bytes.size()<28:
		push_error("Missing context crop; run make_crops.sh")
		return
	n=bytes.decode_u32(12)
	cell=bytes.decode_float(16)
	origin=Vector2(bytes.decode_float(20),bytes.decode_float(24))
	heights=bytes.slice(28,28+n*n*4).to_float32_array()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SIDE := 249
	for j in SIDE:
		for i in SIDE:
			var x := -1984.0+i*16.0
			var z := -1984.0+j*16.0
			var wx := x+data.origin.x
			var wz := z+data.origin.y
			var y := _height(wx,wz)
			# Stitch the shared 512 m border to the detailed heightfield.
			if maxf(absf(x),absf(z))<=512.0:
				y=data.h(x,z)
			verts.append(Vector3(x,y,z))
			normals.append(Vector3(_height(wx-2,wz)-_height(wx+2,wz),4,_height(wx,wz-2)-_height(wx,wz+2)).normalized())
	for j in SIDE-1:
		for i in SIDE-1:
			var x := -1984.0+(i+.5)*16.0
			var z := -1984.0+(j+.5)*16.0
			if absf(x)<512 and absf(z)<512:
				continue
			var a := j*SIDE+i
			indices.append_array([a,a+1,a+SIDE,a+1,a+SIDE+1,a+SIDE])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi := MeshInstance3D.new()
	mi.mesh=mesh
	var mat := ShaderMaterial.new()
	mat.shader=load("res://shaders/bl_context.gdshader")
	mat.set_shader_parameter("world_origin",data.origin)
	mat.set_shader_parameter("rock_tex",load("res://assets/biome/strata_ah.webp"))
	mat.set_shader_parameter("clay_tex",load("res://assets/pbr/dry_soil_ah.webp"))
	mi.material_override=mat
	add_child(mi)
	built = true
