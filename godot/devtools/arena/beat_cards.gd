extends RefCounted
## The beat cards of the loop lab (`-- --arena=beats:bite`, brief docs/briefs/bite-beat-1.md, tracker BITE-1, plan docs/plans/body-first-motion.md section 5, A215.8).
## One card per beat of the bite, built one at a time: the rule in grey-box first, then the look, 2-3 variants the owner picks live, the pick locked in the register.
## Only the wind-up is filled in; the other eight are listed as locked. The data is `beats` in data/rule-cards/cards.json (numbers cite file:line, a test checks the line).
##
## This file is the card's brain and writes nothing to the C world (the practice loop asks the scene for a new world). It reads the state dictionary the extension gives
## every tick (observe), the layer of the foe's body once per frame (observe_frame), and keeps the owner's marks (user://beat_checks.json, one printed line
## `BEAT_CHECK <beat> <mark> <variant>`; `python3 tools/decisions/check.py owner-marks <file>` imports them). The look variants are masks on the wind-up stance
## (action_layer.gd windup_mask): they never reach C, so the fight is identical with every one of them (tests: test_beats.gd).

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const Tracker := preload("res://devtools/ring/ring_tracker.gd")

const MARKS_PATH := "user://beat_checks.json"
const PH_WINDUP := 1
const PH_ACTIVE := 2
const EV_HIT := 1
const EV_BLOCKED := 2
const EV_DODGED := 4
const V_DODGE := 9
const DODGE_LEFT := 2             # as stage_ui.gd: Q -> 2, E -> 6, S + Q/E -> 4 (the back dodge)
const DODGE_RIGHT := 6
const DODGE_BACK := 4
const REST_TICKS := 3             # practice loop: the world starts again this long after a bite resolved (its recovery, combat.c:118; the foe bites again 4 ticks after, so no later). Starting value; BITE-1 checks it by feel.
const TELL_VISIBLE := 0.25        # the pose reads once this fraction of today's wind-up pose (or of the grey tell) shows. Starting value; BITE-1 checks it by eye.
const GREY_RAMP_MS := 100.0       # grey-box: the tint and the lean reach full over the first 100 ms of the wind-up (AN-T2: readable within min(100 ms, 0.4 W))
const TELL_MIN_MS := 200          # the card's expectation: the tell leaves at least this long before the bite lands (plan section 5)
const FOE_WINDUPS := [3, 5, 6, 8]  # A222: the live choice of the foe's bite wind-up in ticks (300 / 500 / 600 / 800 ms); L cycles it. The one the owner leaves becomes the rule
const FOE_WINDUP_DEFAULT := 2     # index into FOE_WINDUPS: 6 ticks
const DODGE_START_MS := 100       # a dodge takes one tick to start (combat.c:61), so a press must come this long before the bite's active tick
const JAW_PEAK := 1.3             # jaw.open at full gape in godot/actions/data/bite*.json (the card's gape looks scale it: a test ties this to the data)
const JAW_REST := 0.06            # the jaw node's shut rotation.x (action_rig.gd)
const JAW_GAPE_MIN := 0.25        # the card's expectation: at full gape the lips are at least this share of the head length apart (brief bite-jaw.md; a starting value the owner confirms on the card)
const JAW_SHUT_ABS := 0.01        # shut on the hit = the lip gap is at most 10 % of the widest gape plus this many metres
const SPEEDS := [1.0, 0.5, 0.25]  # H cycles these (the ring's own T keeps its 0.25 / 0.5 / 1)

static var marks_path_override := ""
static var deck_path_override := ""

var beats: Array = []             # the nine beats of the bite, in build order
var beat: Dictionary = {}         # the open one (the wind-up)
var foe_i := FOE_WINDUP_DEFAULT   # which foe wind-up (L); C reads it through CporeWorld.set_foe_bite_windup
var variant_i := 0                # which look; 0 is today's
var greybox := false              # B: capsules and a simple tell, no creature art
var practice := true              # P: the foe rests between bites, the owner sees the beat again and again
var marks := {}                   # beat id -> {mark, variant, greybox, date, build, rules}
var bite_id := 0                  # the move ids by name (CporeWorld.moves())
var dodge_id := 5

# --- what happened (observe) --------------------------------------------------------------------------------------------
var open_rec := {}                # fighter index -> the wind-up in progress
var recs: Array = []              # every finished wind-up of the bite: see _finish
var others: Dictionary = {}       # move name -> wind-up ms seen for the foe's other moves (they are not this card's)
var tries := 0                    # bites during which the owner had a dodge running
var beaten := 0                   # of those, bites that C said were DODGED
var bites := 0
var tell_log: Dictionary = {}     # label ("grey-box", or a variant id) -> Array of tell_ms
var last: Dictionary = {}         # the last finished wind-up of the bite
var restarts := 0                 # practice loop: how many times it built the world again
var _resolve_tick := -1
var _speed_i := 0

static func deck_path() -> String:
	return deck_path_override if deck_path_override != "" else MatrixData.repo_dir().path_join("data/rule-cards/cards.json")

static func file_path() -> String:
	return marks_path_override if marks_path_override != "" else MARKS_PATH

## The beats of cards.json in build order; [] when the file is unreadable.
static func load_beats() -> Array:
	var v = MatrixData._read_json(deck_path())
	if typeof(v) != TYPE_DICTIONARY:
		return []
	var out: Array = v.get("beats", [])
	out.sort_custom(func(a, b): return int(a.n) < int(b.n))
	return out

func _init() -> void:
	beats = load_beats()
	for b in beats:
		if str(b.status) == "open":
			beat = b
			break
	var names: Array = CporeWorld.moves() if ClassDB.class_exists("CporeWorld") else []
	for i in names.size():
		match str(names[i].name):
			"bite":
				bite_id = i
			"dodge":
				dodge_id = i
	load_marks()

# --- the open beat -----------------------------------------------------------------------------------------------------

# --- the mouth: measuring it (visual only; reads the jaw node the action rig turned) ----------------------------------------------

## The first part of a creature (an ActorHost's `body`) that has a jaw hook, or {}.
static func jaw_part(body) -> Dictionary:
	if body == null or not ("parts" in body):
		return {}
	for e in body.parts:
		if (e.hooks as Dictionary).has("jaw") and e.hooks.jaw is Node3D:
			return e
	return {}

## The tip of the lower jaw in the jaw's own frame: the middle of its meshes' bounds at their front end.
static func jaw_tip(jaw: Node3D) -> Vector3:
	var inv := jaw.global_transform.affine_inverse()
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var stack := [jaw]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh != null:
			var a: AABB = (inv * (n as MeshInstance3D).global_transform) * (n as MeshInstance3D).get_aabb()
			lo = lo.min(a.position)
			hi = hi.max(a.end)
	if lo.x > 1e8:
		return Vector3.ZERO
	return Vector3((lo.x + hi.x) * 0.5, lo.y + (hi.y - lo.y) * 0.5, hi.z)

## The lip gap in metres: how far the lower jaw's tip is from where it is with the jaw shut (rotation JAW_REST), world scale.
static func lip_gap(jaw: Node3D) -> float:
	var tip := jaw_tip(jaw)
	var now: Vector3 = jaw.global_transform * tip
	var rot := jaw.rotation.x
	jaw.rotation.x = JAW_REST
	var shut: Vector3 = jaw.global_transform * tip
	jaw.rotation.x = rot
	return now.distance_to(shut)

## The lip gap the jaw would have at `jaw.open` = x (the rig turns the node to JAW_REST + 0.75 x gape); the node is put back.
static func gap_at_open(jaw: Node3D, gape: float, x: float) -> float:
	var rot := jaw.rotation.x
	jaw.rotation.x = JAW_REST + 0.75 * x * gape
	if float(jaw.get_meta("gape_max", 0.0)) > 0.0:   # a skull mouth opens to its own limit (the same line as action_rig.gd)
		jaw.rotation.x = float(jaw.get_meta("gape_max")) * clampf(x, 0.0, 1.0)
	var g := lip_gap(jaw)
	jaw.rotation.x = rot
	return g

## The head length the card compares the gape with: the action layer's head chain (the head and its neck links), at least 0.3 m.
static func head_len(layer) -> float:
	if layer == null or layer.map == null or layer.map.head_chain.size() == 0:
		return 0.3
	return maxf(0.3, float(layer.map._chain_len([layer.map.head_chain[0]] + layer.map.head_chain)))

## jaw.open that opens the lips `share` of the head length (bisection; 0 when the body has no jaw). Capped at 2.5, which is the most the layer lets through.
static func open_for_share(host, share: float) -> float:
	var jp := jaw_part(host.body)
	if jp.is_empty() or host.layer() == null:
		return 0.0
	var jaw: Node3D = jp.hooks.jaw
	var gape: float = float(preload("res://actions/action_rig.gd").GAPE.get(str(jp.type), 1.0))
	var want := share * head_len(host.layer())
	var lo := 0.0
	var hi := 2.5
	for i in 24:
		var mid := 0.5 * (lo + hi)
		if gap_at_open(jaw, gape, mid) < want:
			lo = mid
		else:
			hi = mid
	return hi

func variants() -> Array:
	return beat.get("variants", [])

func variant() -> Dictionary:
	var v := variants()
	return v[clampi(variant_i, 0, v.size() - 1)] if not v.is_empty() else {}

func foe_ticks() -> int:
	return int(FOE_WINDUPS[foe_i])

func foe_ms() -> int:
	return foe_ticks() * 100

func next_foe_windup(dir := 1) -> void:
	foe_i = posmod(foe_i + dir, FOE_WINDUPS.size())

## The gape of the current look as a share of the head length, or -1 (the action data as authored).
func variant_gape() -> float:
	return float(variant().get("gape", -1.0))

func variant_id() -> String:
	return str(variant().get("id", ""))

func next_variant(dir := 1) -> void:
	variant_i = posmod(variant_i + dir, maxi(1, variants().size()))

## The wind-up stance of the current variant for the action layers: {channel: factor}. Today's look is {}.
func mask() -> Dictionary:
	return (variant().get("mask", {}) as Dictionary).duplicate()

## H: 1x, 0.5x, 0.25x. Returns the factor for the stage's timescale.
func next_speed() -> float:
	_speed_i = (_speed_i + 1) % SPEEDS.size()
	return SPEEDS[_speed_i]

func speed() -> float:
	return SPEEDS[_speed_i]

func set_speed_for(timescale: float) -> void:
	for i in SPEEDS.size():
		if is_equal_approx(SPEEDS[i], timescale):
			_speed_i = i

## Forgets the run (a restart); the owner's counters of the session stay unless `all`.
func reset_run(all := false) -> void:
	open_rec = {}
	_resolve_tick = -1
	if all:
		recs = []
		others = {}
		tries = 0
		beaten = 0
		bites = 0
		tell_log = {}
		last = {}

# --- the dodge key (the arena does not route Q / E; the card does) ------------------------------------------------------------

## The order of Q (dir -1) or E (dir 1); `back` is S held: the back dodge, facing kept (A164).
static func dodge_order(dir: int, back: bool) -> Dictionary:
	return {"verb": V_DODGE, "dir": DODGE_BACK if back else (DODGE_LEFT if dir < 0 else DODGE_RIGHT)}

# --- observe: every tick ------------------------------------------------------------------------------------------------

static func _radius_m(ents: Array, id: int) -> float:
	return float(ents[id].get("radius_cm", 60)) * 0.01 if id >= 0 and id < ents.size() else 0.6

## The surface gap between fighters `a` and `b` (combat.c: centre distance less both body radii).
static func gap_m(st: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var ents: Array = st.get("entities", [])
	var d := Vector2(float(a.x) - float(b.x), float(a.z) - float(b.z)).length()
	return d - _radius_m(ents, int(a.world_id)) - _radius_m(ents, int(b.world_id))

func _player(fighters: Array) -> Dictionary:
	for f in fighters:
		if int(f.world_id) == 0:
			return f
	return {}

## Called with every tick's state. Reads only. A wind-up opens on the first state in the wind-up phase and closes on the first state that is neither the wind-up nor the active tick;
## the bite lands in that state (A71.1: 0.3 s after the press), so `windup_ms` = ticks between the two x 100, and the C event (hit, blocked, dodged) of that tick says how it ended.
func observe(st: Dictionary) -> void:
	var combat: Dictionary = st.get("combat", {})
	var fighters: Array = combat.get("fighters", [])
	if fighters.is_empty():
		open_rec = {}
		return
	var tick := int(st.get("tick", 0))
	var me := _player(fighters)
	var evs: Array = combat.get("events", [])
	for k in fighters.size():
		var f: Dictionary = fighters[k]
		if int(f.world_id) <= 0 or not bool(f.get("alive", true)):
			continue
		var ph := int(f.phase)
		var mv := int(f.move)
		var rec = open_rec.get(k)
		if rec != null and (mv != int(rec.move) or (ph != PH_WINDUP and ph != PH_ACTIVE)):
			_finish(k, rec, st, evs, tick, f)
			rec = null
		if rec == null:
			if ph == PH_WINDUP and mv >= 0 and not open_rec.has(k):
				var ticks: Array = f.get("ticks", [])
				open_rec[k] = {"fighter": k, "move": mv, "start": tick, "active": -1, "plen": int(ticks[0]) if ticks.size() == 3 else int(f.phase_length),
					"gap_start": gap_m(st, f, me) if not me.is_empty() else -1.0, "gap_active": -1.0, "dodge": false, "tell_first": -1.0, "grey": greybox, "variant": variant_id(), "jaw": [], "head_len": 0.0}
			continue
		if ph == PH_ACTIVE and int(rec.active) < 0:
			rec.active = tick
			rec.gap_active = gap_m(st, f, me) if not me.is_empty() else -1.0
		if not me.is_empty() and int(me.move) == dodge_id:
			rec.dodge = true

func _finish(k: int, rec: Dictionary, st: Dictionary, evs: Array, tick: int, f: Dictionary) -> void:
	open_rec.erase(k)
	var by_event := ""
	for ev in evs:
		if int(ev.a) == k and int(ev.move) == int(rec.move) and [EV_HIT, EV_BLOCKED, EV_DODGED].has(int(ev.type)):
			by_event = {EV_HIT: "hit", EV_BLOCKED: "blocked", EV_DODGED: "dodged"}[int(ev.type)]
	var landed := int(rec.active) >= 0                       # it reached its active tick (an interrupted wind-up never does)
	var ms := (tick - int(rec.start)) * 100
	var names := CporeWorld.moves()
	var mname := str(names[int(rec.move)].name) if int(rec.move) < names.size() else str(rec.move)
	if int(rec.move) != bite_id:
		if landed:
			others[mname] = ms
		return
	if not landed:
		last = {"result": "interrupted", "windup_ms": 0}
		return
	var result := by_event if by_event != "" else "missed"
	var r := {"windup_ms": ms, "result": result, "start": int(rec.start), "end": tick, "gap_start": float(rec.gap_start), "gap_active": float(rec.gap_active),
		"dodge": bool(rec.dodge), "tell_first": float(rec.tell_first), "tell_ms": 0.0, "by_event": by_event != "", "grey": bool(rec.grey), "variant": str(rec.variant), "plen": int(rec.plen), "jaw": jaw_result(rec.jaw, float(rec.head_len))}
	if float(rec.tell_first) >= 0.0:
		r.tell_ms = maxf(0.0, float(ms) - float(rec.tell_first))
	recs.append(r)
	last = r
	bites += 1
	if bool(rec.dodge):
		tries += 1
		if result == "dodged":
			beaten += 1
	if float(rec.tell_first) >= 0.0:
		var label := "%s @%d" % ["grey-box" if bool(rec.grey) else str(rec.variant), int(r.windup_ms)]
		if not tell_log.has(label):
			tell_log[label] = []
		(tell_log[label] as Array).append(float(r.tell_ms))
	_resolve_tick = tick

# --- observe_frame: once per rendered frame (the look) -------------------------------------------------------------------------

## `elapsed_ms` of the foe's wind-up in sim time ((tick - start + alpha) x 100) and `visible`: the tell shows. The first frame the tell shows is the start of the tell.
## `st` is the stage's current state, `alpha` its sub-tick fraction. `tint` is the grey-box tell (0..1), `ratio` the layer's windup_ratio; the caller passes the one in use.
func observe_frame(st: Dictionary, alpha: float, tint: float, ratio: float) -> void:
	for k in open_rec:
		var rec: Dictionary = open_rec[k]
		if int(rec.move) != bite_id or float(rec.tell_first) >= 0.0:
			continue
		var shown: float = tint if greybox else ratio
		if shown >= TELL_VISIBLE:
			rec.tell_first = (float(int(st.get("tick", 0)) - int(rec.start)) + alpha) * 100.0
			rec.grey = greybox
			rec.variant = variant_id()

## The wind-up of the foe that is open now ({} when none): the grey-box and the frame probe read it.
func foe_windup() -> Dictionary:
	for k in open_rec:
		if int(open_rec[k].move) == bite_id:
			return open_rec[k]
	return {}

## Once per rendered frame while the foe's bite is open: the lip gap of its jaw (m) and its head length. The last sample before the closing state is the frame the bite lands.
func observe_jaw(st: Dictionary, alpha: float, gap: float, head: float) -> void:
	var rec := foe_windup()
	if rec.is_empty():
		return
	(rec.jaw as Array).append([elapsed_ms(st, alpha), gap])
	rec.head_len = head

## What the samples of one bite say: widest gape (m, share of head), ms to full gape (95 %), ms to the first opening (10 %), the gap on the last frame before the hit, shut on the hit.
## {} when the body has no jaw (no samples).
static func jaw_result(samples: Array, head: float) -> Dictionary:
	if samples.is_empty():
		return {}
	var mx := 0.0
	for p in samples:
		mx = maxf(mx, float(p[1]))
	if mx <= 0.001:
		return {}
	var t_first := -1.0
	var t_full := -1.0
	for p in samples:
		if t_first < 0.0 and float(p[1]) >= 0.1 * mx:
			t_first = float(p[0])
		if t_full < 0.0 and float(p[1]) >= 0.95 * mx:
			t_full = float(p[0])
	var last_gap := float(samples[samples.size() - 1][1])
	return {"max_gap_m": mx, "share": mx / maxf(head, 0.01), "t_first_ms": t_first, "t_full_ms": t_full, "hit_gap_m": last_gap, "shut_on_hit": last_gap <= 0.1 * mx + JAW_SHUT_ABS, "head_len": head}

## Wind-up progress of the open bite in sim ms (for the grey tell), -1 when there is none.
func elapsed_ms(st: Dictionary, alpha: float) -> float:
	var r := foe_windup()
	if r.is_empty():
		return -1.0
	return (float(int(st.get("tick", 0)) - int(r.start)) + alpha) * 100.0

## The grey-box tell at `ms` into the wind-up: 0..1, ease-out cubic over GREY_RAMP_MS, held to the active tick.
static func grey_tell(ms: float) -> float:
	if ms < 0.0:
		return 0.0
	var t := clampf(ms / GREY_RAMP_MS, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

# --- the practice loop --------------------------------------------------------------------------------------------------------

## After every tick, from the arena's ticked signal. A fight foe cannot be held back or moved once the fight is on (C refuses the teleport, the AI flag does not stop a fight), so the
## loop is a new world: REST_TICKS after a bite resolved, with nothing in the foe's hands, it returns "restart" and the scene builds the same world again, the Garfio 6 m away,
## which hunts you down: approach, wind-up, bite, every ~3.5 s. The restart is decided from the C state only (never from the look), so every look sees the same fight.
func practice_step(_session, st: Dictionary) -> String:
	if not practice or int(st.get("active", -1)) < 0:
		return ""
	var tick := int(st.get("tick", 0))
	if _resolve_tick >= 0 and tick >= _resolve_tick + REST_TICKS and open_rec.is_empty():
		_resolve_tick = -1
		restarts += 1
		return "restart"
	return ""

# --- the numbers ---------------------------------------------------------------------------------------------------------------------

func windup_values() -> Array:
	var out: Array = []
	for r in recs:
		out.append(int(r.windup_ms))
	return out

func windup_ms_now():
	return int(last.windup_ms) if not last.is_empty() and int(last.get("windup_ms", 0)) > 0 else null

## The tell, as the last bite measured it (null before one was seen) and the smallest over the session for the same look.
func tell_now():
	for i in range(recs.size() - 1, -1, -1):
		if float(recs[i].tell_first) >= 0.0:
			return float(recs[i].tell_ms)
	return null

func tell_min_of(label: String):
	var a: Array = tell_log.get(label, [])
	if a.is_empty():
		return null
	var m := 1e9
	for x in a:
		m = minf(m, float(x))
	return m

func tell_label() -> String:
	return "%s @%d" % ["grey-box" if greybox else variant_id(), foe_ms()]

# --- marks -----------------------------------------------------------------------------------------------------------------------------

func load_marks() -> void:
	marks = {}
	if FileAccess.file_exists(file_path()):
		var v = JSON.parse_string(FileAccess.get_file_as_string(file_path()))
		if typeof(v) == TYPE_DICTIONARY:
			marks = v

func mark_of() -> String:
	return str(marks.get(str(beat.get("id", "")), {}).get("mark", ""))

## Marks the open beat "holds" (it reads) or "no", with the current look. Returns "" or why not. Writes the file and prints the line.
func mark(value: String) -> String:
	if beat.is_empty():
		return "no beat is open"
	if value == "holds" and recs.is_empty():
		return "watch at least one bite first (the card has measured nothing yet)"
	var sha := MatrixData.build_sha()
	marks[str(beat.id)] = {"mark": value, "variant": variant_id(), "greybox": greybox, "date": Time.get_date_string_from_system(),
		"build": "" if sha == "unknown" else sha, "rules": (beat.get("certifies", []) as Array).duplicate(), "windup_ms": windup_ms_now(), "tell_ms": tell_now(), "foe_windup_ms": foe_ms()}
	var f := FileAccess.open(file_path(), FileAccess.WRITE)
	if f == null:
		return "could not write %s" % file_path()
	f.store_string(JSON.stringify(marks, "\t") + "\n")
	f.close()
	print("BEAT_CHECK %s %s %s" % [str(beat.id), value, variant_id()])
	return ""

## What N's note needs besides the arena's own meta.
func meta() -> Dictionary:
	return {"beat": str(beat.get("id", "")), "variant": variant_id(), "greybox": greybox, "windup_ms": windup_ms_now(), "tell_ms": tell_now(), "foe_windup_ms": foe_ms()}

# --- the panel -------------------------------------------------------------------------------------------------------------------------

static func wrap_text(text: String, width := 78, indent := "") -> String:
	var lines := PackedStringArray()
	var cur := ""
	for w in text.split(" "):
		if cur != "" and cur.length() + 1 + w.length() > width:
			lines.append(cur)
			cur = indent + w
		else:
			cur = w if cur == "" else cur + " " + w
	lines.append(cur)
	return "\n".join(lines)

static func _ms(x) -> String:
	return "--" if x == null else "%d ms" % int(roundf(float(x)))

func _ok(v, expect_min, expect_eq) -> String:
	if v == null:
		return ""
	if expect_eq != null:
		return "   OK" if int(v) == int(expect_eq) else "   NOT MATCHING"
	return "   OK" if float(v) >= float(expect_min) else "   TOO SHORT"

## The card as text, in four blocks that the panel shows side by side (the tests read them): title, info (page 0 the rules and the numbers, page 1 who can do what and what is frozen),
## live (the probes) and look (the variants and the keys).
const COL_W := 52

func sections(page := 0) -> Dictionary:
	var ex: Dictionary = beat.get("expect", {})
	var m := mark_of()
	var title := "BITE-1   beat %d of %d: %s      pillar: %s%s" % [int(beat.get("n", 1)), beats.size(), str(beat.get("title", "")).to_upper(), str(beat.get("pillar", "")),
		("      YOUR MARK: %s (%s)" % ["READS" if m == "holds" else "DOES NOT READ", str(marks[str(beat.id)].get("variant", ""))]) if m != "" else ""]
	var info := PackedStringArray()
	if page == 0:
		info.append("THE RULES                          [I: page 1/2]")
		for l in beat.get("rule_lines", []):
			info.append(wrap_text(str(l), COL_W, "        "))
		info.append("THE NUMBERS (read from the code)")
		for n in beat.get("numbers", []):
			if bool(n.get("show", true)) and int(n.get("page", 0)) == 0:
				info.append(wrap_text("%s: %s   [%s]" % [str(n.label), str(n.value), str(n.cite).replace("core/src/", "").replace("core/include/cpore/", "")], COL_W, "    "))
	else:
		info.append("WHO CAN DO WHAT DURING IT          [I: page 2/2]")
		for l in beat.get("who_can", []):
			info.append(wrap_text("- %s" % str(l), COL_W, "   "))
		info.append("FROZEN WHILE THIS CARD IS OPEN")
		for l in beat.get("frozen", []):
			info.append(wrap_text("- %s" % str(l), COL_W, "   "))
		info.append("MORE NUMBERS (read from the code)")          # kept off page 1/2 so the panel stays short and the fighters above it stay in view
		for n in beat.get("numbers", []):
			if bool(n.get("show", true)) and int(n.get("page", 0)) == 1:
				info.append(wrap_text("%s: %s   [%s]" % [str(n.label), str(n.value), str(n.cite).replace("core/src/", "").replace("core/include/cpore/", "")], COL_W, "    "))
	var live := PackedStringArray()
	live.append("LIVE (measured from the C state)")
	var w = windup_ms_now()
	live.append("windup_ms  %s   chosen %d ms (L)%s" % [_ms(w), foe_ms(), _ok(w, null, foe_ms())])
	live.append("foe bite damage   x%.2f of your own bite (read from C, A223)" % float(CporeWorld.get_foe_bite_damage()))
	var tl = tell_now()
	live.append("tell_ms    %s   expect >= %d ms%s" % [_ms(tl), int(ex.get("tell_ms_min", TELL_MIN_MS)), _ok(tl, ex.get("tell_ms_min", TELL_MIN_MS), null)])
	live.append("           (look: %s)" % tell_label())
	live.append("dodge room %s   from the first sign to the last press that still counts" % _ms(null if tl == null else float(tl) - DODGE_START_MS))
	if last.is_empty() or int(last.get("windup_ms", 0)) <= 0:
		live.append("gap        waiting for a bite")
	else:
		live.append("gap        %.1f m at start, %.1f m at the active tick" % [float(last.gap_start), float(last.gap_active)])
		live.append("           last bite: %s (reach 1.8 m, lunge 0.8 m)" % str(last.result))
	live.append_array(_mouth_lines())
	live.append("dodge      beat the bite %d / %d tries   (bites %d)" % [beaten, tries, bites])
	if not others.is_empty():
		var parts := PackedStringArray()
		for k in others:
			parts.append("%s %d" % [str(k), int(others[k])])
		live.append("other wind-ups, not this card (ms): %s" % ", ".join(parts))
	var tells := PackedStringArray()
	for lab in tell_log:
		tells.append("%s %s" % [str(lab), _ms(tell_min_of(str(lab)))])
	if not tells.is_empty():
		live.append(wrap_text("smallest tell per look: %s" % ",  ".join(tells), COL_W, "    "))
	var look := PackedStringArray()
	look.append("THE LOOK: %s" % ("GREY-BOX  (capsules, tint and lean, no art)" if greybox else "FULL LOOK"))
	for i in variants().size():
		var v: Dictionary = variants()[i]
		look.append("%s %d  %s" % [">" if i == variant_i else " ", i + 1, str(v.label)])
	look.append(wrap_text(str(variant().get("visual", "")), COL_W, "     "))
	look.append("KEYS  Y reads   X does not   N note")
	look.append("      B grey-box   V next look   H speed   Z practice %s" % ("ON" if practice else "off"))
	look.append("      L foe wind-up %s   (300 / 500 / 600 / 800)" % _foe_row())
	look.append("      Q / E dodge (S+Q/E back)   1 bite   R restart")
	look.append("      I rules / who can   G other decks   Esc back")
	var locked := PackedStringArray()
	for b in beats:
		if str(b.status) != "open":
			locked.append(str(b.title))
	look.append(wrap_text("locked until this one is picked: %s" % ", ".join(locked), COL_W, "    "))
	return {"title": title, "info": "\n".join(info), "live": "\n".join(live), "look": "\n".join(look)}

## The foe's mouth in the last bite: the gape, when it is open, and whether it is shut on the hit.
func _mouth_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var gp := variant_gape()
	var lookn := "as authored" if gp < 0.0 else "set to %d %% of head (look %s)" % [int(round(gp * 100.0)), variant_id()]
	if last.is_empty() or int(last.get("windup_ms", 0)) <= 0:
		out.append("mouth      waiting for a bite   (gape %s)" % lookn)
		return out
	var j: Dictionary = last.get("jaw", {})
	if j.is_empty():
		out.append("mouth      no jaw seen on this foe's bite")
		return out
	var ok_share: bool = float(j.share) >= JAW_GAPE_MIN - 0.005
	out.append("mouth      gape %.2f m = %d %% of head   expect >= %d %%%s" % [float(j.max_gap_m), int(round(float(j.share) * 100.0)), int(JAW_GAPE_MIN * 100.0), "   OK" if ok_share else "   LOW"])
	out.append("           opens at %s ms, full at %s ms of %d" % [_ms(float(j.t_first_ms)).replace(" ms", ""), _ms(float(j.t_full_ms)).replace(" ms", ""), int(last.windup_ms)])
	out.append("           shut on the hit: %s (%.2f m)   [gape %s]" % ["YES" if bool(j.shut_on_hit) else "NO", float(j.hit_gap_m), lookn])
	return out

func _foe_row() -> String:
	var parts := PackedStringArray()
	for i in FOE_WINDUPS.size():
		parts.append(("[%d]" if i == foe_i else "%d") % (int(FOE_WINDUPS[i]) * 100))
	return " ".join(parts)

func panel_text() -> String:
	var s := sections(0)
	var s1 := sections(1)
	return "\n".join([str(s.title), str(s.info), str(s1.info), str(s.live), str(s.look)])
