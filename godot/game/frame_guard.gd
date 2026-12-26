extends Node
## Lowers the picture by itself when the game stays slow (A266.6). It never raises it while playing. A child of the island: a pause, which disables the island,
## stops it too. Only with quality = auto, only on a real display, never in tests, tools or the bench.
## The rule is `feed()`: pure, one frame time at a time (quality_test.gd drives it with made-up series, never with real timing).

const Quality := preload("res://game/quality.gd")
const TestIsolation := preload("res://devtools/test_isolation.gd")

# All STARTING VALUES; quality_test.gd.
const SLOW_MS := 36.0                 # under 28 frames a second: a machine locked at 30 is left alone
const WINDOW_S := 5.0                 # the MEDIAN of this long must be slow: a hitch, a load or one busy second does nothing
const WINDOWS := 2                     # and so many in a row: 10 s
const GRACE_S := 10.0                 # after an entry, a pause or a step: shaders compile, caches fill
const GAP_MS := 1000.0                # longer than this is no frame (the window was hidden, the machine slept): start over
const MIN_FRAMES := 12                # and fewer frames than this in a window say nothing
## Steps down, in order. 0 is as built.
const LEVELS := [{"shadows": true, "scale": 1.0}, {"shadows": false, "scale": 1.0}, {"shadows": false, "scale": 0.77}, {"shadows": false, "scale": 0.6}]

var tier := 1
var level := 0
var steps := 0
var island: Node
var _grace := GRACE_S * 1000.0
var _t := PackedFloat32Array()
var _sum := 0.0
var _last := 0
var _slow := 0

static func wanted(settings: Dictionary) -> bool:
	return str(settings.get("quality", "auto")) == "auto" and DisplayServer.get_name() != "headless" and not TestIsolation.active()

func setup(isl: Node, tier_now: int) -> void:
	island = isl
	tier = tier_now
	level = Quality.start_level(RenderingServer.get_video_adapter_name(), tier)
	apply()

## Start the watch again (entry, pause, a step).
func reset() -> void:
	_grace = GRACE_S * 1000.0
	_slow = 0
	_clear()

func _clear() -> void:
	_t.clear()
	_sum = 0.0

## One frame of `ms`. True when the picture must go down a step.
func feed(ms: float) -> bool:
	if ms > GAP_MS:
		reset()
		return false
	if _grace > 0.0:
		_grace -= ms
		return false
	_t.append(ms)
	_sum += ms
	if _sum < WINDOW_S * 1000.0:
		return false
	var sorted := _t.duplicate()
	sorted.sort()
	var slow := sorted.size() >= MIN_FRAMES and sorted[sorted.size() / 2] > SLOW_MS
	_clear()
	_slow = _slow + 1 if slow else 0
	return _slow >= WINDOWS and level < LEVELS.size() - 1

## One step down. The light tier has no shadows to give up: it goes to the scale at once.
func step_down() -> void:
	level += 1
	if tier == 1 and level == 1:
		level = 2
	steps += 1
	reset()
	apply()

func apply() -> void:
	if level == 0 or island == null:
		return
	var l: Dictionary = LEVELS[level]
	var vp := island.get_viewport()
	if not l.shadows:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if island.get("sun") != null:
			island._sun_shadows_ok = false
			island.sun.shadow_enabled = false
	vp.scaling_3d_scale = l.scale

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	if first or not DisplayServer.window_is_focused():      # behind another window the system may draw it once a second
		_clear()
		return
	if feed(ms):
		step_down()
		Quality.remember(RenderingServer.get_video_adapter_name(), tier, level, steps == 1)
		print("frame guard: slow for %d s, picture level %d (scale %.2f)" % [int(WINDOW_S) * WINDOWS, level, LEVELS[level].scale])

func _exit_tree() -> void:
	if island != null and level > 0:
		island.get_viewport().scaling_3d_scale = 1.0
