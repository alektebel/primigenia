extends SceneTree
## EV-1 eval-notes: one rule on one owner note. `godot --headless --audio-driver Dummy --path godot --script res://game/tests/prologue_notes.gd -- rule=<name> dir=<note dir>`
## Prints one line: `NOTE <rule> PASS|FAIL|SKIP <why>`. The notes are the owner's and are never committed (tools/eval/eval_notes.py finds them).
const Lab := preload("res://game/tests/prologue_lab.gd")
const Bots := preload("res://game/tests/prologue_bots.gd")

func _init() -> void:
	var rule := ""
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("rule="):
			rule = a.substr(5)
		elif a.begins_with("dir="):
			dir = a.substr(4)
	var r: Array = _run(rule, dir)
	print("NOTE %s %s %s" % [rule, r[0], r[1]])
	quit(1 if r[0] == "FAIL" else 0)

func _run(rule: String, dir: String) -> Array:
	match rule:
		"egg-task-finishable":
			return _egg(dir)
		"refusal-in-words":
			return _refusal(dir)
	return ["SKIP", "no such rule here"]

## 154955: from the saved state, a competent player can finish "Get your egg back" (pickup or a broken mound) within 3000 ticks.
func _egg(dir: String) -> Array:
	var lab = Lab.load_note(dir)
	if typeof(lab) == TYPE_STRING:
		return ["SKIP", lab]
	var m: Dictionary = lab.mound()
	var before := "raid_kind=%s eggs_held=%s food_left=%s mound=%s eggs=%s pack=%d" % [m.get("raid_kind"), m.get("eggs_held"), m.get("food_left"), m.get("state"), lab.cur.parts.eggs, lab.cur.pack.size()]
	if lab.quest.done_at.has("egg_back"):
		return ["PASS", "the task is already done in the note (" + before + ")"]
	var bot := Bots.new(lab, 1)
	bot.play(3000, Callable(), "egg_back")
	var t: int = lab.task_tick("egg_back")
	var m2: Dictionary = lab.mound()
	if t >= 0:
		return ["PASS", "finished %d ticks after the note (%s); mound now %s, eggs %s" % [t - int(lab.note.get("tick", 0)), before, m2.get("state"), lab.cur.parts.eggs]]
	return ["FAIL", "not finished in 3000 ticks from the note (%s); now mound=%s raid_kind=%s eggs_held=%s eggs=%s" % [before, m2.get("state"), m2.get("raid_kind"), m2.get("eggs_held"), lab.cur.parts.eggs]]

## 154752: the editor's refusal is words, no code. The note's creature is sent to the core's evolve in the saved state; what the editor then shows is read from
## godot/studio/ui/studio.gd (_nest_confirm and _nest_apply: the refusal strings), and none of them may print the core's number.
func _refusal(dir: String) -> Array:
	var lab = Lab.load_note(dir)
	if typeof(lab) == TYPE_STRING:
		return ["SKIP", lab]
	var doc: Dictionary = lab.note.get("genome", {}).duplicate(true)
	doc.schema = "cpore.creature/5"
	for p in doc.get("parts", []):
		p["level"] = int(p.get("level", 1))
		p["tier"] = 0
	var rc: int = lab.world.nest_edit(JSON.stringify(doc))
	var src := FileAccess.get_file_as_string("res://studio/ui/studio.gd")
	var shown: Array = []
	for fn in ["func _nest_confirm", "func _nest_apply"]:
		var a := src.find(fn)
		var b := src.find("\nfunc ", a + 5)
		for line in src.substr(a, b - a).split("\n"):
			if ("rechazad" in line or "refused" in line) and "(%d)" in line:
				shown.append(line.strip_edges().substr(0, 110))
	if shown.is_empty():
		return ["PASS", "the core answered %d on the note's creature; no refusal text in studio.gd prints a code" % rc]
	return ["FAIL", "the core answers %d on the note's creature and studio.gd prints the code in %d refusal lines, e.g. %s" % [rc, shown.size(), shown[0]]]
