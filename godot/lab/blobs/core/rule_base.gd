extends RefCounted
## The base of every experience rule (rules/<id>.gd extends it). A rule is a small switchable piece of fight logic that an experience preset turns on
## (`"rules": ["run_up", "stamina"]`). Override only the hooks you need; every hook has a do-nothing default. The tunable `<id>.on` (1 / 0) turns
## the rule off live. The sim calls the hooks of the active rules (sim.rules_on()): in this order inside one tick: adjust_intent (per blob, after the
## style), can_start, adjust_move + on_start (a move starts), damage_k + on_hit (a hit), step (after the collisions).
##   counters() -> {name: number}   what the result card prints for this rule; they restart with the fight (reset).
##   hud_lines(sim) -> [String]     one or two lines in the experience panel: what the rule is doing right now.
##   draw(view, sim)                shapes on the ground (view._ring, _ribbon, _fill, _tri); body(sim, b) -> {scale, shake}; tag(sim, b) -> a word on the blob label.
##   blob_hud(h, sim, b, sp)        a bar or word near the blob's label (h = the HUD, sp = the label's screen point).

const Blob := preload("res://lab/blobs/core/blob.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")

var id := ""                   # set by the registry from the file name

func title() -> String:
	return id

func help() -> Array:
	return []

func reset(_sim) -> void:
	pass

func counters() -> Dictionary:
	return {}

func hud_lines(_sim) -> Array:
	return []

func adjust_intent(_sim, _b, _ctrl: Dictionary, _it: Dictionary) -> void:
	pass

## "" or why this blob cannot start `move_id` now.
func can_start(_sim, _b, _move_id: String) -> String:
	return ""

func adjust_move(_sim, _snap: Dictionary, _b) -> void:
	pass

func on_start(_sim, _b, _move_id: String, _snap: Dictionary) -> void:
	pass

## A multiplier of the damage of one hit (1.0 = none). May push a word into sim.hit_tags (shown on the damage number).
func damage_k(_sim, _att, _d, _m: Dictionary) -> float:
	return 1.0

func on_hit(_sim, _att, _d, _dmg: float, _m: Dictionary) -> void:
	pass

func step(_sim, _dt: float) -> void:
	pass

## Scenario rules (the scenarios brief): "won" / "lost" end the fight now, "hold" keeps the default win (all foes dead) from firing (more are coming), "" leaves the default.
func verdict(_sim) -> String:
	return ""

## The one-line goal of the scenario's rule for the HUD ("" none) and what the bots need to play it (see tests/exp_bots.gd).
func goal_line(_sim) -> String:
	return ""

## The foe the bots should click ("" for the nearest), a place the careful bot walks to (null none), and the danger shapes it must leave (a list of {kind, ...}, see rules/titan.gd).
func bot_pick(_sim, _p, _foes: Array, _kind: String):
	return null

## True for a foe the careful bot must go for at once, whatever else it does (a raider with an egg).
func bot_urgent(_sim, _foe) -> bool:
	return false

func bot_goal(_sim, _p, _kind: String):
	return null

func danger_dir(_sim, _p) -> Vector2:
	return Vector2.ZERO

## The foe a friend should fight now (null: the friend brain decides).
func friend_target(_sim, _b):
	return null

## A bonding attempt on blob `w` is about to start: "" lets it, any other text refuses it (said on screen). (angry titan: it cannot be greeted while angry)
func bond_refuse(_sim, _w) -> String:
	return ""

## A bonding attempt on `w` ended (`kind`: bonded gave_up scared hostile stopped; `out` is the outcome the log gets, the rule may add keys). true = the rule dealt with `w`, the default
## (walks off, turns hostile ...) is skipped. Called after the attempt is cleared and before a bond makes `w` a friend.
func bond_end(_sim, _w, _kind: String, _why: String, _out: Dictionary) -> bool:
	return false

## The player's left click this tick before the bonding style or the pointer sees it. true = the rule used it (the blob does not also walk there).
func click(_sim, _c: Dictionary, _dn) -> bool:
	return false

## A coach for the bond HUD: {} none, or {step, steps, title, line, sub} (shown instead of the style's own one-line explanation).
func coach(_sim) -> Dictionary:
	return {}

## True when the friends must not attack now (the friends brain keeps close and waits).
func friend_hold(_sim, _b) -> bool:
	return false

func draw(_view, _sim) -> void:
	pass

func body(_sim, _b) -> Dictionary:
	return {}

func tag(_sim, _b) -> String:
	return ""

func blob_hud(_h, _sim, _b, _sp: Vector2) -> void:
	pass

# ---- helpers ------------------------------------------------------------------------------------------------------

static func ours(b) -> bool:
	return b.team != "foe"

## The angle (0..PI) between where `d` faces and the direction from `d` to `p`: PI is straight behind it.
static func off_axis(d, p: Vector2) -> float:
	var to: Vector2 = p - d.pos
	return absf(Shapes.angle_diff(d.yaw, atan2(to.x, to.y)))

static func ring_arc(view, c: Vector2, r: float, frac: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	var n := maxi(2, int(40.0 * clampf(frac, 0.0, 1.0)))
	for i in n + 1:
		var a := TAU * clampf(frac, 0.0, 1.0) * float(i) / float(n)
		pts.append(c + Vector2(sin(a), cos(a)) * r)
	view._ribbon(pts, col, w, false)

static func line(view, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	view._ribbon(PackedVector2Array([a, b]), col, w, false, 0.02)
