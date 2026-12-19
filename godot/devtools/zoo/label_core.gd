extends RefCounted
## The brain of the movement labelling tool (docs/briefs/movement-label-tool.md, A224, tracker M10.2). No scene access: decks, order, repeats,
## resume and the shape of a label line are pure functions of their arguments, so the tests and the bot run them without a window.
##
## Which bodies and courses make a deck is not written here: the caller reads them at run time from motion_bodies.gd and motion_eval_core.gd
## (the protected eval files, which another branch is still changing), and passes them in.

const SCHEMA := "primigenia.movement_label/1"
const REPEAT_EVERY := 10
const DEFAULT_SEED := 20261208
const DECKS := ["fight", "all", "pairs"]
const STARTERS := ["zoo:start0", "zoo:startB"]        # as tools/loco/eval_sets.py: set (a) = the starters + canon:*
## Courses a pair may use: the body-specific ground statics of the drop and climb courses (motion_courses.gd) are shared by two worlds, so those stay out.
const PAIR_KINDS := ["walk", "run", "turn", "stopgo", "fight"]

## What the owner sees in the six-way row, in this order. `where` is what is stored for each (the seed's own keys where one exists; `speed` is new).
const WHERE_CHOICES := [
	{"key": "1", "label": "legs and feet", "where": ["legs", "feet"]},
	{"key": "2", "label": "starting and stopping", "where": ["start_stop"]},
	{"key": "3", "label": "turning", "where": ["turn"]},
	{"key": "4", "label": "speed", "where": ["speed"]},
	{"key": "5", "label": "body", "where": ["body"]},
	{"key": "6", "label": "timing and feel", "where": ["timing"]},
]

## A course in the owner's words (never a check name).
const COURSE_WORDS := {
	"flat_walk": "walking on flat ground", "flat_trot": "trotting on flat ground", "flat_run": "sprinting on flat ground",
	"stopgo": "starting and stopping", "slope_up": "walking up a slope", "slope_down": "walking down a slope",
	"cross_slope": "walking across a slope", "rough": "running over rough ground", "drop": "walking off a ledge", "jump": "running and jumping",
	"turn90_walk": "walking, turning a corner", "turn90_run": "running, turning a corner", "turn90_sprint": "sprinting, turning a corner",
	"turn180_walk": "walking, turning around", "turn180_run": "running, turning around", "turn180_sprint": "sprinting, turning around",
	"zigzag_walk": "walking in a zigzag", "zigzag_run": "running in a zigzag", "zigzag_sprint": "sprinting in a zigzag",
	"climb_up": "climbing up", "climb_down": "climbing down", "climb_side": "climbing sideways", "dig": "digging",
	"fight_approach": "walking up to a foe", "fight_bite": "biting a foe", "fight_guard": "guarding against a bite", "fight_dodge": "dodging a bite",
	"fight_retreat": "backing off after a hit", "fight_flee": "running away from a foe", "befriend_approach": "walking up to make friends",
}

static func is_set_a(body: String) -> bool:
	return body.begins_with("canon:") or body in STARTERS

static func course_words(course: String) -> String:
	return str(COURSE_WORDS.get(course, course.replace("_", " ")))

## "canon:tragarenas" -> "Tragarenas", "zoo:startB" -> "Starter B".
static func body_name(body: String) -> String:
	var n := body.get_slice(":", 1) if body.contains(":") else body
	if n == "start0":
		return "Starter 0"
	if n == "startB":
		return "Starter B"
	return n.replace("_", " ").capitalize()

static func is_pairs(deck: String) -> bool:
	return deck == "pairs"

# ---- decks --------------------------------------------------------------------------------------------
## bodies: set (a) body ids. courses: [{name, kind, legacy}] from the eval's COURSES in its own order. Returns [{body, course, other_body, other_course}].
static func deck_cases(deck: String, bodies: Array, courses: Array, seed_value: int = DEFAULT_SEED) -> Array:
	var out: Array = []
	match deck:
		"fight":
			for c in courses:
				if str(c.kind) == "fight" and not bool(c.legacy):
					for b in bodies:
						out.append(single(str(b), str(c.name)))
		"all":
			for c in courses:
				if not bool(c.legacy):
					for b in bodies:
						out.append(single(str(b), str(c.name)))
		"pairs":
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			for c in courses:
				if bool(c.legacy) or str(c.kind) not in PAIR_KINDS:
					continue
				var bs := shuffled(bodies, rng.randi())
				var k := 0
				while k + 1 < bs.size():
					var a := str(bs[k])
					var b := str(bs[k + 1])
					out.append({"body": a, "course": str(c.name), "other_body": b, "other_course": str(c.name)})
					k += 2
	return out

static func single(body: String, course: String) -> Dictionary:
	return {"body": body, "course": course, "other_body": "", "other_course": ""}

static func key_of(c: Dictionary) -> String:
	return "%s|%s|%s|%s" % [c.body, c.course, c.get("other_body", ""), c.get("other_course", "")]

## Fisher-Yates with a seeded generator: the same seed gives the same order on every machine.
static func shuffled(a: Array, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out

static func order(cases: Array, seed_value: int) -> Array:
	return shuffled(cases, seed_value)

# ---- what the store already holds -----------------------------------------------------------------------
## The lines of one deck at one build, oldest first.
static func lines_for(lines: Array, deck: String, build: String) -> Array:
	var out: Array = []
	for l in lines:
		if str(l.get("deck", "")) == deck and str(l.get("build", "")) == build:
			out.append(l)
	return out

static func line_key(l: Dictionary) -> String:
	var p = l.get("pair")
	var ob := ""
	var oc := ""
	if p is Dictionary:
		ob = str(p.get("other_body", ""))
		oc = str(p.get("other_course", ""))
	return "%s|%s|%s|%s" % [l.get("body", ""), l.get("course", ""), ob, oc]

## The label that counts for each case key: the newest line that no other line replaces. {key: line}
static func effective(lines: Array) -> Dictionary:
	var replaced := {}
	for l in lines:
		if l.has("replaces"):
			replaced[str(l.replaces)] = true
	var out := {}
	for l in lines:
		if not replaced.has(str(l.get("id", ""))):
			out[line_key(l)] = l
	return out

static func originals(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		if not l.has("replaces") and l.get("repeat_of") == null:
			out.append(l)
	return out

## The next clip: a repeat on every REPEAT_EVERY-th line of the deck, else the next unlabelled case in the seeded order; {} when the deck is done.
## `lines` are the lines of this deck at this build (lines_for). A function of its arguments, so a stopped session continues the same order.
static func next_entry(cases: Array, lines: Array, seed_value: int) -> Dictionary:
	var ord := order(cases, seed_value)
	var done := {}
	for l in lines:
		if not l.has("replaces"):
			done[line_key(l)] = true
	var fresh: Dictionary = {}
	for c in ord:
		if not done.has(key_of(c)):
			fresh = c
			break
	if fresh.is_empty():
		return {}
	var presented := 0
	for l in lines:
		if not l.has("replaces"):
			presented += 1
	var by_key := {}
	for c in cases:
		by_key[key_of(c)] = c
	if (presented + 1) % REPEAT_EVERY == 0:
		var seen_repeat := {}
		for l in lines:
			if l.get("repeat_of") != null:
				seen_repeat[str(l.repeat_of)] = true
		var cands: Array = []
		for l in originals(lines):
			if not seen_repeat.has(str(l.id)) and by_key.has(line_key(l)) and str(l.get("verdict", "")) != "":
				cands.append(l)
		if not cands.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value * 1000003 + presented
			var pick: Dictionary = cands[rng.randi_range(0, cands.size() - 1)]
			var e: Dictionary = (by_key[line_key(pick)] as Dictionary).duplicate()
			e["repeat_of"] = str(pick.id)
			return e
	var e2 := fresh.duplicate()
	e2["repeat_of"] = ""
	return e2

## Pair decks show the two bodies in a seeded left/right order (the position of the better one must not be a habit).
static func pair_flipped(c: Dictionary, seed_value: int) -> bool:
	return ("%s%s" % [key_of(c), seed_value]).hash() % 2 == 1

# ---- a label line ---------------------------------------------------------------------------------------
static func where_of(chosen: Array) -> Array:
	var out: Array = []
	for k in chosen:
		for w in WHERE_CHOICES:
			if w.key == str(k):
				for v in w.where:
					if v not in out:
						out.append(v)
	return out

## One line of movement_labels.jsonl. `r` carries what the session saw: verdict, where_keys, marks, text, speeds, loops, seconds, choice, replaces.
static func make_line(entry: Dictionary, deck: String, build: String, id: String, time: String, r: Dictionary) -> Dictionary:
	var l := {
		"schema": SCHEMA, "id": id, "time": time, "build": build,
		"body": str(entry.body), "course": str(entry.course), "deck": deck,
		"verdict": str(r.verdict), "where": where_of(r.get("where_keys", [])), "marks": r.get("marks", []).duplicate(),
		"text": str(r.get("text", "")), "speed_seen": r.get("speeds", [1.0]).duplicate(), "loops_seen": int(r.get("loops", 0)),
		"seconds_watched": snappedf(float(r.get("seconds", 0.0)), 0.1),
		"repeat_of": null, "pair": null,
	}
	var ro := str(entry.get("repeat_of", ""))
	if ro != "":
		l["repeat_of"] = ro
	if is_pairs(deck):
		l["pair"] = {"other_body": str(entry.get("other_body", "")), "other_course": str(entry.get("other_course", "")), "choice": str(r.get("choice", "skip"))}
	if r.has("replaces") and str(r.replaces) != "":
		l["replaces"] = str(r.replaces)
	return l

## An id that is unique on this machine: the time and the number of lines already in the file.
static func new_id(time: String, n_lines: int) -> String:
	return "ml-%s-%04d" % [time.replace("-", "").replace(":", ""), n_lines + 1]

static func counts(lines: Array) -> Dictionary:
	var c := {"good": 0, "off": 0, "skip": 0, "pair": 0, "repeats": 0, "replaced": 0}
	for l in lines:
		var v := str(l.get("verdict", ""))
		c[v] = int(c.get(v, 0)) + 1
		if l.get("repeat_of") != null:
			c.repeats += 1
		if l.has("replaces"):
			c.replaced += 1
	return c

## Total watch time of a deck at `loops` passes per clip: sum of recorded ticks / fps over the deck. courses: {name: {ticks}}.
static func watch_seconds(cases: Array, ticks_of: Dictionary, loops: int = 1, fps: float = 30.0) -> float:
	var t := 0.0
	for c in cases:
		t += float(ticks_of.get(str(c.course), 0)) / fps * float(loops)
		if str(c.get("other_body", "")) != "":
			pass          # a pair plays both at once: the time of one
	return t
