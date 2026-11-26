class_name FROverlay
extends CanvasLayer
## F3 frame-time overlay: frame ms, CPU and GPU render ms (RenderingServer measured render time of the root viewport),
## draw calls, objects and primitives drawn, loaded vegetation instances, texture and video memory.
## Also used by fr_shoot.gd to print the same numbers per preset.

var label: Label
var enabled := false
var _acc := 0.0
var _frames := 0
var _ms_sum := 0.0
var scene_stats: Callable = Callable()   # returns extra text (vegetation instance counts)

func _init() -> void:
	layer = 20
	label = Label.new()
	label.position = Vector2(12, 40)
	label.add_theme_color_override("font_color", Color(1, 1, 0.7))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.visible = false
	add_child(label)

func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)

func toggle() -> void:
	enabled = not enabled
	label.visible = enabled

## numbers for one frame (also used by the still-shot tool)
static func sample(vp: Viewport) -> Dictionary:
	var rid := vp.get_viewport_rid()
	return {
		"cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(),
		"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(rid),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"tex_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		"vid_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	}

func _process(dt: float) -> void:
	_acc += dt
	_frames += 1
	_ms_sum += dt * 1000.0
	if _acc < 0.5:
		return
	if enabled:
		var s := sample(get_viewport())
		var ms := _ms_sum / _frames
		var extra: String = scene_stats.call() if scene_stats.is_valid() else ""
		label.text = "frame %.1f ms (%.0f fps, budget 16.6)   CPU render %.1f ms   GPU render %.1f ms\ndraw calls %d   objects %d   primitives %.2f M   texture %.0f MB   video %.0f MB\n%s" % [
			ms, 1000.0 / maxf(ms, 0.001), s["cpu_ms"], s["gpu_ms"], s["draw_calls"], s["objects"], s["prims"] / 1.0e6, s["tex_mb"], s["vid_mb"], extra]
	_acc = 0.0
	_frames = 0
	_ms_sum = 0.0
