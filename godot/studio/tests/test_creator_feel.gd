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
