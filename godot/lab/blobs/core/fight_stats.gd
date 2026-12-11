extends RefCounted
## The numbers of one fight, the same for every experience (the result card). The sim calls start / step / on_move_start / on_hit / on_move_end / finish.
## "Avoidable" = a foe attack that started on the player (a move with damage, not a guard or dodge) while the player stood inside its shape and the
## wind-up lasted at least `AVOIDABLE_MIN_S`; "avoided" = no damaging hit from it landed (it missed, was blocked, dodged or cancelled).

const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Standing := preload("res://lab/blobs/core/standing.gd")
const AVOIDABLE_MIN_S := 0.25

var t := 0.0
var idle_s := 0.0
var sprint_s := 0.0
var distance := 0.0
var dmg_given := 0.0
var dmg_taken := 0.0
var foe_attacks := 0
var avoidable := 0
var avoided := 0
var last_hit_t := 0.0
var longest_dry := 0.0
var _cur := {}          # foe id -> {avoidable, hit}
var friend_hits := 0
var friend_dmg := 0.0
var done := false
var info := {}          # from Standing.start_info at the start of the fight: foes_start, friends_start, foe_hp_start, bite, hit_k

func start() -> void:
	t = 0.0; idle_s = 0.0; sprint_s = 0.0; distance = 0.0; dmg_given = 0.0; dmg_taken = 0.0
	foe_attacks = 0; avoidable = 0; avoided = 0; last_hit_t = 0.0; longest_dry = 0.0
	_cur = {}
	friend_hits = 0; friend_dmg = 0.0
	done = false

## The start of a fight (sim.reset_fight, after the blobs are there): what the result card needs to say where you stood.
func begin(sim) -> void:
	info = Standing.start_info(sim)

func step(sim, dt: float) -> void:
	if done or sim.fight.state != "on" or sim.player == null or not sim.player.alive:
		return
	var p = sim.player
	t += dt
	if p.move == "" and p.dash_t <= 0.0:
		idle_s += dt
	distance += p.pos.distance_to(p.prev_pos)
	if p.vel.length() > sim.tuning.get_f("global.run_mps") * p.size_k * 1.15:
		sprint_s += dt

func on_move_start(sim, b, snap: Dictionary) -> void:
	if b.team != "foe" or b.wild or sim.player == null or not sim.player.alive:
		return
	_finalize(b.id)
	if float(snap.damage) <= 0.0 or str(snap.kind) in ["guard", "dodge"]:
		return
	foe_attacks += 1
	var av: bool = float(snap.windup_s) >= AVOIDABLE_MIN_S and would_hit(sim, b, sim.player, snap)
	if av:
		avoidable += 1
	_cur[b.id] = {"avoidable": av, "hit": false}

func on_move_end(b) -> void:
	_finalize(b.id)

func _finalize(id: int) -> void:
	if _cur.has(id):
		if _cur[id].avoidable and not _cur[id].hit:
			avoided += 1
		_cur.erase(id)

func on_hit(sim, att, d, dmg: float, _effect: String) -> void:
	if dmg <= 0.0:
		return
	if d == sim.player and _cur.has(att.id) and _effect not in ["avoid", "negate", "reduce"]:
		_cur[att.id].hit = true
	if d == sim.player:
		dmg_taken += dmg
	if att.team == "friend" and d.team == "foe":
		friend_hits += 1
		friend_dmg += dmg
	if att == sim.player:
		dmg_given += dmg
		longest_dry = maxf(longest_dry, t - last_hit_t)
		last_hit_t = t

## Bleed and burn: the damage over time counts as damage taken (yours) and given (what you made bleed).
func on_dot(sim, b, amount: float) -> void:
	if b == sim.player:
		dmg_taken += amount
	elif b.status_src == sim.player.id and b.team == "foe":
		dmg_given += amount

## Would `snap` (a move of `att` that is starting) hit `e` as things stand now? The same shapes the sim hits with.
static func would_hit(sim, att, e, snap: Dictionary) -> bool:
	var kind: String = snap.kind
	match kind:
		"cone", "back_cone", "circle":
			return Shapes.in_cone(att.pos, att.yaw, snap.reach, snap.arc, e.pos, e.r, sim.tuning.get_f("global.lateral_slack"), kind == "back_cone")
		"dash":
			return Shapes.seg_dist(e.pos, att.pos, att.pos + att.fwd() * (float(snap.reach) + att.r)) < e.r + att.r + sim.tuning.get_f("global.contact_gap")
		"projectile":
			return Shapes.seg_dist(e.pos, att.pos, att.pos + att.fwd() * (float(snap.reach) + att.r)) < e.r + sim.tuning.get_f("global.proj_radius")
	return false

## The card: the fight is over (state won or lost). Rule counters are added by the sim.
func finish(sim) -> Dictionary:
	for id in _cur.keys():
		_finalize(id)
	done = true
	var p = sim.player
	longest_dry = maxf(longest_dry, t - last_hit_t)
	var extra: Dictionary = sim.style.card_extra(sim) if sim.style != null else {}
	var card := {"experience": sim.exp_id if sim.exp_id != "" else "none", "scenario": sim.scenario_id, "style": sim.style.id if sim.style != null else "", "seconds": snappedf(sim.fight.t, 0.1), "won": sim.fight.state == "won",
			"hits_given": p.hits_given, "hits_taken": p.hits_taken, "dmg_given": snappedf(dmg_given, 0.1), "dmg_taken": snappedf(dmg_taken, 0.1),
			"foe_attacks": foe_attacks, "avoidable": avoidable, "avoided": avoided, "idle_s": snappedf(idle_s, 0.1), "sprint_s": snappedf(sprint_s, 0.1),
			"distance": snappedf(distance, 0.1), "longest_dry_s": snappedf(longest_dry, 0.1), "rules": sim.rule_counters(), "seed": sim.seed_value}
	card["friend_hits"] = friend_hits                          # what the friends did (the move-dash brief)
	card["friend_dmg"] = snappedf(friend_dmg, 0.1)
	card["friends_lost"] = sim.blobs.filter(func(x): return x.team == "friend" and not x.alive).size()
	card.merge(extra)
	var foe_hp := 0.0
	for b in sim.blobs:
		if b.team == "foe" and not b.wild and b.alive:
			foe_hp += b.hp
	card["foes_start"] = int(info.get("foes_start", 0))
	card["friends_start"] = int(info.get("friends_start", 0))
	card["foe_left_frac"] = snappedf(foe_hp / maxf(float(info.get("foe_hp_start", 0.0)), 1.0), 0.01) if float(info.get("foe_hp_start", 0.0)) > 0.0 else 0.0
	card["hit_k"] = snappedf(float(info.get("hit_k", 0.0)), 0.1)
	card["player_hp_max"] = snappedf(p.hp_max, 0.1)
	var w: Dictionary = Standing.words(sim, card)
	card["lead"] = w.lead
	card["reason"] = w.reason
	card["reason_kind"] = w.kind
	card["impact"] = sim.impact.on_i()                         # the impact pass was on for this fight (brief LAB-4 impact)
	if sim.impact.on():
		card["best_combo"] = sim.impact.best_combo
		card["openings"] = sim.impact.n_openings
		card["opening_hits"] = sim.impact.n_opening_hits
	return card
