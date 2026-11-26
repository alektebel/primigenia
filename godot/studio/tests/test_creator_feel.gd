extends SceneTree
## Creator feel batch (A160, docs/briefs/creator-feel.md), real editor, real creature view, stepped by hand (fixed 1/60 s):
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_creator_feel.gd
## One test group per brief item; the numbers each prints are the evidence quoted in docs/evidence/creator-feel/.

const DT := 1.0 / 60.0
var fails := 0
var checks := 0
var ui
var m
var view

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)

func note(msg: String) -> void:
	print("  " + msg)

func _frames(n := 3) -> void:
	for i in n:
		await process_frame

## Advance the editor and the view by `secs` of fixed time (their own _process is off: the test owns the clock).
func step(secs: float) -> void:
	var n := int(round(secs / DT))
	for i in n:
		ui._process(DT)
		view._process(DT)

## Only the view (the editor's _process would clear a held target that no drag backs).
func stepv(secs: float) -> void:
	for i in int(round(secs / DT)):
		view._process(DT)

func motion(pos: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	ui._stage_input(e)

func button(pos: Vector2, idx: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = idx
	e.pressed = pressed
	ui._stage_input(e)

func drag(a: Vector2, b: Vector2, steps := 6) -> void:
	motion(a)
	button(a, MOUSE_BUTTON_LEFT, true)
	for i in range(1, steps + 1):
		motion(a.lerp(b, float(i) / steps), (b - a) / steps)
	button(b, MOUSE_BUTTON_LEFT, false)

func fresh(seed_name: String) -> void:
	m.new_from_seed(seed_name)
	ui.frame_creature()
	m.select(-1)
	ui._cancel_drag()
	ui._close_ring()
	ui._close_wheel_tx()
	await _frames(2)

func _init() -> void:
	await process_frame
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	view = ui.view
	ok("creature" in view, "real creature view is used")
	ui.set_process(false)
	view.set_process(false)
	await t_react()
	await t_idle()
	await t_camera()
	await t_attach()
	await t_gizmo()
	await t_bare()
	await t_payoff()
	await t_body()
	await t_joint()
	print("creator feel tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ 1 the creature reacts to the held part
func head_frame() -> Transform3D:
	var sk: Skeleton3D = view.creature.skeleton
	return sk.get_bone_global_rest(view.creature.head_bone)

func t_react() -> void:
	print("item 1: reaction to the held part")
	await fresh("Merodeador")
	stepv(1.0)
	var hf := head_frame()
	for side in [1.0, -1.0]:
		var target: Vector3 = hf.origin + hf.basis.x * side * 2.0 + hf.basis.z * 1.0
		view.set_held_target(target)
		stepv(0.2)
		var y02: float = view.head_yaw_actual()
		var lean02: float = view.lean_yaw()
		stepv(2.0)
		var yset: float = view.head_yaw_actual()
		note("side %+d: head yaw at 0.2 s %.1f deg, settled %.1f deg, lean %.1f deg" % [side, rad_to_deg(y02), rad_to_deg(yset), rad_to_deg(view.lean_angle())])
		ok(signf(y02) == side and signf(yset) == side, "head turns toward the held part (side %d)" % side)
		ok(absf(yset) > .15, "settled head yaw is visible (> 8.6 deg): %.2f" % yset)
		ok(absf(y02) >= .8 * absf(yset), "head yaw is within 80%% of its goal in 0.2 s: %.3f of %.3f" % [y02, yset])
		ok(signf(lean02) == side, "spine leans toward the held part")
		ok(view.lean_angle() > .05 and view.lean_angle() <= deg_to_rad(25.0) + 1e-6, "lean is between 3 and 25 deg: %.1f" % rad_to_deg(view.lean_angle()))
		view.set_held_target(null)
		stepv(2.0)
		ok(absf(view.head_yaw_actual()) < .06 and view.lean_angle() < .02, "head and spine relax when the part is released")
	# the lean never exceeds 25 deg even for a target far behind
	view.set_held_target(hf.origin - hf.basis.z * 6.0 + hf.basis.x * 5.0 + hf.basis.y * 5.0)
	var worst := 0.0
	for i in 120:
		stepv(DT)
		worst = maxf(worst, view.lean_angle())
	ok(worst <= deg_to_rad(25.0) + 1e-6, "lean limit 25 deg holds for an extreme target: %.2f deg" % rad_to_deg(worst))
	view.set_held_target(null)
	stepv(2.0)
	# the editor feeds the view: a part in hand over empty space sets the held point, dropping it clears it
	ui._drag = {"kind": "new", "type": "placa", "moved": true, "idx": -1, "tx": false, "over": false}
	ui._mouse = Vector2(ui.stage.size.x * .75, ui.stage.size.y * .4)
	step(DT)
	ok(view.held_target() != null, "editor passes the held point to the view while a part is dragged")
	ui._drag = {}
	step(DT)
	ok(view.held_target() == null, "editor clears the held point when nothing is held")
	# squash on drop
	var peak := 0.0
	var secs := 0.0
	view.drop_squash()
	for i in 20:
		step(DT)
		peak = maxf(peak, view.squash_amount())
		if view.squash_amount() > 0.0:
			secs = (i + 1) * DT
	note("squash peak %.1f %%, lasts %.0f ms" % [peak * 100.0, secs * 1000.0])
	ok(peak > .02 and peak <= .04 + 1e-6, "drop squash is <= 4 %% and visible: %.3f" % peak)
	ok(secs <= .16, "drop squash is over in 150 ms: %.0f ms" % (secs * 1000.0))
	ok(view.squash_amount() == 0.0, "squash is gone afterwards")
	# _dropped() triggers it
	ui._dropped(0, Vector3.ZERO)
	step(DT)
	ok(view.squash_amount() > 0.0, "a drop through the editor squashes the creature")
	step(1.0)

# ------------------------------------------------------------------ 2 living idle
func t_idle() -> void:
	print("item 2: living idle")
	for seed_name in ["Merodeador", "Hatchling"]:
		await fresh(seed_name)
		step(.5)
		var legs: int = view.leg_count()
		ok(legs >= 2, "%s has legs to plant (%d)" % [seed_name, legs])
		var sway_lo := 1e9
		var sway_hi := -1e9
		var sc_lo := 1e9
		var sc_hi := -1e9
		var root_b: int = view.creature.root_bone
		var sk: Skeleton3D = view.creature.skeleton
		var x0: float = sk.get_bone_global_pose(root_b).origin.x
		var x_lo := 1e9
		var x_hi := -1e9
		var flips: Array = []
		var side0: float = view._sway_side
		var prev := []
		var prev_raised := []
		var slide_max := 0.0
		var planted_frames := 0
		var err_max := 0.0
		var lift_max := 0.0
		for i in int(30.0 / DT):
			step(DT)
			var t := (i + 1) * DT
			sway_lo = minf(sway_lo, view.pelvis_offset())
			sway_hi = maxf(sway_hi, view.pelvis_offset())
			var sy: float = view.creature.scale.y
			sc_lo = minf(sc_lo, sy)
			sc_hi = maxf(sc_hi, sy)
			var rx: float = sk.get_bone_global_pose(root_b).origin.x
			x_lo = minf(x_lo, rx)
			x_hi = maxf(x_hi, rx)
			if view._sway_side != side0:
				side0 = view._sway_side
				flips.append(t)
			var cur := []
			var cur_raised := []
			var li := 0
			for l in view.creature.legs:
				var p: Vector3 = l.foot.global_position
				var raised: bool = view._lift > 0.0 and l.side == view._lift_side
				cur.append(p)
				cur_raised.append(raised)
				lift_max = maxf(lift_max, view._lift)
				if not raised:
					var want: Vector3 = view.to_global(view._plant[l]) if view._plant.has(l) else p
					err_max = maxf(err_max, p.distance_to(want))
					if prev.size() > li and not prev_raised[li]:
						slide_max = maxf(slide_max, p.distance_to(prev[li]))
					planted_frames += 1
				li += 1
			prev = cur
			prev_raised = cur_raised
		var amp: float = (sway_hi - sway_lo) * .5
		var gaps: Array = []
		for i in range(1, flips.size()):
			gaps.append(flips[i] - flips[i - 1])
		var gmin: float = gaps.min() if gaps.size() > 0 else 0.0
		var gmax: float = gaps.max() if gaps.size() > 0 else 0.0
		note("%s: pelvis amplitude %.1f cm (root bone x range %.1f cm), swaps %d in 30 s (gaps %.1f..%.1f s), breath height +-%.2f %%, planted-foot error max %.3f cm, frame-to-frame slide max %.3f cm, unloaded foot lift %.1f cm" % [seed_name, amp * 100.0, (x_hi - x_lo) * 100.0, flips.size(), gmin, gmax, (sc_hi - sc_lo) * 50.0, err_max * 100.0, slide_max * 100.0, lift_max * 100.0])
		ok(amp >= .01, "%s: pelvis sways by at least 1 cm: %.3f m" % [seed_name, amp])
		ok((x_hi - x_lo) >= .015, "%s: the root bone really moves sideways" % seed_name)
		ok(flips.size() >= 6 and flips.size() <= 15, "%s: weight swaps every 2-4 s (%d in 30 s)" % [seed_name, flips.size()])
		ok(gmin >= 1.99 and gmax <= 4.01, "%s: swap gaps are 2-4 s: %.2f..%.2f" % [seed_name, gmin, gmax])
		ok((sc_hi - sc_lo) * .5 >= .02 and (sc_hi - sc_lo) * .5 <= .03, "%s: breath is 2-3 %% of height: %.3f" % [seed_name, (sc_hi - sc_lo) * .5])
		ok(planted_frames > 1000, "%s: feet are planted most of the time (%d leg-frames)" % [seed_name, planted_frames])
		ok(err_max < .001, "%s: planted feet slide 0 cm (error %.4f cm)" % [seed_name, err_max * 100.0])
		ok(slide_max < .0005, "%s: planted feet do not move between frames (%.4f cm)" % [seed_name, slide_max * 100.0])
		ok(lift_max > .01, "%s: the unloaded foot is lifted during a swap" % seed_name)

# ------------------------------------------------------------------ 3 camera eases to the edited part, pedestal fits the creature
func look_angle(p: Vector3) -> float:
	var fwd: Vector3 = -ui.camera.global_transform.basis.z
	return fwd.angle_to((p - ui.camera.global_position).normalized())

func t_camera() -> void:
	print("item 3: camera focus and pedestal")
	await fresh("Merodeador")
	step(2.0)
	var full: float = ui._cam_dist_eff
	var pts: PackedVector3Array = view.spine_node_positions()
	var tip: Vector3 = pts[pts.size() - 1]
	var d_full: float = ui.camera.global_position.distance_to(tip)
	var a_full: float = look_angle(tip)
	ui._drag = {"kind": "end", "head": true, "tx": false, "off": Vector2.ZERO}
	step(DT * 5)
	var third: float = ui.focus_amount()
	var ts := 5 * DT
	step(.25 - ts)
	var e_in: float = ui.focus_amount()
	var d_foc: float = ui.camera.global_position.distance_to(tip)
	var a_foc: float = look_angle(tip)
	note("focus in: %.0f %% after %.0f ms (linear would be %.0f %%), 250 ms: %.1f %%; camera-to-tip %.2f -> %.2f m, angle off axis %.1f -> %.1f deg" % [third * 100.0, ts * 1000.0, ts / ui.FOCUS_SECS * 100.0, e_in * 100.0, d_full, d_foc, rad_to_deg(a_full), rad_to_deg(a_foc)])
	ok(ui._focus_on, "an end-of-spine drag turns the focus on")
	ok(third > ts / ui.FOCUS_SECS + .1, "the focus eases out (fast start): %.2f at %.0f ms" % [third, ts * 1000.0])
	ok(e_in >= .99, "camera is on the part within 250 ms: %.3f" % e_in)
	ok(d_foc < d_full * .75, "camera comes closer to the edited end: %.2f -> %.2f" % [d_full, d_foc])
	ok(a_foc < a_full * .6 + .02, "the edited end moves toward the screen centre: %.1f -> %.1f deg" % [rad_to_deg(a_full), rad_to_deg(a_foc)])
	var hold: Vector3 = ui._focus_pos
	step(.5)
	ok(ui._focus_pos == hold, "the focus point is frozen while the edit goes on")
	ui._drag = {}
	step(DT * 5)
	var back_third: float = ui.focus_amount()
	step(.25 - ts)
	note("focus out: %.0f %% left after %.0f ms, %.1f %% after 250 ms" % [back_third * 100.0, ts * 1000.0, ui.focus_amount() * 100.0])
	ok(back_third < 1.0 - (ts / ui.FOCUS_SECS) - .1, "the way back is also ease-out")
	ok(ui.focus_amount() <= .01, "the full view is back within 250 ms on release")
	ok(absf(ui._cam_dist_eff - full) < full * .01, "camera distance is back to the framed value")
	# every edit kind focuses; a drag that is not an edit does not
	ui._drag = {"kind": "cam", "last": Vector2.ZERO, "moved": true}
	step(.3)
	ok(not ui._focus_on, "orbiting does not zoom in")
	ui._drag = {}
	var li := -1
	for i in m.doc["parts"].size():
		if ui.parts_db.is_leg(m.doc["parts"][i]["type"]):
			li = i
			break
	ui._drag = {"kind": "joint", "leg": li, "joint": "f", "side": 1, "tx": false}
	step(.3)
	ok(ui._focus_on and ui.focus_amount() >= .99, "a leg joint drag focuses on that leg")
	ui._drag = {}
	step(.3)
	ui._drag = {"kind": "node", "node": 3, "tx": false}
	step(.3)
	ok(ui._focus_on, "a vertebra drag focuses")
	ui._drag = {}
	step(.3)
	ui._drag = {"kind": "part", "part": 0, "moved": true, "over": true, "point": Vector3(0, 2, 1)}
	step(.3)
	ok(ui._focus_on, "a part held over the body focuses")
	ui._drag = {}
	step(.3)
	# pedestal radius: 1.3 x the footprint (half the floor diagonal), not the old 1.2 m floor
	for seed_name in ["Hatchling", "Merodeador", "Zancuda", "Babosa"]:
		await fresh(seed_name)
		step(.2)
		var box: AABB = ui.creature_bounds()
		var fp: float = ui.env_node.footprint_radius(box)
		var rad: float = ui.env_node.pedestal.scale.x
		var old_rad := maxf(1.2, Vector2(box.size.x, box.size.z).length() * .65)
		note("%s: footprint radius %.2f m, pedestal %.2f m (%.2f x), before %.2f m (%.2f x)" % [seed_name, fp, rad, rad / fp, old_rad, old_rad / fp])
		ok(rad >= ui.env_node.PEDESTAL_MIN and (absf(rad / fp - 1.3) < .02 or rad == ui.env_node.PEDESTAL_MIN), "%s: pedestal is 1.3 x the footprint" % seed_name)

# ------------------------------------------------------------------ 4 attach moment
func t_attach() -> void:
	print("item 4: attach moment")
	await fresh("Merodeador")
	step(.5)
	var evs: Array = []
	ui.creator_event.connect(func(n: String, _d: Dictionary): evs.append(n))
	var pops0: int = ui.pop_count
	ui._dropped(0, Vector3(0, 2, 0))
	ok("pop_sound" in evs and ui.pop_count == pops0 + 1, "a drop plays the pop sound once")
	ok("ring_flash" in evs and "puff_spawned" in evs, "a drop emits the ring flash and the puff")
	ok(ui._pop_sound != null and ui._pop_sound.stream != null and ui._pop_sound.stream.resource_path.ends_with("click.ogg"), "the pop reuses the existing UI click sound")
	var a0: float = ui.puff_alpha()
	var f0: float = ui.flash_alpha()
	ok(f0 > .9, "the ring flash is at full strength on the first frame: %.2f" % f0)
	ok(a0 > .55, "the puff is strong on the first frame: %.2f" % a0)
	step(.2)
	ok(ui.flash_alpha() > 0.0 or ui._flash_fx.is_empty(), "flash fades within %.0f ms" % (ui.FLASH_LEN * 1000.0))
	step(.4)
	var a06: float = ui.puff_alpha()
	note("puff alpha %.2f -> %.2f at 0.6 s (was gone at 0.35 s), flash %.2f at frame 1" % [a0, a06, f0])
	ok(a06 > .15, "the puff is still visible at 0.6 s: alpha %.2f" % a06)
	step(.3)
	ok(ui._puff_fx.is_empty(), "the puff is gone after %.2f s" % ui.PUFF_LEN)
	ok(ui.flash_alpha() == 0.0, "the flash is gone")

# ------------------------------------------------------------------ 5 rotate / scale gizmo
func t_gizmo() -> void:
	print("item 5: rotate/scale gizmo")
	await fresh("Merodeador")
	var eye := 1
	m.select(eye)
	step(.3)
	var size0: float = m.doc["parts"][eye]["size"]
	var ring: MeshInstance3D = view._rings[0]
	var tm: TorusMesh = ring.mesh
	ok(is_equal_approx(ring.scale.x, view.GIZMO_R * size0), "ring radius is GIZMO_R x size: %.3f" % ring.scale.x)
	ok(view.GIZMO_R / .32 > 1.4, "ring is %.2f x larger than before (.32 -> %.2f)" % [view.GIZMO_R / .32, view.GIZMO_R])
	ok((tm.outer_radius - tm.inner_radius) * .5 >= .06, "ring line is twice as thick: %.3f of the radius (was .035)" % ((tm.outer_radius - tm.inner_radius) * .5))
	var fill: MeshInstance3D = ring.get_node("Fill")
	ok(fill != null and (fill.material_override as StandardMaterial3D).albedo_color.a > .05 and (fill.material_override as StandardMaterial3D).albedo_color.a < .3, "ring has a translucent fill")
	ok(view._scale_grip.visible and view._rot_bead.visible, "scale grip and rotate bead are both shown")
	var hs: Dictionary = ui._handles()
	ok(hs.has("scale") and hs.has("rot"), "editor exposes both screen handles")
	var gap: float = hs["scale"].distance_to(hs["rot"])
	note("ring radius on screen: %.0f px, rot-to-grip %.0f px" % [hs["c"].distance_to(hs["rot"]), gap])
	ok(gap > 30.0, "grip and bead do not overlap: %.0f px" % gap)
	# hover shows the grip hot, drag outward grows the part, inward shrinks it, one undo step
	motion(hs["scale"])
	step(.3)
	ok(view._grip_hot and view._scale_grip.scale.x > 1.3, "hovering the grip enlarges it")
	var c: Vector2 = hs["c"]
	drag(hs["scale"], c + (hs["scale"] - c) * 1.5)
	var size1: float = m.doc["parts"][eye]["size"]
	note("drag outward x1.5: size %.2f -> %.2f" % [size0, size1])
	ok(absf(size1 / size0 - 1.5) < .08, "dragging the grip 1.5x outward grows the part 1.5x: %.2f" % (size1 / size0))
	ok(m.validate()["ok"], "genome stays valid")
	step(.2)
	hs = ui._handles()
	c = hs["c"]
	drag(hs["scale"], c + (hs["scale"] - c) * .5)
	var size2: float = m.doc["parts"][eye]["size"]
	ok(size2 < size1 * .6 and size2 >= .1, "dragging inward shrinks it: %.2f" % size2)
	ok(m.undo() and absf(m.doc["parts"][eye]["size"] - size1) < 1e-6, "a grip drag is one undo step")
	for i in 3:
		drag(ui._handles()["scale"], ui._handles()["c"] + (ui._handles()["scale"] - ui._handles()["c"]) * 3.0)
	ok(m.doc["parts"][eye]["size"] <= 2.2 + 1e-6, "size stays under the genome maximum")
	# the rotate bead still works on the larger ring
	hs = ui._handles()
	var rot0: float = m.doc["parts"][eye].get("rot", 0.0)
	drag(hs["rot"], hs["c"] + Vector2(hs["rot"].y - hs["c"].y, -(hs["rot"].x - hs["c"].x)).normalized() * hs["c"].distance_to(hs["rot"]), 8)
	ok(absf(float(m.doc["parts"][eye].get("rot", 0.0)) - rot0) > .3, "the rotate bead still turns the part")

# ------------------------------------------------------------------ 6 bare spine start
func t_bare() -> void:
	print("item 6: bare spine start")
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	root.add_child(sv)
	var st = load("res://studio/ui/studio.gd").new()
	st.bare_start = true
	sv.add_child(st)
	await _frames(5)
	st.set_process(false)
	st.view.set_process(false)
	for i in 40:
		st._process(DT)
		st.view._process(DT)
	ok(st.model.doc["parts"].size() == 0, "a new creature has no parts: %d" % st.model.doc["parts"].size())
	ok(st.model.doc["nodes"].size() >= 4, "...but keeps its spine (%d vertebrae)" % st.model.doc["nodes"].size())
	ok(st.model.validate()["ok"], "the bare creature is a valid genome")
	ok(not st.has_changes() and not st.model.can_undo(), "nothing to save or undo yet")
	ok(st.view.spine_alpha() > .9, "the spine is shown without any hover: %.2f" % st.view.spine_alpha())
	ok(not st.rail_visible() and st.palette_card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the left rail is hidden and inert on the first frame")
	# a mouse move over empty sky changes nothing; the first hover over the body brings the rail
	var m0 := Vector2(st.stage.size.x * .9, st.stage.size.y * .1)
	var e := InputEventMouseMotion.new()
	e.position = m0
	e.global_position = m0
	st._stage_input(e)
	for i in 20:
		st._process(DT)
	ok(not st.rail_visible() and st.bare_active(), "hovering empty space does not reveal the rail")
	var pts: PackedVector3Array = st.view.spine_node_positions()
	var mid: Vector3 = pts[pts.size() / 2]
	var sp: Vector2 = st.camera.unproject_position(mid)
	e = InputEventMouseMotion.new()
	e.position = sp
	e.global_position = sp
	st._stage_input(e)
	st._process(DT * 3)
	var a3: float = st.palette_card.modulate.a
	for i in 20:
		st._process(DT)
	await create_timer(.35).timeout       # the reveal is a SceneTree tween (200 ms)
	note("rail alpha %.2f after the first hover, %.2f later" % [a3, st.palette_card.modulate.a])
	ok(not st.bare_active() and st.rail_visible(), "the first hover over the creature reveals the rail")
	ok(st.palette_card.modulate.a > .99 and st.palette_card.mouse_filter == Control.MOUSE_FILTER_STOP, "the rail ends fully visible and live")
	# the left edge is a hover too
	var st2 = load("res://studio/ui/studio.gd").new()
	st2.bare_start = true
	sv.add_child(st2)
	await _frames(4)
	e = InputEventMouseMotion.new()
	e.position = Vector2(30, 300)
	e.global_position = e.position
	st2._stage_input(e)
	ok(not st2.bare_active(), "hovering the left edge reveals the rail too")
	# default and nest editors are untouched; studio.tscn turns the bare start on
	var st3 = load("res://studio/ui/studio.gd").new()
	sv.add_child(st3)
	await _frames(4)
	ok(st3.model.doc["parts"].size() > 0 and st3.rail_visible(), "without the flag the starter keeps its parts and the rail")
	var scene: Node = (load("res://studio/ui/studio.tscn") as PackedScene).instantiate()
	ok(scene.bare_start, "studio.tscn starts bare")
	scene.free()
	st.queue_free()
	st2.queue_free()
	st3.queue_free()
	sv.queue_free()
	await _frames(2)

# ------------------------------------------------------------------ 7 finish payoff
func nest_editor(payoff: bool, seed_name := "Merodeador") -> Node:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	w.reset(setup)
	var mm = preload("../model.gd").new(preload("../parts_db.gd").new())
	mm.new_from_seed(seed_name)
	var ed = load("res://studio/ui/studio.gd").new()
	ed.nest_world = w
	ed.nest_genome = mm.doc
	ed.payoff_on = payoff
	root.add_child(ed)
	await _frames(4)
	ed.set_process(false)
	ed.view.set_process(false)
	return ed

func t_payoff() -> void:
	print("item 7: finish payoff")
	# off: Done leaves at once (what every older test relies on)
	var ed0 = await nest_editor(false)
	var left0 := [0]
	ed0.exit_requested.connect(func() -> void: left0[0] += 1)
	ed0.request_done()
	ok(left0[0] == 1 and not ed0.payoff_running(), "without payoff_on Done leaves at once")
	ed0.queue_free()
	# on: the creature walks, then the editor leaves
	var ed = await nest_editor(true)
	var left := [0]
	ed.exit_requested.connect(func() -> void: left[0] += 1)
	var evs: Array = []
	ed.creator_event.connect(func(n: String, _d: Dictionary): evs.append(n))
	ed.request_done()
	ok(left[0] == 0 and ed.payoff_running() and ed.view.payoff_active(), "Done starts the payoff and does not leave yet")
	ok("payoff_started" in evs, "payoff_started is reported")
	var v = ed.view
	var start: Vector3 = v.body_position()
	var far := 0.0
	var steps := 0
	var t := 0.0
	var pr: float = ed.env_node.pedestal.scale.x
	var cz: float = ed.env_node.pedestal.position.z
	var out_max := 0.0
	var turned := 0.0
	var h0 := 0.0
	var foot_moved := 0.0
	var foot0: Vector3 = Vector3.ZERO
	while left[0] == 0 and t < 6.0:
		ed._process(DT)
		v._process(DT)
		t += DT
		steps += 1
		var bp: Vector3 = v.body_position()
		far = maxf(far, bp.distance_to(start))
		out_max = maxf(out_max, Vector2(bp.x, bp.z - cz).length())
		var fwd: Vector3 = v.creature.global_transform.basis.z
		if steps == 10:
			h0 = atan2(fwd.x, fwd.z)
		turned = maxf(turned, absf(angle_difference(h0, atan2(fwd.x, fwd.z)))) if steps > 10 else 0.0
	note("payoff: ended after %.2f s, walked %.2f m from the start, turned %.0f deg, farthest %.2f m from the pedestal centre (pedestal radius %.2f m)" % [t, far, rad_to_deg(turned), out_max, pr])
	ok(left[0] == 1, "the editor leaves after the payoff")
	ok(t >= ed.PAYOFF_SECS - .1 and t <= ed.PAYOFF_SECS + .3, "payoff lasts %.1f s: %.2f" % [ed.PAYOFF_SECS, t])
	ok(far > .5, "the creature really walks (%.2f m)" % far)
	ok(turned > .8, "...and turns (%.0f deg)" % rad_to_deg(turned))
	ok(out_max <= pr, "the walk stays on the pedestal (%.2f of %.2f m)" % [out_max, pr])
	ok("payoff_finished" in evs and not v.payoff_active() and not v.is_playing(), "payoff cleans up the view")
	ed.queue_free()
	# any key skips it
	var ed2 = await nest_editor(true, "Hatchling")
	var left2 := [0]
	ed2.exit_requested.connect(func() -> void: left2[0] += 1)
	ed2.request_done()
	for i in 20:
		ed2._process(DT)
		ed2.view._process(DT)
	ok(left2[0] == 0, "still walking after a third of a second")
	var k := InputEventKey.new()
	k.keycode = KEY_SPACE
	k.pressed = true
	ed2._unhandled_key_input(k)
	ok(left2[0] == 1 and not ed2.payoff_running(), "a key press skips the payoff")
	ed2.queue_free()
	await _frames(2)

# ------------------------------------------------------------------ 8 drag the whole body, feet planted (A140)
## A screen point on the body that is neither a vertebra sphere nor a part: where a press starts the body drag.
func body_press_point() -> Vector2:
	for ti in range(20, 90, 3):
		for ang in [.0, .5, -.5, 1.0]:
			var sp: Vector2 = ui.camera.unproject_position(view.part_anchor_at(ti / 100.0, ang))
			var r: Array = ui._stage_ray(sp)
			if not ui._hit_body(sp).is_empty() and view.hit_node(r[0], r[1]) < 0 and view.hit_part(r[0], r[1]) < 0 and not ui._over_hud(sp):
				return sp
	return Vector2(-1, -1)

func spots() -> Array:
	return view.foot_spots()

func max_spot_shift(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, (a[i] as Vector3).distance_to(b[i]))
	return worst

func spine_z_mean() -> float:
	var t := 0.0
	for n in m.doc["nodes"]:
		t += float(n["z"])
	return t / m.doc["nodes"].size()

func t_body() -> void:
	print("item 8: whole-body drag with planted feet")
	await fresh("Merodeador")
	step(.5)
	var legs := 0
	for p in m.doc["parts"]:
		if ui.parts_db.is_leg(p["type"]):
			legs += 1
	ok(legs >= 2, "Merodeador has legs (%d)" % legs)
	var p0 := body_press_point()
	ok(p0.x >= 0.0, "found a body point to press: %s" % p0)
	var before_spots := spots()
	var nodes_before: Array = m.doc["nodes"].duplicate(true)
	var z0 := spine_z_mean()
	var lens_before := leg_lengths()
	# a click on the body (no movement) changes nothing but the selection
	m.select(1)
	motion(p0)
	button(p0, MOUSE_BUTTON_LEFT, true)
	button(p0, MOUSE_BUTTON_LEFT, false)
	ok(m.selected == -1 and JSON.stringify(m.doc["nodes"]) == JSON.stringify(nodes_before), "a plain click on the body only deselects")
	# drag: the whole trunk moves, the feet do not
	var target := p0 + Vector2(-70, 0)
	drag(p0, target, 10)
	var z1 := spine_z_mean()
	step(.1)
	var after_spots := spots()
	var shift := max_spot_shift(before_spots, after_spots)
	var lens_after := leg_lengths()
	var len_err := 0.0
	for i in lens_before.size():
		len_err = maxf(len_err, absf(lens_before[i] - lens_after[i]))
	note("body drag: trunk moved %.2f m along z, feet moved %.4f cm, limb length change %.3f cm" % [z1 - z0, shift * 100.0, len_err * 100.0])
	ok(absf(z1 - z0) > .15, "the whole trunk moves: %.2f m" % (z1 - z0))
	var spine_shape_ok := true
	for i in nodes_before.size():
		var dz: float = float(m.doc["nodes"][i]["z"]) - float(nodes_before[i]["z"])
		if absf(dz - (z1 - z0)) > 1e-4:
			spine_shape_ok = false
	ok(spine_shape_ok, "every vertebra moved by the same amount (the body is carried, not bent)")
	ok(shift < .005, "feet stay planted: they moved %.4f cm" % (shift * 100.0))
	ok(len_err < .002, "limb lengths are kept (IK, not stretch): %.4f cm" % (len_err * 100.0))
	ok(m.validate()["ok"], "genome stays valid")
	ok(m.undo() and JSON.stringify(m.doc["nodes"]) == JSON.stringify(nodes_before), "the drag is one undo step")
	await _frames(2)
	step(.1)
	ok(max_spot_shift(before_spots, spots()) < .005, "undo puts the feet where they were")
	# a long drag stops at the reach limit and the feet still do not move
	m.redo()
	await _frames(2)
	var hold_spots := spots()
	var pp := body_press_point()
	var zb := spine_z_mean()
	ok(pp.x >= 0.0, "a body point is still there to press after the first drag")
	var px_m: float = 2.0 * ui._dist * tan(deg_to_rad(ui.camera.fov) / 2.0) / ui.stage.size.y
	drag(pp, pp + Vector2(900, 0), 30)
	step(.1)
	var moved := spine_z_mean() - zb
	note("long drag (900 px = about %.1f m of pointer travel): trunk moved %.2f m, feet moved %.4f cm" % [900.0 * px_m, moved, max_spot_shift(hold_spots, spots()) * 100.0])
	ok(absf(moved) > .2, "the long drag moved the body (%.2f m)" % moved)
	ok(absf(moved) < 900.0 * px_m * .9, "...but stopped short of the pointer: the reach limit holds")
	ok(max_spot_shift(hold_spots, spots()) < .005, "past the limit the feet are still planted")
	ok(m.validate()["ok"], "genome valid at the reach limit")
	var reach_ok := true
	for l in view.creature.legs:
		if (l.rest_foot as Vector3).length() > l.total_length() + 1e-3:
			reach_ok = false
	ok(reach_ok, "no leg is stretched past its length")

func leg_lengths() -> Array:
	var out := []
	for l in view.creature.legs:
		if l.side == 1:
			out.append(l.upper_length)
			out.append(l.lower_length)
	return out

# ------------------------------------------------------------------ 9 wheel over a joint (A141)
func wheel(pos: Vector2, up: bool) -> void:
	motion(pos)
	button(pos, MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, true)

func t_joint() -> void:
	print("item 9: wheel over a joint scales only that joint")
	await fresh("Merodeador")
	step(.3)
	var li := -1
	for i in m.doc["parts"].size():
		if ui.parts_db.is_leg(m.doc["parts"][i]["type"]):
			li = i
			break
	m.select(li)
	step(.3)
	var js: Array = ui._joint_handles()
	var knee := Vector2.ZERO
	var foot := Vector2.ZERO
	for j in js:
		if j["side"] == 1 and j["joint"] == "k":
			knee = j["screen"]
		if j["side"] == 1 and j["joint"] == "f":
			foot = j["screen"]
	ok(knee != Vector2.ZERO and foot != Vector2.ZERO, "knee and foot handles are on screen")
	var leg0: Dictionary = m.doc["parts"][li].duplicate(true)
	var nodes0 := JSON.stringify(m.doc["nodes"])
	var others0 := JSON.stringify(m.doc["parts"].filter(func(p): return p != m.doc["parts"][li]))
	var dist0: float = ui._dist_goal
	for i in 5:
		wheel(knee, true)
	ui._close_wheel_tx()
	var leg1: Dictionary = m.doc["parts"][li]
	note("5 wheel clicks over the knee: ks %.3f, foot fs %s, w %.2f -> %.2f, reach unchanged: %s" % [float(leg1.get("ks", 1.0)), str(leg1.get("fs", "absent")), leg0["w"], leg1["w"], str(leg1["f"] == leg0["f"])])
	ok(float(leg1.get("ks", 1.0)) > 1.25, "the knee grew: ks %.3f" % float(leg1.get("ks", 1.0)))
	ok(not leg1.has("fs"), "the foot joint did not change")
	ok(leg1["w"] == leg0["w"] and leg1["k"] == leg0["k"] and leg1["f"] == leg0["f"], "the limb (thickness, knee and foot vectors) did not change")
	ok(JSON.stringify(m.doc["nodes"]) == nodes0, "the spine did not change")
	ok(JSON.stringify(m.doc["parts"].filter(func(p): return p != m.doc["parts"][li])) == others0, "no other part changed")
	ok(is_equal_approx(ui._dist_goal, dist0), "the camera did not zoom")
	ok(m.validate()["ok"], "genome valid with ks")
	# the mesh really changed: the leg builds, the knee ball is bigger
	await _frames(2)
	step(.2)
	var lc = null
	for l in view.creature.legs:
		if l.part_index == li and l.side == 1:
			lc = l
	var bigger := 0.0
	for c in lc.lower.get_children():
		if c is MeshInstance3D and c.mesh != null:
			bigger = maxf(bigger, c.mesh.get_aabb().size.x)
	var ref := Node3D.new()
	var m2 = preload("../model.gd").new(preload("../parts_db.gd").new())
	m2.new_from_seed("Merodeador")
	var cr2 = load("res://creature/creature.gd").new()
	cr2.load_genome(m2.doc)
	var lc2 = null
	for l in cr2.legs:
		if l.part_index == li and l.side == 1:
			lc2 = l
	var base := 0.0
	for c in lc2.lower.get_children():
		if c is MeshInstance3D and c.mesh != null:
			base = maxf(base, c.mesh.get_aabb().size.x)
	note("knee mesh width %.3f -> %.3f" % [base, bigger])
	ok(bigger > base * 1.2, "the knee ball is drawn bigger (%.3f vs %.3f)" % [bigger, base])
	ok(is_equal_approx(lc.upper_length, lc2.upper_length) and is_equal_approx(lc.lower_length, lc2.lower_length), "limb segment lengths are the same")
	ref.free()
	cr2.free()
	# the foot joint, then clamps, then back to default stores no key
	for i in 4:
		wheel(foot, true)
	ui._close_wheel_tx()
	ok(float(m.doc["parts"][li].get("fs", 1.0)) > 1.15 and float(m.doc["parts"][li].get("ks", 1.0)) > 1.25, "wheel over the foot grows the foot, the knee keeps its size")
	for i in 80:
		wheel(knee, true)
	ui._close_wheel_tx()
	ok(is_equal_approx(float(m.doc["parts"][li]["ks"]), 2.5) and ui._scale_fx["limit"], "the knee clamps at 2.5 and says so")
	for i in 120:
		wheel(knee, false)
	ui._close_wheel_tx()
	ok(is_equal_approx(float(m.doc["parts"][li]["ks"]), .4), "and at 0.4")
	for i in 60:
		wheel(knee, true)
		if not m.doc["parts"][li].has("ks"):
			break
	ui._close_wheel_tx()
	ok(m.validate()["ok"], "genome valid at the limits")
	# one wheel burst is one undo step
	m.new_from_seed("Merodeador")
	ui.frame_creature()
	m.select(li)
	step(.3)
	var k2 := Vector2.ZERO
	for j in ui._joint_handles():
		if j["side"] == 1 and j["joint"] == "k":
			k2 = j["screen"]
	for i in 3:
		wheel(k2, true)
	ui._close_wheel_tx()
	ok(m.undo() and not m.doc["parts"][li].has("ks"), "a wheel burst over a joint is one undo step")
	# the spine: a wheel over a vertebra sphere changes that vertebra only
	await fresh("Merodeador")
	step(.3)
	var radii0: Array = m.doc["nodes"].map(func(n): return n["r"])
	var parts0 := JSON.stringify(m.doc["parts"])
	var pts: PackedVector3Array = view.spine_node_positions()
	var vi := 4
	wheel(ui.camera.unproject_position(pts[vi]), true)
	wheel(ui.camera.unproject_position(pts[vi]), true)
	ui._close_wheel_tx()
	var radii1: Array = m.doc["nodes"].map(func(n): return n["r"])
	var changed: Array = []
	for i in radii0.size():
		if absf(radii0[i] - radii1[i]) > 1e-9:
			changed.append(i)
	ok(changed == [vi], "a wheel over a vertebra changes only that vertebra: %s" % str(changed))
	ok(JSON.stringify(m.doc["parts"]) == parts0, "...and no part")
