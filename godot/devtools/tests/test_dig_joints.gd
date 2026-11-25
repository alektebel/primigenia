extends RefCounted
# Dig look: no leg joint rises above the spine or crosses the trunk, no knee flips, no sole goes under the ground, on starter B (the body
# the owner plays), the hero, the hexapod, the mite and an 8-leg body, in all three versions, flat and on the 20 and 30 degree zoo ramps.
# The rig is real (the zoo drives it headless); see devtools/zoo/dig_probe.gd for what is measured.

const Probe := preload("res://devtools/zoo/dig_probe.gd")
const BODIES := ["startB", "hero", "hexapod", "mite", "centipede"]

func run(t):
	await t.process_frame                  # the rigs finish building on the first frame
	for b in BODIES:
		for ver in Probe.DigAnim.VERSIONS:
			for ramp in [-1, 1, 2]:
				var r: Dictionary = Probe.run(t.root, b, ver, ramp, 2.5)
				var tag := "%s %s %.0f deg" % [b, ver.left(1), r.deg]
				t.check(r.frames > 40 and r.legs > 0, "%s: the dig ran (%d frames, %d legs)" % [tag, r.frames, r.legs])
				t.check(r.joint_above_cm <= 0.5, "%s: no knee or ankle above the spine line at its attachment (%.1f cm)" % [tag, r.joint_above_cm])
				t.check(r.cross_cm <= 0.0, "%s: no knee through the trunk to the other side (%.1f cm)" % [tag, r.cross_cm])
				t.check(r.flips == 0, "%s: no knee pole flip (%d frames)" % [tag, r.flips])
				t.check(r.foot_min_cm >= -1.5, "%s: no sole under the visual ground (%.1f cm)" % [tag, r.foot_min_cm])
				t.check(r.head_min_cm > 5.0, "%s: the head stays above the ground (%.0f cm)" % [tag, r.head_min_cm])
