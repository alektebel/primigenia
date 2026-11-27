extends CanvasLayer
## AL-0: wall-clock timers and shortcuts for the beats shipped by FL1/FL6a.
## Shortcut recipes restore the session's hatch snapshot, then use the D2 logged teleport.
const Scenario := preload("res://devtools/scenario.gd")
const BEATS := ["hatch", "befriend", "raider", "pass"]
@onready var game = get_node("/root/Game")
var active := false
var pending_beat := ""
var beat := "hatch"
var started := 0
var beat_started := 0
var baseline := {}
var label: Label
var registry
var positions := {}

func _ready() -> void:
	layer = 22
	label = Label.new()
	label.position = Vector2(16, 90)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(label)
	label.hide()

func register_commands(r) -> void:
	registry = r
	r.register("fast", "[on|off|hatch|befriend|raider|pass]", "toggle 2x playtest; jump via a hatch-state scenario", command,
		{"complete": func(_i, _p, _t): return ["on", "off"] + BEATS})

func command(args: PackedStringArray) -> Dictionary:
	if args.size() > 1:
		return registry.fail("usage: fast [on|off|hatch|befriend|raider|pass]")
	if args.size() == 1 and args[0] in BEATS:
		var err := load_beat(args[0])
		return registry.ok("fast scenario: " + args[0]) if err == "" else registry.fail(err)
	if args.size() == 1 and args[0] not in ["on", "off"]:
		return registry.fail("unknown fast beat")
	return set_active(not active if args.is_empty() else args[0] == "on")

func set_active(value: bool) -> Dictionary:
	# Reuse D1 validation and its single stage-speed assignment. Engine supplies the
	# multiplier, so stage speed must stay at 1 (otherwise this would run at 4x).
	var result: Dictionary = registry.execute("timescale 1")
	if not result.ok:
		return result
	active = value
	Engine.time_scale = 2.0 if active else 1.0
	label.visible = active
	if active and started == 0:
		started = Time.get_ticks_msec()
		beat_started = started
	return registry.ok("fast %s (Engine x%s, stage x1)" % ["on" if active else "off", Engine.time_scale])

func island_ready(island, sites) -> void:
	baseline = {}
	positions = {}
	started = 0
	if game.data.island_id != "greybox" or island.first_loop_sites.is_empty():
		return
	var nest: Vector2 = island.stage.world.get_setup().nest
	positions.hatch = nest
	for pair in [["befriend", "grazer"], ["raider", "raider"]]:
		var centre: Vector2 = island.first_loop_sites[pair[1]].pos
		# Stop 10m towards home, outside the nest composition (starting AL-0 value).
		positions[pair[0]] = centre.move_toward(nest, 10.0)
	var marks: Dictionary = preload("res://game/island/greybox_landmarks.gd").read().marks
	positions.pass = marks["Pass guard"].move_toward(nest, 12.0)
	for key in positions:
		var p: Vector2 = positions[key]
		sites.list.append({"id": "alpha-" + key, "name": "alpha " + key, "kind": "beat", "pos": Vector3(p.x, game.ground(p.x, p.y), p.y), "hidden": false, "source": "AL-0"})
	for key in ["Ledge lip", "Pass guard"]:
		var p: Vector2 = marks[key]
		sites.list.append({"id": "alpha-" + key.to_lower().replace(" ", "-"), "name": key, "kind": "site", "pos": Vector3(p.x, game.ground(p.x, p.y), p.y), "hidden": false, "source": "greybox marks"})
	var built := Scenario.build(island.stage, island.scenario_ctx(), "scenario", "alpha_hatch", "AL-0 session hatch", false)
	baseline = {"ok": true, "dict": built.json, "state": built.state, "recipe": "", "error": ""}
	beat = "hatch"
	started = Time.get_ticks_msec()
	beat_started = started
	if "--fast" in OS.get_cmdline_user_args() or active:
		set_active(true)
	if pending_beat != "":
		var err := load_beat(pending_beat)
		pending_beat = ""
		if err != "":
			game.startup_error = err
			push_error(err)

func load_beat(value: String) -> String:
	if baseline.is_empty() or value not in positions:
		return "alpha scenarios require a fresh first-loop greybox island"
	var island = game.stage.get_parent()
	var err: String = island.load_scenario(baseline)
	if err != "":
		return err
	var result: Dictionary = registry.execute("tp alpha-" + value)
	if not result.ok:
		return result.error
	# D2 applies immediately to C; cut interpolation to that state without a tick.
	island.stage.cur = island.stage.world.state()
	island.stage.prev = island.stage.cur
	island.stage.pprev = island.stage.cur
	island._update_actors(0.0)
	island._update_camera(0.0)
	begin_beat(value)
	if active:
		set_active(true)
	return ""

func begin_beat(value: String) -> void:
	beat = value
	beat_started = Time.get_ticks_msec()

func _process(_dt: float) -> void:
	if not active or started == 0 or game.stage == null:
		return
	# FL1 has no authoritative beat events yet: arrival starts the site beat.
	var island = game.stage.get_parent()
	if not island.has_method("player_sample"):
		return
	var p: Vector3 = island.player_sample().pos
	for key in BEATS.slice(1):
		if positions.has(key) and Vector2(p.x, p.z).distance_to(positions[key]) < 15.0 and beat != key:
			begin_beat(key)
	var now := Time.get_ticks_msec()
	label.text = "FAST  %s  %.1fs  |  total %.1fs (wall)" % [beat, (now - beat_started) / 1000.0, (now - started) / 1000.0]
