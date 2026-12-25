extends SceneTree
# creator-solid (docs/briefs/creator-solid.md): a seeded player that cannot leave the creature creator alone. The real valley, the editor opened with E at the nest,
# and nothing but window events (mouse, wheel, keys, resize): the bot reads the editor to know where things are, never to act.
# A run is a list of steps made of plain numbers, so any part of it can be played again. On a break the list is shrunk and written as a file to replay.
#   godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/editor_fuzz.gd -- seeds=1-20 steps=300 [out=<dir>] [noshrink] [verbose]
#   ... -- replay=<file.json>          the shrunk list of a break
#   ... -- only=<op,op>                just these kinds of step
const Genome := preload("res://studio/genome.gd")
const CreatureScript := preload("res://creature/creature.gd")
const ED := "res://studio/ui/studio.gd"
## op: weight. Starting values: about half of the steps put or move parts, the rest is everything else a hand can do.
const OPS := {"add_drag": 16, "add_click": 8, "move": 14, "wheel": 8, "spine": 7, "arrow": 5, "joint": 7, "bead": 5, "orbit": 4, "undo": 6, "redo": 4, "key": 8, "delete": 4,
	"button": 9, "slider": 5, "name": 2, "size": 2, "leave": 6, "empty": 2, "double": 3, "swing": 4, "hud_drag": 2, "shape": 12}
const CHAOS := ["right", "middle", "delete", "undo", "redo", "escape", "enter", "arrows", "wheel", "resize", "outside", "focus", "stats", "paint", "left_again", "save"]
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]
const Shape := preload("res://studio/shape_limits.gd")      # what the alpha's handles may make (A261)
const Model := preload("res://studio/model.gd")
const REPLAYS := 60                  # most replays spent on shrinking one break

class Log extends Logger:
	var lines: Array = []
	var lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, why: String, _n: bool, kind: int, bt: Array) -> void:
		var at := ""
		for b in bt:
			if b.get_frame_count() > 0:
				at = " < %s:%d" % [b.get_frame_file(0).get_file(), b.get_frame_line(0)]
		lock.lock()
		lines.append("%s %s:%d %s %s%s" % ["warning" if kind == Logger.ERROR_TYPE_WARNING else "error", file.get_file(), line, code, why, at])
		lock.unlock()

var log := Log.new()
var game
var island
var sui
var ui
var stage
var ed = null
var base := {}
var out := ""
var verbose := false
var only: Array = []
var broke := ""                      # the first broken rule of this run
var opened := {}                     # what the world was when the editor opened
var open_text := ""
var done_steps := 0
var counts := {}
var opens := 0
var evolved := 0
var held := 0                        # mouse buttons the bot holds down
var here := Vector2(640, 360)
var checked := {}                    # rule -> times checked
var deep_n := 0
var tour := false
var reader: RefCounted                # shape_limits.gd of the line's first body
var line_text := ""
var t_boot := 0

func _initialize() -> void:
	OS.add_logger(log)
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func until(c: Callable, ms: int) -> bool:
	var t := Time.get_ticks_msec()
	while not c.call() and Time.get_ticks_msec() - t < ms:
		await process_frame
	return c.call()

# ------------------------------------------------------------------ the hand: window events only
func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func mask() -> int:
	return held

func to(p: Vector2) -> void:
	if not p.is_finite():
		p = Vector2(640, 360)
	var e := InputEventMouseMotion.new()
	e.position = win(p)
	e.global_position = e.position
	e.relative = win(p) - win(here)
	e.button_mask = mask()
	here = p
	if DisplayServer.get_name() != "headless":
		Input.warp_mouse(p)
	send(e)

func button(b: int, down: bool, dbl := false) -> void:
	var bit := 1 << (b - 1)
	if b < 4:
		held = held | bit if down else held & ~bit
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.double_click = dbl
	e.position = win(here)
	e.global_position = e.position
	e.button_mask = mask()
	send(e)

func click(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	to(p)
	await frames(1)
	button(b, true)
	await frames(1)
	button(b, false)
	await frames(1)

func tap(code: int, ctrl := false, shift := false, uni := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = uni if down else 0
		e.pressed = down
		e.ctrl_pressed = ctrl
		e.shift_pressed = shift
		send(e)
	await frames(1)

func drag(a: Vector2, b: Vector2, steps := 5, chaos := -1.0, chaos_arg := 0.0) -> void:
	to(a)
	await frames(1)
	button(MOUSE_BUTTON_LEFT, true)
	await frames(1)
	var at := int(steps * .6)
	for i in steps:
		to(a.lerp(b, float(i + 1) / steps))
		await frames(1)
		if i == at and chaos >= 0.0:
			await upset(chaos, chaos_arg)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(1)

## Something goes wrong in the middle of a drag.
func upset(c: float, arg: float) -> void:
	var what: String = CHAOS[int(c * CHAOS.size()) % CHAOS.size()]
	match what:
		"right", "middle":
			var b := MOUSE_BUTTON_RIGHT if what == "right" else MOUSE_BUTTON_MIDDLE
			button(b, true)
			await frames(1)
			to(here + Vector2(40, 10) * (arg - .5))
			button(b, false)
		"delete": await tap(KEY_DELETE)
		"undo":
			for i in 1 + int(arg * 3): await tap(KEY_Z, true)
		"redo": await tap(KEY_Y, true)
		"escape": await tap(KEY_ESCAPE)
		"enter": await tap(KEY_ENTER)
		"arrows":
			for i in 3: await tap([KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN][int(arg * 4) % 4])
		"wheel":
			for i in 4:
				button(MOUSE_BUTTON_WHEEL_UP if arg < .5 else MOUSE_BUTTON_WHEEL_DOWN, true)
				button(MOUSE_BUTTON_WHEEL_UP if arg < .5 else MOUSE_BUTTON_WHEEL_DOWN, false)
		"resize": await resize(SIZES[int(arg * 3) % 3])
		"outside": to(Vector2(-300, 900) if arg < .5 else Vector2(4000, -200))
		"focus": root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT); root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		"stats": await tap(KEY_I)
		"paint": await tap(KEY_TAB)
		"left_again": button(MOUSE_BUTTON_LEFT, true)
		"save": await tap(KEY_S, true)
	await frames(1)

func resize(s: Vector2i) -> void:
	root.size = s
	await frames(3)

# ------------------------------------------------------------------ where things are
func stage_pt(w: Vector3) -> Vector2:
	if ed.camera.is_position_behind(w):
		return Vector2(-50, -50)
	return ed.camera.unproject_position(w) + ed.stage.global_position

## A place to aim at, from two numbers: the skin at (t, ang) (tips, belly, middle line, feet), another part, off the body.
func aim(a: float, b: float) -> Vector2:
	var doc: Dictionary = ed.model.doc
	var kind := int(a * 10.0) % 10
	var f := fposmod(a * 10.0, 1.0)
	var s: float = -1.0 if b < .5 else 1.0
	match kind:
		0: return stage_pt(ed.view.part_anchor_at(1.0, 0.0))                 # head tip
		1: return stage_pt(ed.view.part_anchor_at(0.0, PI * b))              # tail tip
		2: return stage_pt(ed.view.part_anchor_at(f, PI))                    # belly
		3: return stage_pt(ed.view.part_anchor_at(f, 0.0) + Vector3(.001 * s, 0, 0))      # middle line, back
		4:
			for l in ed.view.creature.legs:                                 # under a foot
				var hs: Array = ed.view.leg_handles(l.part_index)           # none on a leg without joints
				if hs.size() > 1: return stage_pt(hs[1].pos + Vector3(0, -.03, 0))
		5:
			if doc.parts.size() > 0:                                        # on another part
				return part_pt(int(f * doc.parts.size()))
		6: return Vector2(200 + f * 1000, 90 + b * 540)                      # anywhere, mostly off the body
	return stage_pt(ed.view.part_anchor_at(f, s * PI * fposmod(b * 2.0, 1.0)))

func part_pt(i: int) -> Vector2:
	for e in ed.view.creature.parts:
		if e.index == i:
			var r: Rect2 = ed.view._screen_box(ed.camera, [e.node])
			if r.size.x >= 0:
				return r.get_center() + ed.stage.global_position
	for l in ed.view.creature.legs:
		if l.part_index == i:
			var r: Rect2 = ed.view._screen_box(ed.camera, [l.upper, l.lower])
			if r.size.x >= 0:
				return r.get_center() + ed.stage.global_position
	return stage_pt(ed.view.part_anchor_at(float(ed.model.doc.parts[i].t), float(ed.model.doc.parts[i].ang)))

func kids(n: Node, kind: Callable, into: Array) -> Array:
	for c in n.get_children():
		if kind.call(c):
			into.append(c)
		if not c is SubViewport:
			kids(c, kind, into)
	return into

func reachable(c: Control) -> bool:
	if not c.is_visible_in_tree() or c.size.x < 1:
		return false
	var at := c.get_global_rect().get_center()
	if not root.get_visible_rect().has_point(at):
		return false
	var p := c.get_parent()
	while p is Control:
		if p is ScrollContainer and not p.get_global_rect().has_point(at):
			return false
		p = p.get_parent()
	return true

func popups() -> Array:
	return kids(root, func(n): return n is Window and n.visible, [])

# ------------------------------------------------------------------ steps
func make_steps(sd: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bag := []
	for k in OPS:
		if only.is_empty() or k in only:
			for i in OPS[k]:
				bag.append(k)
	var list := []
	for i in n:
		list.append([bag[rng.randi() % bag.size()], snappedf(rng.randf() * .9999, .0001), snappedf(rng.randf() * .9999, .0001), snappedf(rng.randf() * .9999, .0001), snappedf(rng.randf() * .9999, .0001),
			snappedf(rng.randf() * .9999, .0001) if rng.randf() < .3 else -1.0])
	return list

func start_of(sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919 + 1
	return {"dna": [0, 30, 59, 60, 400, 3000, 3000][rng.randi() % 7], "parts": [0, 1, 1, 2, 2, 3][rng.randi() % 6], "steps_on": rng.randf() < .3}

func do(s: Array) -> void:
	var op: String = s[0]
	var a: float = s[1]
	var b: float = s[2]
	var c: float = s[3]
	var d: float = s[4]
	var chaos: float = s[5]
	var doc: Dictionary = ed.model.doc
	var np: int = doc.parts.size()
	counts[op] = int(counts.get(op, 0)) + 1
	match op:
		"add_drag", "add_click":
			var btn = await palette(a)
			if btn == null:
				return
			if op == "add_drag":
				await drag(btn.get_global_rect().get_center(), aim(b, c), 6, chaos, d)
			else:
				await click(btn.get_global_rect().get_center())
				await click(aim(b, c))
		"move":
			if np > 0:
				await drag(part_pt(int(a * np)), aim(b, c), 6, chaos, d)
		"swing":                                # a part led along the body, over the middle line and back
			if np > 0:
				to(part_pt(int(a * np)))
				await frames(1)
				button(MOUSE_BUTTON_LEFT, true)
				for k in 8:
					to(stage_pt(ed.view.part_anchor_at(clampf(b + (k - 4) * .06, 0, 1), (c * 2.0 - 1.0) * PI + (k - 4) * .5)))
					await frames(1)
				button(MOUSE_BUTTON_LEFT, false)
		"wheel":
			to(part_pt(int(a * np)) if np > 0 and b < .6 else aim(b, c))
			await frames(2)
			for k in 1 + int(d * 30):
				button(MOUSE_BUTTON_WHEEL_UP if c < .5 else MOUSE_BUTTON_WHEEL_DOWN, true)
				button(MOUSE_BUTTON_WHEEL_UP if c < .5 else MOUSE_BUTTON_WHEEL_DOWN, false)
			await frames(2)
			if chaos >= 0.0:
				await upset(chaos, d)
			await frames(30)                       # the wheel's edit closes by itself after .4 s
		"spine":
			var pts: PackedVector3Array = ed.view.column.points
			var at := stage_pt(pts[int(a * pts.size())])
			to(at)
			await frames(12)
			await drag(at, at + Vector2(b - .5, c - .5) * (900.0 * d), 6, chaos, d)
		"arrow":
			to(stage_pt(ed.view.part_anchor_at(.5, 0.0)))
			await frames(12)
			var ar: Dictionary = ed.spine_arrows()
			if not ar.is_empty():
				var p: Vector2 = ar[ar.keys()[int(a * ar.size())]].pos + ed.stage.global_position
				await drag(p, p + Vector2(b - .5, c - .5) * (1100.0 * d), 6, chaos, d)
		"joint":
			var legs := []
			for l in ed.view.creature.legs:
				legs.append(l)
			if legs.is_empty():
				return
			await click(part_pt(int(legs[int(a * legs.size())].part_index)))
			await frames(2)
			if not is_open(): return            # that click closed the editor
			var js: Array = ed._joint_handles()
			if not js.is_empty():
				var p: Vector2 = js[int(b * js.size())].screen + ed.stage.global_position
				await drag(p, p + Vector2(c - .5, d - .5) * 700.0, 6, chaos, d)
		"bead":
			if np > 0:
				await click(part_pt(int(a * np)))
				await frames(14)
				if not is_open(): return            # that click closed the editor
				var hs: Dictionary = ed._handles()
				if hs.has("rot"):                       # one arc turns the part (A260.9), taken anywhere along it
					var p: Vector2 = hs.c + Vector2.from_angle(hs.a + (b - .5) * ed.ARC_SPAN) * hs.r + ed.stage.global_position
					await drag(p, p + Vector2(c - .5, d - .5) * 400.0, 6, chaos, d)
		"orbit":
			to(Vector2(400 + a * 500, 200 + b * 300))
			button(MOUSE_BUTTON_RIGHT, true)
			for k in 5:
				to(here + Vector2(c - .5, d - .5) * 200.0)
				await frames(1)
			button(MOUSE_BUTTON_RIGHT, false)
		"undo":
			for k in 1 + int(a * a * 14):
				await tap(KEY_Z, true)
		"redo":
			for k in 1 + int(a * a * 14):
				if b < .5: await tap(KEY_Y, true)
				else: await tap(KEY_Z, true, true)
		"key":
			var ks := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_I, KEY_SPACE, KEY_TAB, KEY_J, KEY_E, KEY_T, KEY_Q, KEY_G, KEY_B, KEY_U, KEY_1, KEY_2, KEY_3, KEY_4, KEY_R, KEY_F, KEY_W, KEY_A, KEY_S, KEY_D,
				KEY_C, KEY_M, KEY_V, KEY_X, KEY_BACKSPACE, KEY_HOME, KEY_7, KEY_9, KEY_L, KEY_K, KEY_H, KEY_N, KEY_P, KEY_O]
			var code: int = ks[int(a * ks.size())]
			for k in 1 + int(b * 4):
				await tap(code, false, c > .85)
		"delete":
			if np > 0:
				await click(part_pt(int(a * np)))
				await tap(KEY_DELETE if b < .5 else KEY_BACKSPACE)
		"button":
			var list := kids(ed, func(n): return n is BaseButton and not n.disabled and reachable(n) and not n in [ed.done_button, ed.cancel_button] and n.tooltip_text != ed.T("Menú"), [])
			if not list.is_empty():
				await click(list[int(a * list.size())].get_global_rect().get_center())
				await popup(b, c)
		"slider":
			if not ed.details_open:
				await click(ed.details_button.get_global_rect().get_center())
				await frames(16)
				if not is_open(): return            # that click closed the editor
			var sl := kids(ed.right_card, func(n): return n is HSlider and reachable(n), [])
			if not sl.is_empty():
				var r: Rect2 = sl[int(a * sl.size())].get_global_rect()
				await drag(r.position + Vector2(r.size.x * b, r.size.y / 2), r.position + Vector2(r.size.x * (c * 1.6 - .3), r.size.y / 2), 6, chaos, d)
		"name":
			if not ed.details_open:
				await click(ed.details_button.get_global_rect().get_center())
				await frames(16)
				if not is_open(): return            # that click closed the editor
			if ed.name_edit.is_visible_in_tree():
				await click(ed.name_edit.get_global_rect().get_center())
				await tap(KEY_A, true)
				for ch in ["Rex", "<b>x</b>", "ñandú ü 龍", "x".repeat(90), "a\"b\\c", "", "  ", "🦎🦎"][int(a * 8)]:
					await tap(0, false, false, ch.unicode_at(0))
				await tap([KEY_ENTER, KEY_ESCAPE, KEY_TAB][int(b * 3)])
				await tap([KEY_ENTER, KEY_ESCAPE, KEY_NONE][int(b * 3)] if c < .3 else KEY_NONE)
				if is_open():
					await click(Vector2(760, 640))
		"size":
			await resize(SIZES[int(a * 3) % 3])
		"empty":
			await click(Vector2(300 + a * 700, 100 + b * 60))
		"double":
			to(part_pt(int(a * np)) if np > 0 and b < .7 else aim(b, c))
			for k in 2 + int(d * 4):
				button(MOUSE_BUTTON_LEFT, true, k % 2 == 1)
				button(MOUSE_BUTTON_LEFT, false)
			await frames(1)
		"hud_drag":
			var p0 := part_pt(int(a * np)) if np > 0 else aim(a, b)
			await drag(p0, [Vector2(60, 300), Vector2(1200, 40), Vector2(1200, 690), Vector2(200, 30)][int(b * 4)], 6, chaos, d)
		"shape":                                # the body handles, pulled far past their stops: legs' length, an end, the back, the trunk's vertebra, thickness
			match int(a * 5.0):
				0:
					var ls: Array = range(np).filter(func(i): return ed.parts_db.is_leg(doc.parts[i].type))
					if ls.is_empty(): return
					to(part_pt(ls[int(b * ls.size())]))
					await notches(c < .6, 1 + int(d * 20))
				1:
					if not ed.details_open:
						await click(ed.details_button.get_global_rect().get_center())
						await frames(16)
						if not is_open(): return
					var bs := kids(ed.right_card, func(n): return n is Button and not n.disabled and n.text.ends_with(ed.T("Añadir vértebra" if b < .5 else "Quitar vértebra")), [])
					if not bs.is_empty():
						bs[0].grab_focus()          # the panel scrolls to it
						await frames(3)
						await click(bs[0].get_global_rect().get_center())
				2:
					to(stage_pt(ed.view.part_anchor_at(.5, 0.0)))
					await frames(12)
					var ar: Dictionary = ed.spine_arrows()
					if ar.is_empty(): return
					var p: Vector2 = ar[ar.keys()[int(b * ar.size())]].pos + ed.stage.global_position
					await drag(p, p + Vector2.from_angle(c * TAU) * 900.0 * d, 8, chaos, d)
				_:
					var pts: PackedVector3Array = ed.view.column.points
					var at := stage_pt(pts[int(b * pts.size())])
					to(at)
					await frames(12)
					if a < .8: await drag(at, at + Vector2(0, -1.0 if c < .7 else 1.0) * 600.0 * d, 8, chaos, d)
					else: await notches(c < .6, 1 + int(d * 20))
		"leave":
			if d < .7:                             # with something bought, so that Done is often an evolution
				var btn = await palette(c)
				if btn != null and int(ed.parts_db.by_id[String(btn.name).trim_prefix("Part_")].dna_cost) + ed.nest_pending_cost() <= balance():
					await drag(btn.get_global_rect().get_center(), stage_pt(ed.view.part_anchor_at(.35 + .3 * b, .2 + .8 * c)), 6)
					if not is_open(): return
			await leave(a if d >= .5 else snappedf(b * .19, .01), c)

func notches(up: bool, n: int) -> void:
	await frames(2)
	for k in n:
		button(MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, true)
		button(MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, false)
	await frames(30)                       # the wheel's edit closes by itself after .4 s

## The tile of a part the player has, its tab clicked first: tabs open on a click (A260.13), a pointer that passes changes nothing.
func palette(a: float):
	if ed.model.mode != "build":
		await click(ed.mode_buttons.build.get_global_rect().get_center())
		if not is_open(): return null
	var ids: Array = ed.palette_buttons.keys().filter(func(id): return ed.palette_buttons[id].visible)
	if ids.is_empty():
		return null
	return await tile(ids[int(a * ids.size())])

func tile(id: String):
	await click(ed.category_tabs[ed.parts_db.by_id[id].category].get_global_rect().get_center())
	if not is_open(): return null
	await frames(3)
	var b: Button = ed.palette_buttons[id]
	var sc: ScrollContainer = b.get_parent().get_parent().get_parent()
	for k in 20:
		if reachable(b) or not b.is_visible_in_tree():
			break
		to(sc.get_global_rect().get_center())
		button(MOUSE_BUTTON_WHEEL_DOWN, true)
		button(MOUSE_BUTTON_WHEEL_DOWN, false)
		await frames(2)
	return b if reachable(b) else null

func popup(a: float, b: float) -> void:
	await frames(2)
	for w in popups():
		if w is PopupMenu:
			var r := Rect2(w.position, w.size)
			await click(r.position + Vector2(r.size.x * .5, r.size.y * a))
			await frames(2)
		elif w is FileDialog:
			w.hide()
			await frames(1)
		else:
			await click(Vector2(w.position) + Vector2(w.size) * Vector2(a, b))
			await tap(KEY_ESCAPE)
	for w in popups():
		if w is PopupMenu or w is FileDialog or w is PopupPanel:
			await tap(KEY_ESCAPE)
			if is_instance_valid(w) and w.visible:
				await click(Vector2(620, 700))
			if is_instance_valid(w) and w.visible:
				w.hide()

func leave(a: float, b: float) -> void:
	var how := int(a * 5) % 5
	var before := {"doc": JSON.parse_string(ed.model.snapshot()), "cost": ed.nest_pending_cost(), "bal": balance(), "applied": not ed.applied_genome.is_empty(), "can": not ed.nest_evolve_button.disabled, "changes": ed.has_changes()}
	match how:
		0: await click(ed.done_button.get_global_rect().get_center())
		1: await click(ed.cancel_button.get_global_rect().get_center())
		2: await tap(KEY_ESCAPE)
		3: await tap(KEY_ENTER)
		4: await click(ed.top_bar.get_child(0).get_global_rect().get_center())
	await frames(3)
	if is_open() and ed.confirm_open():
		var list := kids(ed._confirm, func(n): return n is Button, [])
		if b < .8:
			await click(list[int(b / .8 * list.size())].get_global_rect().get_center())
		else:
			await tap(KEY_ESCAPE)
	await frames(4)
	if not is_open():
		await left(before, how in [1, 2, 4])

func is_open() -> bool:
	ed = sui.nest_editor if is_instance_valid(sui.nest_editor) else null
	return ed != null and not ed.is_queued_for_deletion()

func balance() -> int:
	return int(stage.world.state().social.dna_balance)

# ------------------------------------------------------------------ rules
func rule(id: String, ok: bool, what: Variant = "") -> bool:
	checked[id] = int(checked.get(id, 0)) + 1
	if not ok and broke == "":
		broke = "%s: %s" % [id, what.call() if what is Callable else what]
	return ok

static func canon(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)

## A level belongs to the kind of part, not to the piece (parts.level[] in the core): a second mouth put on beside one of level 2 goes out at level 2 too (seed 25).
static func kind_levels(parts: Array) -> Array:
	var out: Array = parts.duplicate(true)
	for k in ["level", "tier"]:
		for p in out:
			if p.has(k): p[k] = parts.filter(func(q): return q.type == p.type).map(func(q): return q.get(k, 0)).max()
	return out

## The editor closed: is the world what the exit says?
func left(before: Dictionary, cancelled: bool) -> void:
	await until(func(): return sui.hatch == null or not is_instance_valid(sui.hatch), 20000)
	await frames(3)
	rule("exit", not stage.paused and not island.editor_open, "after closing, the world still waits")
	var bal := balance()
	if int(stage.world.state().ancestry.count) != int(opened.count):
		evolved += 1
		var earned := int(stage.world.state().social.dna_total) - int(opened.total)      # the world may give DNA in the moments after closing
		rule("price", int(opened.balance) + earned - bal == int(before.cost), func(): return "evolving said %d DNA and took %d" % [before.cost, int(opened.balance) - bal])
	rule("price", bal >= 0, "DNA balance %d" % bal)
	if cancelled and not before.applied and int(stage.world.state().ancestry.count) == int(opened.count):
		rule("price", canon(island._genome) == opened.genome, "cancel changed the body in the world")
	elif not cancelled and (before.changes):
		var now: Dictionary = JSON.parse_string(canon(island._genome))
		if int(stage.world.state().ancestry.count) != int(opened.count) or canon(now) != opened.genome:
			rule("after", canon(now.parts) == canon(kind_levels(before.doc.parts)) and canon(now.nodes) == canon(before.doc.nodes) and canon(now.skin) == canon(before.doc.skin),
				func(): return "the accepted body is not the one in the world: %s | %s" % [canon(before.doc.parts), canon(now.parts)])
			await _live(now)

## The new body lives: stands, walks, turns, bites, and is the same after save and load.
func _live(doc: Dictionary) -> void:
	var host = island.hosts[0]
	var from: Vector3 = island.player_pos
	var t0: int = stage.cur.tick
	stage.timescale = 6.0
	for k in 3:
		var to_ := from + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 5.0
		stage.world.command("go %.2f %.2f" % [to_.x, to_.z])
		await frames(12)
	if stage.has_method("queue_order"):
		stage.queue_order({"verb": 1})
	await frames(10)
	stage.timescale = 1.0
	rule("after", stage.cur.tick > t0, "the world does not run after the editor")
	var p: Vector3 = host.position
	rule("after", p.is_finite() and host.scale.is_finite(), "the body in the world is at %s" % p)
	if not doc.is_empty():
		var text := JSON.stringify(island.scenario_ctx().genome)
		rule("after", Genome.parse(text, ed_parts()).ok, "the saved body does not load")

func ed_parts() -> Dictionary:
	return preload("res://studio/parts_db.gd").new().by_id

func ed_parts_db() -> RefCounted:
	return preload("res://studio/parts_db.gd").new()

func finite(v) -> bool:
	match typeof(v):
		TYPE_FLOAT: return is_finite(v)
		TYPE_ARRAY: return v.all(func(x): return finite(x))
		TYPE_DICTIONARY: return v.values().all(func(x): return finite(x))
	return true

func idle() -> bool:
	return ed._drag.is_empty() and not ed._wheel_open and not ed._slider_tx

## Parts as the view knows them; levels are not drawn, and the nest writes the planned ones in the document without a rebuild.
func drawn(parts: Array) -> String:
	return canon(parts.map(func(p): var q: Dictionary = p.duplicate(); q.erase("level"); q.erase("tier"); return q))

func check_step() -> void:
	for l in log.lines:
		rule("log", false, l)
	log.lines.clear()
	if broke != "" or not is_open():
		return
	var m = ed.model
	var doc: Dictionary = m.doc
	var res: Dictionary = m.validate()
	rule("valid", res.ok and finite(doc), func(): return "the document is not valid: %s" % res.error)
	rule("tx", ed._drag.is_empty() or held != 0, func(): return "nothing is held and the editor still drags (%s)" % ed._drag.get("kind"))
	if idle():
		rule("tx", m._depth == 0, "nothing in the hand and an edit is still open")
		rule("tx", ed.view._hidden_part < 0, "a part stays hidden")
		rule("tx", not ed._ghost.visible, "the ghost of a part stays on the screen")
		rule("tx", ed.view._active_node < 0, "a vertebra stays lit")
	rule("same", drawn(ed.view.genome.parts) == drawn(doc.parts) and canon(ed.view.genome.nodes) == canon(doc.nodes) and canon(ed.view.genome.skin) == canon(doc.skin), func(): return "the body on screen is not the document: %s | log %s" % [diff(canon(doc), canon(ed.view.genome)), log.lines.slice(-2)])
	rule("price", balance() >= 0, "negative DNA")
	if m.limited():                        # the shape is one the survey allows, read from the vertebrae by a second reader (A261)
		var line := JSON.stringify(island._line_genome)
		if line != line_text:
			line_text = line
			reader = Shape.new(JSON.parse_string(line), Model.new(ed_parts_db()))
		var s: Dictionary = reader.read(doc)
		rule("shape", not s.is_empty() and Shape.allowed(s), func(): return "a body beyond the limits: %s" % (canon(s) if not s.is_empty() else "it cannot be read"))
	# the world behind
	rule("world", stage.paused and int(stage.cur.tick) == int(opened.tick) and int(stage.world.state().tick) == int(opened.tick), "the world ran while editing")
	if ed.applied_genome.is_empty():
		rule("world", stage.world.hash() == opened.hash, "the world changed while editing")
	rule("world", not ui.paused and not ui.journal.open and not ui.stub.open and not ui.loadout_panel.visible_open and not ui.ring.visible,
		func(): return "opened behind the editor: %s" % str(["pause", "journal", "tree", "loadout", "ring"].filter(func(k): return {"pause": ui.paused, "journal": ui.journal.open, "tree": ui.stub.open, "loadout": ui.loadout_panel.visible_open, "ring": ui.ring.visible}[k])))
	rule("world", editors() == 1, func(): return "%d editors open" % editors())
	rule("world", stage._order_queue.is_empty() and sui._queue.is_empty() and (sui.pending if "pending" in sui else {}).is_empty(), "an order waits for the world behind")
	rule("world", String(ui.verb_bar.armed) == String(opened.armed), func(): return "a verb was armed behind the editor (%s)" % ui.verb_bar.armed)
	_camera_rule()
	_hud_rule()

func editors() -> int:
	var n := 0
	for c in island.get_children():
		if c is CanvasLayer and not c.is_queued_for_deletion():
			for k in c.get_children():
				if "nest_world" in k and k.nest_world != null:
					n += 1
	return n

func _camera_rule() -> void:
	if not idle() or ed.model.mode == "test":
		return
	var box: AABB = ed.creature_bounds()
	var cam: Vector3 = ed.camera.position
	rule("camera", cam.is_finite() and box.position.is_finite() and box.size.is_finite() and box.size.length() < 80.0, func(): return "camera %s, body box %s" % [cam, box])
	rule("camera", ed.view.hit_body(cam, Vector3.UP).is_empty() or ed.view.hit_body(cam, Vector3.DOWN).is_empty(), "the camera is inside the body")

func _hud_rule() -> void:
	var screen := root.get_visible_rect().grow(.5)
	for b in [ed.done_button, ed.cancel_button, ed.top_bar]:
		var r: Rect2 = b.get_global_rect()
		rule("hud", screen.encloses(r), func(): return "%s at %s is outside the window %s" % [b.name, r, screen])
	for b in [ed.done_button, ed.cancel_button]:
		for p in [ed.right_card, ed.stats_tile, ed.palette_card]:
			if p != null and p.is_visible_in_tree() and p.modulate.a > .1:
				rule("hud", not p.get_global_rect().grow(-1).intersects(b.get_global_rect()), func(): return "%s covers %s at %s" % [p.name, b.name, screen.size])

## The slow rules: undo to the end and back, the core's opinion, and a fresh body from the same text.
func calm() -> bool:
	var v: Node3D = ed.view
	return v._pose_t < 0.0 and absf(v._yaw) < .001 and v._pulses.is_empty() and v._look_wait < 0.0 and v._look_hold <= 0.0

func check_deep() -> void:
	if not is_open() or broke != "" or not idle():
		return
	deep_n += 1
	if ed.confirm_open():
		await tap(KEY_ESCAPE)
		await frames(3)
		if not is_open():
			return
	# A turned head or a flexing part moves the box of the whole body: wait until it is still (LOOK_HOLD is 2.6 s), then compare.
	for k in 300:
		if calm() or not is_open():
			break
		await frames(1)
	if not is_open():
		return
	var m = ed.model
	_core_rule(m.doc)
	_fresh_rule(m.doc)
	var now: String = m.snapshot()
	var n := 0
	var full: bool = m._hist.size() < 100
	while m.can_undo() and n < 120:
		m.undo()
		n += 1
	if full:
		rule("undo", m.snapshot() == open_text, func(): return "all the way back is not the body the editor opened with (%s)" % diff(open_text, m.snapshot()))
	var fut: int = m._fut.size()
	for k in n:
		m.redo()
	rule("undo", m.snapshot() == now, func(): return "undo and redo are not the same body: %s" % diff(now, m.snapshot()))
	rule("undo", m._fut.size() == fut - n, "redo lost steps")
	await frames(1)

func diff(a: String, b: String) -> String:
	var x: Dictionary = JSON.parse_string(a)
	var y: Dictionary = JSON.parse_string(b)
	var o := ""
	for k in x:
		if canon(x[k]) != canon(y.get(k)):
			o += "%s: %s -> %s; " % [k, canon(x[k]).left(400), canon(y.get(k)).left(400)]
	return o

func _core_rule(doc: Dictionary) -> void:
	var w := CporeWorld.new()
	if w.set_field(game.terrain) != 0 or w.restore(opened.snap) != 0:
		return
	w.set_edit_anywhere(stage.edit_anywhere)
	var d: Dictionary = doc.duplicate(true)
	d.schema = "cpore.creature/5"
	for p in d.parts:
		var want: Dictionary = ed._nest_target(p.type)
		p["level"] = want.level
		p["tier"] = 0
	var cost: int = ed.nest_pending_cost()
	var bal := int(w.state().social.dna_balance)
	var known: bool = d.parts.all(func(p): return not ed._nest_row(p.type).is_empty())
	var rc: int = w.nest_apply(JSON.stringify(d))
	if not ed.applied_genome.is_empty():
		return
	rule("valid", rc != -1, func(): return "the core refuses the text of this body (%d bytes, name '%s', %d parts)" % [JSON.stringify(d).length(), str(d.name).left(20), d.parts.size()])
	if rc == 0:
		rule("price", cost == 0, func(): return "the editor asks %d DNA for a free change" % cost)
	w.restore(opened.snap)
	w.set_edit_anywhere(stage.edit_anywhere)
	rc = w.nest_edit(JSON.stringify(d))
	if rc == 0:
		var took := bal - int(w.state().social.dna_balance)
		rule("price", took == cost, func(): return "the editor says %d DNA, the core takes %d" % [cost, took])
	elif rc == -24 and ed._nest_growth_gap() == 0:
		rule("price", cost > bal, func(): return "the core says too little DNA, the editor says %d of %d" % [cost, bal])
	elif known and rc != -24:
		rule("valid", false, func(): return "the core refuses to evolve into this body: %d" % rc)

func _fresh_rule(doc: Dictionary) -> void:
	var f: Node3D = CreatureScript.new()
	ed.viewport.add_child(f)
	f.visible = false
	var res: Dictionary = f.load_genome(JSON.parse_string(JSON.stringify(doc)))
	if not rule("same", res.get("ok", false), "a fresh body refuses the text"):
		f.queue_free()
		return
	var v: Node3D = ed.view.creature
	rule("same", f.parts.size() == v.parts.size() and f.legs.size() == v.legs.size(), "another number of parts in a fresh body")
	if broke == "":
		for i in f.parts.size():
			var x = f.parts[i]
			var y = v.parts[i]
			var same: bool = x.index == y.index and x.side == y.side and (x.node.transform.origin - y.node.transform.origin).length() < .002
			rule("same", same, func(): return "part %d (%s) sits elsewhere in a fresh body" % [x.index, x.type])
			rule("valid", y.node.transform.is_finite() and absf(y.node.global_transform.basis.determinant()) > 1e-12, func(): return "part %d (%s) has no size" % [x.index, x.type])
		var bx: AABB = f.rest_aabb()
		var by: AABB = v.rest_aabb()
		if calm(): rule("same", (bx.position - by.position).length() < .02 and (bx.size - by.size).length() < .02, func(): return "a fresh body has other bounds: %s / %s, by part %s" % [bx, by, _wider(f, v)])
		_pairs_rule(doc, v)
	f.queue_free()

## Which parts are drawn otherwise in a fresh body.
func _wider(f: Node3D, v: Node3D) -> Array:
	var bad := []
	for i in f.parts.size():
		var sz := []
		for e in [f.parts[i], v.parts[i]]:
			var box := AABB()
			for mi in e.node.find_children("*", "MeshInstance3D", true, false):
				box = box.merge((e.node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb())
			sz.append(box.size)
		if (sz[0] - sz[1]).length() > .02: bad.append([f.parts[i].type, sz])
	var a: Array = f.mesh_instances()
	var b: Array = v.mesh_instances()
	if a.size() != b.size(): bad.append("%d meshes / %d" % [a.size(), b.size()])
	else:
		for i in a.size():
			var x: AABB = (f.global_transform.affine_inverse() * a[i].global_transform) * a[i].get_aabb()
			var y: AABB = (v.global_transform.affine_inverse() * b[i].global_transform) * b[i].get_aabb()
			if (x.position - y.position).length() + (x.size - y.size).length() > .01: bad.append([str(f.get_path_to(a[i])), str(v.get_path_to(b[i])), x, y])
	return bad

func _pairs_rule(doc: Dictionary, v: Node3D) -> void:
	var sides := {}
	for e in v.parts:
		sides[e.index] = sides.get(e.index, []) + [e]
	for l in v.legs:
		sides[l.part_index] = sides.get(l.part_index, []) + [l]
	for i in doc.parts.size():
		var p: Dictionary = doc.parts[i]
		if not rule("pairs", sides.has(i), func(): return "part %d (%s, t %.3f ang %.3f) is in the document and not on the body" % [i, p.type, p.t, p.ang]):
			return
		var middle: bool = absf(sin(float(p.ang))) < .14 and not ed.parts_db.is_lateral(p.type)
		var n: int = sides[i].size()
		var want := 1 if middle or int(p.get("single", 0)) != 0 else 2
		rule("pairs", n == want, func(): return "part %d (%s, ang %.3f) has %d copies, not %d" % [i, p.type, p.ang, n, want])
		if n == 2 and not sides[i][0] is Dictionary:
			var a: Vector3 = sides[i][0].rest_foot
			var b: Vector3 = sides[i][1].rest_foot
			rule("pairs", (a - Vector3(-b.x, b.y, b.z)).length() < .01, func(): return "legs of part %d are not mirrored: %s %s" % [i, a, b])
		elif n == 2:
			var a: Vector3 = v.global_transform.affine_inverse() * sides[i][0].node.global_position
			var b: Vector3 = v.global_transform.affine_inverse() * sides[i][1].node.global_position
			if absf(ed.view._yaw) < .001 and ed.view._pose_t < 0.0:
				rule("pairs", (a - Vector3(-b.x, b.y, b.z)).length() < .01, func(): return "part %d (%s) is not mirrored: %s %s" % [i, p.type, a, b])
			var where := Vector2(float(p.t), float(p.ang))
			if p.type == "oreja": where = v._ear_place(v.genome.parts, i)      # ears move on purpose to where the skull has room (creature.gd)
			var at: Vector3 = v.body_root.transform * (v.anchor(where.x, where.y).p as Vector3)
			rule("seat", minf(a.distance_to(at), b.distance_to(at)) < .25 + .8 * float(p.get("size", 1.0)), func(): return "part %d (%s) is %.2f m from its place on the skin" % [i, p.type, minf(a.distance_to(at), b.distance_to(at))])

# ------------------------------------------------------------------ one run
func begin(start: Dictionary) -> bool:
	for b in 3:
		if held & (1 << b):
			button(b + 1, false)
	root.size = Vector2i(1280, 720)
	if is_open():
		ed._on_exit()
		await frames(3)
	ui.set_paused(false)
	if ui.journal.open:
		await tap(KEY_ESCAPE)
	var err: String = island.load_scenario({"dict": base.json.duplicate(true), "state": base.state, "recipe": ""})
	if err != "":
		broke = "load: " + err
		return false
	stage.debug_now({"op": 6, "a": 2})             # the wild stands still: no raid between two openings
	var give := int(start.dna)
	var step := 24                                 # the core gives at most 1000 per step and each step once (stage_dig.c): 3000 in one go was refused in silence
	while give > 0:
		if stage.world.quest_award(step, mini(give, 1000)) != 0:
			broke = "load: the DNA was refused"
			return false
		give -= 1000
		step += 1
	var n: int = stage.cur.parts.discovered.size()
	for i in ([] if int(start.parts) == 0 else (range(0, 49, 5) if int(start.parts) == 1 else range(0, 49))):
		if stage.world.state().parts.discovered.all(func(r): return int(r.index) != i):
			stage.debug_now({"op": 8, "id": 0, "a": i, "v": 0.0 if int(start.parts) == 3 else 1.0})      # found and still to be paid, as in play; 3: all paid (a dev build's creature)
	stage.cur = stage.world.state()
	stage.prev = stage.cur
	stage.paused = false
	await frames(4)
	log.lines.clear()
	return true

func open_editor() -> bool:
	if ui.paused:
		return rule("exit", false, "the pause menu is open after leaving the editor")
	for k in 40:
		if bool(stage.cur.parts.get("can_edit", false)) and not stage.paused:
			break
		await frames(3)
	await frames(3)
	var before := {"balance": balance()}
	await tap(KEY_E)
	await frames(4)
	if not rule("exit", is_open(), func(): return "E at the nest does not open the editor (can_edit %s, paused %s)" % [stage.cur.parts.get("can_edit"), stage.paused]):
		return false
	opens += 1
	opened = {"tick": int(stage.cur.tick), "hash": stage.world.hash(), "balance": before.balance, "genome": canon(island._genome), "count": int(stage.world.state().ancestry.count), "total": int(stage.world.state().social.dna_total), "snap": stage.world.snapshot(), "armed": ui.verb_bar.armed}
	open_text = ed.model.snapshot()
	rule("undo", not ed.model.can_undo(), "there is something to undo in an editor just opened")
	await frames(6)
	return true

## Plays a list of steps; returns the index of the step that broke a rule, or -1.
func play(start: Dictionary, steps: Array, deep_every := 12) -> int:
	broke = ""
	if not await begin(start) or not await open_editor():
		return 0
	for i in steps.size():
		if not is_open():
			if not await open_editor():
				return i
		if verbose:
			print("   ", i, " ", steps[i])
		await do(steps[i])
		await frames(1)
		done_steps += 1
		check_step()
		if broke == "" and (i % deep_every == deep_every - 1 or i == steps.size() - 1):
			await check_deep()
			check_step()
		if broke != "":
			return i
	if is_open():
		var n := 0
		while is_open() and n < 5:
			await tap(KEY_ESCAPE)
			await frames(3)
			n += 1
		rule("exit", not is_open() and n <= 4, "Esc does not leave the editor (%d presses)" % n)
		check_step()
	return steps.size() - 1 if broke != "" else -1

func family(s: String) -> String:
	var r := RegEx.create_from_string("[0-9.\\-]+")
	return r.sub(s.left(70), "#", true)

func shrink(start: Dictionary, steps: Array) -> Array:
	var want := family(broke)
	var what := broke
	var best := steps
	var tries := 0
	var size := maxi(1, best.size() / 2)
	while tries < REPLAYS:
		var cut := false
		var i := 0
		while i < best.size() and tries < REPLAYS:
			var cand: Array = best.slice(0, i) + best.slice(i + size)
			tries += 1
			var at: int = await play(start, cand, 1 if want.begins_with("undo") or want.begins_with("same") or want.begins_with("pairs") else 12)
			if at >= 0 and family(broke) == want:
				best = cand.slice(0, at + 1)
				what = broke
				cut = true
			else:
				i += size
		if size == 1 and not cut:
			break
		size = maxi(1, size / 2)
	broke = what
	return best

func _run() -> void:
	t_boot = Time.get_ticks_msec()
	var seeds := [1]
	var per := 300
	var do_shrink := true
	var replay := ""
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("seeds="):
			seeds = range(int(v.get_slice("-", 0)), int(v.get_slice("-", v.get_slice_count("-") - 1)) + 1)
		elif arg.begins_with("steps="): per = int(v)
		elif arg.begins_with("out="): out = v
		elif arg.begins_with("replay="): replay = v
		elif arg.begins_with("only="): only = Array(v.split(","))
		elif arg == "noshrink": do_shrink = false
		elif arg == "verbose": verbose = true
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	if not await boot():
		printerr("FAIL: the valley did not open")
		quit(1)
		return
	print("valley open after %.1f s" % ((Time.get_ticks_msec() - t_boot) / 1000.0))
	var bad := 0
	if replay != "":
		var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(replay))
		verbose = true
		var at := await play(r.start, r.steps, 1)
		print("replay: ", "no break" if at < 0 else "step %d, %s" % [at, broke])
		quit(1 if at >= 0 else 0)
		return
	for sd in seeds:
		var t := Time.get_ticks_msec()
		var start := start_of(sd)
		var steps := make_steps(sd, per)
		var at := await play(start, steps)
		if at < 0:
			print("  ok seed %d: %d steps, %.1f s (so far %d openings, %d evolutions, %d deep checks)" % [sd, per, (Time.get_ticks_msec() - t) / 1000.0, opens, evolved, deep_n])
			continue
		bad += 1
		var short: Array = steps.slice(0, at + 1)
		printerr("FAIL seed %d step %d %s: %s" % [sd, at, str(steps[at]) if at < steps.size() else "", broke])
		if do_shrink:
			short = await shrink(start, short)
			print("  shrunk to %d: %s" % [short.size(), JSON.stringify(short)])
		if out != "":
			var f := FileAccess.open("%s/seed-%d.json" % [out, sd], FileAccess.WRITE)
			f.store_string(JSON.stringify({"start": start, "steps": short, "broke": broke, "seed": sd}))
	var secs := (Time.get_ticks_msec() - t_boot) / 1000.0
	print("editor fuzz: %d seeds, %d steps, %d openings, %d evolutions, %d deep checks, %.0f s, %d seeds broke" % [seeds.size(), done_steps, opens, evolved, deep_n, secs, bad])
	print("  steps ", JSON.stringify(counts))
	print("  rules ", JSON.stringify(checked))
	OS.remove_logger(log)
	quit(1 if bad else 0)

func boot() -> bool:
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": 1, "first_loop": true, "wild": true, "herds": true, "quality": "low", "language": "es", "onboarding": 0x1ff, "grass": 0}, true)
	RenderingServer.render_loop_enabled = DisplayServer.get_name() != "headless"
	change_scene_to_file("res://game/main.tscn")
	if not await until(func(): return current_scene != null and current_scene.get("play_button") != null, 60000):
		return false
	current_scene.play_button.pressed.emit()
	if not await until(func(): return current_scene != null and current_scene.get("stage_ui") != null and current_scene.stage_ui != null and not current_scene._building, 400000):
		return false
	island = current_scene
	await until(func(): return not island.hosts[0].has_meta(&"hatch_hold"), 120000)
	sui = island.stage_ui
	ui = sui.ui
	stage = game.stage
	stage.paused = false
	await frames(10)
	base = preload("res://devtools/scenario.gd").build(stage, island.scenario_ctx(), "save", "fuzz", "", false)
	return true
