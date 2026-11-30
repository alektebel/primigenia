extends Control
## CR-1 off-lock tells (docs/plans/combat-roles.md 1.5): every foe that winds up on the player while it is not the locked one shows a red ring on its
## body and, off screen, a red chevron on the screen edge pointing at it. The rule: an attack aimed at you shows on at least two of three channels
## (body on screen, edge chevron, sound); the sound is the foe's own wind-up cue. Pure presentation; C owns who aims at whom (combat.fighters[].aim).
## Motion: none animated; the mark appears and goes with the wind-up (no animation on a state that follows the sim).

const RED := Color(0.95, 0.22, 0.18, 0.92)
const EDGE_PAD := 34.0
const RING_PX := 26.0

var camera: Camera3D
var marks: Array = []        ## [{world: Vector3 (the foe's chest), id: int}] set every tick by the stage UI

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

## The foes (not the locked one) whose wind-up is aimed at the player; returns the number shown.
func set_marks(list: Array) -> int:
	marks = list
	visible = not list.is_empty()
	queue_redraw()
	return list.size()

## Screen placement of one mark: {pos: Vector2, on_screen: bool, angle: float}. A pure function so the test can call it without a camera.
static func place(screen_pos: Vector2, behind: bool, size: Vector2) -> Dictionary:
	var c := size * 0.5
	var p := screen_pos
	if behind:
		p = c * 2.0 - screen_pos          # a point behind the camera projects mirrored: flip it to the right edge side
	var inside := not behind and p.x >= 0.0 and p.x <= size.x and p.y >= 0.0 and p.y <= size.y
	if inside:
		return {"pos": p, "on_screen": true, "angle": 0.0}
	var d := p - c
	if d.length() < 1.0:
		d = Vector2(0, 1)
	var k := minf((size.x * 0.5 - EDGE_PAD) / maxf(absf(d.x), 1e-3), (size.y * 0.5 - EDGE_PAD) / maxf(absf(d.y), 1e-3))
	return {"pos": c + d * k, "on_screen": false, "angle": d.angle()}

func _draw() -> void:
	if camera == null:
		return
	for m in marks:
		var w: Vector3 = m.world
		var behind := camera.is_position_behind(w)
		var pl := place(camera.unproject_position(w), behind, size)
		if bool(pl.on_screen):
			draw_arc(pl.pos, RING_PX, 0.0, TAU, 40, RED, 3.0, true)
		else:
			var a: float = pl.angle
			var tip: Vector2 = pl.pos + Vector2.from_angle(a) * 14.0
			var l: Vector2 = pl.pos + Vector2.from_angle(a + 2.5) * 16.0
			var r: Vector2 = pl.pos + Vector2.from_angle(a - 2.5) * 16.0
			draw_colored_polygon(PackedVector2Array([tip, l, pl.pos, r]), RED)
