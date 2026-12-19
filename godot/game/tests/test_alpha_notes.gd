extends RefCounted
# ALPHA-6 (owner's play 2026-12-19, the notes still open after ALPHA-3 to 5): the vitals bars explain themselves on hover (154338), the raid is told in big lines
# and on the map (154137), and the grass density trial leaves the default alone unless measured (155023).

const Signs := preload("res://ui/quiet_signs.gd")
const Strings := preload("res://ui/strings.gd")
const EggTask := preload("res://game/stage/egg_task.gd")

func _signs() -> Control:
	var s = Signs.new()
	s.size = Vector2(1280, 720)
	return s

func run(t) -> void:
	# --- 154338: hover over food and stamina ------------------------------------------------------------------------------------------------------------------
	var s := _signs()
	s.set_meters(100, 10, 0, 3, 62, 100)
	s.set_player(80.0, 100.0, 30.0, 100.0)
	s.set_run(400, true)
	for _i in 4:
		s._process(1.0)         # lets stamina and run become visible
	var x: float = s.LINE_X * 1.0 + 40.0     # Style.u() is 1.0 at the default scale
	t.eq(s.sign_at(Vector2(x, s.line_y("hunger"))), "hunger", "the pointer on the food line names it")
	t.eq(s.sign_at(Vector2(x, s.line_y("health"))), "health", "the pointer on the health line names it")
	t.eq(s.sign_at(Vector2(x, s.line_y("stamina"))), "stamina", "the pointer on the stamina line names it")
	t.eq(s.sign_at(Vector2(x, s.line_y("run"))), "run", "the pointer on the sprint line names it")
	t.eq(s.sign_at(Vector2(x, s.line_y("hunger") + 20.0)), "", "between the lines: nothing")
	t.eq(s.sign_at(Vector2(x + 400.0, s.line_y("hunger"))), "", "right of the line: nothing")
	var tip: Array = s.tip_lines("hunger")
	t.check(tip.size() == 2 and "62" in String(tip[0]) and "100" in String(tip[0]), "the food tip says the numbers: %s" % [tip])
	t.check(String(s.tip_lines("stamina")[0]).contains("%"), "the stamina tip says the percentage")
	for k in ["hunger", "health", "stamina", "run"]:
		t.check(Strings.has("vital_" + k) and Strings.has("vital_%s_tip" % k), "strings for %s exist" % k)
		for i in 2:
			t.check(String(Strings.TABLE["vital_%s_tip" % k][i]) != "", "tip %s in language %d is not empty" % [k, i])
	s._process(0.016)
	s.hover_sign = "hunger"
	s._process(0.016)
	t.check(s.sign_alpha("hunger") > 0.99, "a hovered line is at full brightness")
	s.hover_sign = ""
	s.menu_open = true
	t.eq(s.sign_at(Vector2(x, s.line_y("hunger"))), "", "no tip while the menu is open")
	s.free()
	var hidden := _signs()
	hidden.set_player(80.0, 100.0, 100.0, 100.0)
	hidden.set_run(1000, false)
	t.eq(hidden.sign_at(Vector2(x, hidden.line_y("stamina"))), "", "a stamina line that is not drawn (full) has no tip")
	hidden.free()

	# --- 154137: the raid is told in big lines ---------------------------------------------------------------------------------------------------------------
	t.eq(EggTask.raid_cue(0), ["raid_start", true], "the scout starting for the nest is a big line")
	t.eq(EggTask.raid_cue(1), ["raid_taken", true], "the scout taking the egg is a big line")
	t.eq(EggTask.raid_cue(2)[1], false, "the dropped egg is a small line")
	t.eq(EggTask.raid_cue(9), [], "an unknown move says nothing")
	for m in 5:
		var key: String = EggTask.raid_cue(m)[0]
		t.check(Strings.has(key) and String(Strings.TABLE[key][0]) != "" and String(Strings.TABLE[key][1]) != "", "raid line %s in English and Spanish" % key)
