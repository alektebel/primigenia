extends CanvasLayer
## `primigenia --bench` (A266.6): a new game flown over eight fixed views for 60 s with nobody at the keys, then a small text report beside the saves and out.
## `--bench-light`, `--bench-medium`, `--bench-high` force the tier. Nothing personal goes into the file: no user, no path, no machine name.
## It writes no settings and no save; the guard (frame_guard.gd) is off, so the numbers are the tier's own.

const Quality := preload("res://game/quality.gd")
const TIER_NAMES := ["light", "medium", "high"]
const SETTLE_S := 1.5
const VIEW_S := 6.0                    # 8 views x 7.5 s = 60 s
const VIEWS := ["nest", "ridge", "stream", "herd", "mound", "pass", "overlook", "fight"]
const FIXED := {"nest": [Vector2(0, 6), Vector2(0, -100)], "ridge": [Vector2(-38, -26), Vector2(-75, -46)], "stream": [Vector2(-46, -7), Vector2(-150, -28)],
	"pass": [Vector2(0, -99), Vector2(4, -174)], "overlook": [Vector2(2, -134), Vector2(5, -174)]}      # soak_render.gd's views

var view_s := VIEW_S
var settle_s := SETTLE_S
var rows: Array = []
var report_path := ""
var done := false
var _label: Label

static func asked() -> String:         # "" = no bench, "auto", or a quality setting
	var all := OS.get_cmdline_args()
	all.append_array(OS.get_cmdline_user_args())
	for row in [["--bench", "auto"], ["--bench-light", "low"], ["--bench-medium", "medium"], ["--bench-high", "high"]]:
		if row[0] in all:
			return row[1]
	return ""

## avg and 1 % low (the mean of the slowest hundredth, at least one frame) of a list of frame times in ms.
static func stats(ms: PackedFloat32Array) -> Dictionary:
	if ms.is_empty():
		return {"frames": 0, "avg_ms": 0.0, "low_ms": 0.0}
	var s := ms.duplicate()
	s.sort()
	var n := maxi(1, int(ceil(s.size() * 0.01)))
	var sum := 0.0
	var worst := 0.0
	for i in s.size():
		sum += s[i]
		if i >= s.size() - n:
			worst += s[i]
	return {"frames": s.size(), "avg_ms": sum / s.size(), "low_ms": worst / n}

func _ready() -> void:
	layer = 50
	_label = Label.new()               # the one thing on screen: how long it still takes
	_label.position = Vector2(24, 20)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Game.island_ready.connect(_run, CONNECT_ONE_SHOT)

func _island() -> Node:
	return get_tree().current_scene

func _run() -> void:
	var load_ms := Time.get_ticks_msec()
	var isl := _island()
	while Game.veil != null and is_instance_valid(Game.veil):
		await get_tree().process_frame
	isl.stage_ui.ui.visible = false
	Game.stage.debug_now({"op": 6, "a": 1})      # nobody dies; everybody walks, thinks and fights
	for i in VIEWS.size():
		_label.text = "%d s" % int(round((VIEWS.size() - i) * (view_s + settle_s)))
		rows.append(await _view(VIEWS[i], isl))
		print("bench ", VIEWS[i])
	report_path = _write(load_ms, isl)
	print("BENCH ", ProjectSettings.globalize_path(report_path))
	done = true
	if not Engine.has_meta("bench_stays"):       # bench_test.gd reads it first
		get_tree().quit()

func _site(isl: Node, key: String) -> Vector2:
	return isl.first_loop_sites[key].pos if isl.first_loop_sites.has(key) else Vector2(0, -20)

func _view(name: String, isl: Node) -> Dictionary:
	var at: Vector2
	var look: Vector2
	if FIXED.has(name):
		at = FIXED[name][0]
		look = FIXED[name][1]
	else:
		look = _site(isl, "grazer" if name == "herd" else "raider")
		at = look - look.normalized() * (22.0 if name != "fight" else 6.0)
	Game.stage.debug_now({"op": 1, "id": 0, "x": at.x, "z": at.y})
	if name == "fight":                          # the pack stands beside the player, everybody bites
		var k := 0
		for m in Game.stage.cur.get("pack", []):
			k += 1
			Game.stage.debug_now({"op": 1, "id": int(m.id), "x": at.x + 1.5 * k - 3.0, "z": at.y + 1.5})
	var d := (look - at).normalized()
	var out := {"name": name, "draws": 0, "prims": 0}
	var ms := PackedFloat32Array()
	var t0 := Time.get_ticks_usec()
	var last := t0
	var hit := 0
	while true:
		isl.chase.yaw = atan2(-d.x, -d.y)
		isl.chase.view_yaw = isl.chase.yaw
		if name == "fight" and Time.get_ticks_msec() > hit:
			hit = Time.get_ticks_msec() + 1000
			_bite()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var s := (now - t0) / 1e6
		if s > settle_s and last > t0:
			ms.append((now - last) / 1000.0)
			out.draws = maxi(out.draws, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
			out.prims = maxi(out.prims, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
		last = now
		if s > settle_s + view_s and ms.size() >= 3:
			break
	out.merge(stats(ms))
	return out

## The nearest living foe gets a bite, as a click on it would send.
func _bite() -> void:
	var me: Dictionary = Game.stage.cur.entities[0]
	var best := -1
	var near := 20.0
	for i in range(1, Game.stage.cur.entities.size()):
		var e: Dictionary = Game.stage.cur.entities[i]
		if bool(e.get("dead", false)) or not bool(e.get("hostile", false)):
			continue
		var r := Vector2(float(e.x) - float(me.x), float(e.z) - float(me.z)).length()
		if r < near:
			near = r
			best = i
	if best > 0:
		Game.stage.queue_order({"verb": 5, "target": best, "move": 0, "dir": 8})

static func _rss_mb() -> int:
	if FileAccess.file_exists("/proc/self/status"):
		var f := FileAccess.open("/proc/self/status", FileAccess.READ)
		while f != null and not f.eof_reached():
			var l := f.get_line()
			if l.begins_with("VmRSS:"):
				return int(l.trim_prefix("VmRSS:").strip_edges().get_slice(" ", 0)) / 1024
	return int(OS.get_static_memory_usage() / 1048576)

func text(load_ms: int, isl: Node) -> String:
	var win := DisplayServer.window_get_size()
	var tier: int = isl.terrain_chunks.tier
	var out := PackedStringArray(["Primigenia %s   bench" % Game.VERSION,
		"graphics   %s" % RenderingServer.get_video_adapter_name(),
		"renderer   %s, API %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_api_version()],
		"tier       %s (%s)" % [TIER_NAMES[clampi(tier - 1, 0, 2)], str(Game.settings.quality)],
		"system     %s, %s, %d threads" % [OS.get_name(), OS.get_processor_name(), OS.get_processor_count()],
		"window     %d x %d" % [win.x, win.y],
		"start to control  %.1f s" % (load_ms / 1000.0),
		"memory     %d MB, textures %d MB, buffers %d MB" % [_rss_mb(), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0)],
		"", "%-10s %7s %9s %7s %11s %7s %11s" % ["view", "frames", "avg ms", "fps", "1% low ms", "draws", "triangles"]])
	for r in rows:
		out.append("%-10s %7d %9.1f %7.0f %11.1f %7d %11d" % [r.name, r.frames, r.avg_ms, 1000.0 / maxf(r.avg_ms, 0.001), r.low_ms, r.draws, r.prims])
	return "\n".join(out) + "\n"

func _write(load_ms: int, isl: Node) -> String:
	var body := text(load_ms, isl)
	print(body)
	var path := preload("res://devtools/test_isolation.gd").user("bench-%s.txt" % Time.get_datetime_string_from_system().replace(":", "-"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("bench: the report could not be written")
		return ""
	f.store_string(body)
	return path
