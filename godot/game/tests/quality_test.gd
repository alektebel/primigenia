extends SceneTree
# A266.6 (docs/briefs/alpha-shell.md): which tier a machine gets, the guard's rule driven with made-up frame times (never real timing: this machine is shared), and
# the numbers of the bench report.   godot --headless --path godot --script res://game/tests/quality_test.gd
const NAMES := {
	3: ["NVIDIA GeForce RTX 5060 Laptop GPU/PCIe/SSE2", "NVIDIA GeForce GTX 1060 6GB/PCIe/SSE2", "NVIDIA GeForce GTX 1660 Ti", "AMD Radeon RX 7900 XTX (radeonsi, navi31)", "AMD Radeon RX 6600", "AMD Radeon RX 9070 XT", "Intel(R) Arc(TM) A770 Graphics", "ANGLE (NVIDIA, NVIDIA GeForce RTX 3070 Direct3D11 vs_5_0 ps_5_0)"],
	2: ["NVIDIA GeForce GTX 970/PCIe/SSE2", "NVIDIA GeForce GTX 1050 Ti", "Radeon RX 580 Series", "AMD Radeon RX 6400"],
	1: ["", "Mesa Intel(R) UHD Graphics 620 (KBL GT2)", "Intel(R) HD Graphics 4000", "Mesa Intel(R) Iris(R) Xe Graphics (TGL GT2)", "Intel(R) Arc(TM) Graphics", "Intel(R) Arc(TM) 140V GPU (16GB)",
		"AMD Radeon Graphics (radeonsi, renoir, LLVM 19)", "AMD Radeon(TM) Vega 8 Graphics", "AMD Radeon 780M Graphics", "AMD Radeon(TM) R7 Graphics", "ATI Radeon HD 5450", "NVIDIA GeForce GT 710/PCIe/SSE2",
		"NVIDIA GeForce MX150/PCIe/SSE2", "NV166", "Qualcomm Adreno X1-85", "Something new from 2027"]}
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
	print("  ok " if ok else "FAIL: ", what)
	return ok

func _initialize() -> void:
	_run.call_deferred()

func _feed(g, ms: float, seconds: float, spike_every := 0, spike := 0.0) -> int:
	var steps := 0
	var t := 0.0
	var i := 0
	while t < seconds * 1000.0:
		i += 1
		var x := spike if spike_every > 0 and i % spike_every == 0 else ms
		t += x
		if g.feed(x):
			g.step_down()
			steps += 1
	return steps

func _run() -> void:
	var Q = load("res://game/quality.gd")
	var RC = load("res://game/render_choice.gd")
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.quality = "auto"
	game.settings.quality_learnt = {}
	print("== which tier")
	for tier in NAMES:
		for n in NAMES[tier]:
			check(Q.auto_tier(n) == tier, "%d: '%s'" % [tier, n])
			check(RC.strong_enough(n) == (tier == 3), "   Forward+ only for the high tier")
	check(Q.is_software("Microsoft Basic Render Driver"), "Windows without a driver is software")
	check(Q.auto_tier("llvmpipe (LLVM 23.1.4, 256 bits)") == 2, "software GL in a tool or a test: medium, as its older pictures")
	check(Q.resolve("low", "NVIDIA GeForce RTX 5060") == 1 and Q.resolve("high", "") == 3, "the setting wins over the name")
	game.settings.quality = "low"
	check(Q.tier() == 1 and load("res://creature/exemplars.gd").low_detail(), "tier 1 also builds the creatures' light parts")
	var beast = load("res://creature/creature.gd").new()
	beast.load_genome(game._read_genome(game.STARTER_FILES[game.STARTER]))
	var hidden: int = load("res://game/actors/actor_host.gd").hide_tiny(beast)
	var parts: Array = beast.find_children("*", "MeshInstance3D", true, false)
	check(hidden > 20 and hidden < parts.size(), "tier 1: %d of the starter's %d meshes are not drawn far away" % [hidden, parts.size()])
	check(parts.all(func(p): return p.visibility_range_end == 0.0 or p.visibility_range_end >= 25.0), "none of them within 25 m")
	beast.free()
	game.settings.quality = "auto"
	print("== the guard")
	var G = load("res://game/frame_guard.gd")
	var run := func(ms: float, seconds: float, every := 0, spike := 0.0) -> int:
		var g = G.new()
		g.tier = 2
		var n := _feed(g, ms, seconds, every, spike)
		g.free()
		return n
	check(run.call(16.7, 600.0) == 0, "60 fps for ten minutes: nothing")
	check(run.call(33.4, 600.0) == 0, "locked at 30 fps: nothing")
	check(run.call(16.7, 600.0, 40, 400.0) == 0, "60 fps with a 0.4 s hitch every 40 frames: nothing")
	check(run.call(60.0, 19.0) == 0, "slow for 19 s after the entry: still waiting")
	check(run.call(60.0, 21.0) == 1, "slow for 21 s: one step")
	check(run.call(60.0, 600.0) == 3, "slow for ten minutes: three steps and no more")
	check(run.call(700.0, 60.0) == 0, "too few frames to judge: nothing")
	var g = G.new()
	g.tier = 2
	_feed(g, 16.7, 11.0)
	check(_feed(g, 60.0, 7.0) == 0 and _feed(g, 16.7, 30.0) == 0, "7 slow seconds between fast ones: nothing")
	_feed(g, 60.0, 15.2)
	check(g.level == 1 and _feed(g, 8.0, 300.0) == 0 and g.level == 1, "after a step a fast game stays where it is: it never goes up")
	check(not g.feed(5000.0) and _feed(g, 60.0, 9.0) == 0, "after a gap (sleep, hidden window) it waits again")
	g.free()
	g = G.new()
	g.tier = 1
	_feed(g, 60.0, 21.0)
	check(g.level == 2, "the light tier has no shadows to give up: the scale at once")
	g.free()
	check(not G.wanted({"quality": "auto"}), "never in tests")
	var last := 9.0
	for l in G.LEVELS:
		check(float(l.scale) <= last, "each step draws no more than the one before")
		last = l.scale
	print("== what it learns")
	var gpu := "NVIDIA GeForce GTX 1050"
	Q.remember(gpu, 2, 1, true)
	Q.remember(gpu, 2, 2, false)
	check(Q.resolve("auto", gpu) == 2 and int(game.settings.quality_learnt.strikes) == 1, "one bad launch: the next one starts as before")
	Q.remember(gpu, 2, 1, true)
	check(Q.resolve("auto", gpu) == 1, "two bad launches: one tier lower")
	check(Q.resolve("auto", "NVIDIA GeForce RTX 5060") == 3, "another card: forgotten")
	check(Q.start_level(gpu, 1) == 0, "the lower tier starts at full scale")
	Q.remember(gpu, 1, 2, true)
	check(Q.resolve("auto", gpu) == 1 and Q.start_level(gpu, 1) == 2, "and if that was slow as well, with the scale it needed")
	Q.remember("", 1, 2, true)
	Q.remember("", 1, 3, true)
	check(Q.resolve("auto", "Unknown") == 1 and Q.start_level("", 1) == 3, "a light machine keeps its scale")
	game.settings.quality_learnt = {}
	print("== the bench's numbers")
	var B = load("res://game/bench.gd")
	var ms := PackedFloat32Array()
	for i in 198:
		ms.append(10.0)
	ms.append(50.0)
	ms.append(70.0)
	var s: Dictionary = B.stats(ms)
	check(s.frames == 200 and is_equal_approx(s.avg_ms, 10.5) and is_equal_approx(s.low_ms, 60.0), "average %.2f, 1 %% low %.1f" % [s.avg_ms, s.low_ms])
	check(B.asked() == "" and B.VIEWS.size() * (B.VIEW_S + B.SETTLE_S) == 60.0, "60 s, and only when asked")
	print("quality: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
