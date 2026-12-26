extends Node
## Glue of the first end-to-end chain (docs/godot/FIRST-QUEST.md): the task model (quest.gd), its card and whispers, the dig verb
## (key X and the chip at your feet), the beds and holes (dig_site.gd), the finds, the burn a flame leaves on a creature and the
## minimap ping. The world is C's; this node only reads `stage.cur` once per tick and sends the same orders a player would.

const Quest := preload("res://game/stage/quest.gd")
const Guide := preload("res://game/stage/goal_guide.gd")
const DigSite := preload("res://game/stage/dig_site.gd")
const FlameFx := preload("res://game/actors/flame_fx.gd")
const Strings := preload("res://ui/strings.gd")
const Palette := preload("res://ui/palette.gd")

var growth_dna := Quest.FIRST_GROWTH_DNA_FALLBACK   # read from the core state (social.first_growth_dna) on every refresh
const END_CARD_DELAY := 5.0
const GIANT_LOOK_S := 3.0            # STARTING VALUE: with no cinematic, this long to look at the giant before the end card (goals_test)
const REMIND_TICKS := 600            # STARTING VALUE: 60 s at 1x with no progress and the goal line is said again (goals_test: the reminder)
const REMIND_NEARER_M := 5.0         # coming this much nearer to the goal is progress
const WALK_WARN_M := 45.0            # STARTING VALUE: m to the leader. Running inside 15 m of any member scares the herd (stage_nest.c), seen 24 m from the leader; 45 leaves time to read (goals_test meet)
const V_DIG := 20
const V_QUEST := 21
const EV_DUG := 30
const EV_MOVE_USED := 31
const EV_PART_FOUND := 21
const FIND_NAMES := ["dig_nothing", "dig_grub", "dig_pebble", "dig_wing", "dig_bone"]

signal task_done(id: String)
signal first_friend(friend: int, leader: int, sent_home: int)      # A263.3, once in a lineage, in the tick the last note lands: world ids; sent_home 0 when there was room
signal giant_seen                    # the last task of the prologue is done: once in a life

var island: Node3D
var stage: Node
var ui                       # GameUI
var quest := Quest.new()
var dig_site: Node3D
var enabled := true
var log: Array = []          # [{tick, id}] completed tasks, for tests and the evidence
var _burning := {}           # entity id -> true while its host carries flames
var _pending: Array = []     # completion announcements waiting for the previous whisper to clear
var _announce_clock := 0.0
var _was_digging := 0
var goals: Array = []        # goal_guide.gd goals of the open tasks, the one on the card first
var _front := ""             # step id of the goal on the card
var _progress := ""          # what counts as "the same goal as before"
var _progress_t := 0
var _progress_d := INF
var _warned_t := -1000
var _was_at := Vector2.INF   # the player a tick ago
var _called := 0             # the grazer that calls, put in Befriend by the guide (negative: between two of its phrases)

func setup(isl: Node3D) -> void:
	island = isl
	stage = isl.stage
	ui = isl.stage_ui.ui
	enabled = bool(Game.settings.get("first_quest", true))
	if not bool(Game.settings.get("first_loop", false)):
		quest = Quest.new("res://game/data/quests/second.json")
	dig_site = DigSite.new()
	dig_site.name = "DigSite"
	island.add_child(dig_site)
	dig_site.setup(stage, Callable(Game, "visual_ground"))
	ui.dig_pressed.connect(dig)
	stage.ticked.connect(_on_tick)
	ui.quest_card.enabled = enabled
	ui.end_card.keep_playing.connect(_end_seen)
	quest.island_id = String(Game.data.island_id)
	Quest.Places.ground = Callable(Game.data, "ground")
	var giant := preload("res://game/stage/pass_giant.gd").new()
	giant.name = "PassGiant"
	add_child(giant)
	giant.setup(island)
	_refresh(stage.cur)

# --- the dig verb ----------------------------------------------------------------------------------------------------------

## The same order the key sends: one input at the next tick; C answers (hard ground, already dug, tired) and the refusal is a whisper.
func dig() -> void:
	if stage == null or stage.paused or ui.paused or ui.journal.open:
		return
	stage.queue_order({"verb": V_DIG})
	_check_refusal()

func _check_refusal() -> void:
	await stage.ticked        # the order is applied on the next step; C's answer is in `error` after it
	match int(stage.cur.get("error", 0)):
		-27:
			ui.show_message(Strings.t("dig_hard"), "info")
		-28:
			ui.show_message(Strings.t("dig_again"), "info")
		-19:
			ui.show_message(Strings.t("dig_tired"), "info")
			ui.signs.poke("stamina")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("dig"):
		dig()
		get_viewport().set_input_as_handled()

# --- every tick ------------------------------------------------------------------------------------------------------------

func _on_tick(state: Dictionary) -> void:
	_first_friend(state)
	for ev in state.get("social_events", []):
		match int(ev.type):
			EV_DUG:
				_dug(ev, state)
			EV_PART_FOUND:
				if int(ev.target) == _part_index(state, "fire_gland"):
					ui.show_message(Strings.t("fire_gland_found"), "info")
	for n in state.get("nests", []):
		if str(n.kind) == "grazer":
			ui.petals.call_progress(n)
	if enabled and island.get("cine") != null and "by_sight" in island.cine:
		island.cine.by_sight = str(quest.chain.id) != "first"      # the last task plays the giant's cinematic, not the first glimpse of it
	if enabled:
		for id in quest.update(state):
			_complete(id, state)
	var digging := int(state.get("dig", {}).get("digging", 0))
	if digging > 0 and _was_digging == 0 and island.hosts.has(0) and island.hosts[0].layer() != null:
		island.hosts[0].layer().trigger("eat")     # the head goes down to the soil
	_was_digging = digging
	_dig_hint(state)
	_refresh(state)
	_guide(state)
	_burn_fx(state)
	_announce_clock = maxf(_announce_clock - 0.1, 0.0)
	if _announce_clock <= 0.0 and not _pending.is_empty():
		var line: String = _pending.pop_front()
		ui.show_message(line, "info")
		_announce_clock = 2.4

## The only dig prompt (A54): "X: dig", once per profile, the first time the dig task is the one in front of the player.
func _dig_hint(state: Dictionary) -> void:
	if bool(Game.settings.get("hint_dig_seen", false)):
		return
	var seen := int(state.get("dig", {}).get("dug", 0)) > 0
	if not seen and enabled and not quest.finished() and String(quest.current().get("id", "")) == "dig" and not stage.paused and not ui.paused:
		ui.show_message(Strings.t("dig_hint"), "info")
		seen = true
	if seen:
		Game.settings["hint_dig_seen"] = true
		Game.save_settings()

func _part_index(state: Dictionary, id: String) -> int:
	for p in state.get("parts", {}).get("discovered", []):
		if String(p.id) == id:
			return int(p.index)
	return -999

func _dug(ev: Dictionary, state: Dictionary) -> void:
	var find := int(ev.move)
	if find < 0:
		ui.show_message(Strings.t("dig_stopped"), "info")
		return
	ui.show_message(Strings.t(FIND_NAMES[clampi(find, 0, FIND_NAMES.size() - 1)]), "info")

func _complete(id: String, state: Dictionary) -> void:
	var i := quest.step_index(id)
	var step: Dictionary = quest.steps()[i]
	var dna := quest.reward_of(id)
	if dna > 0:
		stage.queue_order({"verb": V_QUEST, "target": i + (5 if str(quest.chain.id) == "second" else 0), "move": dna})      # an input like any other: logged, so a replay pays it too
	var lang := Strings.language()
	log.append({"tick": int(state.tick), "id": id})
	if quest.finished() and str(quest.chain.id) == "first":
		_meet_giant()
	var au = island.stage_ui.ui.audio
	if au != null and au.has_method("pointer_cue"):
		au.pointer_cue("open", island.player_pos)      # the two-note chime the game already has
	if id in ["friend", "recruit"]:
		island.stage_ui.release_verb(&"recruit")      # U stays armed otherwise, and the next click near a packmate sends it home
	ui.quest_card.done_beat(quest.text_of(step.title, lang))      # on the card itself, with its tick: no second line in the middle of the screen
	task_done.emit(id)
	Game.loop_event.emit("quest_done:" + id, {})

const EV_BOND_MADE := 12
const EV_FRIEND_JOINED := 32
const EV_FRIEND_LEFT := 33
const LEFT_DISBAND := 7
## A friend that joins in the very tick it is made is the first one (stage_world.c cp_stage_first_friend): later ones wait for U. Its cinematic (ui/cinematics) hangs here.
func _first_friend(state: Dictionary) -> void:
	var made := 0
	var joined := 0
	var home := 0
	for ev in state.get("social_events", []):
		match int(ev.type):
			EV_BOND_MADE: made = int(ev.target)
			EV_FRIEND_JOINED: joined = int(ev.by)
			EV_FRIEND_LEFT: home = int(ev.by) if int(ev.move) == LEFT_DISBAND else home
	if made <= 0 or made != joined:
		return
	var leader := 0
	for n in state.get("nests", []):
		if n.get("members", []).has(float(made)) or n.get("members", []).has(made):
			leader = int(n.get("leader", 0))
	first_friend.emit(made, leader, home)
	var cine = island.get("cine")
	if cine != null and cine.has_method("play"):
		cine.play("first_friend", {"friend": made, "leader": leader, "sent_home": home})

## The giant is seen (A257): its cinematic (ui/cinematics: island.cine), then the end card. Without one, a moment to look at it.
func _meet_giant() -> void:
	giant_seen.emit()
	while is_inside_tree() and spines_due(stage.cur):       # A265.4: the film too waits for the fight with the spines, 60 s at the most (CP_SPINES_WAIT_T)
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var cine = island.get("cine")
	if cine != null and cine.has_method("play") and cine.play("giant"):
		await cine.finished
		if cine.play("beyond"):          # A266.1: the closing image, the island behind the pass; never over a fight
			await cine.finished
		_end_soon(0.0)
	else:
		_end_soon(GIANT_LOOK_S)

const RAID_SPINES := 5               # world.h CP_RAID_SPINES
## A raider is on its way to the spined player, or fights them (A265.4). The core ends it after 60 s without a fight, so the end never waits longer for one that cannot come.
static func spines_due(state: Dictionary) -> bool:
	for n in state.get("nests", []):
		if int(n.get("raid_kind", 0)) == RAID_SPINES and str(n.get("state", "")) == "broken":
			return true
	return false

## The end card comes after the last whisper (A240). A game saved in between shows it when it is loaded (from_dict).
func _end_soon(delay := END_CARD_DELAY) -> void:
	_end_wait = maxf(delay, 0.01)
	_calm = CALM_S

const CALM_S := 2.0                  # STARTING VALUE: out of a fight and alive this long before the end card may cover the picture (review2_test)
var _end_wait := 0.0                 # s until the end card is due; 0 = none is
var _calm := 0.0

func _end_card_due(dt: float) -> void:
	if _end_wait <= 0.0 or stage.paused or ui.paused:
		return
	if not (quest.finished() and str(quest.chain.id) == "first"):
		_end_wait = 0.0
		return
	var st: Dictionary = stage.cur
	var busy := int(st.get("active", -1)) >= 0 or bool(st.entities[0].get("dead", false)) or int(st.get("respawn_ticks", 0)) > 0 or spines_due(st)
	_calm = 0.0 if busy else _calm + dt
	_end_wait = maxf(_end_wait - dt, 0.01)
	if _end_wait <= 0.01 and _calm >= CALM_S:
		_end_wait = 0.0
		ui.end_card.show_card(_minutes())

func _end_seen() -> void:
	if quest.finished() and str(quest.chain.id) == "first":
		_free_play()

# --- after the end card, and the time played (review-feel F4) ----------------------------------------------------------------

var free_play := false       # the end card was read: the valley stays, with no task card, no mark and no new chain
var played_s := 0.0          # real seconds of play: walking, fighting and the nest editor; not the pause menu
const FRAME_MAX_S := 0.25    # a frame longer than this is a load or a suspended laptop, not play

func _free_play() -> void:
	free_play = true
	enabled = false
	_front = ""
	ui.quest_card.enabled = false
	_refresh(stage.cur)
	_guide(stage.cur)

func _process(dt: float) -> void:
	if ui != null and not ui.paused and not ui.end_card.open:
		played_s += minf(dt, FRAME_MAX_S)
	if ui != null:
		_end_card_due(dt)

func _minutes() -> int:
	return maxi(1, roundi(played_s / 60.0))

# --- the goal in front (goal_guide.gd) ---------------------------------------------------------------------------------------

func front() -> Dictionary:
	return goals[0] if not goals.is_empty() else {}

func _find_goals(state: Dictionary) -> void:
	goals = Guide.goals(state, quest) if enabled else []
	if goals.is_empty():
		return
	var i := Guide.focus(goals, _front, Vector2(float(state.entities[0].x), float(state.entities[0].z)))
	goals.push_front(goals.pop_at(i))
	_front = String(goals[0].step)

func goal_text(g: Dictionary) -> String:
	if int(stage.cur.get("active", -1)) >= 0 and not String(g.key) in ["egg_scout", "egg_coming"]:
		return Strings.t("goal_fight")
	return Strings.t("goal_" + String(g.key), g.args)

## The marks in the world, the help with the leader's call, the walking warning and the reminder.
func _guide(state: Dictionary) -> void:
	var me := Vector2(float(state.entities[0].x), float(state.entities[0].z))
	var marks: Array = []
	var sui = island.stage_ui
	# before the marks: the song puts its creature down when it ends, and the mark is drawn on it from the same tick
	var call: Array = goals.filter(func(g): return String(g.key) == "herd_answer")
	if not call.is_empty() and _called != int(call[0].id):
		_called = int(call[0].id)
		sui.hear_call(_called)
	elif call.is_empty() and _called != 0 and goals.any(func(g): return String(g.key) == "herd_listen" and int(g.id) == absi(_called)):
		_called = -absi(_called)               # between two phrases the keys stay; the next call is heard anew
	elif call.is_empty() and _called != 0:
		_called = 0
		sui.release_verb(&"befriend")
	for g in goals.slice(0, 1):
		var name_key := Guide.mark_key(g)
		if name_key == "" or Guide.has_own_mark(g) or (int(g.id) > 0 and int(g.id) == sui.selected_id):      # a picked creature has its own arrows and name
			continue
		var tall := 2.6
		if int(g.id) > 0 and island.hosts.has(int(g.id)):
			tall = float(island.hosts[int(g.id)].height()) + 0.3 + 0.07 * me.distance_to(Vector2(float(g.x), float(g.z)))      # close by it sits on its head, not over whoever stands behind (review 2, u6); far off its number hangs under it and must not lie on the body
		if String(g.step) == "giant":
			tall = 0.6                        # on the ground of the overlook: higher up it would sit on the giant behind it
		marks.append({"key": "%s:%s" % [g.step, name_key], "world": Vector3(float(g.x), Game.visual_ground(float(g.x), float(g.z)) + tall, float(g.z)),
			"label": "", "dist": me.distance_to(Vector2(float(g.x), float(g.z))) if String(g.key) != "mound_bite" else 0.0,
			"click": String(g.key) == "mound_bite" and not sui.mound_biting() and int(state.get("active", -1)) < 0 and not bool(state.entities[0].get("dead", false))})      # the card names the place; the mark points and says how far
	ui.goal_mark.set_items(marks)
	if sui.pack_slots != null:
		sui.pack_slots.point_home = goals.any(func(g): return String(g.key) == "friend_slot")
	if goals.is_empty():
		_was_at = me
		return
	var g: Dictionary = goals[0]
	var d := me.distance_to(Vector2(float(g.x), float(g.z)))
	var tick := int(state.get("tick", 0))
	if String(g.key) in ["herd_walk", "herd_stay", "herd_give", "herd_listen"] and d < WALK_WARN_M and tick - _warned_t > 100 and String(state.get("player", {}).get("gait", "")) != "walk" and me.distance_to(_was_at) > 0.1:      # > 1 m/s, as cp_stage_player_runs
		_warned_t = tick
		if _taught():
			island.first_steps.insist()          # the tutorial strip is asking for the same: one voice
		else:
			ui.show_message(Strings.t("goal_walk_warning"), "info")
	_was_at = me
	var sign_now := "%s|%s|%s" % [g.step, g.key, str(g.args)]
	if sign_now != _progress or d < _progress_d - REMIND_NEARER_M or bool(g.wait) or int(state.get("active", -1)) >= 0:
		_progress = sign_now
		_progress_t = tick
		_progress_d = d
	elif tick - _progress_t >= REMIND_TICKS:
		_progress_t = tick
		_progress_d = d
		ui.goal_mark.nudge()                 # the line is on the card already: the card and the mark light up
		ui.quest_card.nudge()
		ui.minimap.poke()

## The task card has a goal of the prologue on it: it says what the raid and the herd ask for, so the passing lines for the same events stay silent (stage_ui.gd).
func card_speaks() -> bool:
	return enabled and not goals.is_empty() and ui.quest_card.enabled and not ui.quest_card.collapsed

## Something the card is about just happened: look at it.
func nudge() -> void:
	ui.quest_card.nudge()
	ui.goal_mark.nudge()

## The tutorial strip (first_steps.gd) is speaking.
func _taught() -> bool:
	return island.first_steps != null and island.first_steps.speaking()

## The journal's Tareas page: [{title, hint, done, status: done|now|later, reward}] in chain order.
func task_rows() -> Array:
	var out: Array = []
	for i in quest.steps().size():
		var s: Dictionary = quest.steps()[i]
		out.append({"title": s.title, "hint": _with_dna(s.hint), "done": s.done, "reward": int(s.get("reward", {}).get("dna", 0)),
			"status": "done" if quest.done_at.has(String(s.id)) else ("now" if quest.active_steps().has(s) else "later")})
	return out

## DNA still missing for an "evolved" condition inside `cond` (0 when none, or when the lifetime DNA already covers it).
func _growth_of(state: Dictionary) -> int:
	return int(state.get("social", {}).get("first_growth_dna", Quest.FIRST_GROWTH_DNA_FALLBACK))

## Fills {dna} in a quest text (en/es dictionary or string) with the core threshold.
func _with_dna(v: Variant) -> Variant:
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = String(v[k]).replace("{dna}", str(growth_dna))
		return o
	return String(v).replace("{dna}", str(growth_dna))

func dna_gap(cond: Dictionary, state: Dictionary) -> int:
	var need := -1
	if String(cond.get("type", "")) == "evolved":
		need = int(cond.get("dna", _growth_of(state)))
	for c in cond.get("of", []):
		if c is Dictionary and String(c.get("type", "")) == "evolved":
			need = int(c.get("dna", _growth_of(state)))
	if need < 0:
		return 0
	return maxi(0, need - int(state.get("social", {}).get("dna_total", 0)))

## The card's model and the minimap ping, from the quest and the state.
func _refresh(state: Dictionary) -> void:
	var lang := Strings.language()
	var marks: Array = []
	for i in quest.steps().size():
		marks.append(quest.done_at.has(String(quest.steps()[i].id)))
	growth_dna = _growth_of(state)
	var m := {"title": quest.text_of(quest.chain.get("title", ""), lang), "index": quest.step, "total": quest.steps().size(),
		"marks": marks, "finished": quest.finished(), "step_title": "", "hint": "", "parts": []}
	_find_goals(state)
	if not goals.is_empty():
		m.step_title = quest.text_of(quest.steps()[quest.step_index(String(goals[0].step))].title, lang)
		m.index = quest.step_index(String(goals[0].step))
		m.hint = goal_text(goals[0])
		m["also"] = goals.slice(1).map(func(g): return quest.text_of(quest.steps()[quest.step_index(String(g.step))].title, lang))      # the other open task, by its name
	elif not quest.finished():
		var s: Dictionary = quest.current()
		m.step_title = quest.text_of(s.title, lang)
		m.hint = quest.text_of(_with_dna(s.hint), lang)
		var gap := dna_gap(s.get("cond", {}), state)
		if gap > 0:
			m.hint += "\n" + Strings.t("quest_dna_missing", [gap])
		if bool(quest.chain.get("parallel", false)):
			var titles: PackedStringArray = []
			for active in quest.active_steps():
				titles.append(quest.text_of(active.title, lang))
			if titles.size() > 1:
				m.step_title = quest.text_of(quest.chain.title, lang)
		var parts: Array = []
		for p in quest.parts_of(state):
			parts.append({"text": Strings.t("q_sub_" + String(p.type), [growth_dna]), "done": bool(p.done)})
		if quest.active_steps().size() > 1:
			parts = []
			for active in quest.active_steps():
				parts.append({"text": quest.text_of(active.title, lang), "done": false})
		m.parts = parts
	m.active = []
	for active in quest.active_steps():
		m.active.append(quest.step_index(String(active.id)))
	ui.quest_card.set_model(m)
	var spots: Array = goals.map(func(g): return Vector2(float(g.x), float(g.z))) if not goals.is_empty() else quest.markers(state)      # the map points where the mark points
	ui.minimap.quest_ping = spots[0] if enabled and not spots.is_empty() else Vector2.INF
	ui.minimap.quest_pings = spots if enabled else []
	# the dig ring: only the progress while digging; no button or prompt (A54)
	var dig_state: Dictionary = state.get("dig", {})
	ui.dig_chip.digging = float(int(dig_state.get("digging", 0))) / float(maxi(int(dig_state.get("ticks", 20)), 1))
	var cam: Camera3D = Game.camera
	if cam != null and island.hosts.has(0):
		var p: Vector3 = island.hosts[0].global_position
		var fwd := Vector3(float(state.entities[0].fx), 0.0, float(state.entities[0].fz))
		var at := p + fwd * 1.6
		if not cam.is_position_behind(at):
			ui.dig_chip.centre = cam.unproject_position(at)

# --- the flame's burn --------------------------------------------------------------------------------------------------------

func _burn_fx(state: Dictionary) -> void:
	var now := {}
	for f in state.combat.fighters:
		if int(f.get("burn", 0)) > 0:
			now[int(f.world_id)] = true
	for id in now.keys():
		if not _burning.has(id) and island.hosts.has(id):
			FlameFx.burn_on(island.hosts[id], float(island.hosts[id].height()))
			_burning[id] = true
	for id in _burning.keys():
		if not now.has(id):
			if island.hosts.has(id) and is_instance_valid(island.hosts[id]):
				FlameFx.burn_off(island.hosts[id])
			_burning.erase(id)

# --- save and console ----------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	quest.collapsed = ui.quest_card.collapsed
	var d := quest.to_dict()
	d["played_s"] = snappedf(played_s, 0.1)
	d["free"] = free_play
	return d

func from_dict(d: Dictionary) -> void:
	if str(d.get("id", "")) in ["first", "second"]:
		quest = Quest.new("res://game/data/quests/%s.json" % str(d.id))
		quest.island_id = String(Game.data.island_id)
	quest.from_dict(d)
	ui.quest_card.set_collapsed(quest.collapsed)
	_pending.clear()
	_front = ""
	_called = 0                          # a load drops the selection: a call that is on is heard again, so the keys answer it at once (soak 4: dead for 22 s)
	_refresh(stage.cur)
	played_s = float(d.get("played_s", float(stage.cur.get("tick", 0)) / 10.0))      # a save from before this: the sim's time
	if bool(d.get("free", false)):
		_free_play()
	elif quest.finished() and str(quest.chain.id) == "first":
		_end_soon()          # saved between the last task and the end card

func skip() -> String:
	var id := quest.skip()
	if id != "":
		_refresh(stage.cur)
		task_done.emit(id)
	return id

func reset_quest() -> void:
	quest.reset()
	_pending.clear()
	_refresh(stage.cur)
