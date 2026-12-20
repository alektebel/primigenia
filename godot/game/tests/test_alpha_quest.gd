extends RefCounted
# ALPHA-3 part A (owner's play 2026-12-19, notes 154137 / 154955): the egg task says what to do and marks the scout and the egg; a broken mound closes it.

const EggTask := preload("res://game/stage/egg_task.gd")
const Interact := preload("res://game/stage/interact.gd")
const Quest := preload("res://game/stage/quest.gd")
const Strings := preload("res://ui/strings.gd")
const InteractMark := preload("res://ui/interact_mark.gd")

class FakeStage extends Node:
	var cur := {}

func _ents(flags: Dictionary) -> Array:
	return [{"x": 0.0, "z": 0.0}, {"x": 3.0, "z": 0.0, "dead": false, "hidden": false, "hostile": true}.merged(flags, true)]

func _state(raid_kind: int, eggs_held: int, mask: int, food_left: int, nest_state := "alive") -> Dictionary:
	var ents := [{"x": 0.0, "z": 0.0, "radius_cm": 60}]
	for i in 3:
		ents.append({"x": 10.0 * (i + 1), "z": 5.0, "dead": false, "species": 2})
	return {"tick": 100, "entities": ents, "social": {"species": []}, "pack": [], "social_events": [],
		"nests": [{"kind": "raider", "state": nest_state, "raid_kind": raid_kind, "eggs_held": eggs_held, "raiders": mask, "food_left": food_left, "food_x": 7.0, "food_z": -3.0, "food_id": 3300}]}

func run(t) -> void:
	# the phases, in plain words (EN and ES)
	t.eq(EggTask.phase(_state(0, 0, 0, 0)), "wait", "before the raid: wait")
	t.eq(EggTask.phase(_state(1, 0, 1, 0)), "coming", "the scout walks to the nest")
	t.eq(EggTask.phase(_state(2, 1, 2, 0)), "scout", "the scout carries the egg")
	t.eq(EggTask.phase(_state(3, 0, 0, 1)), "dropped", "the egg is on the ground")
	t.eq(EggTask.phase(_state(3, 1, 0, 0)), "mound", "the scout reached the mound (or died with the egg in an older save): break the mound")
	t.eq(EggTask.phase(_state(3, 1, 0, 0, "broken")), "", "a broken mound has nothing to say")
	for ph in ["wait", "coming", "scout", "dropped", "mound"]:
		var row: Array = Strings.TABLE.get("egg_hint_" + ph, [])
		t.check(row.size() == 2 and String(row[0]) != "" and String(row[1]) != "", "hint %s in English and Spanish" % ph)
	t.check(Strings.TABLE.has("act_egg") and Strings.TABLE.has("mark_scout"), "mark strings exist")
	# marks: the carrying scout and the dropped egg, at any distance; the egg is E's inside reach
	var far := _state(2, 1, 2, 0)
	far.entities[0].x = -200.0
	var list := Interact.items(far)
	var scouts := list.filter(func(it): return str(it.kind) == "scout")
	t.eq(scouts.size(), 1, "the scout that carries the egg has a mark")
	t.check(scouts.size() == 1 and float(scouts[0].dist) > 200.0 and Interact.far(list).has(scouts[0]) and Interact.noticed(list).is_empty(), "it is shown from far away, and is not an E target")
	t.check(Interact.in_reach(list).is_empty(), "the scout is never in reach (no order)")
	t.check(Interact.far(list).all(func(it): return it.has("text") and str(it.text) != ""), "every far mark carries its hover text (stage_ui reads it.text; was a script error)")
	var egg := _state(3, 0, 0, 1)
	egg.entities[0].x = 7.0
	egg.entities[0].z = -3.0
	list = Interact.items(egg)
	var it := Interact.in_reach(list)
	t.check(not it.is_empty() and str(it.kind) == "egg", "standing on the dropped egg, E has it")
	t.eq(Interact.order_for(it), {"verb": 15, "target": 3300}, "E on the egg sends the pick-up order C accepts (eat, the egg id)")
	t.check(Interact.items(_state(3, 1, 0, 0)).is_empty(), "no mark when the egg is in the mound")
	# the mark sits on the screen edge when what it marks is off screen
	var m = InteractMark.new()
	m.size = Vector2(1280, 720)
	m.project = func(w: Vector3) -> Variant: return Vector2(w.x, w.y)
	var inside = m.screen_pos({"world": Vector3(300, 200, 0), "edge": true})
	t.eq(inside, Vector2(300, 200), "an on-screen mark stays where it is")
	var off: Vector2 = m.screen_pos({"world": Vector3(5000, 360, 0), "edge": true})
	t.check(off.x <= 1280.0 and off.x > 1180.0 and absf(off.y - 360.0) < 1.0, "off to the right: on the right edge")
	var plain = m.screen_pos({"world": Vector3(5000, 360, 0)})
	t.eq(plain, Vector2(5000, 360), "an ordinary mark is not clamped")
	t.check(m.goal_of({"in_reach": false, "edge": true}) == 1.0 and m.goal_of({"in_reach": false}) < 1.0, "an egg-task mark is never dimmed")
	m.free()
	# the quest: a broken mound closes the egg task (C returns the egg without an event), also when the scout never raided
	var q := Quest.new("res://game/data/quests/first.json")
	t.eq(q.update(_state(3, 1, 0, 0)), [], "egg not back: the task stays")
	t.eq(q.update(_state(3, 0, 0, 0, "broken")), ["egg_back"], "a broken mound completes 'Get your egg back'")
	# item 3: a left click in the pointer fight never picks a friend as a foe (it walks there instead)
	var sui = load("res://game/stage/stage_ui.gd").new()
	var fs := FakeStage.new()
	sui.stage = fs
	fs.cur = {"active": 5, "entities": _ents({}), "pack": [], "combat": {}}
	t.check(sui.is_foe(1), "a hostile creature is a foe")
	fs.cur.pack = [{"id": 1}]
	t.check(not sui.is_foe(1), "a pack member is never a foe, even flagged hostile in a fight")
	fs.cur.pack = []
	fs.cur.entities = _ents({"bonded": true})
	t.check(not sui.is_foe(1), "a bonded creature is never a foe")
	fs.cur.entities = _ents({"family": true})
	t.check(not sui.is_foe(1), "a family member is never a foe")
	sui.free()
	fs.free()
	# item 4: a killing blow leaves a body that stops (no flash / squash rebound); an ordinary hit still reacts
	var PF := load("res://game/player/pointer_feel.gd")
	t.check(PF.body_reacts(false) and not PF.body_reacts(true), "a killed body does not react; a living one does")
