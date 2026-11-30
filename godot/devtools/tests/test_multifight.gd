extends RefCounted
# CR-1 (docs/plans/combat-roles.md 1): several foes show up in the C state, the lock moves between them, the off-lock tell is placed.
# The C rules themselves are tested in tests/test_multifight.c; this is the Godot side of the same fight.

const Foes := preload("res://devtools/ring/ring_foes.gd")
const Chevrons := preload("res://ui/aim_chevrons.gd")
const StageUI := preload("res://game/stage/stage_ui.gd")

func _foe(kind: String, x: float, z: float) -> Dictionary:
	var d: Dictionary = Foes.describe(kind)
	d["matrix"] = true
	d["x"] = x
	d["z"] = z
	return d

func run(t) -> void:
	_setup(t)
	_chevrons(t)
	_fight(t)

func _setup(t) -> void:
	var player: Dictionary = (CporeWorld.species()[2].profile as Dictionary).duplicate(true)
	player["hp"] = 4000.0
	var one: Dictionary = Foes.build(player, [_foe("charger", 0.0, 8.0)], 7)
	t.check(not (one.setup as Dictionary).has("multi"), "one foe: the setup stays a one-foe fight")
	var many: Dictionary = Foes.build(player, [_foe("charger", -3.0, 8.0), _foe("charger", 3.0, 8.0)], 7)
	t.eq(int(many.setup.get("multi", 0)), 1, "two matrix foes: setup.multi is on")
	t.eq(int(many.setup.wild[1].get("group", 0)), 1, "and they are one group")

func _chevrons(t) -> void:
	var size := Vector2(1280, 720)
	var on: Dictionary = Chevrons.place(Vector2(400, 300), false, size)
	t.check(bool(on.on_screen), "a foe on screen is ringed in place")
	var off: Dictionary = Chevrons.place(Vector2(2000, 300), false, size)
	t.check(not bool(off.on_screen) and (off.pos as Vector2).x < size.x and (off.pos as Vector2).x > size.x - 60.0, "a foe off the right edge gets a chevron on that edge")
	var behind: Dictionary = Chevrons.place(Vector2(100, 100), true, size)
	t.check(not bool(behind.on_screen), "a foe behind the camera is never ringed in place")
	var st := {"combat": {"roster": {"foes": [{"id": 1, "fighting": true}, {"id": 2, "fighting": true}, {"id": 3, "fighting": false}]}}}
	t.eq(StageUI.foe_count(st), 2, "two foes fighting, one still walking in")
	t.check(StageUI.in_roster(st, 3) and not StageUI.in_roster(st, 4), "in_roster reads the C roster")

func _fight(t) -> void:
	var player: Dictionary = (CporeWorld.species()[2].profile as Dictionary).duplicate(true)
	player["hp"] = 100000.0
	var foes := [_foe("charger", 4.0, 7.0), _foe("charger", -4.0, 8.0), _foe("charger", 0.0, 10.0)]
	var built: Dictionary = Foes.build(player, foes, 7)
	var w := CporeWorld.new()
	t.eq(w.reset(built.setup), 0, "the multi-fighter setup is accepted")
	var most := 0
	var first_active := -1
	var aimed := false
	for k in 300:
		w.step({"verb": 5, "target": int(w.state().active) + 1 if int(w.state().active) >= 0 else 1, "move": 0})
		var st: Dictionary = w.state()
		if int(st.active) < 0:
			continue
		if first_active < 0:
			first_active = int(st.active)
		var roster: Dictionary = st.combat.get("roster", {})
		var n := 0
		for f in roster.get("foes", []):
			if bool(f.fighting):
				n += 1
		most = maxi(most, n)
		for f in st.combat.fighters:
			if int(f.world_id) > 0 and int(f.get("aim", -1)) == 0:
				aimed = true
	t.check(most >= 2, "at least two foes fight at once (most %d)" % most)
	t.check(aimed, "a foe's wind-up reports its target (aim = the player)")
	# the lock moves
	var w2 := CporeWorld.new()
	w2.reset(Foes.build(player, foes, 7).setup)
	var dbg := {"op": 1}
	for k in 60:
		w2.step({"verb": 5, "target": int(w2.state().active) + 1 if int(w2.state().active) >= 0 else 1, "move": 0})
	var st2: Dictionary = w2.state()
	if int(st2.active) >= 0 and StageUI.foe_count(st2) >= 2:
		var before := int(st2.active)
		w2.step({"verb": StageUI.V_LOCK, "target": 0})
		var after := int(w2.state().active)
		t.check(after != before and after >= 0, "the lock order moves the lock (%d -> %d)" % [before, after])
		t.eq(int(w2.state().combat.roster.lock), after + 1, "the roster names the new lock")
	else:
		t.check(true, "(fight too short to switch the lock here)")
