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
	t.eq([node.on, node.harness], [false, true], "headless test run: off and inert by default (no silent effect in tests)")
	t.eq(InfiniteStamina.flags_to_set(3, true), 7, "the bit is added and god / ai-off are kept")
	t.eq(InfiniteStamina.flags_to_set(7, false), 3, "the bit is removed and god / ai-off are kept")
	t.eq(InfiniteStamina.flags_to_set(5, true), -1, "nothing to do when the world already has it")

	# --- harness: even with the toggle on nothing is logged ---
	var inert = _world()
	node.on = true
	node.bind(inert)
	_run(inert, 20)
	t.eq(inert.log_debug.size(), 0, "a harness never logs an op, toggle or not")

	# --- off (a person's session, toggle off): no op, stamina drains while sprinting ---
	node.harness = false
	node.on = false
	var off = _world()
	node.bind(off)
	_run(off, 300)
	t.eq(off.log_debug.size(), 0, "toggle off: no debug op is logged")
	var e0: Dictionary = off.cur.entities[0]
	t.check(float(e0.stamina) < float(e0.stamina_max) - 1.0, "sprinting without it drains stamina (%.1f / %.1f)" % [e0.stamina, e0.stamina_max])

	# --- on: one logged FLAGS op, stamina and the run bar stay full, hp untouched ---
	var onw = _world()
	node.on = true
	node.bind(onw)
	t.eq(onw.log_debug.size(), 1, "binding with the toggle on logs exactly one op")
	t.eq(onw.log_debug[0].op.op, 6, "and it is a FLAGS op")
	onw.input_provider = func() -> Dictionary:
		return {"verb": 3, "hx": 5000, "hz": 20000, "sprint": 1, "run": 1}
	var low_run := 1000
	var low_st := 1e9
	for i in 300:
		onw.step_once()
		if int(onw.cur.player.stamina) < low_run:
			low_run = int(onw.cur.player.stamina)
		low_st = minf(low_st, float(onw.cur.entities[0].stamina))
	var e1: Dictionary = onw.cur.entities[0]
	t.eq(low_run, 1000, "run bar stays full over 300 running ticks")
	t.check(onw.cur.player.running, "still running at the end")
	t.check(low_st >= float(e1.stamina_max) - 1e-3, "move stamina stays at its max (%.1f / %.1f)" % [low_st, e1.stamina_max])
	t.eq(onw.log_debug.size(), 1, "no per-tick ops: the log did not grow")
	t.eq(float(e1.hp), float(e0.hp), "hp is untouched")
	var off_run = _world()
	node.on = false
	node.bind(off_run)
	off_run.input_provider = func() -> Dictionary:
		return {"verb": 3, "hx": 5000, "hz": 20000, "sprint": 1, "run": 1}
	var low2 := 1000
	for i in 300:
		off_run.step_once()
		low2 = mini(low2, int(off_run.cur.player.stamina))
	t.check(low2 < 150, "without the flag the run bar drains (%d)" % low2)
	node.on = true

	# --- replay hash equality ---
	var rec := {"setup": CporeWorld.default_setup(42), "inputs": onw.log_inputs.duplicate(true), "debug": onw.log_debug.duplicate(true)}
	node.bind(null)
	var rep = _world()
	t.eq(rep.replay_recipe(rec), 0, "the recording replays")
	var same: bool = rep.hashes.size() == onw.hashes.size()
	for i in mini(rep.hashes.size(), onw.hashes.size()):
		same = same and rep.hashes[i] == onw.hashes[i]
	t.check(same, "replay hash equality over %d ticks" % onw.hashes.size())
	t.check(off.hashes[59] != onw.hashes[59], "with and without the toggle the sessions differ")

	# --- the toggle changing: one op each way, flags of god / ai-off kept ---
	node.bind(onw)
	node.on = true
	onw.debug_now({"op": 6, "a": 3})          # god + ai-off set by the console, the bit cleared
	t.eq(int(onw.world.state().flags), 3, "console flags set")
	onw.cur = onw.world.state()
	t.check(node.sync(), "sync adds the bit again")
	t.eq(int(onw.world.state().flags), 7, "god and ai-off kept, stamina bit set")
	t.check(not node.sync(), "and a second sync is a no-op")
	node.set_on(false)
	t.eq(int(onw.world.state().flags), 3, "off clears only its own bit")
	node.bind(null)

	# --- a load never queues anything; after it the toggle is one explicit op ---
	var rec2: Dictionary = {"setup": CporeWorld.default_setup(42), "inputs": off.log_inputs.duplicate(true), "debug": []}
	var la = _world()
	var lb = _world()
	node.on = true
	node.bind(lb)        # toggle on, bound before the load
	var n_b: int = lb.log_debug.size()
	t.eq(la.replay_recipe(rec2), 0, "rebuild with the toggle off")
	t.eq(lb.replay_recipe(rec2), 0, "rebuild with the toggle on")
	var eq_hash: bool = la.hashes.size() == lb.hashes.size()
	for i in mini(la.hashes.size(), lb.hashes.size()):
		eq_hash = eq_hash and la.hashes[i] == lb.hashes[i]
	t.check(eq_hash and la.cur.hash == lb.cur.hash, "scenario rebuilt from its recipe: same hash with the toggle on as off")
	t.eq(lb.log_debug.size(), la.log_debug.size(), "the load queued no op")
	t.check(node.sync(), "after the load the toggle is applied as one logged op")
	t.check(lb.cur.hash != la.cur.hash, "and only then does the state differ")
	node.bind(null)
	node.free()
	for w in [sw, a, la, b, off, off_run, onw, rep, inert]:
		w.free()
