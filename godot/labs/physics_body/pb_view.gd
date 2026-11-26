extends Node3D
## Draws a lab creature (A163): a sphere per body node, a capsule-like link to its parent, limbs as links and a foot marker
## (dark = planted, light = in swing). Read-only on the body.

var body
var spheres: Array = []
var links: Array = []
var limb_links: Array = []
var feet: Array = []
var _mat: StandardMaterial3D
var _dark: StandardMaterial3D
var _light: StandardMaterial3D
var _cyl: CylinderMesh
var _sph: SphereMesh

func _init(b, col: Color) -> void:
	body = b
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = col
	_mat.roughness = 0.75
	var limb := StandardMaterial3D.new()
	limb.albedo_color = col.darkened(0.25)
	limb.roughness = 0.8
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.1, 0.1, 0.12)
	_light = StandardMaterial3D.new()
	_light.albedo_color = Color(0.95, 0.95, 0.4)
	_cyl = CylinderMesh.new()
	_cyl.top_radius = 1.0
	_cyl.bottom_radius = 1.0
	_cyl.height = 1.0
	_cyl.radial_segments = 10
	_cyl.rings = 1
	_sph = SphereMesh.new()
	_sph.radius = 1.0
	_sph.height = 2.0
	_sph.radial_segments = 14
	_sph.rings = 8
	for k in b.nn:
		var s := MeshInstance3D.new()
		s.mesh = _sph
		s.material_override = _mat
		add_child(s)
		spheres.append(s)
		var l := MeshInstance3D.new()
		l.mesh = _cyl
		l.material_override = _mat
		add_child(l)
		links.append(l)
	for L in b.limbs:
		var arr: Array = []
		for j in L.segs.size():
			var m := MeshInstance3D.new()
			m.mesh = _cyl
			m.material_override = limb
			add_child(m)
			arr.append(m)
		limb_links.append(arr)
		var f := MeshInstance3D.new()
		f.mesh = _sph
		f.material_override = _dark
		add_child(f)
		feet.append(f)

static func place(mi: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.0005:
		mi.visible = false
		return
	mi.visible = true
	var yn := d / ln
	var xn := yn.cross(Vector3.RIGHT)
	if xn.length() < 0.05:
		xn = yn.cross(Vector3.FORWARD)
	xn = xn.normalized()
	var zn := xn.cross(yn)
	mi.transform = Transform3D(Basis(xn * r, d, zn * r), (a + b) * 0.5)

func refresh() -> void:
	var b = body
	for k in b.nn:
		var s: MeshInstance3D = spheres[k]
		s.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * b.rad[k]), b.pos[k])
		var pk: int = b.par[k]
		if pk >= 0:
			place(links[k], b.pos[pk], b.pos[k], minf(b.rad[k], b.rad[pk]) * 0.9)
		else:
			links[k].visible = false
	for i in b.limbs.size():
		var L = b.limbs[i]
		var n: int = L.segs.size()
		var lr: float = clampf(b.unit * 0.13 * (1.0 if n == 2 else 0.7), 0.02, 0.07)
		for j in n:
			place(limb_links[i][j], L.joints[j], L.joints[j + 1], lr * (1.0 - 0.45 * float(j) / float(n)))
		var f: MeshInstance3D = feet[i]
		f.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lr * 1.4), L.foot)
		f.material_override = _dark if L.planted else _light
