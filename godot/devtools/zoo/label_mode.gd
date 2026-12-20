extends Node3D
## The owner labels movement clips (docs/briefs/movement-label-tool.md, A224, tracker M10.2). Built on the eval's own case session
## (motion_eval_core open / frame / close, the same simulation motion_replay.gd shows), with the eval overlay off and no check name or count anywhere.
##
##   godot --path godot -- --label[=fight|all|pairs] [--label-seed=N]          the owner's window
##   godot --headless --path godot -- --label --label-bot=12 --label-file=/tmp/x.jsonl     the bot: plays 12 labels with a fixed key script and quits
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --path godot -- --label --label-file=/tmp/x.jsonl --label-script=B --shot=/tmp/s.jpg   a still
##   godot --headless --path godot -- --label --label-timing                     how long one loop of every course of the deck takes
## Keys: G good   B off (then 1-6 where, Enter)   S cannot tell   Space pause   H speed 1x / 0.5x / 0.25x   R restart   Backspace previous clip
##       M mark this frame (paused)   T a few words   Esc quit.  Pairs: Left / Right the better one, S cannot tell.

const Core := preload("res://devtools/zoo/motion_eval_core.gd")
const Bodies := preload("res://devtools/zoo/motion_bodies.gd")
const LC := preload("res://devtools/zoo/label_core.gd")
const LS := preload("res://devtools/zoo/label_store.gd")
const MC := preload("res://devtools/zoo/motion_courses.gd")
const Foes := preload("res://devtools/ring/ring_foes.gd")
const FPS := 30.0
const SPEEDS := [1.0, 0.5, 0.25]
const FLASH_S := 0.6
const ST_PLAY := 0
const ST_WHERE := 1
const ST_TEXT := 2
const ST_DONE := 3

## The bot's key script, one entry per label line it writes (fixed, so a bot run is reproducible). "T=..." types the words, "S" is cannot tell.
const BOT_SCRIPT := [
	["G"], ["B", "1", "3", "Enter"], ["S"], ["T=slow start", "B", "Enter"], ["H", "G"], ["Space", "M", "Space", "B", "4", "Enter"],
	["B", "5", "6", "Enter"], ["Backspace", "G"], ["G"], ["B", "2", "Enter"], ["G"], ["B", "1", "6", "Enter"],
]
const BOT_SCRIPT_PAIRS := [["Left"], ["Right"], ["S"], ["Right"]]

class Slot:
	extends RefCounted
	var parent: Node
	var ctx: Dictionary = {}
	var body := ""
	var course := ""
	var fi := -1
	var over := false
	var cam: Camera3D
	var yaw := 0.0
	var tgt := Vector3.ZERO
	var dist := 6.0
	var snap := true
	var frames := 0
	var foe_mark: MeshInstance3D

var deck := "fight"
var seed_value := LC.DEFAULT_SEED
var store: LS
var build := ""
var cases: Array = []
var slots: Array = []
var containers: Array = []
var history: Array = []         # [{entry, label_id}]
var cursor := -1
var state := ST_PLAY
var playing := true
var speed_i := 0
var acc := 0.0
var cam_pitch := 0.2
# what the open clip has seen
var marks: Array = []
var text := ""
var where_keys: Array = []
var speeds_seen: Array = []
var loops := 0
var seconds := 0.0
var flip := false
var base_n := 0          # lines of this deck at this build when the session began
# bot, shot
var bot_n := 0
var bot_start := 0
var bot_script: Array = []
var script_tokens: Array = []
var shot := ""
var shot_frame := 40
var timing_only := false
var flash_until := 0.0
var shown_frames := 0
# ui
var hud := Label.new()
var flash := Label.new()
var where_row := Label.new()
var where_bg := ColorRect.new()
var text_edit := LineEdit.new()
var label_layer := CanvasLayer.new()
var root_vp: Control

func _ready() -> void:
	var file_path := ""
	for a in OS.get_cmdline_user_args():
		if a == "--label":
			deck = "fight"
		elif a.begins_with("--label="):
			deck = a.substr(8)
		elif a.begins_with("--label-seed="):
			seed_value = int(a.substr(13))
		elif a.begins_with("--label-file="):
			file_path = a.substr(13)
		elif a.begins_with("--label-bot="):
			bot_n = int(a.substr(12))
		elif a.begins_with("--label-script="):
			script_tokens = a.substr(15).split(",")
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--label-shot-frame="):
			shot_frame = int(a.substr(19))
		elif a == "--label-timing":
			timing_only = true
	if deck not in LC.DECKS:
		printerr("label: unknown deck '%s' (decks: %s)" % [deck, ", ".join(LC.DECKS)])
		get_tree().quit(2)
		return
	store = LS.new(file_path)
	build = LS.build_id()
	cases = LC.deck_cases(deck, set_a_bodies(), course_list(), seed_value)
	print("label: deck %s, %d cases, seed %d, build %s, file %s" % [deck, cases.size(), seed_value, build, store.path])
	if timing_only:
		_timing()
		return
	if bot_n > 0:
		bot_start = store.count()
		bot_script = BOT_SCRIPT_PAIRS if LC.is_pairs(deck) else BOT_SCRIPT
	base_n = 0
	for l in _all_lines():
		if not l.has("replaces"):
			base_n += 1
	_build_ui()
	_advance_fresh()

# ---- what the eval offers, read at run time --------------------------------------------------------------
static func set_a_bodies() -> Array:
	var out: Array = []
	for b in Bodies.fixed_ids():
		if LC.is_set_a(str(b)):
			out.append(str(b))
	return out

static func course_list() -> Array:
	var out: Array = []
	for c in Core.COURSE_ORDER:
		if Core.COURSES.has(c):
			var cfg: Dictionary = Core.COURSES[c]
			out.append({"name": str(c), "kind": str(cfg.kind), "legacy": bool(cfg.legacy), "ticks": int(cfg.get("ticks", 0))})
	return out

# ---- the clip ---------------------------------------------------------------------------------------------
func _all_lines() -> Array:
	return LC.lines_for(store.read_all(), deck, build)

func _advance_fresh() -> void:
	var e: Dictionary = LC.next_entry(cases, _all_lines(), seed_value)
	if e.is_empty():
		_finished()
		return
	history.append({"entry": e, "label_id": ""})
	cursor = history.size() - 1
	_show_clip()

func _finished() -> void:
	_close_slots()
	state = ST_DONE
	hud.text = "Every clip of this deck is labelled at this build.  Thank you.  Esc to quit."
	where_row.visible = false
	where_bg.visible = false
	if bot_n > 0:
		_bot_done()

func _close_slots() -> void:
	for s in slots:
		if not s.ctx.is_empty():
			Core.close(s.ctx)
		if s.foe_mark != null:
			s.foe_mark.queue_free()
	slots.clear()
	for c in containers:
		c.queue_free()
	containers.clear()

func _show_clip() -> void:
	_close_slots()
	var e: Dictionary = history[cursor].entry
	flip = LC.is_pairs(deck) and LC.pair_flipped(e, seed_value)
	var pair := LC.is_pairs(deck)
	var bodies := [str(e.body), str(e.other_body)] if pair else [str(e.body)]
	if pair and flip:
		bodies.reverse()
	for i in bodies.size():
		var s := Slot.new()
		s.body = bodies[i]
		s.course = str(e.course)
		if pair:
			var vc := SubViewportContainer.new()
			vc.stretch = true
			vc.anchor_right = 0.5 if i == 0 else 1.0
			vc.anchor_left = 0.0 if i == 0 else 0.5
			vc.anchor_bottom = 1.0
			var vp := SubViewport.new()
			vp.own_world_3d = true
			vp.size = Vector2i(640, 720)
			vc.add_child(vp)
			add_child(vc)
			move_child(vc, 0)
			containers.append(vc)
			s.parent = vp
		else:
			s.parent = self
		_open_slot(s)
		slots.append(s)
	marks = []
	text = ""
	where_keys = []
	speeds_seen = []
	loops = 0
	seconds = 0.0
	speed_i = 0
	acc = 0.0
	playing = true
	state = ST_PLAY
	where_row.visible = false
	where_bg.visible = false
	text_edit.visible = false
	_update_hud()

func _open_slot(s: Slot) -> void:
	if not s.ctx.is_empty():
		Core.close(s.ctx)
	s.ctx = Core.open(s.parent, s.body, s.course)
	if s.ctx.has("error"):
		printerr("label: cannot open %s : %s" % [s.body, s.course])
		s.ctx = {}
		return
	s.ctx.z.hud.get_parent().visible = false
	s.cam = s.ctx.z.camera
	if s.foe_mark == null and not MC.wild(str(s.course)).is_empty():
		s.foe_mark = _make_foe_mark(s)
	s.fi = -1
	s.over = false
	s.snap = true
	_step(s)

## The eval's foe is a C-world entity with no picture of its own in the zoo (the replay never drew it), so a plain stand-in shows where it is: a dull red capsule the size of its radius.
func _make_foe_mark(s: Slot) -> MeshInstance3D:
	var spec: Dictionary = MC.wild(str(s.course))[0]
	var prof: Dictionary = Foes.describe(str(spec.kind)).profile
	var rad := float(int(prof.get("radius_cm", 0))) / 100.0
	rad = clampf(rad if rad >= 0.2 else 0.6, 0.25, 0.9)
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = rad
	cap.height = rad * 3.0
	m.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.28, 0.24)
	mat.roughness = 0.9
	cap.material = mat
	s.parent.add_child(m)
	m.visible = false
	return m

func _step(s: Slot) -> bool:
	if s.ctx.is_empty() or s.over:
		return false
	if not Core.frame(s.ctx):
		s.over = true
		return false
	s.fi = s.ctx.rec.states.size() - 1
	s.frames = s.fi + 1
	return true

func _restart() -> void:
	for s in slots:
		_open_slot(s)
	acc = 0.0

func _process(delta: float) -> void:
	if state == ST_DONE or slots.is_empty():
		_camera_all(delta)
		return
	if bot_n > 0 or shot != "":
		_bot_or_shot()
		return
	if flash.visible and Time.get_ticks_msec() / 1000.0 > flash_until:
		flash.visible = false
	seconds += delta
	if playing:
		var sp: float = SPEEDS[speed_i]
		if not speeds_seen.has(sp):
			speeds_seen.append(sp)
		acc += delta * sp
		var moved := false
		while acc >= 1.0 / FPS:
			acc -= 1.0 / FPS
			var any := false
			for s in slots:
				if _step(s):
					any = true
			if not any:
				loops += 1
				_restart()
				break
			moved = true
		if moved:
			_update_hud()
	_camera_all(delta)

# ---- the camera: the whole body, and the foe when there is one ----------------------------------------------
func _camera_all(delta: float) -> void:
	for s in slots:
		_camera(s, delta)

func _camera(s: Slot, delta: float) -> void:
	if s.ctx.is_empty() or s.cam == null:
		return
	var host = s.ctx.host
	var r: Dictionary = s.ctx.r
	var h: float = host.height()
	var g: Dictionary = s.ctx.genome
	var zmin := INF
	var zmax := -INF
	for nd in g.get("nodes", []):
		zmin = minf(zmin, float(nd.z))
		zmax = maxf(zmax, float(nd.z))
	var span := maxf(zmax - zmin, 1.0)
	var base := clampf(maxf(h * 3.0 + 2.0, span * 1.5), 3.0, 40.0)
	var me: Vector3 = host.global_position
	var fi := maxi(s.fi, 0)
	var foe := Vector3.INF
	if s.ctx.rec.foe.size() > fi:
		foe = s.ctx.rec.foe[fi]
	if s.foe_mark != null:
		var near := foe.is_finite()
		s.foe_mark.visible = near
		if near:
			s.foe_mark.position = Vector3(foe.x, float(r.ground.call(foe.x, foe.z)) + (s.foe_mark.mesh as CapsuleMesh).height * 0.5, foe.z)
	var want_tgt := me + Vector3(0, h * 0.45, 0)
	var want_dist := base
	var want_yaw: float = float(s.ctx.rec.yaw[fi]) + 1.35 if s.ctx.rec.yaw.size() > fi else 1.35
	if foe.is_finite() and Vector2(foe.x - me.x, foe.z - me.z).length() < 60.0:
		var fy := float(r.ground.call(foe.x, foe.z))
		var mid := Vector3((me.x + foe.x) * 0.5, (me.y + fy) * 0.5 + h * 0.45, (me.z + foe.z) * 0.5)
		var d := Vector2(foe.x - me.x, foe.z - me.z).length()
		want_tgt = mid
		want_dist = clampf(maxf(base, (d * 0.5 + maxf(span, h * 2.0) * 0.8) / 1.0), 3.0, 60.0)
		want_yaw = atan2(foe.x - me.x, foe.z - me.z) + PI * 0.5       # side on to the line between the two
	if s.snap:
		s.tgt = want_tgt
		s.dist = want_dist
		s.yaw = want_yaw
		s.snap = false
	else:
		var k := 1.0 - exp(-6.0 * delta)
		s.tgt = s.tgt.lerp(want_tgt, k)
		s.dist = lerpf(s.dist, want_dist, k)
		s.yaw = lerp_angle(s.yaw, want_yaw, k)
	var pos: Vector3 = s.tgt + Vector3(sin(s.yaw) * cos(cam_pitch), sin(cam_pitch), cos(s.yaw) * cos(cam_pitch)) * s.dist
	pos.y = maxf(pos.y, float(r.ground.call(pos.x, pos.z)) + 0.6)
	s.cam.position = pos
	s.cam.look_at(s.tgt)

# ---- keys ---------------------------------------------------------------------------------------------------
static func token_of(k: int) -> String:
	match k:
		KEY_G: return "G"
		KEY_B: return "B"
		KEY_S: return "S"
		KEY_SPACE: return "Space"
		KEY_H: return "H"
		KEY_R: return "R"
		KEY_M: return "M"
		KEY_T: return "T"
		KEY_BACKSPACE: return "Backspace"
		KEY_ESCAPE: return "Esc"
		KEY_ENTER, KEY_KP_ENTER: return "Enter"
		KEY_LEFT: return "Left"
		KEY_RIGHT: return "Right"
		KEY_1, KEY_KP_1: return "1"
		KEY_2, KEY_KP_2: return "2"
		KEY_3, KEY_KP_3: return "3"
		KEY_4, KEY_KP_4: return "4"
		KEY_5, KEY_KP_5: return "5"
		KEY_6, KEY_KP_6: return "6"
	return ""

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		var t := token_of((ev as InputEventKey).keycode)
		if t != "":
			press(t)

## One key, by name. The window, the bot and the tests all come through here.
func press(t: String) -> void:
	if t.begins_with("T="):
		text = t.substr(2)
		return
	if state == ST_DONE:
		if t == "Esc":
			get_tree().quit(0)
		return
	if state == ST_TEXT:
		return
	var pair := LC.is_pairs(deck)
	match t:
		"Esc":
			if state == ST_WHERE:
				state = ST_PLAY
				where_row.visible = false
				where_bg.visible = false
				_update_hud()
			else:
				get_tree().quit(0)
		"Space":
			playing = not playing
			_update_hud()
		"H":
			speed_i = (speed_i + 1) % SPEEDS.size()
			_update_hud()
		"R":
			_restart()
			playing = true
			_update_hud()
		"M":
			if not playing and not slots.is_empty():
				var f: int = slots[0].fi
				if f not in marks:
					marks.append(f)
				_flash("marked frame %d" % f)
		"T":
			_open_text()
		"Backspace":
			_back()
		"G":
			if not pair and state == ST_PLAY:
				_submit("good")
		"B":
			if not pair and state == ST_PLAY:
				state = ST_WHERE
				_update_where()
		"S":
			if state == ST_PLAY:
				_submit("skip")
		"Left":
			if pair and state == ST_PLAY:
				_submit("pair", "other" if flip else "this")
		"Right":
			if pair and state == ST_PLAY:
				_submit("pair", "this" if flip else "other")
		"Enter":
			if state == ST_WHERE:
				_submit("off")
		"1", "2", "3", "4", "5", "6":
			if state == ST_WHERE:
				if t in where_keys:
					where_keys.erase(t)
				else:
					where_keys.append(t)
				where_keys.sort()
				_update_where()

func _submit(verdict: String, choice: String = "skip") -> void:
	var h: Dictionary = history[cursor]
	var lines: Array = store.read_all()
	var tm := Time.get_datetime_string_from_system(true) + "Z"
	var r := {"verdict": verdict, "where_keys": where_keys.duplicate(), "marks": marks.duplicate(), "text": text, "speeds": speeds_seen.duplicate(),
		"loops": loops, "seconds": seconds, "choice": choice}
	if verdict == "pair" and choice == "skip":
		r.verdict = "skip"
	if str(h.label_id) != "":
		r["replaces"] = str(h.label_id)
	if not r.speeds.has(SPEEDS[speed_i]):
		r.speeds.append(SPEEDS[speed_i])
	var line := LC.make_line(h.entry, deck, build, LC.new_id(tm, lines.size()), tm, r)
	if str(h.label_id) != "":
		for l in lines:
			if str(l.get("id", "")) == str(h.label_id):
				line["repeat_of"] = l.get("repeat_of")
	if not store.append(line):
		_flash("COULD NOT WRITE THE LABEL")
		return
	h["label_id"] = str(line.id)
	_flash({"good": "GOOD", "off": "OFF", "skip": "SKIPPED", "pair": "SAVED"}[str(line.verdict)])
	if cursor < history.size() - 1:
		cursor += 1
		_show_clip()
	else:
		_advance_fresh()

func _back() -> void:
	if cursor <= 0:
		_flash("this is the first clip")
		return
	cursor -= 1
	_show_clip()
	var h: Dictionary = history[cursor]
	if str(h.label_id) != "":
		for l in store.read_all():
			if str(l.get("id", "")) == str(h.label_id):
				_flash("you said: %s" % str(l.verdict))
				break

func _flash(msg: String) -> void:
	flash.text = msg
	flash.visible = true
	flash_until = Time.get_ticks_msec() / 1000.0 + FLASH_S

func _open_text() -> void:
	state = ST_TEXT if state == ST_PLAY else state
	text_edit.text = text
	text_edit.visible = true
	text_edit.grab_focus()

func _text_done(t: String) -> void:
	text = t.strip_edges()
	text_edit.visible = false
	text_edit.release_focus()
	if state == ST_TEXT:
		state = ST_PLAY
	_update_hud()

func _text_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
		text_edit.visible = false
		text_edit.release_focus()
		if state == ST_TEXT:
			state = ST_PLAY
		get_viewport().set_input_as_handled()

# ---- the screen ---------------------------------------------------------------------------------------------
func _build_ui() -> void:
	label_layer.layer = 10
	add_child(label_layer)
	hud.position = Vector2(14, 10)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	label_layer.add_child(hud)
	flash.set_anchors_preset(Control.PRESET_CENTER_TOP)
	flash.position = Vector2(-120, 20)
	flash.add_theme_font_size_override("font_size", 44)
	flash.add_theme_color_override("font_outline_color", Color.BLACK)
	flash.add_theme_constant_override("outline_size", 10)
	flash.visible = false
	label_layer.add_child(flash)
	where_bg.color = Color(0, 0, 0, 0.62)
	where_bg.anchor_left = 0.0
	where_bg.anchor_right = 1.0
	where_bg.anchor_top = 1.0
	where_bg.anchor_bottom = 1.0
	where_bg.offset_top = -92.0
	where_bg.visible = false
	label_layer.add_child(where_bg)
	where_row.position = Vector2(20, 0)
	where_row.anchor_top = 1.0
	where_row.anchor_bottom = 1.0
	where_row.offset_top = -84.0
	where_row.add_theme_font_size_override("font_size", 20)
	where_row.visible = false
	label_layer.add_child(where_row)
	text_edit.placeholder_text = "a few words, Enter to keep, Esc to drop"
	text_edit.anchor_left = 0.2
	text_edit.anchor_right = 0.8
	text_edit.anchor_top = 1.0
	text_edit.anchor_bottom = 1.0
	text_edit.offset_top = -50.0
	text_edit.offset_bottom = -14.0
	text_edit.visible = false
	text_edit.text_submitted.connect(_text_done)
	text_edit.gui_input.connect(_text_input)
	label_layer.add_child(text_edit)

func _update_where() -> void:
	var parts: Array = []
	for w in LC.WHERE_CHOICES:
		parts.append(("[%s %s]" if w.key in where_keys else " %s %s ") % [w.key, w.label])
	where_row.text = "What looks off?  " + "  ".join(parts) + "\nEnter: confirm (none is allowed)    Esc: take it back    T: a few words    Space: pause    M: mark the moment"
	where_row.visible = true
	where_bg.visible = true
	_update_hud()

func _update_hud() -> void:
	if history.is_empty() or cursor < 0:
		return
	var e: Dictionary = history[cursor].entry
	var total := cases.size() + cases.size() / (LC.REPEAT_EVERY - 1)       # the deck plus the repeats it will carry
	var n := mini(base_n + cursor + 1, total)
	var lines: Array = []
	lines.append("clip %d of %d" % [n, total])
	if LC.is_pairs(deck):
		lines.append("%s (left)  against  %s (right)" % [LC.body_name(slots[0].body), LC.body_name(slots[1].body)] if slots.size() > 1 else "")
	else:
		lines.append(LC.body_name(str(e.body)))
	lines.append(LC.course_words(str(e.course)))
	lines.append("")
	var sp: float = SPEEDS[speed_i]
	var st := "playing" if playing else "paused"
	lines.append("%s  %sx%s%s" % [st, str(sp), ("   marks %d" % marks.size()) if not marks.is_empty() else "", ("   \"%s\"" % text) if text != "" else ""])
	if LC.is_pairs(deck):
		lines.append("Left / Right the better one    S cannot tell    Space pause    H speed    R restart    Backspace back    T words    Esc quit")
	else:
		lines.append("G good    B off    S cannot tell    Space pause    H speed    R restart    Backspace back    M mark (paused)    T words    Esc quit")
	hud.text = "\n".join(lines)

# ---- the bot, the still, the timing ------------------------------------------------------------------------
func _bot_or_shot() -> void:
	if shot != "":
		_shot_run()
		return
	# play the clip to its end as fast as the machine goes: the seconds it would have taken at 1x are what is recorded
	for s in slots:
		while _step(s):
			pass
	seconds = float(slots[0].frames) / FPS
	loops = 1
	speeds_seen = [1.0]
	var idx := store.count() - bot_start
	var toks: Array = bot_script[idx % bot_script.size()]
	var before := store.count()
	for t in toks:
		press(t)
		if state == ST_DONE:
			return
	if store.count() == before:
		printerr("label bot: the script for line %d wrote nothing" % idx)
		_bot_done()
		return
	if store.count() - bot_start >= bot_n:
		_bot_done()

func _bot_done() -> void:
	var got := store.count() - bot_start
	print("label bot: %d labels written to %s" % [got, store.path])
	get_tree().quit(0 if got >= bot_n or state == ST_DONE else 1)
	bot_n = 0
	shot = ""

func _shot_run() -> void:
	for t in script_tokens:
		press(t)
	script_tokens = []
	for s in slots:
		while s.fi < shot_frame and _step(s):
			pass
		s.snap = true
	_update_hud()
	_camera_all(1.0)
	var path := shot
	shot = ""
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_camera_all(1.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_jpg(path, 0.88)
	print("label shot %s : %s frame %d" % [path, history[cursor].entry.course, shot_frame])
	get_tree().quit(0)

## One loop of every course of the deck, for the first body of the deck: the frames the eval records and how long opening the case takes.
func _timing() -> void:
	var seen := {}
	var total_s := 0.0
	var by_course := {}
	for c in cases:
		if seen.has(c.course):
			continue
		seen[c.course] = true
		var t0 := Time.get_ticks_msec()
		var ctx: Dictionary = Core.open(self, str(c.body), str(c.course))
		var t1 := Time.get_ticks_msec()
		var n := 0
		while Core.frame(ctx):
			n += 1
		var t2 := Time.get_ticks_msec()
		Core.close(ctx)
		by_course[c.course] = n
		print("timing %-18s %-14s frames %4d = %5.2f s at 1x   open %4d ms   sim %4d ms" % [c.course, LC.body_name(str(c.body)), n, n / FPS, t1 - t0, t2 - t1])
	var sum := 0.0
	for c in cases:
		sum += float(by_course.get(c.course, 0)) / FPS
	total_s = sum
	print("timing: %d cases, one loop each at 1x = %.0f s = %.1f min (frames of the first body of each course applied to every body)" % [cases.size(), total_s, total_s / 60.0])
	get_tree().quit(0)
