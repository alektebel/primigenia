extends Node3D
## Debug overlay of the movement eval (replay and contact sheets). One draw per frame from the recorded sample of the case:
##   foot dots        green = planted (stance), orange = swing; the stick joins the foot to the controller's target
##   yellow cross     the foot target (the controller's IK goal: loco_controller pose.feet)
##   cyan cross       the foot home (where the controller wants this foot at rest, on the ground)
##   white arrow      the C root: the core position (sim tick) and the heading
##   violet polygon   the support polygon (hull of the planted feet on the ground); the dot is the centre of mass projected on the ground,
##                    green inside the polygon and red outside
##   red ring + text  a fault in this frame: the leg (or the body) that tripped the check, with the check's name and value
## `hits_by_frame` is built by hits_by_frame(): {frame: [{check, leg, value}]}, from motion_eval_core._broken(..., with_idx = true).

var _mi := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _labels: Array = []
var enabled := true

func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.render_priority = 10
	_mi.mesh = _mesh
	_mi.material_override = m
	_mi.top_level = true
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)

static func hits_by_frame(broken: Dictionary) -> Dictionary:
	var out := {}
	for chk in broken:
		var b: Dictionary = broken[chk]
		if not bool(b.get("broken", false)) or not b.has("hits"):
			continue
		for h in b.hits:
			var f := int(h[0])
			if f < 0:
				continue
			if not out.has(f):
				out[f] = []
			out[f].append({"check": chk, "leg": int(h[1]), "value": float(h[2])})
	return out

func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(b)

func _cross(p: Vector3, size: float, c: Color) -> void:
	_line(p - Vector3(size, 0, 0), p + Vector3(size, 0, 0), c)
	_line(p - Vector3(0, 0, size), p + Vector3(0, 0, size), c)
	_line(p - Vector3(0, size, 0), p + Vector3(0, size, 0), c)

func _ring(p: Vector3, rad: float, c: Color) -> void:
	var prev := p + Vector3(rad, 0, 0)
	for i in range(1, 17):
		var a := TAU * float(i) / 16.0
		var q := p + Vector3(cos(a) * rad, 0, sin(a) * rad)
		_line(prev, q, c)
		prev = q

func _label(i: int, text: String, at: Vector3, size: float) -> Label3D:
	while _labels.size() <= i:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color(1, 0.35, 0.3)
		l.outline_size = 8
		l.top_level = true
		add_child(l)
		_labels.append(l)
	var lb: Label3D = _labels[i]
	lb.visible = true
	lb.text = text
	lb.pixel_size = size
	lb.global_position = at
	return lb

## Draws frame `fi` of the recording in ctx (motion_eval_core.open). `ground` is the course height callable.
func show_frame(ctx: Dictionary, fi: int, hits: Dictionary) -> void:
	_mesh.clear_surfaces()
	for l in _labels:
		(l as Label3D).visible = false
	var rec: Dictionary = ctx.rec
	if not enabled or fi < 0 or fi >= rec.states.size():
		return
	var ground: Callable = ctx.r.ground
	var scale_m := 0.08 * maxf(float(ctx.host.height()), 0.4)
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var nl: int = ctx.snap.size()
	var planted := []
	for j in nl:
		var f: Vector3 = rec.foot[fi][j]
		var up: bool = rec.contact[fi][j] == 1
		var col := Color(0.3, 1, 0.3) if up else Color(1, 0.6, 0.15)
		_cross(f, scale_m, col)
		_line(f, rec.target[fi][j], Color(1, 0.9, 0.2, 0.8))
		_cross(rec.target[fi][j], scale_m * 0.8, Color(1, 0.95, 0.1))
		_cross(rec.home[fi][j], scale_m * 0.8, Color(0.2, 0.9, 1.0))
		_line(rec.home[fi][j], rec.home[fi][j] + Vector3.UP * scale_m * 2.0, Color(0.2, 0.9, 1.0))
		if up:
			planted.append(Vector2(f.x, f.z))
	# the C root and heading
	var cp: Vector3 = rec.core[fi]
	var yaw := float(rec.yaw[fi])
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var base := Vector3(cp.x, float(ground.call(cp.x, cp.z)) + 0.03, cp.z)
	_ring(base, scale_m * 1.5, Color.WHITE)
	_line(base, base + fwd * scale_m * 8.0, Color.WHITE)
	_line(base + fwd * scale_m * 8.0, base + fwd * scale_m * 6.5 + fwd.cross(Vector3.UP) * scale_m * 1.2, Color.WHITE)
	_line(base + fwd * scale_m * 8.0, base + fwd * scale_m * 6.5 - fwd.cross(Vector3.UP) * scale_m * 1.2, Color.WHITE)
	# the support polygon and the projected centre of mass
	var com: Vector3 = rec.pcom[fi]
	var cg := Vector3(com.x, float(ground.call(com.x, com.z)) + 0.03, com.z)
	var hull: Array = ctx.mod.hull2(planted) if ctx.has("mod") else []
	var inside := false
	if hull.size() >= 3:
		for k in hull.size():
			var u: Vector2 = hull[k]
			var w: Vector2 = hull[(k + 1) % hull.size()]
			_line(Vector3(u.x, float(ground.call(u.x, u.y)) + 0.03, u.y), Vector3(w.x, float(ground.call(w.x, w.y)) + 0.03, w.y), Color(0.75, 0.4, 1.0))
		inside = ctx.mod._in_hull(planted, Vector2(com.x, com.z), 0.0)
	_cross(cg, scale_m * 1.2, Color(0.3, 1, 0.3) if inside else Color(1, 0.2, 0.2))
	# the faults of this frame
	var texts := []
	for h in hits.get(fi, []):
		var at: Vector3 = rec.root[fi]
		var j := int(h.leg)
		if j >= 0 and j < nl:
			at = rec.foot[fi][j]
		_ring(at, scale_m * 2.5, Color(1, 0.1, 0.1))
		_cross(at, scale_m * 3.0, Color(1, 0.1, 0.1))
		texts.append([at, "%s %s %.3f" % [h.check, ("L%d" % j) if j >= 0 else "body", h.value]])
	_mesh.surface_end()
	var i := 0
	for tx in texts:
		_label(i, tx[1], (tx[0] as Vector3) + Vector3.UP * scale_m * 5.0 * (1.0 + float(i) * 0.6), scale_m * 0.025)
		i += 1
