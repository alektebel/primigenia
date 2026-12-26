extends RefCounted
## Writes the action layer's part values into the real rig's hook nodes (docs/godot/PLAN-actions.md 1.4.5,
## constants from web/creature/rig.js lines 469-475). Stateless: every hook is written every frame.

const EYE_TURN := 0.5             # rad: past this the pupil goes under the lid. STARTING VALUE
const GAPE := {"pico": 0.7, "romo": 0.6, "fauces": 0.6}

## act: {parts: {jaw, tremble, lids, sacs, display, arms, inflate, time}, ...}
static func apply_parts(c, act: Dictionary) -> void:
	var p: Dictionary = act.parts
	var t: float = p.time
	var jaw_a: float = 0.06 + 0.75 * (float(p.jaw) + float(p.tremble))
	for e in c.parts + c.native:
		var h: Dictionary = e.hooks
		if h.is_empty():
			continue
		var side := float(e.side)
		if h.has("jaw") and h.jaw is Node3D:
			var gape: float = GAPE.get(str(e.type), 1.0)
			h.jaw.rotation.x = 0.06 + (jaw_a - 0.06) * gape
			var gape_max := float(h.jaw.get_meta("gape_max", 0.0))   # a skull mouth names its own largest opening (mouth_looks.gd `gape`)
			if gape_max > 0.0:
				h.jaw.rotation.x = gape_max * clampf((jaw_a - 0.06) / 0.75, 0.0, 1.0)
			h.jaw.rotation.y = float(p.get("jaw_side", 0.0))   # a chewing jaw swings sideways (cine_pose.gd)
			if h.jaw.has_meta("bone"):   # mouth v3: the jaw is a bone of the skeleton; the node above carries the rigid parts (teeth, tongue)
				var sk: Skeleton3D = h.jaw.get_meta("skeleton")
				var jb: int = h.jaw.get_meta("bone")
				sk.set_bone_pose_rotation(jb, sk.get_bone_rest(jb).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, h.jaw.rotation.y) * Quaternion(Vector3.RIGHT, h.jaw.rotation.x))
		if h.has("pinch"):
			for q in h.pinch:
				q.rotation.y = float(q.get_meta("sx", 1.0)) * (0.25 - jaw_a * 1.1)
		if h.has("lid") and h.lid.has_meta("lid_segments"):
			var blink := clampf(float(p.lids), 0, 1)
			var alert := float(p.get("alert", 0))
			h.lid.set_blend_shape_value(0, blink * (1.0 - alert))
			h.lid.set_blend_shape_value(1, alert)
		elif h.has("lid"):
			h.lid.rotation.x = -0.3 + 1.5 * float(p.lids)
		if h.has("gaze"):   # the globe turns under its lids towards a world point, as far as an eye goes
			var g := Vector3.ZERO
			if p.has("gaze_at"):
				var d: Vector3 = (h.gaze.get_parent() as Node3D).global_transform.affine_inverse() * (p.gaze_at as Vector3)
				g = Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, maxf(d.z, 0.001)), 0)
				g = g.limit_length(EYE_TURN) * float(p.get("gaze", 0.0))
			h.gaze.rotation = g
		if h.has("ear") and h.ear is Node3D:
			_ear(h.ear, e, p, t)
		elif h.has("sway") and h.sway is Node3D and h.sway != h.get("jaw"):
			var disp := -1.0
			h.sway.rotation.x = sin(t * 2.2 + float(e.t) * 9.0) * 0.12 * (1.0 - float(p.still)) + disp * 0.5 * float(p.display)
		if h.has("wing"):
			var d: float = p.display
			h.wing.rotation.z = 0.12 + 0.8 * d
			h.wing.rotation.y = lerpf(0.32, 0.12, d)
		if h.has("sacs"):
			for sac in h.sacs:
				sac.scale = Vector3.ONE * (1.0 + 0.35 * float(p.sacs))
		if h.has("arm"):
			h.arm.rotation.x = 1.0 * float(p.arms)
	var s: float = p.inflate
	c.body_root.scale = Vector3.ONE * (1.0 + s)
	var com: Vector3 = act.get("com", Vector3.ZERO)
	c.body_root.position = Vector3(0, c.ground_offset, 0) - s * Vector3(0, com.y, com.z)

static func reset(c) -> void:
	apply_parts(c, {"parts": {"jaw": 0.0, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})


## Ears (oreja.gd, hook "ear"): look-only life, no sim read. The node turns about the hinge inside the mound, in the ear's own frame
## (x forward, y up, z out: so both ears use the same signs). Each ear has its own phase: a slow swivel, now and then a quick flick
## (more when the animal stands still), folded back while it moves (the `still` channel is 0) and flat against the head when it
## trembles (hurt, afraid), perked forward when it displays or attends (the `display` channel).
## Not wired: singing and listening have no channel in `parts`, so the ear cannot perk for them without a new action channel.
static func _ear(node: Node3D, e: Dictionary, p: Dictionary, t: float) -> void:
	var ph := float(e.index) * 1.7 + float(e.side) * 2.3
	var still := clampf(float(p.still), 0.0, 1.0)
	var x := sin(t * .7 + ph) * sin(t * 1.9 + ph * 1.3)
	var burst := pow(maxf(x - .45, 0.0) / .55, 2.0)
	var flick := burst * .22 * sin(t * 26.0 + ph) * (.4 + .6 * still)
	var swivel := .06 * sin(t * .6 + ph)
	var nod := .04 * sin(t * .9 + ph * 2.0)
	var run := 1.0 - still
	var hurt := clampf(float(p.tremble) * 1.4, 0.0, 1.0)
	var alert := clampf(float(p.display), 0.0, 1.0)
	var back := run * .38 + hurt * .6 - alert * .2
	node.rotation = Vector3(nod + flick * .5 + run * .1 + hurt * .15 - alert * .1, swivel + flick - back, 0.0)
