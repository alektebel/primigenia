extends SceneTree
# ED-2 item 8b: the map pings the place of every open task (first quest), and the last task points at the home nest.
# godot --headless --audio-driver Dummy --path godot --script res://game/tests/where_to_go_test.gd
const Quest := preload("res://game/stage/quest.gd")
var checks := 0
var fails := 0

func eq(a, b, what: String) -> void:
	checks += 1
	if a != b:
		fails += 1
		printerr("FAIL: %s (got %s, want %s)" % [what, str(a), str(b)])

func _init() -> void:
	var q := Quest.new("res://game/data/quests/first.json")
	var st := {"nests": [{"kind": "home", "x": 1.0, "z": 2.0}, {"kind": "grazer", "x": 30.0, "z": 0.0}, {"kind": "raider", "x": -40.0, "z": 9.0}], "entities": [{"x": 0.0, "z": 0.0}]}
	eq(q.markers(st), [Vector2(-40.0, 9.0)], "egg task: the raider mound")
	q.skip()                                    # egg_back done: friend (grazers) and nest (raider mound) are open together
	eq(q.markers(st), [Vector2(30.0, 0.0), Vector2(-40.0, 9.0)], "two open tasks, two pings")
	eq(q.marker(st), Vector2(30.0, 0.0), "marker() is still the first open task")
	while String(q.current().get("id", "")) != "evolve" and not q.finished():
		q.skip()
	eq(q.markers(st), [Vector2(1.0, 2.0)], "the growth points at the home nest")
	q.skip()
	eq(q.markers(st), [Vector2(2.0, -134.0)], "the last task points at the overlook of the pass")
	print("where-to-go: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
