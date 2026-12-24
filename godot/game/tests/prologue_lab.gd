extends RefCounted
## EV-1 lab: the real first-loop world (the island, the roster and the C core exactly as island.gd builds them) driven without a scene, and the real quest.gd
## evaluated every tick, with the same QUEST payments first_quest.gd sends. Bots (prologue_bots.gd) play through the real verbs only (GO, ATTACK, EAT, GIFT,
## BEFRIEND, RECRUIT, LOCK, FLEE, DASH and the nest editor); nothing else changes the world. Used by `make eval-clumsy` and `make eval-dna`.

const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Quest := preload("res://game/stage/quest.gd")
const Setup := preload("res://game/stage/stage_setup.gd")
const Profile := preload("res://game/stage/profile.gd")

const V_GO := 2
const V_FLEE := 6
const V_ATTACK := 5
const V_GIFT := 12
const V_BEFRIEND := 11
const V_EAT := 15
const V_QUEST := 21
const V_RECRUIT := 22
const V_LOCK := 24
const V_DASH := 25
const V_WAIT := 1
const V_HEADING := 3
const REPEAT_BIT := 8
const EGG_ID := 3300
const MOUND_ID := 3202

var world: CporeWorld
var quest: Quest
var cur: Dictionary = {}
var seed_n := 1
var nest := Vector2.ZERO
var player_genome: Dictionary = {}
var log_done: Array = []          # [{tick, id, dna_total}]
var active_at: Dictionary = {}    # task id -> {tick, dna_total} when it became active
var deaths := 0
var _was_dead := false
var _paid := {}
var tick_count := 0
var note: Dictionary = {}

func _init(seed_value: int, island := "greybox") -> void:
	seed_n = seed_value
	var entry: Dictionary = Cache.build(Cache.game_params(seed_n, island), CporeTerrain.new(), "", false)
	var data := Data.new()
	data.setup(entry, false)
	world = CporeWorld.new()
	world.set_field(entry)
	var probe := CporeWorld.new()
	probe.set_field(entry)
	probe.reset({"terrain": 2})
	var manifest := Profile.load_json("res://game/data/parts.json")
	player_genome = Profile.load_json("res://game/data/starters/e_first.json")
	var pr := Profile.from_studio(player_genome, manifest)
	var setup: Dictionary = Setup.build(data, seed_n, pr.profile, Setup.garfio_profile(manifest), true, probe, true, false, {}, true)
	Setup.apply_pointer(setup, data, false, probe)
	nest = setup.nest
	if world.reset(setup) != 0:
		push_error("lab: the world rejected the setup")
	world.apply_legacy(-1, "fauces")        # StageSetup.apply_starter_parts: the jaws
	var lineage_error: String = preload("res://game/stage/lineage_session.gd").install(self, player_genome)    # island.gd: the first form of the lineage
	if lineage_error != "":
		push_error("lab: lineage " + lineage_error)
	quest = Quest.new("res://game/data/quests/first.json")
	quest.Places.ground = Callable(data, "ground")
	cur = world.state()
	_update_quest()

## Loads an owner's note: `dir` holds scenario.json and scenario.cpstate. The world is rebuilt for the note's island and seed, the saved state restored over it (the
## hash must match) and the quest put where the note had it. Returns "" or what went wrong.
static func load_note(dir: String):
	var jp := dir.path_join("scenario.json")
	var sp := dir.path_join("scenario.cpstate")
	if not FileAccess.file_exists(jp) or not FileAccess.file_exists(sp):
		return "no scenario.json / scenario.cpstate"
	var d = JSON.parse_string(FileAccess.get_file_as_string(jp))
	if typeof(d) != TYPE_DICTIONARY:
		return "scenario.json is not a JSON object"
	var lab = (load("res://game/tests/prologue_lab.gd")).new(int(d.get("island", {}).get("seed", 1)), str(d.get("island", {}).get("id", "greybox")))
	var rc: int = lab.restore_from(FileAccess.get_file_as_bytes(sp))
	if rc != 0:
		return "the saved state does not load in this build: " + CporeWorld.snapshot_error(rc)
	if str(lab.cur.hash) != str(d.get("hash", "")):
		return "the saved state and its .json disagree (hash)"
	lab.quest.from_dict(d.get("quest", {}))
	lab.note = d
	return lab

func restore_from(bytes: PackedByteArray) -> int:     # what LineageSession.install asks of the stage
	var rc := world.restore(bytes)
	cur = world.state()
	return rc

func tick() -> int:
	return int(cur.tick)

func me() -> Dictionary:
	return cur.entities[0]

func ent(id: int) -> Dictionary:
	return cur.entities[id]

func dist_to(id: int) -> float:
	return Vector2(float(ent(id).x) - float(me().x), float(ent(id).z) - float(me().z)).length()

func lost() -> bool:
	return bool(cur.parts.get("lost", false))

func in_fight() -> bool:
	return int(cur.active) >= 0

func finished() -> bool:
	return quest.finished()

## One tick with one input (the same as one stage_world.gd step_once with a queued order).
func step(input := {}) -> void:
	if input.has("run") or input.has("walk"):
		world.set_run(int(input.get("run", 0)) != 0)
		world.set_walk(int(input.get("walk", 0)) != 0)
	var h := world.step(input)
	if h == "":
		push_error("lab: input rejected: %s" % [input])
		return
	cur = world.state()
	tick_count += 1
	var dead := float(me().hp) <= 0.0 or int(cur.respawn_ticks) > 0
	if dead and not _was_dead:
		deaths += 1
	_was_dead = dead
	_update_quest()

func steps(n: int) -> void:
	for i in n:
		step()

func _update_quest() -> void:
	for id in quest.update(cur):
		var i := quest.step_index(id)
		log_done.append({"tick": tick(), "id": id, "dna_total": int(cur.social.dna_total)})
		var dna := quest.reward_of(id)
		if dna > 0 and not _paid.has(i):
			_paid[i] = true
			var h := world.step({"verb": V_QUEST, "target": i, "move": dna})   # first_quest.gd _complete: the payment is an input like any other
			cur = world.state()
	for s in quest.active_steps():
		var id := String(s.id)
		if not active_at.has(id):
			active_at[id] = {"tick": tick(), "dna_total": int(cur.social.dna_total)}

func task_tick(id: String) -> int:
	for r in log_done:
		if r.id == id:
			return int(r.tick)
	return -1

func mound() -> Dictionary:
	for n in cur.get("nests", []):
		if str(n.kind) == "raider":
			return n
	return {}

func herd() -> Dictionary:
	for n in cur.get("nests", []):
		if str(n.kind) == "grazer":
			return n
	return {}

func in_pack(id: int) -> bool:
	for c in cur.get("pack", []):
		if int(c.id) == id:
			return true
	return false
