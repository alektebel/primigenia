extends Control
## The way into the editor at the nest (docs/briefs/verb-target.md, part 3): the E key and the DNA glyph, no words (A256). Shown while the player is inside the
## nest radius and not fighting; a copper dot says there are parts found since the last edit. Under the pointer it says "Edit creature" and names them. Fades 180 ms ease-out, no
## scale animation. E (or a click on the text) opens the nest editor through the stage.

const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")
const Strings := preload("res://ui/strings.gd")
const Glyphs := preload("res://ui/glyphs.gd")

signal pressed

var want := false                    # at the nest and free to edit
var new_parts: Array = []            # display names found since the last edit
var hover := false
var _a := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func shown() -> bool:
	return _a > 0.5

## Bottom left, above the health and stamina lines: clear of the player's own ring and of the verb bar column.
func centre() -> Vector2:
	return Vector2(Style.u(34.0) + Style.u(28.0), size.y - Style.u(104.0))

func hit(p: Vector2) -> bool:
	var c := centre()
	return _a > 0.5 and absf(p.x - c.x) < Style.u(44.0) and absf(p.y - c.y) < Style.u(24.0)

func handle_input(e: InputEvent) -> bool:
	if e is InputEventMouseMotion and hit(e.position) != hover:
		hover = not hover
		queue_redraw()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and hit(e.position):
		pressed.emit()
		return true
	return false

func line() -> String:
	return Strings.t("nest_edit") if new_parts.is_empty() else extra()

func extra() -> String:
	return "" if new_parts.is_empty() else Strings.t("nest_new_parts", [", ".join(new_parts)])

func _process(dt: float) -> void:
	var a := Style.approach(_a, 1.0 if want else 0.0, dt, 0.18)
	if a != _a:
		_a = a
		queue_redraw()
	visible = _a > 0.01

func _draw() -> void:
	if _a <= 0.01:
		return
	var k := Style.ease_out(_a)
	var f := Style.font_sans(true)
	var c := centre()
	var cap := Rect2(c + Vector2(-Style.u(28.0), -Style.u(15.0)), Vector2(Style.u(28.0), Style.u(28.0)))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.BONE, 0.92 * k)
	box.set_corner_radius_all(int(Style.u(5.0)))
	draw_style_box(box, cap)
	Style.put(self, f, Vector2(cap.position.x, c.y + Style.u(5.0)), "E", HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, int(Style.u(18.0)), Color(Palette.INK, k))
	Glyphs.draw(self, "dna", c + Vector2(Style.u(20.0), -Style.u(1.0)), 26.0, Color(Palette.COPPER if not new_parts.is_empty() else Palette.BONE, k))
	if not new_parts.is_empty():
		draw_circle(c + Vector2(Style.u(33.0), -Style.u(12.0)), Style.u(4.5), Color(Palette.COPPER, k))
	if hover:
		Style.text(self, f, c + Vector2(Style.u(46.0), Style.u(5.0)), line(), Style.u(16.0), Color(Palette.BONE, k))
