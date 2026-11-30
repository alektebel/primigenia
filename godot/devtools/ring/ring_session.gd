extends RefCounted
## The fight ring without a window (docs/briefs/fight-ring.md): one C stage on flat terrain, the player's body, the foes, the tracker, the
## time controls and the scripted kiter. The scene (ring_scene.gd) only draws it; tests drive this class directly.
##
## Determinism: the C world sees only the inputs it is given. Anything the ring adds (the kiter's teleports, the AI_OFF flag, the loadout
## orders of a preset) goes through the logged debug ops and orders, so a ring session replays bit for bit, overlays on or off.

const StageWorld := preload("res://game/stage/stage_world.gd")
const Profile := preload("res://game/stage/profile.gd")
const Tracker := preload("res://devtools/ring/ring_tracker.gd")
const Foes := preload("res://devtools/ring/ring_foes.gd")
const LineageSession := preload("res://game/stage/lineage_session.gd")

const V_WAIT := 1
const V_ATTACK := 5
const V_LOADOUT := 10
const DBG_TELEPORT := 1
const DBG_HEAL := 4
const DBG_FLAGS := 6
const DBG_GRANT := 8
const FLAG_AI_OFF := 2
const FLAG_INF_STAMINA := 4
const FLAG_SONG_CALM := 64
const SPEEDS := [0.25, 0.5, 1.0]

## Presets: id, label, the foes ({kind, x, z} relative to the player's start at the origin, +z ahead), and a one-line instruction. `needs` names
## what greys a preset out (friends need the pack-defend branch, A108).
const PRESETS := [
	{"id": "runner", "label": "bite a fleeing runner", "foes": [{"kind": "runner", "x": 0.0, "z": 9.0}], "how": "press 1 (bite): it runs, count the cancels"},
	{"id": "charge", "label": "charge then bite", "foes": [{"kind": "dummy", "x": 0.0, "z": 16.0}], "how": "press the charge slot, then the bite; the body must have a horn", "loadout": [1, 0]},
	{"id": "kiter", "label": "kiter", "foes": [{"kind": "kiter", "x": 0.0, "z": 10.0}], "how": "chase it: it keeps 8-12 m outside a fight"},
	{"id": "garfio", "label": "Garfio: stalks, then bites", "foes": [{"kind": "Garfio", "x": 0.0, "z": 14.0}], "how": "watch only the foe: circling is a stalk, a wind-up is an attack"},
	{"id": "espinodo", "label": "Espinodo: never turns its back to shoot", "foes": [{"kind": "Espinodo", "x": 0.0, "z": 14.0}], "how": "it shoots from the circle band, facing you"},
	{"id": "rondo", "label": "Rondo: bite it under half hp", "foes": [{"kind": "Rondo", "x": 0.0, "z": 14.0}], "how": "above half it stalks and spits; under half it flees, back turned"},
	{"id": "two", "label": "two foes", "foes": [{"kind": "Garfio", "x": -6.0, "z": 14.0}, {"kind": "Rondo", "x": 7.0, "z": 12.0}], "how": "Tab picks the target"},
	{"id": "friends", "label": "friends join", "foes": [{"kind": "Garfio", "x": 0.0, "z": 14.0}], "how": "the pack defends the player", "needs": "pack-defend"},
	# The loop lab (docs/plans/loop-lab.md): the same C world, two arenas. `family` = siblings of the player's body (FL7), `flags` = C debug flags.
	{"id": "lab_fight", "label": "Loop lab: fight arena", "foes": [{"kind": "scout", "x": 0.0, "z": 14.0}], "how": "the raider scout; your two siblings join about 3 s after your first bite", "family": 2, "lab": "fight"},
	{"id": "lab_song", "label": "Loop lab: song arena", "foes": [{"kind": "Rondo", "x": 0.0, "z": 12.0}], "how": "Tab, echo the phrase with 1-3, then U", "family": 3, "kin": 1, "lab": "song", "flags": 64},
	{"id": "lab_matrix", "label": "Loop lab: fight matrix", "foes": [{"kind": "scout", "x": 0.0, "z": 14.0}], "how": "Tab next scenario, Shift+Tab previous", "family": 2, "lab": "matrix"},
	{"id": "dummy", "label": "dummy", "foes": [{"kind": "dummy", "x": 0.0, "z": 8.0}], "how": "a body that never moves: every attack should land"},
]

var stage                              # StageWorld
var tracker := Tracker.new()
var genome: Dictionary = {}
var player_profile: Dictionary = {}
var foes: Array = []                   # describe() + x, z, id (entity id)
var foe_specs: Array = []              # the [{kind, x, z}] the world was built from (reset repeats it)
var extra: Dictionary = {}             # loop lab: {family, nest}, passed to Foes.build
static var matrix_start: Dictionary = {}     # fight matrix: {foes, extra, seed} the next load_preset("lab_matrix") builds
var extra_flags := 0                   # loop lab: C debug flags OR-ed into the session flags (SONG_CALM)
var selected := -1                     # entity id of the target
var pending = null                     # {target, move}: the attack re-sent every tick (like stage_ui)
var speed_index := 2
var infinite_stamina := false
var rounds := 0
var preset_id := ""
var error := ""
var keys_override = null               # tests: a Callable returning a movement input, else null
var move_input: Callable = Callable()  # () -> Dictionary movement input of the player when no attack is pending (the scene's PlayerInput)
var attack_log: Array = []             # [{tick, move, target}] every explicit press, for tests and the CSV
var _last_input := {"verb": 0}
var _kite_dirty := false
var _was_active := false

func _init() -> void:
	tracker.move_reach = tracker.move_reach.duplicate()

# --- build -----------------------------------------------------------------------------------------------

## Builds the stage for `genome` and `specs` ([{kind, x, z}]). Returns "" or the error.
func start(p_genome: Dictionary, specs: Array, seed := 7, p_extra := {}) -> String:
	genome = p_genome
	extra = p_extra.duplicate()
	extra_flags = int(extra.get("flags", 0))
	foe_specs = specs.duplicate(true)
	var manifest := Profile.load_json("res://game/data/parts.json")
	var pr := Profile.from_studio(genome, manifest)
	if not pr.ok:
		error = "the body has no combat profile: %s" % pr.error
		return error
	player_profile = pr.profile
	if extra.has("player_profile"):
		player_profile = player_profile.duplicate(true)
		player_profile.merge((extra.player_profile as Dictionary).duplicate(true), true)       # the fight matrix: the attack set of the scenario (matrix_data.gd)
	if stage != null and is_instance_valid(stage):
		stage.free()
	stage = StageWorld.new()
	stage.name = "RingStage"
	stage.edit_anywhere = true
	var built: Dictionary = Foes.build(player_profile, foe_specs, seed, extra)
	foes = built.foes
	for i in foes.size():
		foes[i]["id"] = i + 1
	stage.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	stage.input_provider = _provide
	stage.after_tick = _after_tick
	var rc: int = stage.reset(built.setup)
	if rc != 0:
		error = "the C world rejected the ring setup (%d)" % rc
		return error
	for i in foes.size():
		tracker.kinds[i + 1] = str(foes[i].kind)
	_grant_parts()
	var flags := extra_flags
	if Foes.all_dummies(foes):
		flags |= FLAG_AI_OFF
	if infinite_stamina:
		flags |= FLAG_INF_STAMINA
	if flags != 0:
		stage.debug_now({"op": DBG_FLAGS, "a": flags})
	if extra.has("hp_share") and float(extra.hp_share) < 1.0:
		stage.debug_now({"op": DBG_HEAL, "id": 0, "x": float(player_profile.hp) * float(extra.hp_share), "z": -1.0})       # an escape scenario starts hurt
		stage.cur = stage.world.state()
	selected = 1 if foes.size() > 0 else -1
	pending = null
	_was_active = false
	_kite_dirty = false
	rounds += 1
	error = ""
	return ""

func _grant_parts() -> void:
	var ids: Array = LineageSession.part_ids()
	var done := {}
	for p in genome.get("parts", []):
		var id: int = ids.find(str(p.type))
		if id >= 0 and not done.has(id):
			done[id] = true
			stage.debug_now({"op": DBG_GRANT, "id": 0, "a": id})

## Same foes, same body, new world. The tracker keeps its counters (a session is many rounds); `clear_counters()` empties it.
func reset() -> String:
	return load_preset(preset_id) if preset_id != "" else start(genome, foe_specs, 7, extra)

func free_all() -> void:
	if stage != null and is_instance_valid(stage):
		stage.free()
	stage = null

func clear_counters() -> void:
	var kinds := tracker.kinds.duplicate()
	tracker = Tracker.new()
	tracker.kinds = kinds
	attack_log = []

func load_preset(id: String) -> String:
	if id == "lab_matrix" and not matrix_start.is_empty():
		preset_id = id
		return start(genome, matrix_start.foes, int(matrix_start.get("seed", 1)), matrix_start.extra)       # a scenario of the fight matrix (arena_scene.gd sets matrix_start)
	for p in PRESETS:
		if p.id == id:
			if p.has("needs") and not preset_available(id):
				return "preset '%s' needs %s, which is not merged" % [id, p.needs]
			preset_id = id
			var ex := {}
			if p.has("family"):
				ex["family"] = int(p.family)
			if p.has("kin"):
				ex["kin"] = int(p.kin)       # a 4th of your species, unbonded, waiting at the nest: U alone recruits it (A136)
			if p.has("flags"):
				ex["flags"] = int(p.flags)
			var err := start(genome, p.foes, 7, ex)
			if err == "":
				if p.has("loadout"):
					var mv: Array = p.loadout
					for i in mv.size():
						stage.queue_order({"verb": V_LOADOUT, "target": i + 1, "move": int(mv[i])})
					stage.step_ticks(mv.size())
			return err
	return "no preset '%s'" % id

## Greyed presets: "friends join" needs A108 (branch sim/pack-defend). It is merged when the C world has a pack-defend rule; none is built yet.
static func preset_available(id: String) -> bool:
	for p in PRESETS:
		if p.id == id:
			return not p.has("needs")
	return false

# --- input ----------------------------------------------------------------------------------------------

## The stage asks for the input of the next tick: the standing attack (like stage_ui re-sends it) or the player's movement.
func _provide() -> Dictionary:
	var st: Dictionary = stage.cur
	var active: bool = int(st.active) >= 0
	if _was_active and not active:
		pending = null
	_was_active = active
	# the player's own movement is read first: keys or a click-walk replace a standing attack (as stage_ui does)
	var walk := {"verb": V_WAIT}
	if keys_override != null:
		walk = (keys_override as Callable).call()
	elif move_input.is_valid():
		walk = move_input.call()
	if int(walk.get("verb", 0)) == 3 or int(walk.get("verb", 0)) == 2:
		pending = null
	var out := {"verb": 0}
	if pending != null:
		var tgt: int = int(pending.target)
		if tgt >= st.entities.size() or bool(st.entities[tgt].dead) or (active and int(st.active) + 1 != tgt):
			pending = null
		else:
			out = {"verb": V_ATTACK, "target": tgt, "move": int(pending.move), "run": 0 if active else 1}
			if int(pending.move) == 3 or int(pending.move) == 10:
				out["dir"] = int(pending.get("hold", 0))
			_last_input = out
			return out
	out = walk
	_last_input = out
	return out

## Key 1-4: press the move in loadout slot `slot` on the selected foe. Returns "" or why nothing happened.
func press_slot(slot: int) -> String:
	var lo: Dictionary = stage.cur.loadout
	var mv := int(lo.slots[slot]) if slot >= 0 and slot < lo.slots.size() else -1
	if mv < 0:
		return "slot %d is empty" % (slot + 1)
	return press_move(mv)

func press_move(mv: int, hold := 0) -> String:
	if selected < 1 or selected >= stage.cur.entities.size() or bool(stage.cur.entities[selected].dead):
		return "no live target (Tab picks one)"
	tracker.press(mv, selected, stage.cur)
	attack_log.append({"tick": int(stage.cur.tick), "move": mv, "target": selected})
	pending = {"target": selected, "move": mv, "hold": hold}
	return ""

## A debug op applied between ticks (kill, heal, teleport): the result code, with the stage state refreshed so the next press sees it.
func debug(op: Dictionary) -> int:
	var rc: int = stage.debug_now(op)
	stage.cur = stage.world.state()
	return rc

## The wild entity ids of the player's family (loop lab): they come after the foes.
func family_ids() -> Array:
	var out: Array = []
	for j in int(extra.get("family", 0)) + int(extra.get("kin", 0)):
		out.append(foes.size() + 1 + j)
	return out

func select_next() -> void:
	var n: int = foes.size() + 1
	for k in range(1, n):
		var id := (selected - 1 + k) % (n - 1) + 1
		if not bool(stage.cur.entities[id].dead):
			selected = id
			return

func cancel_attack() -> void:
	pending = null

# --- time -------------------------------------------------------------------------------------------------

func set_speed_index(i: int) -> void:
	speed_index = clampi(i, 0, SPEEDS.size() - 1)
	stage.timescale = SPEEDS[speed_index]

func cycle_speed() -> void:
	set_speed_index((speed_index + 1) % SPEEDS.size())

func toggle_pause() -> void:
	stage.paused = not stage.paused

func frame_step() -> void:
	stage.step_ticks(1)

func set_infinite_stamina(on: bool) -> void:
	infinite_stamina = on
	var flags := extra_flags | (FLAG_AI_OFF if Foes.all_dummies(foes) else 0) | (FLAG_INF_STAMINA if on else 0)
	stage.debug_now({"op": DBG_FLAGS, "a": flags})

# --- per tick -------------------------------------------------------------------------------------------

func _after_tick(state: Dictionary) -> void:
	tracker.feed(stage.prev, state, _last_input)
	_drive_puppets(state)

## Puppets after every tick: the kiter is put back inside its band, a dummy back on its spot, each with a logged teleport (the next tick's first
## debug op). Never during the foe's own fight (C refuses it).
func _drive_puppets(state: Dictionary) -> void:
	var p: Dictionary = state.entities[0]
	for f in foes:
		var mode := str(f.puppet)
		if mode == "":
			continue
		var id := int(f.id)
		var e: Dictionary = state.entities[id]
		if bool(e.dead) or int(state.active) + 1 == id:
			continue
		var here := Vector2(float(e.x), float(e.z))
		var to = null
		if mode == "kiter":
			to = Foes.kite_step(here, Vector2(float(p.x), float(p.z)))
		elif here.distance_to(Vector2(float(f.x), float(f.z))) > 0.01:
			to = Vector2(float(f.x), float(f.z))
		if to != null:
			stage.queue_debug({"op": DBG_TELEPORT, "id": id, "x": (to as Vector2).x, "z": (to as Vector2).y})

# --- queries (the overlays and the HUD read these) -----------------------------------------------------------

func player_pos() -> Vector2:
	var p: Dictionary = stage.cur.entities[0]
	return Vector2(float(p.x), float(p.z))

func foe_pos(id: int) -> Vector2:
	var e: Dictionary = stage.cur.entities[id]
	return Vector2(float(e.x), float(e.z))

func gap(id: int) -> float:
	return Tracker.gap_to(stage.cur, id)

func hash_text() -> String:
	return str(stage.cur.hash)

## Plain-text session summary line for the on-screen bar and the exported .txt.
func summary_line() -> String:
	return tracker.summary_line()

func export_csv() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	return tracker.export_session("user://fight-ring", stamp)
