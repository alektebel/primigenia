extends Node
## Dev toggle: infinite stamina (owner 2026-11-24, P3 299e28): the run bar, move stamina (sprint, jump, dig, combat moves) and the
## fight's creature stay full. The C core does the work: debug flag CP_STAGE_FLAG_INF_STAMINA (bit 4 of the FLAGS debug op) tops
## the player up at tick end and never touches hp. This node only keeps that bit equal to the toggle with ONE logged FLAGS op
## (the other bits, god and ai-off, are kept), when the toggle changes or a stage binds. So a recording carries the op and
## replays to the same hashes, and with the toggle off nothing is ever logged.
## DEFAULT ON in a dev build a person plays; OFF and never acting under any harness (CPORE_TEST, --script, --test-isolated), with
## --agent and with --no-infinite-stamina. Nothing is queued during a load: the check runs between frames (_process), so after a
## scenario load or replay_recipe the toggle is applied afterwards as an explicit logged op.

const TestIsolation := preload("res://devtools/test_isolation.gd")
const DBG_FLAGS := 6
const FLAG_INF_STAMINA := 4

var on := false
var harness := false      # true: never acts (tests, scenarios, soak, e2e, loop bot)
var stage = null

## The default for a fresh dev session: on for a person at the game, off for every harness.
static func default_on(args: PackedStringArray, harness_run: bool) -> bool:
	if harness_run or "--agent" in args or "--no-infinite-stamina" in args:
		return false
	return true

func _ready() -> void:
	harness = TestIsolation.active()
	on = default_on(OS.get_cmdline_user_args(), harness)

func bind(s) -> void:
	stage = s
	sync()

func set_on(v: bool) -> void:
	on = v
	sync()

func _process(_dt: float) -> void:
	if Game.stage != stage:
		bind(Game.stage)
	else:
		sync()

## The FLAGS value that makes the bit equal to the toggle, or -1 when the world already has it.
static func flags_to_set(cur_flags: int, want: bool) -> int:
	var f := (cur_flags | FLAG_INF_STAMINA) if want else (cur_flags & ~FLAG_INF_STAMINA)
	return f if f != cur_flags else -1

## Logs one FLAGS op when the world's bit differs from the toggle. Returns true when it did.
func sync() -> bool:
	if harness or stage == null or stage.cur.is_empty():
		return false
	var f := flags_to_set(int(stage.cur.get("flags", 0)), on)
	if f < 0:
		return false
	var rc: int = stage.debug_now({"op": DBG_FLAGS, "a": f})
	if rc == 0:
		stage.cur = stage.world.state()    # the flags show in cur at once, so the next frame does not repeat the op
	return rc == 0
