extends SceneTree
# pointer-calm (A238) CPU cost of the fight effects: the real C raid (3 foes, 2 friends), 300 ticks of fight at 6 frames per tick, one PointerFx.update call per frame
# and one StageUI._update_bars per tick, timed with Time.get_ticks_usec. Script and mesh-building time only (no renderer): the GPU cost of the removed shapes is not measured here.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/pointer_fx_bench.gd
const PointerFight := preload("res://game/player/pointer_fight.gd")


class FakeData extends RefCounted:
	var trunks: Array = []
	func ground(_x: float, _z: float) -> float:
		return 5.0
	func is_pond_at(_x: float, _z: float) -> bool:
		return false
	func normal(_x: float, _z: float) -> Vector3:
		return Vector3.UP

class FakeStage extends RefCounted:
	var cur := {}

class FakeSUI extends RefCounted:
	var pf := PointerFight.new()
	var refusal_shake := 0.0
	const REFUSAL_SHAKE_S := 0.15

class FakeIsland extends Node3D:
	var hosts := {}
	var stage := FakeStage.new()
	var stage_ui
	var player_pos := Vector3.ZERO

class FakeGameUI extends CanvasLayer:
	var bars := FakeBars.new()
	var marker = load("res://ui/target_marker.gd").new()
	var veil = load("res://ui/veil.gd").new()
	class FakeBars extends RefCounted:
		var lost_drain := 0.2
		func set_creatures(_rows: Array) -> void:
			pass

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var PointerFx = load("res://game/island/pointer_fx.gd")
	var StageUI = load("res://game/stage/stage_ui.gd")
	var StageWorld = load("res://game/stage/stage_world.gd")
	var StageSetup = load("res://game/stage/stage_setup.gd")
	var a = StageSetup.parse_arena("--arena=pointer:raid")
	var setup: Dictionary = CporeWorld.default_setup(7)
	setup.terrain = 1
	setup.flat_height = 0.0
	setup.obstacles = []
	setup.nest = Vector2.ZERO
	setup.wild = []
	StageSetup.apply_pointer(setup, FakeData.new(), true, null, int(a.foes), int(a.friends), bool(a.raid))
	setup.player.hp = 100000.0
	for w in setup.wild:
		w.profile.hp = 600.0
	var sw = StageWorld.new()
	sw.reset(setup)
	sw.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	sw.step_once()
	var first := true
	for i in 160:
		if int(sw.cur.active) >= 0:
			break
		sw.queue_order({"verb": 5, "target": 1, "move": 0, "dir": 0} if first else {"verb": 0})
		first = false
		sw.step_once()
	print("BENCH fight active=%d fighters=%d" % [int(sw.cur.active), sw.cur.combat.fighters.size()])
	var fx = PointerFx.new()
	fx._ready()
	fx._ground = func(_x: float, _z: float) -> float: return 0.0
	var isl := FakeIsland.new()
	var sui := FakeSUI.new()
	sui.pf.enabled = true
	isl.stage_ui = sui
	var su = StageUI.new()
	su.pf.enabled = true
	su.ui = FakeGameUI.new()
	var fx_us: Array = []
	var bars_us: Array = []
	for tk in 300:
		if int(sw.cur.get("outcome", 0)) != 0:
			break
		sw.queue_order({"verb": 0})
		sw.step_once()
		isl.stage.cur = sw.cur
		isl.player_pos = Vector3(float(sw.cur.entities[0].x), 0.0, float(sw.cur.entities[0].z))
		var t0 := Time.get_ticks_usec()
		su._update_bars(sw.cur)
		bars_us.append(Time.get_ticks_usec() - t0)
		for f in 6:
			var t1 := Time.get_ticks_usec()
			fx.update(1.0 / 60.0, isl, sui)
			fx_us.append(Time.get_ticks_usec() - t1)
	fx_us.sort()
	bars_us.sort()
	var sum := 0.0
	for v in fx_us:
		sum += float(v)
	var bsum := 0.0
	for v in bars_us:
		bsum += float(v)
	print("BENCH frames %d ticks %d: fx.update mean %.1f us, median %.1f us, p95 %.1f us, max %.1f us; _update_bars mean %.1f us" % [fx_us.size(), bars_us.size(), sum / maxf(fx_us.size(), 1), float(fx_us[fx_us.size() / 2]), float(fx_us[int(fx_us.size() * 0.95)]), float(fx_us[fx_us.size() - 1]), bsum / maxf(bars_us.size(), 1)])
	quit(0)
