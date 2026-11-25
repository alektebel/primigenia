extends Control
## Standalone lab for the planet: debug slider for `epoch`. Left/Right go to the next stop (tween), R toggles reduced motion,
## L toggles libration, D shows the land mask. `-- --epoch=2.5` starts at a value.
@onready var _planet = $Planet
@onready var _slider: HSlider = $Bar/Slider
@onready var _label: Label = $Bar/Label

func _ready() -> void:
	var start := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--epoch="):
			start = float(a.get_slice("=", 1))
	_slider.value = start
	_planet.epoch = start
	_slider.value_changed.connect(func(v: float) -> void: _planet.epoch = v)
	_planet.epoch_changed.connect(_on_epoch)
	_on_epoch(start)

func _on_epoch(v: float) -> void:
	_label.text = "epoch %.2f   (Left/Right: stops, R: reduced motion, L: libration, D: land mask)" % v
	if absf(_slider.value - v) > 0.001:
		_slider.set_value_no_signal(v)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo:
		return
	match ev.keycode:
		KEY_RIGHT: _planet.go_to(minf(5.0, floorf(_planet.epoch + 0.001) + 1.0))
		KEY_LEFT: _planet.go_to(maxf(0.0, ceilf(_planet.epoch - 0.001) - 1.0))
		KEY_R: _planet.reduced_motion = not _planet.reduced_motion
		KEY_L: _planet.libration = not _planet.libration
		KEY_D: _planet.debug_land = not _planet.debug_land
