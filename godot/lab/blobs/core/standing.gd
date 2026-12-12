extends RefCounted
## Where you stand in a fight: a strength mark for every foe, and the plain words on the result card (befriend brief, A233). One formula, no state.
##
## power(b)  = health(b) x damage per second(b)               (health now; Lanchester: the side with the bigger product wins a straight fight)
## dps(b)    = damage of the blob's best move / its cycle     a foe's move cycle = wind-up + active + recovery + standing.pause_s (the brain's breather);
##             a foe's damage x impact.foe_dmg_k when the impact pass is on; yours and your friends' = the bite / (pointer.bite_s x friend.bite_k).
## side      = (your health + your living friends' health) x (your dps + your friends' dps)
## ratio r   = power(foe) x (1 + standing.crowd_k x (other foes - 0)) / side     the foe counted with the others that fight beside it (they cannot all reach you at once, so crowd_k < 1);
##             r < 1: you win a straight fight against this foe and its crowd.
## pips      = clamp(ceil(r / standing.pip_r), 1, 5), a skull when r >= standing.skull_r.   1 "easy", 2 "even", 3-4 "tough", 5 and skull "deadly".
##
## The loss card's one plain line is "You need to get stronger" and one reason, the first that fits (all numbers from the fight, `reason_of`):
##   1 close       the foes still had <= standing.close_frac of their health:                "Close: 12 % of its health left"
##   2 alone       no friends at the start against >= standing.alone_foes foes:               "You fought alone against four: befriend first"
##   3 hit         the hardest hit of a foe is >= standing.hit_k x your bite:                 "They hit for 3x your bite: bring friends"
##   4 no dash     you never right clicked (layout 1) and took at least half your health:    "You never dashed out: right click to escape"
##   5 else                                                                                   "They out-powered you: get stronger"

const NUMBERS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"]

static func _tn(sim, k: String) -> float:
	return sim.tuning.get_f("standing." + k)

## The kit move of `b` that deals the most damage per second of its cycle (the cycle of a foe includes the brain's breather), and that damage per second.
static func dps_of(sim, b) -> float:
	var best := 0.0
	var is_foe: bool = b.team == "foe"
	var k: float = 1.0
	if is_foe and sim.impact.on():
		k = sim.impact.f("foe_dmg_k")
	for id in b.kit:
		if id == "" or sim.is_self_move(id) or sim.kind_of(id) == "dodge":
			continue
		var m: Dictionary = sim.tuning.move(id)
		var dmg := float(m.damage)
		if dmg <= 0.0:
			continue
		var cycle: float
		if is_foe:
			cycle = (float(m.windup) + maxf(float(m.active), 0.5) + float(m.recovery)) * sim.TICK + _tn(sim, "pause_s")
			if int(m.get("cooldown", 0)) > 0:
				cycle = maxf(cycle, float(m.cooldown) * sim.TICK)
		else:
			cycle = sim.tuning.get_f("pointer.bite_s") * (sim.tuning.get_f("friend.bite_k") if b.team == "friend" else 1.0)
		best = maxf(best, dmg * k / maxf(cycle, 0.2))
	return best

## Your side: {hp, dps, power} (you and your living friends).
static func side(sim) -> Dictionary:
	var hp := 0.0
	var dps := 0.0
	for b in sim.blobs:
		if b.alive and (b.team == "player" or b.team == "friend"):
			hp += b.hp
			dps += dps_of(sim, b)
	return {"hp": hp, "dps": dps, "power": hp * dps}

static func power_of(sim, f) -> float:
	return maxf(f.hp, 0.0) * dps_of(sim, f)

## foe power (with the crowd beside it) / your side's power (a foe's strength against you and your friends).
static func ratio(sim, f) -> float:
	var s: Dictionary = side(sim)
	return power_of(sim, f) * crowd(sim, f) / maxf(float(s.power), 1.0)

## 1 + crowd_k per other foe that fights (alive, not calm).
static func crowd(sim, f) -> float:
	var n := 0
	for b in sim.blobs:
		if b != f and b.alive and b.team == "foe" and not b.wild and not b.yielding and not b.passive:
			n += 1
	return 1.0 + _tn(sim, "crowd_k") * float(n)

static func pips_of(sim, r: float) -> int:
	return clampi(int(ceil(r / maxf(_tn(sim, "pip_r"), 0.05))), 1, 5)

static func is_skull(sim, r: float) -> bool:
	return r >= _tn(sim, "skull_r")

## "easy", "even", "tough" or "deadly" for a ratio.
static func word_of(sim, r: float) -> String:
	if is_skull(sim, r):
		return "deadly"
	return ["easy", "even", "tough", "tough", "deadly"][pips_of(sim, r) - 1]

## Every foe that is a fight (alive, not wild): {id, ratio, pips, skull, word}.
static func marks(sim) -> Array:
	var out: Array = []
	if sim.player == null or not sim.player.alive:
		return out
	var s: Dictionary = side(sim)
	for b in sim.blobs:
		if b.alive and b.team == "foe" and not b.wild and not b.yielding and not b.passive:
			var r: float = power_of(sim, b) * crowd(sim, b) / maxf(float(s.power), 1.0)
			out.append({"id": b.id, "ratio": r, "pips": pips_of(sim, r), "skull": is_skull(sim, r), "word": word_of(sim, r)})
	return out

## The numbers the card needs from the start of the fight (FightStats.begin).
static func start_info(sim) -> Dictionary:
	var foes := 0
	var hp := 0.0
	var best_hit := 0.0
	var friends := 0
	for b in sim.blobs:
		if b.team == "foe" and not b.wild:
			foes += 1
			hp += b.hp_max
			best_hit = maxf(best_hit, _hit_of(sim, b))
		elif b.team == "friend":
			friends += 1
	var bite: float = float(sim.tuning.move("bite").damage)
	return {"foes_start": foes, "friends_start": friends, "foe_hp_start": hp, "bite": bite, "hit_k": best_hit / maxf(bite, 1.0)}

## The hardest single hit this blob's kit deals to you (impact on: times foe_dmg_k).
static func _hit_of(sim, b) -> float:
	var k: float = sim.impact.f("foe_dmg_k") if sim.impact.on() else 1.0
	var best := 0.0
	for id in b.kit:
		if id == "" or sim.is_self_move(id) or sim.kind_of(id) == "dodge":
			continue
		best = maxf(best, float(sim.tuning.move(id).damage) * k)
	return best

static func _count(n: int) -> String:
	return NUMBERS[n] if n >= 0 and n < NUMBERS.size() else str(n)

## The plain words of a finished fight from its card: {lead, reason, kind}. `card` has: won, scenario, foes_start, friends_start, foe_left_frac, hit_k, dash_used (layout 1),
## dmg_taken, player_hp_max, dmg_given, friend_dmg.
static func words(sim, card: Dictionary) -> Dictionary:
	if str(card.get("scenario", "")) == "titan_angry":                   # the angry titan has its own words (rules/titan_angry.gd)
		var tr = sim.rule("titan_angry")
		if tr != null:
			return tr.words(sim, card)
	if bool(card.get("won", false)):
		var fd := float(card.get("friend_dmg", 0.0))
		var share := fd / maxf(float(card.get("dmg_given", 0.0)) + fd, 1.0)
		if str(card.get("scenario", "")) == "loop" and int(card.get("friends_start", 0)) > 0:
			return {"lead": "You won", "reason": "With friends you beat what you could not alone.", "kind": "friends"}
		if fd > 0.0:
			return {"lead": "You won", "reason": "Your friends did %d %% of the damage." % int(round(share * 100.0)), "kind": "friends"}
		return {"lead": "You won", "reason": "You won on your own." if int(card.get("friends_start", 0)) == 0 else "Your friends did not land a hit.", "kind": "alone"}
	var lead := "You need to get stronger"
	var left := float(card.get("foe_left_frac", 1.0))
	var foes := int(card.get("foes_start", 0))
	var many: bool = foes > 1
	if left <= _tn(sim, "close_frac"):
		return {"lead": lead, "reason": "Close: %d %% of %s health left" % [int(round(left * 100.0)), "their" if many else "its"], "kind": "close"}
	if int(card.get("friends_start", 0)) == 0 and foes >= int(_tn(sim, "alone_foes")):
		var fix := "befriend first" if str(card.get("scenario", "")) == "loop" else "bring friends"
		return {"lead": lead, "reason": "You fought alone against %s: %s" % [_count(foes), fix], "kind": "alone"}
	var hk := float(card.get("hit_k", 0.0))
	if hk >= _tn(sim, "hit_k"):
		return {"lead": lead, "reason": "They hit for %d× your bite: bring friends" % int(round(hk)), "kind": "hit"}
	if card.has("dash_used") and int(card.get("dash_used", 0)) == 0 and float(card.get("dmg_taken", 0.0)) >= 0.5 * float(card.get("player_hp_max", 100.0)):
		return {"lead": lead, "reason": "You never dashed out: right click to escape", "kind": "dash"}
	return {"lead": lead, "reason": "They out-powered you: get stronger", "kind": "power"}
