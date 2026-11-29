extends Control
## The creature info card (AT-3 part 1, DESIGN A202/A204): top-left, in the journal's paper and ink, where the Tasks card sits.
## It replaces the Tasks card while a creature is targeted (GameUI hides that card), so it never reaches the pack column on
## the right. Unlearned facts read "?". It fades in and out in 150 ms (ease-out) and never grows from scale 0; a change of
## target while it is open swaps the text at once (no animation on keyboard target changes). It never takes the mouse.

const Style := preload("res://ui/style.gd")
const Palette := preload("res://ui/palette.gd")
const Strings := preload("res://ui/strings.gd")
const Facts := preload("res://ui/known_facts.gd")

const PAPER := Color("#E9DFC6")
const PAPER_EDGE := Color("#B9A982")
const INK_T := Color("#2A2820")
const INK_SOFT := Color("#5A5444")
const INK_FAINT := Color("#8D8670")
const COPPER_D := Color("#9A5222")
const LICHEN_D := Color("#2D7555")
const WIDTH := 300.0
const MARGIN := 24.0
const FADE := 0.15

var model: Dictionary = {}
var hide_now := false
var _alpha := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

## True while a creature is targeted and nothing covers the card (GameUI hides the Tasks card then).
func active() -> bool:
	return not model.is_empty() and not hide_now

## `info` is the stage's target info (stage_ui.info_for); `facts` the known-facts store.
func set_info(info: Dictionary, facts) -> void:
	model = build(info, facts)
	queue_redraw()

func clear() -> void:
	model = {}
	queue_redraw()

## The text of the card for a target (pure: the test and the evidence read it). Kinds of friendship: "none", "trust",
## "bonded", "pack"; `trust` is 0..1.
static func build(info: Dictionary, facts) -> Dictionary:
	if info.is_empty() or int(info.get("carcass_meat", -1)) >= 0:
		return {}
	var sp := int(info.get("species_id", -1))
	var friend_kind := "trust"
	var pack := bool(info.get("family", false))
	var bonded := bool(info.get("bonded", false))
	if pack:
		friend_kind = "pack"
	elif bonded:
		friend_kind = "bonded"
	var all := pack or bonded                 # a packmate or a bonded creature is known through and through
	var seen: bool = all or facts.has(sp, Facts.SEEN)
	var diet_known: bool = all or facts.has(sp, Facts.DIET)
	var temper_known: bool = all or facts.has(sp, Facts.TEMPER)
	var weak_known: bool = all or facts.has(sp, Facts.WEAK)
	var weak_hint := String(info.get("weak_hint", ""))        # a text-table key ("weak_*"), or plain text
	if Strings.TABLE.has(weak_hint):
		weak_hint = Strings.t(weak_hint)
	var diet := int(info.get("diet", -1))
	var temper := int(info.get("temperament", -1))
	return {
		"name": String(info.get("species", "")) if seen else Strings.t("ic_unknown"),
		"name_known": seen,
		"old_one": bool(info.get("old_one", false)) and seen,
		"diet": Strings.t("ic_diet_%d" % diet) if diet_known and diet >= 0 and diet <= 3 else "?",
		"temper": Strings.t("j_temper_%d" % temper) if temper_known and temper >= 0 and temper <= 2 else "?",
		"friend_kind": friend_kind,
		"trust": clampf(float(info.get("trust", 0)) / 100.0, 0.0, 1.0),
		"friend": Strings.t("ic_bonded") if friend_kind == "bonded" else (Strings.t("ic_pack") if friend_kind == "pack" else ""),
		"weak": (weak_hint if weak_hint != "" else Strings.t("ic_weak_known")) if weak_known else "?",
		"understood": all or (seen and diet_known and temper_known and weak_known),
	}

func _process(dt: float) -> void:
	var target := 1.0 if active() else 0.0
	var a := Style.approach(_alpha, target, dt, FADE)
	if a != _alpha:
		_alpha = a
		queue_redraw()
	visible = _alpha > 0.01

func card_rect() -> Rect2:
	return Rect2(Vector2(Style.u(MARGIN), Style.u(MARGIN)), Vector2(Style.u(WIDTH), Style.u(_rows_h())))

func _rows_h() -> float:
	return 156.0 + (22.0 if bool(model.get("understood", false)) else 0.0)

func _draw() -> void:
	if model.is_empty() or _alpha <= 0.01:
		return
	var r := card_rect()
	var a := Style.ease_out(_alpha)
	var fi := Style.font_italic()
	var fs := Style.font_sans()
	var fm := Style.font_sans(true)
	draw_rect(Rect2(r.position + Vector2(0, Style.u(3.0)), r.size + Vector2(Style.u(2.0), 0)), Color(Palette.INK, 0.28 * a))
	draw_rect(r, Color(PAPER, 0.93 * a))
	draw_rect(r, Color(PAPER_EDGE, a), false, 1.5)
	draw_line(r.position + Vector2(Style.u(14.0), Style.u(3.0)), r.position + Vector2(Style.u(14.0), r.size.y - Style.u(3.0)), Color(COPPER_D, 0.3 * a), 1.0)
	var x := r.position.x + Style.u(24.0)
	var xv := x + Style.u(96.0)
	var y := r.position.y + Style.u(32.0)
	var known := bool(model.get("name_known", false))
	draw_string(fi, Vector2(x, y), String(model.name), HORIZONTAL_ALIGNMENT_LEFT, int(Style.u(WIDTH - 130.0 if model.old_one else WIDTH - 44.0)), int(Style.u(24.0)), Color(INK_T if known else INK_FAINT, a))
	if bool(model.old_one):
		var t := Strings.t("ic_old_one")
		var tw := Style.text_width(fm, t, Style.u(13.0))
		var br := Rect2(Vector2(r.end.x - Style.u(16.0) - tw - Style.u(14.0), y - Style.u(17.0)), Vector2(tw + Style.u(14.0), Style.u(22.0)))
		draw_rect(br, Color(COPPER_D, 0.16 * a))
		draw_rect(br, Color(COPPER_D, a), false, 1.2)
		draw_string(fm, br.position + Vector2(Style.u(7.0), Style.u(16.0)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(13.0)), Color(COPPER_D, a))
	y += Style.u(10.0)
	draw_line(Vector2(x, y), Vector2(r.end.x - Style.u(16.0), y), Color(INK_FAINT, 0.6 * a), 1.0)
	y = _row(fm, fs, x, xv, y, "ic_diet", String(model.diet), a)
	y = _row(fm, fs, x, xv, y, "ic_temper", String(model.temper), a)
	# friendship: a trust ring, or the word
	y += Style.u(25.0)
	draw_string(fm, Vector2(x, y), Strings.t("ic_friend"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(14.0)), Color(COPPER_D, a))
	var kind := String(model.friend_kind)
	var c := Vector2(xv + Style.u(8.0), y - Style.u(5.0))
	if kind == "trust":
		draw_arc(c, Style.u(7.0), 0.0, TAU, 24, Color(INK_FAINT, 0.7 * a), 1.6, true)
		if float(model.trust) > 0.01:
			draw_arc(c, Style.u(7.0), -PI * 0.5, -PI * 0.5 + TAU * float(model.trust), 24, Color(LICHEN_D, a), 3.0, true)
		draw_string(fs, Vector2(xv + Style.u(24.0), y), "%d%%" % int(round(float(model.trust) * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(16.0)), Color(INK_T, a))
	else:
		draw_circle(c, Style.u(6.0), Color(LICHEN_D, a))
		draw_string(fs, Vector2(xv + Style.u(24.0), y), String(model.friend), HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(16.0)), Color(INK_T, a))
	y = _row(fm, fs, x, xv, y, "ic_weak", String(model.weak), a)
	if bool(model.understood):
		y += Style.u(24.0)
		draw_string(fm, Vector2(x, y), "✓ " + Strings.t("ic_understood"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(15.0)), Color(LICHEN_D, a))

func _row(fm: Font, fs: Font, x: float, xv: float, y: float, key: String, value: String, a: float) -> float:
	y += Style.u(25.0)
	draw_string(fm, Vector2(x, y), Strings.t(key), HORIZONTAL_ALIGNMENT_LEFT, -1, int(Style.u(14.0)), Color(COPPER_D, a))
	draw_string(fs, Vector2(xv, y), value, HORIZONTAL_ALIGNMENT_LEFT, int(Style.u(WIDTH - 130.0)), int(Style.u(16.0)), Color(INK_FAINT if value == "?" else INK_T, a))
	return y
