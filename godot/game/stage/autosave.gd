extends Node
## Keeps the player's game on disk while it is played (docs/briefs/save-resume.md). Never seen or heard; it reads the world and never steps it.

const Scenario := preload("res://devtools/scenario.gd")
const SaveSlot := preload("res://game/stage/save_slot.gd")
const EVERY_S := 5.0                 # STARTING VALUE: what a kill can cost. One save is a few ms (save_resume_test `cost`)

var island: Node3D
var on := false                      # a game started from the start screen; dev scenarios, the arena and agents never write the player's save
var saves := 0                       # tests
var last_us := 0
var _clock := 0.0
var _soon := false
var _point := false                  # a safe point is owed: it waits for the fight or the fall to end
var _tick := -1

func setup(isl: Node3D) -> void:
	island = isl
	island.first_quest.task_done.connect(func(_id: String) -> void: _point = true)
	island.first_quest.first_friend.connect(func(_f: int, _l: int, _h: int) -> void: soon())
	island.stage_ui.ui.end_card.keep_playing.connect(soon)

func begin(new_game: bool) -> void:
	on = true
	if new_game:
		SaveSlot.begin_new()
		_point = true
		_soon = true
	else:
		_tick = int(island.stage.cur.tick)      # on disk already

func soon() -> void:
	_soon = true

func _lost() -> bool:
	return bool(island.stage.cur.get("parts", {}).get("lost", false))

func _calm() -> bool:
	var st: Dictionary = island.stage.cur
	return int(st.get("active", -1)) < 0 and int(st.get("respawn_ticks", 0)) == 0 and not bool(st.entities[0].get("dead", false))

func _process(dt: float) -> void:
	if not on or island._building or island.stage.held or island.cine.busy():      # a film: no tick passes, and what is on screen is not the world
		return
	_clock += dt * island.stage.timescale      # seconds of the game's own time: a bot at 8x is saved as often per tick as a player
	if not (_soon or _clock >= EVERY_S or (_point and _calm())):
		return
	# not while the creator is open (its draft is nobody's body yet), nor with a reward still in the queue (the file would hold the task done and the DNA unpaid)
	if island.editor_open or island.stage.has_orders() or _lost() or (int(island.stage.cur.tick) == _tick and not _soon):
		return
	save(_point and _calm())

func save(safe_point: bool, wait := false) -> void:
	var t0 := Time.get_ticks_usec()
	var built: Dictionary = Scenario.build(island.stage, island.save_ctx(), "save", Scenario.SAVE_SLOT, "", false)
	SaveSlot.write(Scenario.pack(built), safe_point, wait)
	last_us = Time.get_ticks_usec() - t0
	saves += 1
	_tick = int(island.stage.cur.tick)
	_clock = 0.0
	_soon = false
	_point = _point and not safe_point

## The window closes or the island goes away.
func leave() -> void:
	if not on or island._building or island.stage.held or _lost():      # held: what is on disk is what is on screen
		SaveSlot.finish()
		return
	island.stage.drain_orders()
	save(_point and _calm() and not island.cine.busy(), true)

## However the scene ends, no write is left running behind it.
func _exit_tree() -> void:
	SaveSlot.finish()
