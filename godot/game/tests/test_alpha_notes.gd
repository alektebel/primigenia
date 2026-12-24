extends RefCounted
# ALPHA-6 (owner's play 2026-12-19, the notes still open after ALPHA-3 to 5): the vitals bars explain themselves on hover (154338), the raid is told in big lines
# and on the map (154137), and the grass density trial leaves the default alone unless measured (155023).

const Signs := preload("res://ui/quiet_signs.gd")
const Strings := preload("res://ui/strings.gd")
const EggTask := preload("res://game/stage/egg_task.gd")
const PointerFeel := preload("res://game/player/pointer_feel.gd")
const NestMarkers := preload("res://game/island/nest_markers.gd")

class FlatGround extends RefCounted:
	func ground(_x: float, _z: float) -> float:
		return 0.0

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
	t.eq(EggTask.raid_cue(0), [], "the scout setting out has no line of its own: it is in sight at the hatch and the card says it (review-rules R1)")
	t.eq(EggTask.raid_cue(1), ["raid_taken", true], "the scout taking the egg is a big line")
	t.eq(EggTask.raid_cue(2)[1], false, "the dropped egg is a small line")
	t.eq(EggTask.raid_cue(9), [], "an unknown move says nothing")
	for m in range(1, 5):
		var key: String = EggTask.raid_cue(m)[0]
		t.check(Strings.has(key) and String(Strings.TABLE[key][0]) != "" and String(Strings.TABLE[key][1]) != "", "raid line %s in English and Spanish" % key)

	# --- 154955 "what is this?": the raider mound says what it is -----------------------------------------------------------------------------------------------
	var markers = NestMarkers.new()
	markers.build(FlatGround.new(), {"raider": {"pos": Vector2(5, 5)}, "grazer": {"pos": Vector2(9, 9)}})
	t.check(markers.names.has("raider") and not markers.names.has("grazer"), "only the raider mound has a name label")
	var lab: Label3D = markers.names.raider
	t.check(lab.text == Strings.t("mound_name") and lab.text != "", "the label says: %s" % lab.text)
	t.check(Strings.has("mound_name") and String(Strings.TABLE.mound_name[1]) != String(Strings.TABLE.mound_name[0]), "the mound name is translated")
	markers.apply_state([{"kind": "raider", "state": "alive", "hp": 100.0, "hp_max": 190.0, "food_id": 3300, "food_x": 5.0, "food_z": 5.0, "food_left": 0}])
	t.check(lab.visible, "the label shows while the mound stands")
	markers.apply_state([{"kind": "raider", "state": "broken", "hp": 0.0, "hp_max": 190.0, "food_id": 3300, "food_x": 5.0, "food_z": 5.0, "food_left": 0}])
	t.check(not lab.visible, "the label goes when the mound is broken")
	markers.free()

	# --- 154825: a death says so ---------------------------------------------------------------------------------------------------------------------------------
	t.check(PointerFeel.fell_word_due(true, false, 500, -1000), "a killed foe gets the word")
	t.check(not PointerFeel.fell_word_due(false, false, 500, -1000), "a hit that does not kill does not")
	t.check(not PointerFeel.fell_word_due(true, true, 500, -1000), "the player's own death has the fog, not the word")
	t.check(not PointerFeel.fell_word_due(true, false, 510, 500), "the same death does not say it twice")
	t.check(PointerFeel.fell_word_due(true, false, 800, 500), "a later death says it again")
	t.check(Strings.has("fell") and String(Strings.TABLE.fell[0]) != String(Strings.TABLE.fell[1]), "the word is in both languages")
