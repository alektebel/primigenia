extends Node
## Dev toggle: infinite move stamina (sprint, jump, dig, combat moves: the C `stamina` of the player). Owner 2026-11-24 (P3 299e28).
## It goes through the logged HEAL debug op (id 0, hp kept as it is, stamina = max), queued after every tick in which the
## player's stamina is below its max, so a recorded session carries the ops in its debug log and replays to the same hashes.
## DEFAULT ON in dev builds that a person plays; OFF (and never bound) under a harness (CPORE_TEST, --script, --test-isolated),
## with --agent and with --no-infinite-stamina. Not covered: the run latch `run_stamina` (Shift): no debug op reaches it (see the brief report).

const TestIsolation := preload("res://devtools/test_isolation.gd")
const DBG_HEAL := 4

var on := false
var stage = null
var heals := 0

## The default for a fresh dev session: on for a person at the game, off for every harness.
static func default_on(args: PackedStringArray, harness: bool) -> bool:
	if harness or "--agent" in args or "--no-infinite-stamina" in args:
		return false
	return true

func _ready() -> void:
	on = default_on(OS.get_cmdline_user_args(), TestIsolation.active())

func bind(s) -> void:
	if stage != null and is_instance_valid(stage) and stage.ticked.is_connected(_on_tick):
		stage.ticked.disconnect(_on_tick)
	stage = s
	if stage != null:
		stage.ticked.connect(_on_tick)

func set_on(v: bool) -> void:
	on = v

func _process(_dt: float) -> void:
	if Game.stage != stage:
		bind(Game.stage)

## The op that tops the player's stamina up, or {} when there is nothing to do.
static func op_for(state: Dictionary) -> Dictionary:
	var ents: Array = state.get("entities", [])
	if ents.is_empty():
		return {}
	var e: Dictionary = ents[0]
	var hp := float(e.get("hp", 0.0))
	if hp <= 0.0:
		return {}
	if float(e.get("stamina", 0.0)) >= float(e.get("stamina_max", 1e30)) - 1e-3:
		return {}
	return {"op": DBG_HEAL, "id": 0, "x": hp, "z": -1.0}

func _on_tick(state: Dictionary) -> void:
	if not on or stage == null:
		return
	var op := op_for(state)
	if not op.is_empty():
		stage.queue_debug(op)
		heals += 1
