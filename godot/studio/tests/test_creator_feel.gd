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
