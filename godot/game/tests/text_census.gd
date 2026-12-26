extends RefCounted
## Every string on screen right now, for the word counts of docs/briefs/text-audit.md: what the ui draws (Style.census) and the text of every visible Label, Button and
## LineEdit. A word has two letters or more and is not the name of a key; "K", "1" and "Alt" are counted apart as keys, numbers are not counted.
const Style := preload("res://ui/style.gd")
const KEYS := ["alt", "esc", "tab", "enter", "space", "espacio", "shift", "ctrl", "del"]

static func words(s: String) -> int:
	var n := 0
	for w in s.replace("\n", " ").replace("·", " ").replace("/", " ").split(" ", false):
		var bare := ""
		for ch in w:
			if ch.to_upper() != ch.to_lower():
				bare += ch
		n += int(bare.length() > 1 and not bare.to_lower() in KEYS)
	return n

static func _alpha(n: Node) -> float:
	var a := 1.0
	if n is CanvasItem:
		a = (n as CanvasItem).self_modulate.a
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a

static func _source(n: Node) -> String:
	while n != null:
		var s: Script = n.get_script()
		if s != null:
			return s.resource_path.get_file()
		n = n.get_parent()
	return "?"

static func _under(n: Node, skip: Array) -> bool:
	for s in skip:
		if s != null and (n == s or s.is_ancestor_of(n)):
			return true
	return false

## [{text, from, words}] of everything readable now. Takes two frames.
static func take(tree: SceneTree, skip: Array = []) -> Array:
	var all := tree.root.find_children("*", "CanvasItem", true, false)
	Style.census = []
	for c: CanvasItem in all:
		if c.is_visible_in_tree():
			c.queue_redraw()
	await tree.process_frame
	await tree.process_frame
	var raw: Array = Style.census
	Style.census = null
	var out: Array = []
	var seen := {}
	var screen := Rect2(Vector2.ZERO, tree.root.get_visible_rect().size)
	for r in raw:
		if not is_instance_valid(r[0]) or _under(r[0], skip) or _alpha(r[0]) * float(r[3]) < 0.08 or not screen.has_point(r[1]):
			continue
		var key := "%d|%s|%d" % [r[0].get_instance_id(), r[2], int(r[1].y / 6.0)]
		if not seen.has(key):           # two frames, one string
			seen[key] = true
			out.append({"text": r[2], "from": _source(r[0]), "words": words(r[2])})
	for c in all:
		if not is_instance_valid(c) or not (c is Label or c is Button or c is LineEdit or c is RichTextLabel) or not c.is_visible_in_tree() or _under(c, skip):
			continue
		var s := String(c.text)
		if s.strip_edges() == "" or _alpha(c) < 0.08 or not screen.intersects(c.get_global_rect()):
			continue
		out.append({"text": s, "from": _source(c), "words": words(s)})
	var cam := tree.root.get_viewport().get_camera_3d()
	for l: Label3D in tree.root.find_children("*", "Label3D", true, false):
		if cam == null or not l.is_visible_in_tree() or cam.is_position_behind(l.global_position) or not screen.has_point(cam.unproject_position(l.global_position)):
			continue
		var px := float(l.font_size) * l.pixel_size * screen.size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * cam.global_position.distance_to(l.global_position))
		if px >= 7.0:                       # smaller cannot be read
			out.append({"text": l.text, "from": _source(l), "words": words(l.text)})
	return out

static func total(list: Array) -> Vector2i:
	var n := Vector2i.ZERO
	for r in list:
		n += Vector2i(int(r.words), int(int(r.words) > 0))
	return n
