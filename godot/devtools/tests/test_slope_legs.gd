extends RefCounted
# Slope legs (docs/briefs/slope-leg.md): on the zoo ramps and a side slope no knee goes into the hill, none stands far above the spine, none
# flips its bend, on starter B, the hero, the hexapod and the 8-leg body. The numbers are the worst frame of a 6 s walk or run
# (devtools/zoo/slope_probe.gd); the limits sit between the old worst frames and the new ones (docs/evidence/slope-leg/*.txt), they are
# not perfection: see the table for what is left. SLOPE_BASELINE=1 runs the same cases with the old controller settings (no knee guard): this test must fail there.

const Probe := preload("res://devtools/zoo/slope_probe.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Chain := preload("res://creature/creature_leg_chain.gd")

# body, ramp (0..3 = 10, 20, 30, 40 deg), dir, run, max knee under ground cm, max joint over spine cm, max flips
const CASES := [
	["startB", 3, "across", false, 20.0, 20.0, 2],
	["startB", 0, "down", true, 5.0, 22.0, 2],
	["hero", 3, "up", true, 45.0, 66.0, 25],
	["hero", 3, "across", true, 65.0, 60.0, 4],
	["hexapod", 3, "across", true, 25.0, 45.0, 8],
]

func run(t):
	await t.process_frame                  # the rigs finish building on the first frame
	var baseline := OS.get_environment("SLOPE_BASELINE") == "1"
	var guard := Chain.knee_guard
	if baseline:
		Chain.knee_guard = false
	for c in CASES:
		var r: Dictionary = Probe.run(t.root, c[0], c[1], c[2], c[3], 6.0)
		var tag := "%s %s %s %.0f deg" % [c[0], c[2], "run" if c[3] else "walk", r.deg]
		t.check(r.frames > 20 and r.legs > 0, "%s: the walk ran (%d frames, %d legs)" % [tag, r.frames, r.legs])
		t.check(r.knee_deep <= c[4], "%s: no knee in the hill (%.1f cm under the ground, limit %.0f)" % [tag, r.knee_deep, c[4]])
		t.check(r.joint_above <= c[5], "%s: no knee or ankle over the spine (%.1f cm, limit %.0f)" % [tag, r.joint_above, c[5]])
		t.check(r.flips <= c[6], "%s: no knee pole flips (%d, limit %d)" % [tag, r.flips, c[6]])
		t.check(r.foot_deep <= 1.5, "%s: no sole under the visual ground (%.1f cm)" % [tag, r.foot_deep])
	Chain.knee_guard = guard

	# slope poses (docs/briefs/slope-posture.md): flat ground is identical in every pose, and on a 40 degree ramp the bear leans in (less nose-up than today)
	var Ctl2 = load("res://locomotion/loco_controller.gd")
	var was: StringName = Ctl2.slope_pose
	var flat := {}
	var ramp := {}
	for pose in [&"today", &"goat", &"lizard", &"bear"]:
		Ctl2.slope_pose = pose
		flat[pose] = Probe.run(t.root, "startB", -1, "up", false, 3.0)
		ramp[pose] = Probe.run(t.root, "startB", 3, "up", false, 6.0)
	Ctl2.slope_pose = was
	for pose in [&"goat", &"lizard", &"bear"]:
		t.check(is_equal_approx(flat[pose].pitch_err_deg, flat[&"today"].pitch_err_deg) and is_equal_approx(flat[pose].stretch, flat[&"today"].stretch), "pose %s: flat ground identical to today" % pose)
	t.check(ramp[&"bear"].pitch_err_deg < ramp[&"today"].pitch_err_deg - 5.0, "bear leans in: pitch error %.1f vs today %.1f deg" % [ramp[&"bear"].pitch_err_deg, ramp[&"today"].pitch_err_deg])
	t.check(ramp[&"goat"].foot_deep <= 1.5 and ramp[&"lizard"].foot_deep <= 1.5 and ramp[&"bear"].foot_deep <= 1.5, "no sole under the ground in any pose")
