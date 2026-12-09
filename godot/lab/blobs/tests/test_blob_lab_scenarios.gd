extends RefCounted
## Blob lab, the scenarios (docs/briefs/blob-lab-scenarios.md, LAB-4): the two fixes, the scenario picker, the seven scenarios, the titan and its three.
##   godot --headless --path godot --script res://devtools/tests/run_devtools_tests.gd -- only=test_blob_lab_scenarios

const Factory := preload("res://lab/blobs/core/factory.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const LabScript := preload("res://lab/blobs/blob_lab.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const DT := 1.0 / 60.0
const TEST_DIR := "user://blob_lab_test_scenarios"

func run(t) -> void:
	_fix2_pair(t)

func _tick(sim, ctrl := {}) -> void:
	sim.player_ctrl = ctrl.duplicate()
	sim.step(DT)
	sim.clear_events()

func _run(sim, secs: float, ctrl := {}) -> void:
	for i in int(round(secs * 60.0)):
		_tick(sim, ctrl)

func _foes(sim) -> Array:
	return sim.blobs.filter(func(b): return b.team == "foe")

func _made(id: String, seed_value := 7) -> Dictionary:
	var made := Factory.make("melee", "biter", "ground", seed_value, "bite_only", "brawler", 1)
	made.sim.auto_reset = false
	Experience.apply(made.sim, id)
	return made

# ---- fix 2: the default pointer fight is harder without more raw damage ------------------------------------------------------------

func _fix2_pair(t) -> void:
	var made := _made("pair")
	var sim = made.sim
	t.eq(made.tuning.get_f("impact.foe_dmg_k"), 1.75, "pair: foe damage x1.75 (the impact default is 1.5, the old 2.0 was raw damage)")
	t.eq(made.data.tunables["impact.foe_dmg_k"].v, 1.5, "fix 2: the shared impact.foe_dmg_k default is back at 1.5")
	t.eq(_foes(sim).size(), 2, "pair: two foes at the start (a biter and a spitter)")
	_run(sim, 7.5)
	t.eq(_foes(sim).size(), 2, "pair: the third foe has not come at 7.5 s")
	_run(sim, 1.0)
	t.eq(_foes(sim).size(), 3, "pair: the third foe arrives at 8 s")
	t.eq(sim.scenario_id, "pair", "pair: the scenario id is on the sim")
	t.eq(made.data.exp_for("pair"), "pair", "pair: its preset is pair.json")
	t.eq(sim.fight.state, "on", "pair: the default win is held back while a wave is to come")
	var m2 := _made("pair")
	for b in _foes(m2.sim):
		b.hp = 0.0
		b.alive = false
	_run(m2.sim, 0.5)
	t.eq(m2.sim.fight.state, "on", "pair: killing the first two does not win before the third has come")
	_run(m2.sim, 8.0)
	_foes(m2.sim).back().hp = 1.0
	t.eq(m2.sim.fight.state, "on", "pair: the third foe is alive, the fight goes on")
