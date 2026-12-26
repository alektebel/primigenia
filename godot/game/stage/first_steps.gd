extends Node
## The guided first steps (docs/briefs/first-steps.md, reflowed by docs/briefs/review-rules.md R1): teaches the controls by doing them, one at a time, each at the moment it is
## first needed. The game opens on the scout: the first step is to walk at it. Presentation only: it reads the public state and the input nodes and never sends an order, so a game with it and one without it
## are the same game. Progress is per player (Game.settings), not per save. Off under a test harness unless the test asks for it (`first_steps_in_tests`).

const Guide := preload("res://game/stage/goal_guide.gd")
const Strip := preload("res://ui/tutorial_strip.gd")
const Strings := preload("res://ui/strings.gd")
const Pointer := preload("res://game/player/pointer.gd")
const TestIsolation := preload("res://devtools/test_isolation.gd")

const START := ["move"]
const LATER := ["bite", "look", "sneak", "gift", "song", "home", "join", "edit"]
const EDITOR := ["weapons", "spines", "done"]
const ICON := {"move": "left", "look": "drag", "bite": "left", "sneak": "Alt", "gift": "G", "song": "", "home": "left", "join": "U",
	"edit": "E", "weapons": "left", "spines": "left", "done": "left"}
const FRAME_ONLY := ["weapons", "done"]      # the frame on the button says it; words only when the step waits
# All STARTING VALUES, in world ticks (0.1 s): first_steps_test `idle` checks that walking and biting are both asked before the scout is at the egg (about tick 113).
const SOFT := 30                     # then the strip insists
const HARD := 60                     # then it moves on
const DONE_T := 6                    # the tick mark
const LATER_SOFT := 80
const LATER_HARD := 300              # the later steps wait longer: nothing comes after them in a hurry
const MOVE_M := 3.0
const WALK_M := 1.5
const LOOK_RAD := 0.2
const SCOUT_M := 12.0                # until the player has walked, the bite is only asked from here: the thief starts 14 m away (world.h CP_RAID_OPEN_M) and runs, so walking after it comes first
const LOST_T := 20                   # the place to go has been out of the picture this long: now looking around is needed
const GIFT_M := 15.0                 # near enough to click the leader; on the way there the card is enough
const HERD_M := 45.0                 # first_quest.gd WALK_WARN_M

signal step_ended(id: String, how: String)      # how: "done" | "passed" (its time ran out) | "known" (done before its turn)

var island: Node3D
var stage: Node
var ui
var fq
var strip: Control
var editor_strip: Control
var on := false                      # the tutorial runs for this player and this game
var current := ""
var insisting := false
var hold := false                    # evidence only: keep the strip while the world stands still for a picture
var _seen := false                   # the current step was on screen
var log: Array = []                  # [{id, how, tick, shown}] for tests
var _done := {}
var _start_open := false             # the start steps may show (a new game, or a replay)
var _clock := {}                     # step -> ticks it was on screen
var _tick_mark := 0                  # ticks left of the tick mark
var _mark_of := ""
var _was := Vector2.INF
var _goal := ""                      # key of the goal in front a tick ago
var _moved := 0.0
var _sneaked := 0.0
var _looked := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _lost := 0
var _bites := 0
var _editor_t := 0.0
var _veil = null                      # the loading screen: it still takes the clicks while it fades
var _held := {}                      # step -> true when its deed was seen this tick

func setup(isl: Node3D) -> void:
	island = isl
	stage = isl.stage
	ui = isl.stage_ui.ui
	fq = isl.first_quest
	_veil = Game.veil
	strip = Strip.new()
	ui.root.add_child(strip)
	ui.root.move_child(strip, ui.words.get_index() + 1)      # over the passing lines, under the menu, the journal and the end card
	strip.skipped.connect(skip)
	stage.ticked.connect(_on_tick)
	ui.menu.setting_changed.connect(_on_setting)
	ui.menu.hints_reset_requested.connect(replay)
	_begin(int(stage.cur.get("tick", 0)) < 50)

func allowed() -> bool:
	return not TestIsolation.active() or bool(Game.settings.get("first_steps_in_tests", false))

func _begin(new_game: bool) -> void:
	_done.clear()
	for id in str(Game.settings.get("first_steps_done", "")).split(",", false):
		_done[id] = true
	_start_open = new_game
	_clock.clear()
	_moved = 0.0
	_sneaked = 0.0
	_looked = 0.0
	_lost = 0
	_yaw = island.chase.view_yaw
	_pitch = island.chase.orbit_pitch
	_bites = _bite_count()
	_goal = ""
	_was = Vector2.INF
	_set_current("")
	_tick_mark = 0
	on = allowed() and bool(Game.settings.get("first_steps", true)) and fq.enabled and str(fq.quest.chain.get("id", "")) == "first" and not fq.quest.finished() and not _all_done()
	if allowed():
		ui.onboarding.enabled = not on     # one voice: the old hint line waits until this is over

func _all_done() -> bool:
	return (START + LATER + EDITOR).all(func(id): return _done.has(id))

func is_done(id: String) -> bool:
	return _done.has(id)

## True while the strip is saying something: the reminder, the walk warning and the whispers wait (first_quest.gd, words.gd).
func speaking() -> bool:
	return on and strip.want

## The player is doing the opposite of what the strip asks (running at the herd): say it louder.
func insist() -> void:
	insisting = true

# --- skip, replay, settings ----------------------------------------------------------------------------------------------------

func skip() -> void:
	if not on:
		return
	Game.settings["first_steps"] = false
	_stop(true)
	if stage_editor() != null:
		stage_editor()._flash(Strings.t("fs_skipped"))
	else:
		ui.show_answer(Strings.t("fs_skipped"))

func _stop(all_hints: bool) -> void:
	on = false
	_set_current("")
	strip.cut()
	ui.words.hush = false
	ui.quest_card.quiet = false
	if is_instance_valid(editor_strip):
		editor_strip.cut()
	var ob = ui.onboarding
	ob.enabled = true
	ob.done_mask |= 0x1ff if all_hints else 0b111        # who skips wants no hints at all; who finished knows how to walk, look and click
	ob._save()

func replay() -> void:
	Game.settings["first_steps"] = true
	Game.settings["first_steps_done"] = ""
	Game.settings["dodge_known"] = false
	Game.save_settings()
	_begin(true)

func _on_setting(key: String, v: Variant) -> void:
	if key != "first_steps":
		return
	if not bool(v):
		if on:
			_stop(true)
	elif not on:
		_begin(int(stage.cur.get("tick", 0)) < 700)

## Loading a game: the steps done stay done, what was half done starts again.
func reloaded() -> void:
	var was := on
	_begin(_start_open and on)
	if was and not on:
		_stop(false)

func _unhandled_key_input(e: InputEvent) -> void:
	if on and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Y and not e.ctrl_pressed and not e.meta_pressed and (current != "" or _tick_mark > 0):
		skip()
		get_viewport().set_input_as_handled()

# --- what the player has done --------------------------------------------------------------------------------------------------

func _bite_count() -> int:
	return island.stage_ui.pf.log.filter(func(r): return String(r.label).begins_with("pointer bite")).size()

static func _gift_wakes_song(state: Dictionary) -> bool:
	var herd := Guide.nest(state, "grazer")
	return int(herd.get("beat", 0)) == 1 and bool(herd.get("carried_reed", false))      # stage_nest.c grazer_order GIFT: then beat 2, and the call comes the same tick

static func _bonded(state: Dictionary, herd: Dictionary) -> bool:
	return herd.get("members", []).any(func(id): return bool(state.entities[int(id)].get("bonded", false)))

func _watch(state: Dictionary, g: Dictionary) -> void:
	var me := Vector2(float(state.entities[0].x), float(state.entities[0].z))
	var d := me.distance_to(_was) if _was != Vector2.INF else 0.0
	_was = me
	if d > 2.5:
		d = 0.0                          # a respawn, not a step
	var slow := String(state.get("player", {}).get("gait", "")) == "walk"
	_moved += d
	var key := String(g.get("key", ""))
	if key == "herd_walk" and slow and me.distance_to(Vector2(g.x, g.z)) < HERD_M:
		_sneaked += d
	_held = {"move": _moved >= MOVE_M, "look": _looked >= LOOK_RAD, "sneak": _sneaked >= WALK_M or key == "herd_stay",
		"bite": _bite_count() > _bites}
	var herd := Guide.nest(state, "grazer")
	_held["song"] = (_goal == "herd_answer" or current == "song") and not herd.is_empty() and _bonded(state, herd)      # the whole song, not its first note: the strip says each key
	_held["gift"] = _goal == "herd_give" and int(herd.get("beat", 0)) >= 2
	_held["home"] = _goal == "friend_slot" and key == "friend_join"
	_held["join"] = _goal == "friend_join" and not key in ["friend_join", "friend_slot"] and state.get("pack", []).any(func(m): return bool(state.entities[int(m.id)].get("bonded", false)))
	_held["edit"] = stage_editor() != null and _can_grow(state)
	_goal = key
	_lost = _lost + 1 if not g.is_empty() and not bool(g.wait) and _out_of_view(Vector2(g.x, g.z)) else 0

## The place to go is not in the picture.
func _out_of_view(p: Vector2) -> bool:
	var cam: Camera3D = Game.camera
	if cam == null:
		return false
	var at := Vector3(p.x, Game.visual_ground(p.x, p.y), p.y)
	return cam.is_position_behind(at) or not ui.root.get_rect().has_point(cam.unproject_position(at))

func stage_editor():
	var e = island.stage_ui.nest_editor
	return e if is_instance_valid(e) else null

func _can_grow(_state: Dictionary) -> bool:
	return fq.goals.any(func(g): return String(g.step) == "evolve" and String(g.key) in ["grow_go", "grow_edit"])

# --- which step ------------------------------------------------------------------------------------------------------------------

func _wanted(state: Dictionary, g: Dictionary) -> String:
	var key := String(g.get("key", ""))
	var me := Vector2(float(state.entities[0].x), float(state.entities[0].z))
	var far := me.distance_to(Vector2(float(g.x), float(g.z))) if not g.is_empty() else INF
	var id := ""
	match key:
		"egg_coming": id = "bite" if far <= SCOUT_M else ""
		"egg_scout": id = "bite" if far <= SCOUT_M or _done.has("move") else ""
		"herd_walk": id = "sneak" if far <= HERD_M else ""
		"herd_give": id = "gift" if far <= GIFT_M and _gift_wakes_song(state) else ""
		"herd_answer": id = "song"
		"friend_slot": id = "home"
		"friend_join": id = "join"
		"grow_edit": id = "edit"
	if id != "" and not _done.has(id):
		return id
	if id == "" and _lost >= LOST_T and not _done.has("look"):
		return "look"
	if _start_open:
		for s in START:
			if not _done.has(s):
				return s
	return ""

func _set_current(id: String) -> void:
	if id == current:
		return
	current = id
	insisting = false
	_seen = false
	if id == "song":
		ui.words.drop_answer()           # "wait for it to call": it calls

func _end(id: String, how: String) -> void:
	_done[id] = true
	log.append({"id": id, "how": how, "tick": int(stage.cur.tick), "shown": int(_clock.get(id, 0))})
	Game.settings["first_steps_done"] = ",".join(_done.keys())
	Game.save_settings()
	step_ended.emit(id, how)
	if id == current:
		if how == "done":
			_mark_of = id
			_tick_mark = DONE_T
		_set_current("")
	if START.has(id) and START.all(func(s): return _done.has(s)):
		_start_open = false

func _finish_if_over() -> void:
	if on and _tick_mark == 0 and (_all_done() or fq.quest.finished() or str(fq.quest.chain.get("id", "")) != "first"):
		_stop(false)

## Counts one tenth of a second of the step on screen: it insists, then it lets go. Nothing can wait here for ever.
func _count() -> void:
	if _tick_mark > 0:
		_tick_mark -= 1
		return
	if current == "":
		return
	var t := int(_clock.get(current, 0)) + 1
	_clock[current] = t
	var start := START.has(current)
	if t >= (SOFT if start else LATER_SOFT):
		insisting = true
	if t >= (HARD if start else LATER_HARD):
		_end(current, "passed")

func _on_tick(state: Dictionary) -> void:
	if not on:
		return
	var g: Dictionary = fq.front()
	_watch(state, g)
	for id in START + LATER:
		if not _done.has(id) and bool(_held.get(id, false)) and (id != "bite" or _goal.begins_with("egg") or current == "bite"):
			_end(id, "done" if id == current and _seen else "known")
	if _done.has("bite") and not _done.has("move"):
		_end("move", "known")              # the first click was the thief: it is running after it already, "click the ground to walk" would come late
	if strip.want or _tick_mark > 0:
		_count()
	var next := _wanted(state, g)
	if next == "song":
		_tick_mark = 0                     # 4 s a note: the tick mark of the step before does not take any of them
	if _tick_mark == 0:
		_set_current(next)
	_quiet_card()
	_finish_if_over()

# --- every frame: who speaks, and the drawing ----------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if not on:
		return
	var ch = island.chase
	if ch.orbit_active:
		_looked += absf(wrapf(ch.view_yaw - _yaw, -PI, PI)) + absf(ch.orbit_pitch - _pitch)
	_yaw = ch.view_yaw
	_pitch = ch.orbit_pitch
	if stage_editor() != null:
		strip.want = false
		ui.words.hush = false
		_in_editor(dt)
		return
	strip.want = (current != "" or _tick_mark > 0) and _my_turn()
	ui.words.hush = strip.want
	_quiet_card()
	if strip.want:
		_seen = _seen or _tick_mark == 0
		_fill(strip, _mark_of if _tick_mark > 0 else current)

## Fight, menus, death and the end card first; then an answer the player asked for; then "task done" and other moments. The song has 4 s a note, stands in its own place and waits for nobody.
func _my_turn() -> bool:
	if not ui.visible or ui.paused or ui.dying or ui.journal.open or ui.stub.open or ui.loadout_panel.visible_open or ui.end_card.open or ui.minimap.fade >= 0.5 or (stage.paused and not hold):
		return false
	if int(stage.cur.get("active", -1)) >= 0 or int(stage.cur.get("respawn_ticks", 0)) > 0 or is_instance_valid(_veil):
		return false
	return current == "song" or (not ui.words.telling() and ui.words.moment_text == "" and not ui.quest_card.beating())

## One voice: the card keeps its title and holds its line while the strip speaks.
func _quiet_card() -> void:
	ui.quest_card.quiet = strip.want

func _fill(s: Control, id: String) -> void:
	s.done = _tick_mark > 0
	s.strong = insisting
	s.icon = ICON[id]
	s.text = "" if FRAME_ONLY.has(id) and not insisting else Strings.t("fs_%s_strong" % id if insisting and not s.done else "fs_" + id)
	s.first = START.has(id)
	s.high = id == "song" or (s == strip and ui.petals.visible)      # the skill keys take the low place
	s.spot = null
	s.frames = []
	if s.done:
		return
	match id:
		"move":
			s.spot = _ground_ahead()     # the ring and the mouse on the ground say "click here"; the strip only says what for
		"gift":
			if island.stage_ui.selected_id != int(Guide.nest(stage.cur, "grazer").get("leader", -1)):      # G gives to the one you clicked
				s.icon = "left"
				s.text = Strings.t("fs_gift_pick")
		"song":
			s.icon = _next_note()        # the key cap is the note to press
		"home":
			for row in island.stage_ui.pack_slots.rows:
				if int(row.id) > 0 and bool(stage.cur.entities[int(row.id)].get("family", false)) and not row.button.disabled:
					s.frames.append(row.button.get_global_rect().grow(3.0))

func _next_note() -> String:
	var herd := Guide.nest(stage.cur, "grazer")
	var i := int(herd.get("call_i", 0))
	return str(int(herd.call[i]) + 1) if i < int(herd.get("call_n", 0)) else ""

## A point of the ground on the way to the goal (else in front of the creature, as the player sees it): "click here". Never on a creature (that click picks it) or on ground it cannot walk to.
func _ground_ahead() -> Variant:
	var cam: Camera3D = Game.camera
	if cam == null or island.player_pos == Vector3.INF:
		return null
	var f := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var g: Dictionary = fq.front()
	if not g.is_empty() and Vector2(g.x - island.player_pos.x, g.z - island.player_pos.z).length() > 6.0:
		f = Vector3(g.x - island.player_pos.x, 0, g.z - island.player_pos.z).normalized()
	var mark: Rect2 = ui.goal_mark.first_rect().grow_individual(64.0, 28.0, 28.0, 28.0)      # neither the ring nor the mouse at its right covers the words
	for m: float in [6.0, 9.0]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var p: Vector3 = island.player_pos + f.rotated(Vector3.UP, turn) * m
			p.y = Game.visual_ground(p.x, p.z)
			if cam.is_position_behind(p) or island.walk_blocked(p):
				continue
			var at := cam.unproject_position(p)
			if ui.goal_mark.is_free(at) and not mark.has_point(at) and Pointer.pick_entity(cam.project_ray_origin(at), cam.project_ray_normal(at), stage.cur.entities, Callable(Game, "visual_ground"), 0.5).is_empty():
				return at
	return null

# --- the nest editor: the world is paused, so the clock is the frame's --------------------------------------------------------------

func _in_editor(dt: float) -> void:
	var ed = stage_editor()
	if not _can_grow(stage.cur) or EDITOR.all(func(id): return _done.has(id)):
		return
	if not _done.has("edit"):
		_end("edit", "done" if current == "edit" else "known")
	if not is_instance_valid(editor_strip):
		editor_strip = Strip.new()
		editor_strip.z_index = 90         # over the "evolve?" panel (studio.gd: 80)
		ed.get_parent().add_child(editor_strip)
		editor_strip.skipped.connect(skip)
		_tick_mark = 0
		_set_current("")
	var has: bool = ed.model.doc.parts.any(func(p): return String(p.type) == "pua") and ed._drag.is_empty()
	var tab: bool = ed.palette_open and ed.current_category == "weapons"
	if has or (tab and current == "weapons"):
		if not _done.has("weapons"):
			_end("weapons", "done" if current == "weapons" else "known")
	elif tab and not _done.has("weapons") and ed.shown_part != "":
		_end("weapons", "known")          # the editor opened there by itself (review-feel F3): nothing to teach
	if has and not _done.has("spines"):
		_end("spines", "done" if current == "spines" else "known")
	_editor_t += dt
	while _editor_t >= 0.1:
		_editor_t -= 0.1
		_count()
	if _tick_mark == 0:
		var next := ""
		for id in EDITOR:
			if next == "" and not _done.has(id):
				next = id
		_set_current(next)
	editor_strip.want = current != "" or _tick_mark > 0
	if not editor_strip.want:
		return
	_fill(editor_strip, _mark_of if _tick_mark > 0 else current)
	if _tick_mark > 0:
		return
	var at: Control = null
	match current:
		"weapons":
			at = ed.category_tabs.weapons
		"spines":
			at = ed.palette_buttons.pua if tab else ed.category_tabs.weapons       # the palette folds when the mouse leaves it: then the way back is the tab
			if ed._pending_type == "pua" or not ed._drag.is_empty():      # in the hand: only the body is left
				at = null
				editor_strip.text = Strings.t("fs_spines_body")
		"done":
			at = ed.done_button
			if ed.confirm_open():
				at = ed._confirm.find_child("ConfirmPrimary", true, false)
				editor_strip.text = ""       # one button in a frame
			elif ed._done_evolves():
				editor_strip.text = ""       # the button itself says "Evolucionar" (review-feel F3)
	if at != null and at.is_visible_in_tree():
		editor_strip.frames = [at.get_global_rect().grow(4.0)]

## The editor closed on a new body (stage_ui.gd): the last step.
func evolved() -> void:
	if on and not _done.has("done"):
		for id in EDITOR:
			if not _done.has(id):
				_end(id, "done" if id == current else "known")
		_tick_mark = 0
