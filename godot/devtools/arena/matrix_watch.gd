extends RefCounted
## Watch mode of the fight matrix (W on the card): the player side is driven by the decent bot of the pre-pass (apps/fight_matrix.c), a short GDScript port.
## It only uses what the keys can do: a standing attack (session.press_move), a heading, a dodge. Nothing here reaches C except through the session, so a
## watched run replays like a played one.

const V_WAIT := 1
const V_HEADING := 3
const V_DODGE := 9
const SELF := [2, 5, 12]                    # guard, dodge, curl_up: moves that are not attacks (combat.h)

var rs := 12345
var strafe_t := 0
var strafe_dir := 1
var dodged_tick := -99

func _rnd() -> int:
	rs = (rs * 1664525 + 1013904223) & 0xFFFFFFFF
	return rs >> 8

## The movement input of this tick (the session re-sends a standing attack by itself).
func think(s) -> Dictionary:
	var st: Dictionary = s.stage.cur
	if st.is_empty() or s.selected < 1 or s.selected >= st.entities.size():
		return {"verb": V_WAIT}
	var foe: Dictionary = st.entities[s.selected]
	if bool(foe.dead):
		var alive := -1
		for i in range(1, st.entities.size()):
			if not bool(st.entities[i].dead) and i <= s.foes.size():
				alive = i
				break
		if alive < 0:
			return {"verb": V_WAIT}
		s.selected = alive
		foe = st.entities[alive]
	var lo: Dictionary = st.loadout
	var slots: Array = lo.get("slots", [])
	if int(st.active) < 0:
		if s.pending == null and not slots.is_empty():
			s.press_move(_best(s, st, 99.0))
		return {"verb": V_WAIT}
	var me: Dictionary = {}
	var fo: Dictionary = {}
	for f in st.combat.fighters:
		if int(f.world_id) == 0:
			me = f
		elif int(f.world_id) == s.selected:
			fo = f
	if me.is_empty() or fo.is_empty():
		return {"verb": V_WAIT}
	var gap: float = s.gap(s.selected)
	# the gallery's standing dummy never opens up, so the decent bot's patience would wait for ever: the card is about the attack, so press it
	if s.selected - 1 < s.foes.size() and str(s.foes[s.selected - 1].kind) == "dummy":
		if s.pending == null or int(me.phase) == 0:
			s.press_move(_best(s, st, gap))
		return {"verb": V_WAIT}
	# a visible wind-up (250 ms): a dodge 60 % of the time, once per wind-up
	if int(fo.phase) == 1 and int(fo.phase_tick) >= 3 and not SELF.has(int(fo.move)) and int(me.phase) == 0:
		var key := int(st.tick) - int(fo.phase_tick)
		if key != dodged_tick:
			dodged_tick = key
			if _rnd() % 100 < 60:
				s.stage.queue_order({"verb": V_DODGE, "dir": 2 if (_rnd() & 1) == 0 else 6})
				return {"verb": V_WAIT}
	var open: bool = int(fo.phase) == 3 or int(fo.stun) > 0
	var idle_foe: bool = int(fo.phase) == 0 and int(fo.move) < 0
	if open or (gap <= 2.2 and int(fo.phase) != 1) or (idle_foe and gap <= 2.4):
		if s.pending == null or int(me.phase) == 0:
			s.press_move(_best(s, st, gap))
		return {"verb": V_WAIT}
	s.cancel_attack()
	var p: Dictionary = st.entities[0]
	var ux: float = float(foe.x) - float(p.x)
	var uz: float = float(foe.z) - float(p.z)
	var l: float = maxf(sqrt(ux * ux + uz * uz), 0.001)
	ux /= l
	uz /= l
	if gap > 7.0:
		return {"verb": V_HEADING, "hx": int(ux * 32767.0), "hz": int(uz * 32767.0)}
	strafe_t -= 1
	if strafe_t <= 0:
		strafe_t = 15 + _rnd() % 16
		strafe_dir = 1 if (_rnd() & 1) == 0 else -1
	var fwd := 0.6 if gap > 3.2 else 0.0
	var hx := ux * fwd - uz * 0.8 * strafe_dir
	var hz := uz * fwd + ux * 0.8 * strafe_dir
	var hl: float = maxf(sqrt(hx * hx + hz * hz), 0.001)
	return {"verb": V_HEADING, "hx": int(hx / hl * 32767.0), "hz": int(hz / hl * 32767.0)}

static var _moves: Array = []

## The equipped move with the best damage per tick whose reach covers the gap (the first slot when none does).
func _best(_s, st: Dictionary, gap: float) -> int:
	if _moves.is_empty():
		_moves = CporeWorld.moves()
	var best: int = -1
	var score := -1.0
	var slots: Array = st.loadout.slots
	for i in slots.size():
		var m := int(slots[i])
		if m < 0 or m >= _moves.size() or not bool(_moves[m].slottable):
			continue
		var info: Dictionary = _moves[m]
		var ticks := maxf(float(int(info.windup) + int(info.active) + int(info.recovery) + 1), 1.0)
		if gap > float(info.reach) + 0.4:
			continue
		var sc := float(info.damage) / ticks
		if sc > score:
			score = sc
			best = m
	if best < 0:
		best = int(slots[0]) if slots.size() > 0 and int(slots[0]) >= 0 else 0
	return best
