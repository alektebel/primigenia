extends RefCounted
## Writes the action layer's part values into the real rig's hook nodes (docs/godot/PLAN-actions.md 1.4.5,
## constants from web/creature/rig.js lines 469-475). Stateless: every hook is written every frame.

const WingLooks := preload("res://creature/wing_looks.gd")
const GAPE := {"pico": 0.7, "romo": 0.6, "fauces": 0.6}

## act: {parts: {jaw, tremble, lids, sacs, display, arms, inflate, time}, ...}
static func apply_parts(c, act: Dictionary) -> void:
	var p: Dictionary = act.parts
	var t: float = p.time
	var jaw_a: float = 0.06 + 0.75 * (float(p.jaw) + float(p.tremble))
	for e in c.parts:
		var h: Dictionary = e.hooks
		if h.is_empty():
			continue
		var side := float(e.side)
		if h.has("jaw") and h.jaw is Node3D:
			var gape: float = GAPE.get(str(e.type), 1.0)
			h.jaw.rotation.x = 0.06 + (jaw_a - 0.06) * gape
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
		if h.has("ear") and h.ear is Node3D:
			_ear(h.ear, e, p, t)
		elif h.has("sway") and h.sway is Node3D and h.sway != h.get("jaw"):
			var disp := -1.0
			h.sway.rotation.x = sin(t * 2.2 + float(e.t) * 9.0) * 0.12 * (1.0 - float(p.still)) + disp * 0.5 * float(p.display)
		if h.has("wing"):
			var d: float = p.display
			# Our wings rest folded on the body and open with the display; the older sails only tilt.
			var folded := 1.0 - clampf(d * 1.25, 0.0, 1.0) if h.wing.has_meta("wing_meshes") else 0.0
			h.wing.rotation.z = (0.12 + 0.8 * d) * (1.0 - folded)
			h.wing.rotation.y = lerpf(0.32, 0.12, d) * (1.0 - folded)
			WingLooks.set_fold(h.wing, folded)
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
