extends RefCounted
## Fight-ring tracker (docs/briefs/fight-ring.md): turns the C stage states of a session into per-attack and per-fight counters.
## Pure on the states it is fed (no nodes, no clock, no C calls), so a test feeds it a scripted fight and compares it with the C events.
##
## Vocabulary (one tick = 0.1 s):
##   press     the player asked for an attack (`press()`), an explicit act; C keeps the order standing and repeats the move by itself,
##             so a single press can produce several cycles. Repeats open an implicit press (counted as started, not as a press).
##   started   a cycle began: the player's fighter entered wind-up (stamina paid).
##   landed    the cycle ended with at least one CB_EV_HIT from the player (damage added up).
##   missed    the cycle reached its active frames without a hit; the reason is dodged / blocked / target left range / in range.
##   cancelled the press or the cycle ended without finishing: the reasons are the C order errors (cooldown, mode wrong), no stamina,
##             target left range (it was inside the move's reach and went out of it: before the active frames, or while the repeat waited),
##             target fled (it ran before it was ever inside the reach), path blocked (inferred: standing still and not closing),
##             interrupted, replaced, target gone, fight ended.
## Surface gap = centre distance minus the target's body radius, the quantity combat.c compares with the move's reach.

const V_ATTACK := 5
const PH_IDLE := 0
const PH_WINDUP := 1
const PH_ACTIVE := 2
const PH_RECOVERY := 3
const EV_HIT := 1
const EV_BLOCKED := 2
const EV_DODGED := 4
const EV_INTERRUPTED := 5
const EV_STUNNED := 6
const EV_NO_STAMINA := 8
const EV_NO_METER := 9
const EV_PROJECTILE := 10
const DT := 0.1
const FLED_TICKS := 25          ## starting value: no cycle this long after the press and the gap grew = the target ran (test: dummy 0 cancels, runner some)
const STUCK_TICKS := 15         ## starting value: standing still this long, out of reach, with the target not moving away = "path blocked"
const FLED_GAIN := 1.0          ## m the gap must have grown to call it a flight
const FO_MODES := ["free", "hold", "circle", "flee"]      ## CB_FO_* of core/include/cpore/combat.h
const FO_BANDS := ["grapple", "strike", "circle", "run-in"]    ## CB_FOB_*
const FO_BACK_SPEED := 0.5      ## m/s: moving away from the target faster than this is backward motion (docs/plans/faceoff.md section 4)
const MV_GUARD := 2
const MV_DODGE := 5
const MV_CURL := 12
const REASONS := ["target left range", "target fled", "out of stamina", "cooldown", "path blocked", "mode wrong",
	"interrupted", "replaced", "target gone", "fight ended"]
const MOVE_NAMES := ["bite", "charge", "guard", "spit", "tail strike", "dodge", "claw swipe", "peck", "pounce", "quill volley", "roar",
	"stomp", "curl up", "spine volley", "flame"]
## C order error codes that reject a press (core/include/cpore/combat.h, world.h).
const ERR_REASON := {-8: "cooldown", -9: "mode wrong", -3: "mode wrong", -5: "mode wrong", -6: "mode wrong", -11: "mode wrong", -12: "mode wrong",
	-25: "mode wrong", -19: "out of stamina", -2: "target gone", -14: "mode wrong"}

var move_reach: Dictionary = {}       ## move id -> reach (m); from CporeWorld.moves() when it exists
var kinds: Dictionary = {}            ## foe entity id -> kind label shown in the CSV ("runner", "Garfio"...)

var moves: Dictionary = {}            ## move id -> counters
var rows: Array = []                  ## one dictionary per finished cycle / cancelled press (the CSV)
var fights: Array = []                ## one dictionary per finished fight
var pending: Dictionary = {}          ## the press (explicit or implicit) waiting for its cycle, {} = none
var cycle: Dictionary = {}            ## the cycle in progress, {} = none
var fight: Dictionary = {}            ## the fight in progress, {} = none
var presses_total := 0
## A164 face-off counters (faceoff-3), one dictionary per fighter (key = world id, 0 = the player), over every tick it fought under the face-off rules.
var fo: Dictionary = {}
var _prev_fo: Dictionary = {}          ## world id -> {x, z, ang, hp, kb} of the fighter on the previous tick (velocity and angular speed come from it)
var _turnback: Dictionary = {}         ## world id -> true while the body is turning back to its foe after a committed attack (counted apart, as in tests/test_faceoff.c)
var _hurt_age: Dictionary = {}         ## world id -> ticks since the fighter last lost hp (a hit shoves it: not a move)
var _prev_fighter: Dictionary = {}
var _fight_no := 0
var _last_tick := -1

func _init() -> void:
	if ClassDB.class_exists("CporeWorld"):
		for m in CporeWorld.moves():
			move_reach[int(m.id)] = float(m.reach)

# --- helpers ---------------------------------------------------------------------------------------------

static func move_name(id: int) -> String:
	return MOVE_NAMES[id] if id >= 0 and id < MOVE_NAMES.size() else "move%d" % id

static func radius_of(ent: Dictionary) -> float:
	var cm := float(ent.get("radius_cm", 0))
	return (cm if cm > 0.0 else 60.0) * 0.01

## Surface gap between the player (entity 0) and entity `id`: centre distance minus the target's radius.
static func gap_to(state: Dictionary, id: int) -> float:
	var ents: Array = state.entities
	if id <= 0 or id >= ents.size():
		return INF
	var p: Dictionary = ents[0]
	var e: Dictionary = ents[id]
	return Vector2(float(e.x) - float(p.x), float(e.z) - float(p.z)).length() - radius_of(e)

func _counters(move: int) -> Dictionary:
	if not moves.has(move):
		moves[move] = {"name": move_name(move), "presses": 0, "started": 0, "landed": 0, "missed": 0, "hits": 0, "cancelled": {}, "missed_by": {},
			"damage": 0.0, "stamina": 0.0, "press_to_hit_n": 0, "press_to_hit_s": 0.0, "range_press_sum": 0.0, "range_press_n": 0,
			"range_hit_sum": 0.0, "range_hit_n": 0}
	return moves[move]

func _foe_name(id: int) -> String:
	return str(kinds.get(id, "foe%d" % id))

# --- API -------------------------------------------------------------------------------------------------

## The player pressed an attack key (called before the tick that carries the order). `state` is the last C state.
func press(move: int, target: int, state: Dictionary) -> void:
	if not pending.is_empty() and int(pending.cycles) == 0:
		_cancel_pending("replaced", state)
	var c := _counters(move)
	c.presses += 1
	presses_total += 1
	pending = _new_pending(move, target, state, true)

func _new_pending(move: int, target: int, state: Dictionary, explicit: bool) -> Dictionary:
	var g := gap_to(state, target)
	return {"move": move, "target": target, "tick": int(state.tick), "gap": g, "gap_min": g, "age": 0, "cycles": 0, "explicit": explicit,
		"still": 0, "judged": false}

## One C tick has run. `prev` and `cur` are CporeWorld.state() dictionaries, `sent` the input the tick carried.
func feed(prev: Dictionary, cur: Dictionary, sent: Dictionary) -> void:
	var tick := int(cur.tick)
	if tick == _last_tick:
		return
	_last_tick = tick
	var active := int(cur.get("active", -1))
	var was_active := int(prev.get("active", -1)) >= 0
	# fight bookkeeping
	if active >= 0 and not was_active:
		_open_fight(cur, active + 1)
	var combat: Dictionary = cur.get("combat", {})
	var fighters: Array = combat.get("fighters", [])
	var evs: Array = combat.get("events", [])
	var f0: Dictionary = fighters[0] if active >= 0 and fighters.size() > 0 else {}
	if active >= 0:
		_feed_faceoff(fighters, cur)
	else:
		_prev_fo.clear()
	var foe_id := active + 1 if active >= 0 else int(pending.get("target", -1))
	if foe_id <= 0 and not fight.is_empty():
		foe_id = int(fight.foe)
	# the press tick: C rejects an order on the tick it carries it (last_error is sticky, so it is read once)
	if not pending.is_empty() and int(pending.age) == 0 and int(pending.cycles) == 0 and bool(pending.explicit):
		var err := int(cur.get("error", 0))
		if err < 0:
			var why: String = ERR_REASON.get(err, "mode wrong")
			_cancel_pending(why, cur)
	# events of this tick
	var hit_amount := 0.0
	var hit_n := 0
	var dodged := false
	var blocked := false
	var interrupted := false
	var no_stamina := false
	var projectile := false
	for ev in evs:
		var a := int(ev.a)
		var b := int(ev.b)
		match int(ev.type):
			EV_HIT:
				if a == 0 and b == 1:
					hit_amount += float(ev.amount)
					hit_n += 1
				elif a == 1 and b == 0 and not fight.is_empty():
					fight.hits_taken += 1
					fight.damage_taken += float(ev.amount)
			EV_DODGED:
				if a == 0:
					dodged = true
			EV_BLOCKED:
				if a == 0:
					blocked = true
			EV_INTERRUPTED, EV_STUNNED:
				if b == 0:
					interrupted = true
			EV_NO_STAMINA, EV_NO_METER:
				if a == 0:
					no_stamina = true
			EV_PROJECTILE:
				if a == 0:
					projectile = true
	if hit_n > 0 and not fight.is_empty():
		fight.damage_dealt += hit_amount
	# the player's cycle: wind-up starts it, the end of the recovery (or a break) closes it
	var phase := int(f0.get("phase", PH_IDLE)) if not f0.is_empty() else PH_IDLE
	var pphase := int(_prev_fighter.get("phase", PH_IDLE)) if not _prev_fighter.is_empty() else PH_IDLE
	if not f0.is_empty():
		if not cycle.is_empty() and phase >= PH_WINDUP and (int(f0.move) != int(cycle.move) or phase < pphase):
			_close_cycle(cur, foe_id)       # a new wind-up straight after the old one
		if cycle.is_empty() and phase >= PH_WINDUP and (pphase == PH_IDLE or int(_prev_fighter.get("move", -1)) != int(f0.move) or phase < pphase):
			_open_cycle(cur, f0, foe_id)
	if not cycle.is_empty():
		if hit_n > 0:
			cycle.hits += hit_n
			cycle.damage += hit_amount
			if int(cycle.hit_tick) < 0:
				cycle.hit_tick = tick
				cycle.hit_gap = gap_to(cur, foe_id)
		if dodged:
			cycle.dodged = true
		if blocked:
			cycle.blocked = true
		if interrupted:
			cycle.interrupted = true
		if projectile:
			cycle.projectile = true
		if phase == PH_ACTIVE:
			cycle.reached_active = true
		if phase >= PH_ACTIVE:
			cycle.gap_end = gap_to(cur, foe_id)
		if f0.is_empty():
			_close_cycle(cur, foe_id, "fight ended")    # the killing hit lands on the tick the fight is over: it still counts
		elif phase == PH_IDLE or interrupted:
			if not bool(cycle.projectile) or _no_shot_in_flight(combat) or interrupted:
				_close_cycle(cur, foe_id)
	# the press that waits for a cycle
	if not pending.is_empty() and int(pending.cycles) == 0 and cycle.is_empty():
		pending.age += 1
		var g := gap_to(cur, int(pending.target))
		pending.gap_min = minf(float(pending.gap_min), g)
		var p: Dictionary = cur.entities[0]
		var moving := float(p.get("speed", 0.0)) > 0.2
		pending.still = 0 if moving else int(pending.still) + 1
		if no_stamina and not bool(pending.get("stamina_logged", false)):
			pending.stamina_logged = true
			_cancel_pending("out of stamina", cur, false)
		elif int(pending.get("age", 0)) >= FLED_TICKS and not bool(pending.judged):
			_judge_stalled(cur)
		elif int(cur.get("order", {}).get("verb", 0)) != V_ATTACK and active < 0 and int(pending.age) > 1:
			var dead := _is_dead(cur, int(pending.target))
			_cancel_pending("target gone" if dead else "replaced", cur)
	# the fight ends
	if was_active and active < 0:
		_close_fight(prev, cur)
	elif active >= 0 and not fight.is_empty():
		fight.last_tick = tick
	_prev_fighter = f0

# --- face-off counters (A164, docs/plans/faceoff.md section 4) -----------------------------------------------------

func _fo_row(id: int) -> Dictionary:
	if not fo.has(id):
		fo[id] = {"id": id, "kind": "player" if id == 0 else _foe_name(id), "ticks": 0, "away_n": 0, "away": 0, "back_n": 0, "back": 0,
			"wind": {}, "winds": 0, "bands": [0, 0, 0, 0], "modes": [0, 0, 0, 0], "stalk": 0, "stalk_in_band": 0, "stalk_ang": 0.0, "fights": 0}
	return fo[id]

## The ticks the facing and backward counts leave out, as in tests/test_faceoff.c: a flee, a dodge, the overshoot, fear, helplessness, and the committed
## ticks of an attack (active, recovery) where the body is frozen on purpose.
static func fo_excluded(f: Dictionary) -> bool:
	if int(f.get("fo_mode", 0)) == 3 or int(f.get("move", -1)) == MV_DODGE or int(f.get("over", 0)) > 0 or int(f.get("fear", 0)) > 0 or int(f.get("stun", 0)) > 0:
		return true
	var ph := int(f.get("phase", 0))
	var mv := int(f.get("move", -1))
	if mv < 0 and ph == PH_RECOVERY:
		return true
	return (ph == PH_ACTIVE or ph == PH_RECOVERY) and mv != MV_GUARD and mv != MV_CURL

func _feed_faceoff(fighters: Array, cur: Dictionary) -> void:
	var by_id := {}
	for f in fighters:
		if bool(f.get("alive", false)) and int(f.get("world_id", -1)) >= 0:
			by_id[int(f.world_id)] = f
	var now := {}
	for id in by_id:
		var f: Dictionary = by_id[id]
		if not bool(f.get("fo_on", false)):
			continue
		var lk := int(f.get("lock", -1))
		if lk < 0 or not by_id.has(lk):
			continue
		var t: Dictionary = by_id[lk]
		var row := _fo_row(int(id))
		var pos := Vector2(float(f.x), float(f.z))
		var d := Vector2(float(t.x), float(t.z)) - pos
		var dist := d.length()
		var ents: Array = cur.entities
		var surf := dist - (radius_of(ents[int(id)]) if int(id) < ents.size() else 0.6) - (radius_of(ents[lk]) if lk < ents.size() else 0.6)
		var u := d / dist if dist > 1e-4 else Vector2(float(f.fx), float(f.fz))
		var ang := atan2(pos.y - float(t.z), pos.x - float(t.x))
		now[int(id)] = {"x": pos.x, "z": pos.y, "ang": ang, "mode": int(f.fo_mode), "phase": int(f.phase), "move": int(f.move), "hp": float(f.hp)}
		var hurt := not _prev_fo.is_empty() and _prev_fo.has(int(id)) and float(f.hp) < float(_prev_fo[int(id)].hp) - 1e-4
		_hurt_age[int(id)] = 0 if hurt else int(_hurt_age.get(int(id), 99)) + 1
		var dotf := float(f.fx) * u.x + float(f.fz) * u.y
		row.ticks += 1
		var band := int(f.get("band", -1))
		if band >= 0 and band < 4:
			row.bands[band] += 1
		var mode := int(f.get("fo_mode", 0))
		if mode >= 0 and mode < 4:
			row.modes[mode] += 1
		# a wind-up begins: its length is what C runs it with (phase_length at the first wind-up tick)
		var ph := int(f.phase)
		var pv: Dictionary = _prev_fo.get(int(id), {})
		if ph == PH_WINDUP and (pv.is_empty() or int(pv.phase) != PH_WINDUP or int(pv.move) != int(f.move)) and not (int(f.move) == MV_GUARD or int(f.move) == MV_DODGE or int(f.move) == MV_CURL):
			var n := int(f.get("phase_length", 0))
			row.wind[n] = int(row.wind.get(n, 0)) + 1
			row.winds += 1
		# facing away and backward motion, over the ticks the plan counts. After a committed attack the lock turn brings the body back: those ticks are counted apart.
		var committed := (ph == PH_ACTIVE or ph == PH_RECOVERY) and int(f.move) >= 0 and int(f.move) != MV_GUARD and int(f.move) != MV_CURL
		var turning := false
		if committed and dotf < 0.0:
			_turnback[int(id)] = true
		elif bool(_turnback.get(int(id), false)) and not committed:
			if dotf < 0.0:
				turning = true
			else:
				_turnback[int(id)] = false
		if turning:
			row.turnback = int(row.get("turnback", 0)) + 1
		if not fo_excluded(f) and not turning:
			row.away_n += 1
			if dotf < 0.0:
				row.away += 1
			var shoved := int(_hurt_age.get(int(id), 99)) <= 5 or absf(float(f.get("kbx", 0.0))) + absf(float(f.get("kbz", 0.0))) > 0.05
			if not pv.is_empty() and surf > 0.05 and not shoved:      # touching bodies push each other apart: not a move
				var v := (pos - Vector2(float(pv.x), float(pv.z))) / DT
				row.back_n += 1
				if -(v.dot(u)) > FO_BACK_SPEED:
					row.back += 1
		# stalk: the circle mode, its band and the angular speed around the target
		if mode == 2:
			row.stalk += 1
			if band == 2:
				row.stalk_in_band += 1
			if not pv.is_empty() and int(pv.mode) == 2:
				var da := ang - float(pv.ang)
				if da > PI:
					da -= TAU
				elif da < -PI:
					da += TAU
				row.stalk_ang += absf(da) / DT
	_prev_fo = now

func fo_rate(id: int, what: String) -> float:
	if not fo.has(id):
		return 0.0
	var r: Dictionary = fo[id]
	match what:
		"away":
			return 100.0 * float(r.away) / maxf(float(r.away_n), 1.0)
		"back":
			return 100.0 * float(r.back) / maxf(float(r.back_n), 1.0)
		"stalk_band":
			return 100.0 * float(r.stalk_in_band) / maxf(float(r.stalk), 1.0)
		"stalk_speed":
			return float(r.stalk_ang) / maxf(float(r.stalk), 1.0)
	return 0.0

static func wind_text(w: Dictionary) -> String:
	var keys := w.keys()
	keys.sort()
	var parts := PackedStringArray()
	for k in keys:
		parts.append("%d:%d" % [int(k), int(w[k])])
	return " ".join(parts) if not parts.is_empty() else "-"

## HUD lines: one per fighter that fought under the face-off rules.
func fo_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var ids := fo.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = fo[id]
		out.append("face-off %s: away %.1f%% back %.1f%% | wind-ups %s | bands g/s/c/r %d/%d/%d/%d | stalk %d ticks %.0f%% in band %.2f rad/s | flee %d" % [
			r.kind, fo_rate(int(id), "away"), fo_rate(int(id), "back"), wind_text(r.wind), r.bands[0], r.bands[1], r.bands[2], r.bands[3],
			r.stalk, fo_rate(int(id), "stalk_band"), fo_rate(int(id), "stalk_speed"), r.modes[3]])
	return out

## The mode a fighter shows on the overlay: what its body is doing, read the way a player reads it.
static func fo_mode_name(f: Dictionary) -> String:
	if int(f.get("fo_mode", 0)) == 3:
		return "flee"
	var ph := int(f.get("phase", 0))
	if ph != PH_IDLE and int(f.get("move", -1)) >= 0 and int(f.get("move", -1)) != MV_GUARD and int(f.get("move", -1)) != MV_DODGE:
		return "attack"
	if int(f.get("fo_mode", 0)) == 2:
		return "stalk"
	return "hold"

const CSV_FO_HEAD := "fighter,kind,ticks,away_pct,back_pct,windups,windup_lengths,band_grapple,band_strike,band_circle,band_runin,mode_free,mode_hold,mode_circle,mode_flee,stalk_ticks,stalk_in_band_pct,stalk_rad_s"

func fo_csv_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if fo.is_empty():
		return out
	out.append(CSV_FO_HEAD)
	var ids := fo.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = fo[id]
		out.append("%d,%s,%d,%.2f,%.2f,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%.1f,%.2f" % [id, r.kind, r.ticks, fo_rate(int(id), "away"), fo_rate(int(id), "back"), r.winds,
			wind_text(r.wind).replace(" ", ";"), r.bands[0], r.bands[1], r.bands[2], r.bands[3], r.modes[0], r.modes[1], r.modes[2], r.modes[3], r.stalk,
			fo_rate(int(id), "stalk_band"), fo_rate(int(id), "stalk_speed")])
	return out

func _no_shot_in_flight(combat: Dictionary) -> bool:
	for p in combat.get("projectiles", []):
		if int(p.owner) == 0:
			return false
	return true

func _is_dead(state: Dictionary, id: int) -> bool:
	return id <= 0 or id >= state.entities.size() or bool(state.entities[id].get("dead", false))

# --- fights ---------------------------------------------------------------------------------------------

func _open_fight(cur: Dictionary, foe: int) -> void:
	_fight_no += 1
	var ent: Dictionary = cur.entities[foe] if foe < cur.entities.size() else {}
	fight = {"no": _fight_no, "foe": foe, "kind": _foe_name(foe), "species": int(ent.get("species", -1)), "tick0": int(cur.tick), "last_tick": int(cur.tick),
		"hits_taken": 0, "damage_taken": 0.0, "damage_dealt": 0.0, "hp0": float(cur.entities[0].get("hp", 0.0)), "gap0": gap_to(cur, foe)}

func _close_fight(prev: Dictionary, cur: Dictionary) -> void:
	if fight.is_empty():
		return
	if not pending.is_empty() and int(pending.cycles) == 0:
		_cancel_pending("fight ended", cur)
	var outcome := int(cur.get("outcome", 0))
	var names := {1: "victory", 2: "death", 3: "fled"}
	var ticks := int(cur.tick) - int(fight.tick0)
	fight["outcome"] = str(names.get(outcome, "ended"))
	fight["ticks"] = ticks
	fight["time_s"] = ticks * DT
	fight["time_to_kill_s"] = ticks * DT if outcome == 1 else -1.0
	fights.append(fight)
	fight = {}
	pending = {}

# --- cycles ---------------------------------------------------------------------------------------------

func _open_cycle(cur: Dictionary, f0: Dictionary, foe_id: int) -> void:
	var move := int(f0.move)
	var press_t: Dictionary = pending
	if press_t.is_empty() or int(press_t.move) != move or bool(press_t.get("judged", false)):
		# a cycle the player did not press this move for (a chained peck, a repeat of another move): an implicit press
		if not press_t.is_empty() and int(press_t.cycles) == 0:
			_cancel_pending("replaced", cur)     # (a press already judged and logged is dropped silently there)
		press_t = _new_pending(move, foe_id, cur, false)
		press_t.tick = int(cur.tick) - 1
		pending = press_t
	var c := _counters(move)
	c.started += 1
	press_t.cycles = int(press_t.cycles) + 1
	var stamina_used := 0.0
	if not _prev_fighter.is_empty():
		stamina_used = maxf(0.0, float(_prev_fighter.get("stamina", 0.0)) - float(f0.get("stamina", 0.0)))
	elif cur.entities.size() > 0:
		stamina_used = 0.0
	var reach := float(move_reach.get(move, 0.0))
	cycle = {"move": move, "foe": foe_id, "press_tick": int(press_t.tick), "start_tick": int(cur.tick), "explicit": bool(press_t.explicit),
		"press_gap": float(press_t.gap), "start_gap": gap_to(cur, foe_id), "reach": reach, "stamina": stamina_used,
		"hits": 0, "damage": 0.0, "hit_tick": -1, "hit_gap": -1.0, "reached_active": false, "dodged": false, "blocked": false,
		"interrupted": false, "projectile": false, "gap_end": gap_to(cur, foe_id), "ctx": int(f0.get("ctx", 0))}

func _close_cycle(cur: Dictionary, foe_id: int, forced := "") -> void:
	var cy := cycle
	cycle = {}
	var move := int(cy.move)
	var c := _counters(move)
	var outcome := ""
	var reason := ""
	var reach: float = maxf(float(cy.reach), 0.01)
	var gap_end := gap_to(cur, foe_id) if forced == "" else float(cy.gap_end)
	if int(cy.hits) > 0:
		outcome = "landed"
		c.landed += 1
		c.hits += int(cy.hits)
		c.damage += float(cy.damage)
		var to_hit := float(int(cy.hit_tick) - int(cy.press_tick)) * DT
		c.press_to_hit_n += 1
		c.press_to_hit_s += to_hit
		c.range_hit_sum += float(cy.hit_gap)
		c.range_hit_n += 1
	elif forced != "":
		outcome = "cancelled"
		reason = forced
	elif bool(cy.reached_active):
		if bool(cy.dodged):
			outcome = "missed"
			reason = "dodged"
		elif bool(cy.blocked):
			outcome = "missed"
			reason = "blocked"
		elif float(cy.gap_end) > reach * 1.05 or gap_end > reach * 1.05:
			outcome = "cancelled"            # the move went off and nothing was there: the target left
			reason = "target left range"
		else:
			outcome = "missed"
			reason = "in range"
		if outcome == "missed":
			c.missed += 1
			c.missed_by[reason] = int(c.missed_by.get(reason, 0)) + 1
	else:
		outcome = "cancelled"
		reason = "interrupted" if bool(cy.interrupted) else ("target left range" if float(cy.gap_end) > reach * 1.05 else "interrupted")
	if outcome == "cancelled":
		c.cancelled[reason] = int(c.cancelled.get(reason, 0)) + 1
	c.stamina += float(cy.stamina)
	c.range_press_sum += float(cy.press_gap)
	c.range_press_n += 1
	rows.append({"fight": int(fight.get("no", 0)), "foe": _foe_name(foe_id), "move": move, "name": move_name(move), "explicit": bool(cy.explicit),
		"press_tick": int(cy.press_tick), "start_tick": int(cy.start_tick), "end_tick": int(cur.tick), "outcome": outcome, "reason": reason,
		"press_to_hit_s": float(int(cy.hit_tick) - int(cy.press_tick)) * DT if int(cy.hit_tick) >= 0 else -1.0,
		"range_press": float(cy.press_gap), "range_start": float(cy.start_gap), "range_hit": float(cy.hit_gap), "reach": float(cy.reach),
		"damage": float(cy.damage), "stamina": float(cy.stamina), "hits": int(cy.hits)})
	# C repeats the move while the order stands: the next cycle belongs to an implicit press that starts now
	var order_verb := int(cur.get("order", {}).get("verb", 0))
	var own_pending: bool = pending.is_empty() or int(pending.cycles) > 0     # a fresh explicit press made during the cycle stays
	if own_pending and forced == "" and int(cur.get("active", -1)) >= 0 and order_verb == V_ATTACK:
		pending = _new_pending(int(cur.order.get("move", move)), int(cur.order.get("target", foe_id)), cur, false)
		# the repeat inherits where the target was during the cycle just ended: inside the reach then, so a target that is out by now left the range
		var seen := float(cy.hit_gap) if int(cy.hit_tick) >= 0 else float(cy.start_gap)
		pending.gap_min = minf(float(pending.gap_min), seen)
	elif own_pending:
		pending = {}

func _cancel_pending(reason: String, state: Dictionary, close := true) -> void:
	if pending.is_empty():
		return
	if close and bool(pending.get("judged", false)):
		pending = {}          # already logged by _judge_stalled: one press, one cancel
		return
	var pd := pending
	var c := _counters(int(pd.move))
	c.cancelled[reason] = int(c.cancelled.get(reason, 0)) + 1
	rows.append({"fight": int(fight.get("no", 0)), "foe": _foe_name(int(pd.target)), "move": int(pd.move), "name": move_name(int(pd.move)),
		"explicit": bool(pd.explicit), "press_tick": int(pd.tick), "start_tick": -1, "end_tick": int(state.tick), "outcome": "cancelled", "reason": reason,
		"press_to_hit_s": -1.0, "range_press": float(pd.gap), "range_start": -1.0, "range_hit": -1.0, "reach": float(move_reach.get(int(pd.move), 0.0)),
		"damage": 0.0, "stamina": 0.0, "hits": 0})
	if close:
		pending = {}
	else:
		pending.judged = true      # logged once; the press stays open (C keeps the order) and a later cycle is an implicit press

## A press that has waited FLED_TICKS with no cycle: standing still short of the target = path blocked; the gap grew = the target ran. It ran
## out of reach ("target left range") when the press had it inside the move's reach at some point, "target fled" when it never got there.
func _judge_stalled(cur: Dictionary) -> void:
	var g := gap_to(cur, int(pending.target))
	var grew := g - float(pending.gap_min)
	var reach := float(move_reach.get(int(pending.move), 0.0))
	if int(pending.still) >= STUCK_TICKS and grew < FLED_GAIN:
		pending.judged = true
		_cancel_pending("path blocked", cur, false)
	elif grew >= FLED_GAIN:
		pending.judged = true
		_cancel_pending("target left range" if float(pending.gap_min) <= reach * 1.05 else "target fled", cur, false)

# --- reports --------------------------------------------------------------------------------------------

## Totals over every move.
func totals() -> Dictionary:
	var t := {"presses": 0, "started": 0, "landed": 0, "missed": 0, "cancelled": 0, "damage": 0.0, "stamina": 0.0, "hits_taken": 0}
	for k in moves:
		var c: Dictionary = moves[k]
		t.presses += int(c.presses)
		t.started += int(c.started)
		t.landed += int(c.landed)
		t.missed += int(c.missed)
		for r in c.cancelled:
			t.cancelled += int(c.cancelled[r])
		t.damage += float(c.damage)
		t.stamina += float(c.stamina)
	for f in fights:
		t.hits_taken += int(f.hits_taken)
	if not fight.is_empty():
		t.hits_taken += int(fight.hits_taken)
	return t

func cancels_of(reason: String) -> int:
	var n := 0
	for k in moves:
		n += int(moves[k].cancelled.get(reason, 0))
	return n

func cancel_total() -> int:
	return int(totals().cancelled)

## HUD text, one line per move that was pressed or started, then the totals and the fights.
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	var keys := moves.keys()
	keys.sort()
	for k in keys:
		var c: Dictionary = moves[k]
		var can := _cancel_text(c.cancelled)
		var pth := "%.1fs" % (float(c.press_to_hit_s) / maxf(float(c.press_to_hit_n), 1.0)) if int(c.press_to_hit_n) > 0 else "-"
		var rp := "%.1f" % (float(c.range_press_sum) / maxf(float(c.range_press_n), 1.0)) if int(c.range_press_n) > 0 else "-"
		var rh := "%.1f" % (float(c.range_hit_sum) / maxf(float(c.range_hit_n), 1.0)) if int(c.range_hit_n) > 0 else "-"
		out.append("%s: press %d  start %d  land %d  miss %d  cancel %d%s | press-to-hit %s  range press %s hit %s m  dmg %.0f  st %.0f" % [
			c.name, c.presses, c.started, c.landed, c.missed, _cancel_sum(c.cancelled), (" (%s)" % can) if can != "" else "", pth, rp, rh, c.damage, c.stamina])
	if keys.is_empty():
		out.append("no attack yet (keys 1-4 press the loadout)")
	var t := totals()
	out.append("total: press %d  start %d  land %d  miss %d  cancel %d  hits taken %d" % [t.presses, t.started, t.landed, t.missed, t.cancelled, t.hits_taken])
	for f in fights.slice(maxi(0, fights.size() - 3)):
		out.append("fight %d vs %s: %s in %.1fs  hits taken %d  dmg dealt %.0f" % [f.no, f.kind, f.outcome, f.time_s, f.hits_taken, f.damage_dealt])
	for l in fo_lines():
		out.append(l)
	if not fight.is_empty():
		out.append("fight %d vs %s: running %.1fs  hits taken %d" % [fight.no, fight.kind, float(_last_tick - int(fight.tick0)) * DT, fight.hits_taken])
	return out

static func _cancel_sum(d: Dictionary) -> int:
	var n := 0
	for r in d:
		n += int(d[r])
	return n

static func _cancel_text(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in d:
		parts.append("%s %d" % [r, int(d[r])])
	return ", ".join(parts)

func summary_line() -> String:
	var t := totals()
	var kills := 0
	var ttk := 0.0
	for f in fights:
		if f.outcome == "victory":
			kills += 1
			ttk += float(f.time_to_kill_s)
	return "presses %d, started %d, landed %d, missed %d, cancelled %d (%s), damage %.0f, stamina %.0f, fights %d, kills %d%s, hits taken %d" % [
		t.presses, t.started, t.landed, t.missed, t.cancelled, _all_cancel_text(), t.damage, t.stamina, fights.size(), kills,
		(" (mean time to kill %.1fs)" % (ttk / kills)) if kills > 0 else "", t.hits_taken]

func _all_cancel_text() -> String:
	var agg := {}
	for k in moves:
		for r in moves[k].cancelled:
			agg[r] = int(agg.get(r, 0)) + int(moves[k].cancelled[r])
	return _cancel_text(agg) if not agg.is_empty() else "none"

const CSV_HEAD := "fight,foe,move,name,explicit_press,press_tick,start_tick,end_tick,outcome,reason,press_to_hit_s,range_at_press_m,range_at_start_m,range_at_hit_m,reach_m,hits,damage,stamina_used"

func to_csv() -> String:
	var out := PackedStringArray([CSV_HEAD])
	for r in rows:
		out.append("%d,%s,%d,%s,%d,%d,%d,%d,%s,%s,%.1f,%.2f,%.2f,%.2f,%.2f,%d,%.2f,%.2f" % [r.fight, r.foe, r.move, r.name, 1 if r.explicit else 0, r.press_tick,
			r.start_tick, r.end_tick, r.outcome, r.reason, r.press_to_hit_s, r.range_press, r.range_start, r.range_hit, r.reach, r.hits, r.damage, r.stamina])
	out.append("")
	out.append("fight,foe,outcome,time_s,time_to_kill_s,hits_taken,damage_taken,damage_dealt,gap_at_start_m")
	for f in fights:
		out.append("%d,%s,%s,%.1f,%.1f,%d,%.1f,%.1f,%.2f" % [f.no, f.kind, f.outcome, f.time_s, f.time_to_kill_s, f.hits_taken, f.damage_taken, f.damage_dealt, f.gap0])
	var fl := fo_csv_lines()
	if not fl.is_empty():
		out.append("")
		out.append_array(fl)
	return "\n".join(out) + "\n"

## Writes <dir>/<stamp>.csv and <stamp>.txt (the one-line summary). Returns the csv path, or "" when it could not be written.
func export_session(dir: String, stamp: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(stamp + ".csv")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(to_csv())
	f.close()
	var s := FileAccess.open(dir.path_join(stamp + ".txt"), FileAccess.WRITE)
	if s != null:
		s.store_string(summary_line() + "\n")
		s.close()
	return path
