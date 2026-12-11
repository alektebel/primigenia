extends RefCounted
## The impact pass, sim side (docs/briefs/blob-lab-impact.md, LAB-4). One master switch, `impact.on` (key . in the lab), and per-effect numbers in
## data/tunables/impact.json. Everything here changes the fight itself, so it lives in the sim and is deterministic (no extra random numbers, sim time only):
##   hit-stop (sim.freeze), knockback eased out over impact.kb_s, a wind-up cancelled by a heavy bite or a lunge, a foe bumped into another one staggers it,
##   the opening after you lunge out of a wedge (the next hit on that foe is heavy for free), the hit counter, the white flash.
## What is only drawn or heard (squash, burst, numbers, camera, sound, health bars) is in view/impact_fx.gd and view/hud.gd; they read the events made here:
##   {type: "impact", att, def, pos (contact point), dir, cls light|heavy|lunge, dmg, kill, charged, move, to_player}
##   {type: "swing", id, move, foe}   a move starts         {type: "dodge", id, foe}   you left a wedge         {type: "opening", id, until}   that foe is open
## With impact off nothing here runs and the fight is exactly the one the pointer brief made (the test replays the cards).

const Blob := preload("res://lab/blobs/core/blob.gd")
const FightStats := preload("res://lab/blobs/core/fight_stats.gd")

var sim
var combo := 0                 # your hits in a row without being hit (the HUD shows it; no gameplay effect)
var best_combo := 0
var openings := {}             # foe id -> sim.time until which its next hit is heavy
var dodgers := {}              # foe id -> {mv, active, who}: a foe whose wedge you lunged out of (it gets an opening if its attack misses)
var pend_heavy := false        # the hit being resolved is a free heavy one (damage_k saw an opening)
var n_openings := 0            # openings granted this fight
var n_opening_hits := 0        # of them, used

func _init(s) -> void:
	sim = s

func on() -> bool:
	return sim.tuning.get_i("impact.on") == 1

func on_i() -> int:
	return 1 if on() else 0

func reset() -> void:
	combo = 0
	best_combo = 0
	openings.clear()
	dodgers.clear()
	pend_heavy = false
	n_openings = 0
	n_opening_hits = 0

func f(name: String) -> float:
	return sim.tuning.get_f("impact." + name)

func opening_left(b) -> float:
	return maxf(float(openings.get(b.id, 0.0)) - sim.time, 0.0)

# ---- the hit ------------------------------------------------------------------------------------------------------------------

## A damage multiplier for the hit being resolved: the free heavy hit on a foe that is open (taken once, in on_hit).
func damage_k(att, d, _m: Dictionary) -> float:
	pend_heavy = false
	if att.team == "foe":
		return f("foe_dmg_k") if d.team != "foe" else 1.0
	if d.team != "foe" or opening_left(d) <= 0.0:
		return 1.0
	pend_heavy = true
	sim.hit_tags.append("OPENING")
	return f("opening_dmg_k")

## The class of a hit: "lunge" (a dash, a lunge, a leap), "heavy" (charged, free, big) or "light".
func classify(m: Dictionary) -> String:
	var id := str(m.get("id", ""))
	if id in ["lunge", "leap"] or str(m.get("kind", "")) == "dash":
		return "lunge"
	if pend_heavy or float(m.get("heavy", 0.0)) >= 0.5 or float(m.get("damage", 0.0)) >= f("heavy_dmg"):
		return "heavy"
	return "light"

func kb_of(cls: String) -> float:
	return f("kb_lunge_m") if cls == "lunge" else (f("kb_heavy_m") if cls == "heavy" else f("kb_light_m"))

## Called from sim.resolve_hit for a hit that did damage (hp already lowered). Pushes the victim, freezes both, interrupts a wind-up, counts the combo.
func on_hit(att, d, m: Dictionary, dmg: float) -> void:
	var killed: bool = d.hp <= 0.0
	var cls := classify(m)
	var was_free := pend_heavy
	pend_heavy = false
	if was_free:
		openings.erase(d.id)
		n_opening_hits += 1
	var away: Vector2 = d.pos - att.pos
	away = away.normalized() if away.length() > 0.01 else att.fwd()
	var kb := kb_of(cls)
	if kb > 0.0 and d.alive:
		d.rs["ikb"] = {"dir": away, "dist": kb, "t": 0.0, "dur": maxf(f("kb_s"), 0.02), "att": att.id, "bumped": {}}
	var ms := f("hitstop_kill_ms") if killed else (f("hitstop_heavy_ms") if cls != "light" else f("hitstop_light_ms"))
	if ms > 0.0:
		sim.freeze = maxf(sim.freeze, ms / 1000.0)
	d.flash = f("flash_ms") / 1000.0
	if cls != "light" and d.alive and d.move != "" and d.phase == Blob.PH_WINDUP:       # a heavy bite or a lunge cancels a wind-up; a light bite never does
		sim.cancel_move(d)
		d.stagger = maxf(d.stagger, f("interrupt_s"))
		d.say("interrupted")
		if att.team != "foe" and d.team == "foe" and d.alive:                          # fix 1: breaking a wind-up also opens the foe for the next hit
			open_foe(d, "interrupt", false)
	if att == sim.player:
		combo += 1
		best_combo = maxi(best_combo, combo)
	if d == sim.player:
		combo = 0
	var contact: Vector2 = d.pos - away * d.r
	sim.events.append({"type": "impact", "att": att.id, "def": d.id, "pos": contact, "dir": away, "cls": cls, "dmg": dmg, "kill": killed, "charged": was_free or float(m.get("heavy", 0.0)) >= 0.5,
			"move": str(m.get("id", "")), "to_player": d == sim.player, "t": sim.time})

## The knockback of one blob, one step (called by the sim after the movement): the push is eased out (quadratic) over kb_s. A blob knocked into another one staggers it.
func step_kb(b, dt: float) -> void:
	if not b.rs.has("ikb"):
		return
	var k: Dictionary = b.rs["ikb"]
	var t0: float = k.t
	k.t = minf(float(k.t) + dt, float(k.dur))
	var e0 := 1.0 - pow(1.0 - t0 / float(k.dur), 2.0)
	var e1 := 1.0 - pow(1.0 - float(k.t) / float(k.dur), 2.0)
	b.pos += (k.dir as Vector2) * float(k.dist) * (e1 - e0)
	for o in sim.blobs:
		if o == b or not o.alive or o.id == int(k.att) or k.bumped.has(o.id) or bool(o.rs.get("ghost", false)) or absf(o.z - b.z) > 1.6:
			continue
		if o.pos.distance_to(b.pos) < o.r + b.r + 0.08:
			k.bumped[o.id] = true
			var s := f("bump_stagger_s")
			if s > 0.0 and o.team == b.team:                      # a foe thrown into its friend staggers the friend (and cancels its wind-up)
				sim.cancel_move(o)
				o.stagger = maxf(o.stagger, s)
	if float(k.t) >= float(k.dur):
		b.rs.erase("ikb")

# ---- the opening --------------------------------------------------------------------------------------------------------------

## The foe `e` is open for impact.opening_s: its next hit from you is the free heavy one. `hang`: it stumbles forward and hangs (a short stagger) so the window is usable.
## The event reaches the view (gold shrinking ring, OPEN, a sound). Deterministic: no random numbers.
func open_foe(e, why: String, hang := true) -> void:
	openings[e.id] = sim.time + f("opening_s")
	n_openings += 1
	if hang:
		sim.cancel_move(e)
		e.stagger = maxf(e.stagger, f("open_hang_s"))
		e.rs["ikb"] = {"dir": e.fwd(), "dist": f("open_stumble_m"), "t": 0.0, "dur": maxf(f("kb_s"), 0.02), "att": -1, "bumped": {}}
	sim.events.append({"type": "opening", "id": e.id, "until": openings[e.id], "pos": e.pos, "why": why, "t": sim.time})

## Fix 1: the player was inside the wedge of a foe attack during its wind-up, by any means (walking, running, a lunge, a leap): if the attack then ends without hitting
## him, the foe is open. Remembered every tick the wedge covers him; the same bookkeeping as the lunge (`dodgers`).
func _watch_wedges() -> void:
	var p = sim.player
	if p == null or not p.alive:
		return
	for e in sim.enemies_of(p):
		if e.move == "" or e.phase != Blob.PH_WINDUP or float(e.mv.damage) <= 0.0 or str(e.mv.kind) not in ["cone", "back_cone", "circle", "dash"]:
			continue
		if dodgers.has(e.id) and is_same(dodgers[e.id].mv, e.mv):
			continue
		if FightStats.would_hit(sim, e, p, e.mv):
			dodgers[e.id] = {"mv": e.mv, "active": false, "who": p.id}

## Your lunge (or leap) just started: every foe whose wedge you stand in while it winds up is remembered. If its attack then misses, it is open.
func on_lunge_out(b) -> void:
	for e in sim.enemies_of(b):
		if e.move == "" or e.phase != Blob.PH_WINDUP or float(e.mv.damage) <= 0.0 or str(e.mv.kind) not in ["cone", "back_cone", "circle", "dash"]:
			continue
		if FightStats.would_hit(sim, e, b, e.mv):
			dodgers[e.id] = {"mv": e.mv, "active": false, "who": b.id}

## Every tick: a foe you dodged that finished its active frames without hitting you becomes open for impact.opening_s.
func step(_dt: float) -> void:
	_watch_wedges()
	for id in dodgers.keys():
		var e = sim.blob_by_id(id)
		var rec: Dictionary = dodgers[id]
		var who = sim.blob_by_id(int(rec.who))
		if e == null or not e.alive or who == null or not who.alive:
			dodgers.erase(id)
			continue
		if e.move != "" and not is_same(e.mv, rec.mv):          # another attack: this one is over
			dodgers.erase(id)
			continue
		if e.move != "" and e.phase == Blob.PH_ACTIVE:
			rec["active"] = true
		if not bool(rec.active):
			if e.move == "":                                    # cancelled in its wind-up: no dodge to reward
				dodgers.erase(id)
			continue
		if e.move == "" or e.phase == Blob.PH_RECOVERY:
			dodgers.erase(id)
			var swallowed := false                              # layout 1: the invulnerable start of a dash swallowed the hit; it counts as dodged when I now stand outside the wedge
			var ia = who.rs.get("inv_abs", null)
			if e.hit_set.has(who.id) and ia != null and int(ia.id) == e.id and is_same(ia.mv, rec.mv) and not FightStats.would_hit(sim, e, who, rec.mv):
				swallowed = true
			if not e.hit_set.has(who.id) or swallowed:
				sim.events.append({"type": "dodge", "id": who.id, "foe": e.id, "pos": who.pos, "t": sim.time})
				open_foe(e, "dodge")
	for id in openings.keys():
		if float(openings[id]) <= sim.time:
			openings.erase(id)

## A move started (called from sim.start_move): the view hears wind-up ticks and whooshes from this.
func on_start(b, snap: Dictionary) -> void:
	sim.events.append({"type": "swing", "id": b.id, "move": str(snap.get("id", "")), "foe": b.team == "foe", "windup_s": float(snap.get("windup_s", 0.0)), "t": sim.time})
