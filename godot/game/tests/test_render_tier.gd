extends RefCounted
# RenderTier.lit() decision table (I1-1 step 2): lit by default only in Forward+, CPORE_LIT=0|1 overrides either way.

func run(t) -> void:
	for row in [["forward_plus", "", true], ["forward_plus", "0", false], ["forward_plus", "1", true],
			["gl_compatibility", "", false], ["gl_compatibility", "1", true], ["gl_compatibility", "0", false],
			["mobile", "", false], ["gl_compatibility", "2", false], ["forward_plus", "x", true]]:
		t.eq(RenderTier.decide_lit(row[0], row[1]), row[2], "decide_lit(%s, '%s')" % [row[0], row[1]])
