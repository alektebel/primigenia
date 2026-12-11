extends RefCounted
# A232 / A231.2 pointer fight, the feel (pointer-5 / T5). Pure numbers and rules, no scene: what a hit is worth (hit-stop tier, trauma, class), the kill slow
# motion, the wedge a foe's wind-up draws, the opening ring, the defeat reason and the strength word. The scene pieces (island.gd, pointer_fx.gd,
# stage_ui.gd, chase_camera.gd) call these; game/tests/pointer_fight_test.gd checks them. Every number is a STARTING VALUE from the lab's
# data/tunables/impact.json (blob-lab LAB-4) unless a source is named; PF-2 is the tracker test that checks them by hand.

const TICK_S := 0.1                    # the C sim ticks at 10 Hz

# --- what a hit is worth ----------------------------------------------------------------------------------------------------
const STOP_LIGHT := 0.06               # s of visual hit-stop (action_layer.hit_pause; the core never waits)
const STOP_HEAVY := 0.11               # heavy bite, dash hit, opening hit
const STOP_KILL := 0.14
const HEAVY_FROM := 3                  # bite level that counts as heavy: the core's CB_PT_HEAVY_FROM (pointer-4)
const HEAVY_DMG := 18.0                # a hit this big is heavy too (lab impact.heavy_dmg; a full-charge bite is 22)
const TRAUMA_LIGHT := 0.2
const TRAUMA_HEAVY := 0.45
const TRAUMA_HURT := 0.35              # added when the player is the one hit
const FLASH_S := 0.08                  # the body-hit flash
const SQUASH_S := 0.18                 # the victim's squash eases back in this long (ease-out)
const SQUASH_K := 0.16                 # squash depth at heavy strength (light uses 0.6 of it)
const SLOWMO_SCALE := 0.35             # Engine.time_scale during the kill slow motion
const SLOWMO_S := 0.25                 # real seconds it lasts
const CLASS_LIGHT := "light"
const CLASS_HEAVY := "heavy"
const YELLOW := Color(1.0, 0.85, 0.28)   # a heavy hit's number
const OPEN_GOLD := Color(1.0, 0.80, 0.25)

## "heavy" for a dash hit (move -1), a hit on an open foe, a bite of level >= HEAVY_FROM or one of >= HEAVY_DMG damage; else "light".
static func hit_class(move: int, amount: float, level: int, opened: bool) -> String:
	if move == -1 or opened or level >= HEAVY_FROM or amount >= HEAVY_DMG:
		return CLASS_HEAVY
	return CLASS_LIGHT

## Seconds of hit-stop for a hit of class `cls`; the killing blow is longer than any.
static func hit_stop(cls: String, kill: bool) -> float:
	if kill:
		return STOP_KILL
	return STOP_HEAVY if cls == CLASS_HEAVY else STOP_LIGHT

## Trauma added by a hit: the player being hit adds TRAUMA_HURT whatever the class.
static func trauma_for(cls: String, to_player: bool) -> float:
	if to_player:
		return TRAUMA_HURT
	return TRAUMA_HEAVY if cls == CLASS_HEAVY else TRAUMA_LIGHT

## The kill slow motion: Engine.time_scale SLOWMO_SCALE for SLOWMO_S of REAL time, always put back (step() counts real seconds; restore() on scene exit and pause).
class SlowMo extends RefCounted:
	var left := 0.0
	func start() -> void:
		left = SLOWMO_S
		Engine.time_scale = SLOWMO_SCALE
	func active() -> bool:
		return left > 0.0
	## `real_dt`: seconds of wall time since the last call (the scaled frame delta divided by the time scale).
	func step(real_dt: float) -> void:
		if left <= 0.0:
			return
		left -= real_dt
		if left <= 0.0:
			restore()
	func restore() -> void:
		left = 0.0
		Engine.time_scale = 1.0

## Squash of a victim: scale on its body frame (z along the hit). `t` is the time left (SQUASH_S .. 0), `k` the strength 0..1. Ease-out, never from 0: it starts at the full squash.
static func squash_scale(t: float, k: float) -> Vector3:
	if t <= 0.0:
		return Vector3.ONE
	var e := (t / SQUASH_S)
	e = e * e
	var d := SQUASH_K * k * e
	return Vector3(1.0 + 0.5 * d, 1.0 + 0.5 * d, 1.0 - d)

# --- the wedge a wind-up draws -----------------------------------------------------------------------------------------------

## The move table row by id (CporeWorld.moves()), or {}.
static func move_row(moves: Array, id: int) -> Dictionary:
	return moves[id] if id >= 0 and id < moves.size() else {}

## The wedge of a foe fighter (a bridge fighters entry) that is in the wind-up of a move that hurts: {origin: Vector2, face: Vector2, reach, arc, progress 0..1, bright, inside}.
## `reach` is the move's reach plus `target_r` (the core measures the gap to the target's surface); the arc is the move's full angle (a full circle at >= 2 pi).
## `progress` fills over the wind-up; `bright` is the last tick of it (100 ms); `inside` is the bridge's in_wedge (the player stands in it). {} when the foe is not winding up.
static func wedge_of(f: Dictionary, moves: Array, target_r: float) -> Dictionary:
	if int(f.get("team", 0)) != 1 or not bool(f.get("alive", true)) or int(f.get("phase", 0)) != 1:
		return {}
	var m := move_row(moves, int(f.get("move", -1)))
	if m.is_empty() or float(m.get("damage", 0.0)) <= 0.0 or float(m.get("reach", 0.0)) <= 0.0:
		return {}
	var len_t := maxf(float(f.get("phase_length", 1)), 1.0)
	var tick := float(f.get("phase_tick", 0))
	var face := Vector2(float(f.get("fx", 0.0)), float(f.get("fz", 1.0)))
	return {"origin": Vector2(float(f.x), float(f.z)), "face": face.normalized() if face.length() > 1e-6 else Vector2(0, 1),
		"reach": float(m.reach) + target_r, "arc": float(m.arc), "progress": clampf((tick + 1.0) / len_t, 0.0, 1.0),
		"bright": tick >= len_t - 1.0, "inside": bool(f.get("in_wedge", false))}

## The outline of a wedge on the ground (x, z): the origin, then `n` + 1 points along the arc at `radius`; a full circle has no origin vertex. Facing (fx, fz) is the middle of the arc.
static func wedge_points(origin: Vector2, face: Vector2, radius: float, arc: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var full := arc >= TAU - 0.01
	var a0 := atan2(face.x, face.y) - arc * 0.5      # ring angle: x = sin, z = cos (the same as pointer_fx's rings)
	if not full:
		pts.append(origin)
	for k in n + 1:
		var a := a0 + arc * float(k) / float(n)
		pts.append(origin + Vector2(sin(a), cos(a)) * radius)
	return pts

# --- the opening -------------------------------------------------------------------------------------------------------------

const OPEN_TICKS := 12                 # CP_PT_OPEN_TICKS (pointer-4)

## Seconds the gold ring has left for `open_ticks` ticks left (the ring's life is the opening's life).
static func open_life(open_ticks: int) -> float:
	return float(clampi(open_ticks, 0, OPEN_TICKS)) * TICK_S

## Ring size factor 1 .. 0.5 from the fresh opening to its last tick (it shrinks, and never starts from nothing).
static func open_shrink(life_s: float) -> float:
	return 0.5 + 0.5 * clampf(life_s / (float(OPEN_TICKS) * TICK_S), 0.0, 1.0)

# --- why you lost ------------------------------------------------------------------------------------------------------------

const CLOSE_FRAC := 0.2                # the foes still had at most this share of their health (lab standing.close_frac)
const ALONE_FOES := 3                  # that many foes or more against a player with no friends (lab standing.alone_foes)
const HIT_K := 2.0                     # a foe's best hit is this many times the player's bite (lab standing.hit_k)

## The reason of a lost fight, the first that fits: {kind, key, args}. `card`: foes_start, friends_start, foe_left_frac (0..1), hit_k (best foe hit / the player's bite),
## dash_used (count), dmg_taken, player_hp_max. kind "close" | "alone" | "hit" | "dash" | "power" (the general line, string pointer_defeat).
static func defeat_reason(card: Dictionary) -> Dictionary:
	var left := float(card.get("foe_left_frac", 1.0))
	var foes := int(card.get("foes_start", 0))
	if left <= CLOSE_FRAC:
		return {"kind": "close", "key": "pointer_defeat_close", "args": [int(round(left * 100.0))]}
	if int(card.get("friends_start", 0)) == 0 and foes >= ALONE_FOES:
		return {"kind": "alone", "key": "pointer_defeat_alone", "args": [clampi(foes, 2, 6)]}
	if float(card.get("hit_k", 0.0)) >= HIT_K:
		return {"kind": "hit", "key": "pointer_defeat_hit", "args": []}
	if int(card.get("dash_used", 1)) == 0 and float(card.get("dmg_taken", 0.0)) >= 0.5 * float(card.get("player_hp_max", 100.0)):
		return {"kind": "dash", "key": "pointer_defeat_dash", "args": []}
	return {"kind": "power", "key": "pointer_defeat", "args": []}

const Strings := preload("res://ui/strings.gd")

## The line for a lost fight in the player's language (a `defeat_reason` result): the number of foes is written out (three, tres).
static func defeat_text(r: Dictionary) -> String:
	var args: Array = (r.args as Array).duplicate()
	if str(r.kind) == "alone":
		args = [Strings.t("pointer_n%d" % int(args[0]))]
	return Strings.t(str(r.key), args)

# --- strength word -----------------------------------------------------------------------------------------------------------
# The lab's core/standing.gd, kept as it is:   power = health x damage per second;   foe power x (1 + CROWD_K per other foe beside it) / (your side's health x
# your side's damage per second) = r.   pips = clamp(ceil(r / PIP_R), 1, 5), a skull at r >= SKULL_R. The lab shows easy / even / tough / deadly; the brief asks
# for three words, so pips 1-2 (r <= 0.8) read "even", 3-4 (r <= 1.6) "tough", 5 or a skull "deadly".
const CROWD_K := 0.4
const PIP_R := 0.4
const SKULL_R := 3.0
const PAUSE_S := 0.6                   # the brain's breather between a foe's attacks (lab standing.pause_s)
const PLAYER_BITE_S := 0.8             # the core's auto-bite period, 8 ticks
const LEVEL_DAMAGE := 0.2              # CB_LEVEL_DAMAGE: +20 % damage per part level above 1
const PART_OF := {"bite": "mouth", "charge": "charge", "tail_strike": "tail", "spit": "spit", "flame": "fire"}   # the moves whose part level is a plain profile key; claw/peck/etc. (extra[]) are not counted

## Damage per second of a creature profile's best hurting move: damage x level / (wind-up + max(active, 0.5) + recovery ticks x 0.1 s + the breather), or the cooldown if longer.
## `bite_cycle` > 0 uses that fixed period for the bite (the player's auto-bite) instead of the foe's cycle.
static func profile_dps(profile: Dictionary, moves: Array, bite_cycle: float = 0.0) -> float:
	var best := 0.0
	for m in moves:
		var key: String = str(PART_OF.get(str(m.get("name", "")), ""))
		if key == "" or float(m.get("damage", 0.0)) <= 0.0:
			continue
		var lv := int(profile.get(key, 0))
		if lv <= 0:
			continue
		var dmg := float(m.damage) * (1.0 + LEVEL_DAMAGE * float(lv - 1))
		var cycle: float
		if bite_cycle > 0.0 and str(m.name) == "bite":
			cycle = bite_cycle
		else:
			cycle = (float(m.windup) + maxf(float(m.active), 0.5) + float(m.recovery)) * TICK_S + PAUSE_S
			cycle = maxf(cycle, float(m.get("cooldown", 0)) * TICK_S)
		best = maxf(best, dmg / maxf(cycle, 0.2))
	return best

## r of a foe against your side. `others`: the other foes fighting beside it.
static func strength_ratio(foe_hp: float, foe_dps: float, others: int, side_hp: float, side_dps: float) -> float:
	return maxf(foe_hp, 0.0) * foe_dps * (1.0 + CROWD_K * float(others)) / maxf(side_hp * side_dps, 1.0)

## "even" | "tough" | "deadly".
static func strength_word(r: float) -> String:
	if r >= SKULL_R:
		return "deadly"
	var pips := clampi(int(ceil(r / PIP_R)), 1, 5)
	return "even" if pips <= 2 else ("tough" if pips <= 4 else "deadly")
