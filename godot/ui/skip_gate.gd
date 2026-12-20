extends RefCounted
## ED-2 skip audit: the one rule for "any key or click skips" (hatch, opening, death fog, end card).
## A press is fresh when it is a key down that is not auto-repeat, a mouse button down, or a gamepad button down; Esc is a key, so it always counts.
## A key (or button) that was already held when the sequence began never skips it: `begin()` remembers what is down, and that key only counts again
## after its release was seen. Releases and echoes never skip. The hint text is in both languages (`hint()`), shown from the first frame.

const Strings := preload("res://ui/strings.gd")

var _held_keys := {}
var _held_joy := {}
## Test hook: pretend these physical keycodes / joypad buttons are down at begin() (Input does not see synthetic events).
var held_override_keys: Array = []

const WATCH := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_E, KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	KEY_SHIFT, KEY_CTRL, KEY_TAB, KEY_Q, KEY_R, KEY_F, KEY_1, KEY_2, KEY_3]

func begin() -> void:
	_held_keys.clear()
	_held_joy.clear()
	for k in WATCH:
		if Input.is_physical_key_pressed(k):
			_held_keys[k] = true
	for k in held_override_keys:
		_held_keys[k] = true
	for pad in Input.get_connected_joypads():
		for b in 16:
			if Input.is_joy_button_pressed(pad, b):
				_held_joy[b] = true

static func is_press(e: InputEvent) -> bool:
	return (e is InputEventKey and e.pressed and not e.echo) \
		or (e is InputEventMouseButton and e.pressed) \
		or (e is InputEventJoypadButton and e.pressed)

## True when `e` should skip. Call it for every event; it also tracks releases of the keys held at begin().
func wants_skip(e: InputEvent) -> bool:
	if e is InputEventKey and not e.pressed:
		_held_keys.erase(e.physical_keycode)
		return false
	if e is InputEventJoypadButton and not e.pressed:
		_held_joy.erase(e.button_index)
		return false
	if not is_press(e):
		return false
	if e is InputEventKey and (e.keycode == KEY_ESCAPE):
		return true
	if e is InputEventKey and _held_keys.has(e.physical_keycode):
		return false
	if e is InputEventJoypadButton and _held_joy.has(e.button_index):
		return false
	return true

static func hint(continue_word := false) -> String:
	return Strings.t("skip_hint_continue" if continue_word else "skip_hint")
