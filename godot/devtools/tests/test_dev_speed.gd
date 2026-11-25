extends RefCounted
# Dev switches (P3 299e28, 79d9ea): the F9 x1/x2/x5 cycle and the infinite-stamina toggle (logged HEAL ops, replayable, off in harnesses).

const StageWorld := preload("res://game/stage/stage_world.gd")
const TimeControl := preload("res://devtools/time_control.gd")
const InfiniteStamina := preload("res://devtools/infinite_stamina.gd")

func _world() -> Node:
	var sw = StageWorld.new()
	sw.reset(CporeWorld.default_setup(42))
	sw.input_provider = func() -> Dictionary:
		return {"verb": 3, "hx": 5000, "hz": 20000, "sprint": 1}
	return sw

func _run(sw, n: int) -> void:
	while sw.hashes.size() < n:
		sw.step_once()

func run(t) -> void:
	# --- F9 cycle ---
	var sw = _world()
	var tc = TimeControl.new()
	tc.bind(sw)
	var seen := []
	for i in 4:
		tc.cycle()
		seen.append(sw.timescale)
	t.eq(seen, [2.0, 5.0, 1.0, 2.0], "the cycle key goes x1 -> x2 -> x5 -> x1")
	tc.set_timescale(0.5)
	tc.cycle()
	t.eq(sw.timescale, 1.0, "from another speed the cycle goes to x1")
	tc.set_timescale(5.0)
	sw.achieved_scale = 5.0
	t.eq(tc.text(), "x5", "chip says x5")
	# x5 runs five times the ticks per frame, each a fixed 0.1 s tick
	var a = _world()
	var b = _world()
	b.timescale = 5.0
	var na: int = a.advance(0.2)
	var nb: int = b.advance(0.2)
	t.eq([na, nb], [2, 10], "x5 steps 5x the fixed ticks (never a bigger dt)")
	tc.free()
	t.check(InputMap.has_action("time_cycle") and InputMap.action_get_events("time_cycle")[0].physical_keycode == KEY_F9, "time_cycle is F9")

	# --- infinite stamina: defaults ---
	t.eq(InfiniteStamina.default_on(PackedStringArray(), false), true, "default ON for a person in a dev build")
	t.eq(InfiniteStamina.default_on(PackedStringArray(), true), false, "OFF under a harness (CPORE_TEST, --script)")
	t.eq(InfiniteStamina.default_on(PackedStringArray(["--agent"]), false), false, "OFF with --agent")
	t.eq(InfiniteStamina.default_on(PackedStringArray(["--no-infinite-stamina"]), false), false, "OFF with --no-infinite-stamina")
	var node = InfiniteStamina.new()
	node._ready()
	t.eq(node.on, false, "headless test run: off by default (no silent effect in tests)")

	# --- off: no ops, the run is untouched and stamina drains while sprinting ---
	var off = _world()
	node.bind(off)
	_run(off, 60)
	t.eq(off.log_debug.size(), 0, "toggle off: no debug op is logged")
	var e0: Dictionary = off.cur.entities[0]
	t.check(float(e0.stamina) < float(e0.stamina_max) - 1.0, "sprinting without it drains stamina (%.1f / %.1f)" % [e0.stamina, e0.stamina_max])

	# --- on: stamina stays at max, the ops are logged, and the session replays to the same hashes ---
	var onw = _world()
	node.bind(onw)
	node.set_on(true)
	_run(onw, 60)
	var e1: Dictionary = onw.cur.entities[0]
	t.check(float(e1.stamina) >= float(e1.stamina_max) - 1.5, "toggle on: sprinting keeps stamina topped up (%.1f / %.1f)" % [e1.stamina, e1.stamina_max])
	t.check(onw.log_debug.size() > 0, "toggle on: the heals are in the debug log (%d)" % onw.log_debug.size())
	t.eq(float(e1.hp), float(e0.hp), "the heal keeps hp as it was")
	var rec := {"setup": CporeWorld.default_setup(42), "inputs": onw.log_inputs.duplicate(true), "debug": onw.log_debug.duplicate(true)}
	node.bind(null)
	var rep = _world()
	var rc: int = rep.replay_recipe(rec)
	t.eq(rc, 0, "the recording replays")
	t.eq(rep.hashes.size(), onw.hashes.size(), "same tick count")
	var same: bool = rep.hashes.size() == onw.hashes.size()
	for i in mini(rep.hashes.size(), onw.hashes.size()):
		same = same and rep.hashes[i] == onw.hashes[i]
	t.check(same, "replay hash equality over %d ticks" % onw.hashes.size())
	# the same inputs without the ops hash differently (so the equality above is not vacuous)
	t.check(off.hashes[59] != onw.hashes[59], "with and without the toggle the sessions differ")
	# toggling off again stops the ops
	node.bind(onw)
	node.set_on(false)
	onw.step_once()     # the heal queued before the switch still lands
	var n0: int = onw.log_debug.size()
	for i in 30:
		onw.step_once()
	t.eq(onw.log_debug.size(), n0, "toggle off again: no more ops")
	node.bind(null)
	node.free()
	for w in [sw, a, b, off, onw, rep]:
		w.free()
