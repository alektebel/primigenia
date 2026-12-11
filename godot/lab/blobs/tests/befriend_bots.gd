extends RefCounted
## Player stand-ins for the befriend brief: copy bots (perfect, forgetful, idle), gift bots (calm, rusher, idle) and the loop bots (with and without friends).
## They send what the mouse sends (sim.player_ctrl: click, lmb_down / lmb_up, rclick, cursor, mmb) so the pointer style and the bonding styles run exactly as in the lab.
## Each bond run returns {bonded, seconds (the attempt clock), outcome, ticks, misses}.

const Factory := preload("res://lab/blobs/core/factory.gd")
const ExpBots := preload("res://lab/blobs/tests/exp_bots.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const CopyBond := preload("res://lab/blobs/bonds/copy.gd")
const DT := 1.0 / 60.0

## The pointer style, layout 1, impact off (the bots test the bonds), one wild blob 14 m north of you; no auto restart.
static func arena(style: String, seed_value := 5, n_wild := 1) -> Dictionary:
	var made := Factory.make("pointer", "biter", "ground", seed_value, "bite_only", "wild", n_wild)
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("global.hit_pause_ms", 0)
	sim.tuning.set_value("global.pushback_m", 0)
	sim.bonding.set_style(style)
	return {"made": made, "sim": sim, "bc": sim.bonding}

static func result(sim, ticks: int) -> Dictionary:
	var o: Dictionary = sim.bonding.last
	return {"bonded": bool(o.get("bonded", false)), "seconds": float(o.get("seconds", -1.0)), "outcome": o, "ticks": ticks, "misses": int(o.get("misses", 0)), "running": not sim.bonding.att.is_empty()}

## Runs `fn(n)` before every tick until the attempt that started ends (or max_s). `fn` sets sim.player_ctrl.
static func run_until_done(sim, fn: Callable, max_s: float) -> Dictionary:
	var bc = sim.bonding
	var n := 0
	var started := false
	while n < int(max_s * 60.0):
		if not bc.att.is_empty():
			started = true
		elif started:
			break
		sim.player_ctrl = {}
		fn.call(n)
		sim.step(DT)
		sim.clear_events()
		n += 1
	return result(sim, n)

# ---- copy ---------------------------------------------------------------------------------------------------------------------

## The controls that perform gesture `g` for a bot at tick-phase `k` (0 = the first tick of the gesture). Returns {} once it is done; sets mem.busy while it goes on.
static func copy_gesture(sim, w, g: String, mem: Dictionary, how := "") -> Dictionary:
	var p = sim.player
	var to_w: Vector2 = (w.pos - p.pos).normalized()
	var left := Vector2(to_w.y, -to_w.x)
	match g:
		"left":
			return {"click": {"pos": p.pos + left * 2.5, "pick": -2}}
		"right":
			return {"click": {"pos": p.pos - left * 2.5, "pick": -2}}
		"dash":
			mem["dash_n"] = int(mem.get("dash_n", 0)) + 1
			return {"rclick": {"pos": p.pos + left * (3.0 if int(mem.dash_n) % 2 == 0 else -3.0)}}      # alternating sideways: it does not drift away
		"bow":
			mem["bow_t"] = 0.0
			return {"lmb_down": {"pos": p.pos, "pick": -2}}
		"spin":
			if how == "mmb":
				return {"mmb": true}
			mem["spin_a"] = atan2(0.0, 1.0)
			mem["spin_n"] = 0
			return {"cursor": p.pos + Vector2(3.0, 0.0)}
	return {}

## A copy bot. mode: "perfect" | "forgetful" (a wrong gesture 20 % of the time) | "idle" (does nothing after the greeting click).
static func copy(sim, mode := "perfect", max_s := 160.0, wrong_p := 0.2, spin_how := "", target = null) -> Dictionary:
	var bc = sim.bonding
	var w = target if target != null else sim.blobs[1]
	var mem := {"clicked": false, "last": -9.0, "i_done": -1, "busy": ""}
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	return run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		if att.is_empty():
			if not bool(mem.clicked):
				mem.clicked = true
				sim.player_ctrl = {"click": {"pos": w.pos, "pick": -2}}
			return
		if mode == "idle":
			return
		var p = sim.player
		if str(mem.busy) == "bow":
			mem.bow_t = float(mem.bow_t) + DT
			if float(mem.bow_t) >= 0.5:
				sim.player_ctrl = {"lmb_up": {"pos": p.pos}}
				mem.busy = ""
			return
		if str(mem.busy) == "spin":
			var a: float = float(mem.spin_a) + 0.12
			mem.spin_a = a
			mem.spin_n = int(mem.spin_n) + 1
			sim.player_ctrl = {"cursor": p.pos + Vector2(cos(a), sin(a)) * 3.0}
			if a > 0.12 * 50.0:
				mem.busy = ""
			return
		if str(att.ph) != "copy":
			mem.last = -9.0
			mem.i_done = -1
			return
		if float(att.ph_t) - float(mem.last) < 0.45:
			return
		var want: String = att.seq[int(att.i)]
		var g := want
		if mode == "forgetful" and rng.randf() < wrong_p:
			g = CopyBond.GESTURES[(CopyBond.GESTURES.find(want) + 1 + rng.randi() % 4) % 5]
		mem.last = att.ph_t
		mem.i_done = int(att.i)
		var c := copy_gesture(sim, w, g, mem, spin_how)
		if g == "bow":
			mem.busy = "bow"
		elif g == "spin" and spin_how != "mmb":
			mem.busy = "spin"
		sim.player_ctrl = c, max_s)

# ---- gift ---------------------------------------------------------------------------------------------------------------------

static func _step_click(p, dir: Vector2, k := 2.0) -> Dictionary:
	return {"click": {"pos": p.pos + dir.normalized() * k, "pick": -2}}

## A gift bot. mode: "calm" (plays the three steps: fetch, slow approach, put down, back off), "rusher" (runs at the creature, dashes inside its zone) | "idle" (J, then nothing).
static func gift(sim, mode := "calm", max_s := 240.0) -> Dictionary:
	var bc = sim.bonding
	var w = sim.blobs[1]
	var mem := {"s": "fetch", "last": -9.0, "fi": 0}
	if mode == "idle":
		bc.start()
	return run_until_done(sim, func(_n):
		if mode == "idle":
			return
		var att: Dictionary = bc.att
		var p = sim.player
		var tn = sim.tuning
		if sim.time - float(mem.last) < 0.4:
			return
		var s = bc.style()
		var d: float = p.pos.distance_to(w.pos)
		var toward: Vector2 = (w.pos - p.pos)
		match str(mem.s):
			"fetch":
				if bc.carried >= 0:
					mem.s = "approach"
					return
				var fi := -1
				for i in bc.fruits.size():
					if str(bc.fruits[i].state) == "ground":
						fi = i
						break
				if fi >= 0 and sim.time - float(mem.last) > 0.9:
					mem.last = sim.time
					sim.player_ctrl = {"click": {"pos": bc.fruits[fi].pos, "pick": -2}}
			"approach":
				if att.is_empty():
					mem.last = sim.time
					if mode == "rusher":
						sim.player_ctrl = {"click": {"pos": w.pos, "pick": -2}}
					else:
						sim.player_ctrl = {"click": {"pos": w.pos - toward.normalized() * 13.0, "pick": -2}}
					return
				var zone: float = s.zone_of(bc, att)
				mem.last = sim.time
				if mode == "rusher":
					if d < zone * 0.7:
						sim.player_ctrl = {"rclick": {"pos": w.pos}}
					else:
						sim.player_ctrl = {"click": {"pos": w.pos, "pick": -2}}
					if d < tn.get_f("gift.place_m") + 1.0:
						mem.s = "place"
					return
				if d > zone - 0.4:
					sim.player_ctrl = _step_click(p, toward, 2.0)
				elif float(att.trust) >= tn.get_f("gift.eat_trust"):
					mem.s = "place"
			"place":
				var q: Vector2 = w.pos - toward.normalized() * 3.5
				mem.last = sim.time
				if p.pos.distance_to(q) > tn.get_f("gift.reach_m") - 0.5 and mode != "rusher":
					sim.player_ctrl = _step_click(p, toward, 2.0)
				else:
					sim.player_ctrl = {"click": {"pos": q, "pick": -2}}
					mem.s = "back"
			"back":
				mem.last = sim.time
				var f: Dictionary = {}
				for ff in bc.fruits:
					if str(ff.state) == "dropped":
						f = ff
				if f.is_empty():
					if not att.is_empty() and int(att.gifts) >= int(mem.fi) + 1:
						mem.fi = int(mem.fi) + 1
						mem.s = "fetch"
					elif bc.carried >= 0 or bc.fruits.any(func(x): return str(x.state) == "carried"):
						mem.s = "approach"
					return
				if p.pos.distance_to(f.pos) < tn.get_f("gift.back_off_m") + 0.8:
					sim.player_ctrl = _step_click(p, p.pos - f.pos, 2.0) if mode != "rusher" else {}
		, max_s)

# ---- the loop ------------------------------------------------------------------------------------------------------------------

## The loop scenario with `friends` friends from the start (the friends you would have made), played by the careful pointer bot until the fight ends (or `max_s`).
static func loop_fight(seed_value: int, friends: int, kind := "careful", max_s := 90.0) -> Dictionary:
	var made := ExpBots.make("loop", seed_value)
	var sim = made.sim
	if friends != int(sim.config.n_friends):
		sim.config.n_friends = friends
		sim.reset_fight()
	return _fight_out(sim, kind, max_s)

static func _fight_out(sim, kind: String, max_s: float) -> Dictionary:
	var mem := {}
	while sim.fight.state == "on" and sim.fight.t < max_s:
		sim.player_ctrl = ExpBots.ctrl(sim, kind, mem)
		sim.step(DT)
		sim.clear_events()
	return {"sim": sim, "won": sim.fight.state == "won", "seconds": sim.fight.t, "hp_left": maxf(sim.player.hp, 0.0), "state": sim.fight.state}

## The whole loop: the perfect copy bot befriends both calm blobs, then the careful bot fights with them. Returns {won, friends, bond_seconds, ...}.
static func loop_full(seed_value: int, max_s := 90.0) -> Dictionary:
	var made := ExpBots.make("loop", seed_value)
	var sim = made.sim
	var secs: Array = []
	var reasons: Array = []
	for nm in ["calm1", "calm2"]:
		var w = null
		for b in sim.blobs:
			if b.name == nm:
				w = b
		if w == null or sim.bonding.style_id != "copy":
			break
		var r: Dictionary = copy(sim, "perfect", 80.0, 0.2, "", w)
		secs.append(float(r.seconds))
		reasons.append(str(r.outcome.get("reason", "")) + ("" if r.bonded else " [MISS]"))
	var out := _fight_out(sim, "careful", max_s)
	out["bond_seconds"] = secs
	out["reasons"] = reasons
	out["friends"] = sim.blobs.filter(func(b): return b.team == "friend").size()
	out["retry_won"] = false
	out["friends_retry"] = -1
	if not out.won:                                        # the retry: the friends carried over, so the fight starts with them at full health
		sim.reset_fight()
		out["friends_retry"] = sim.blobs.filter(func(b): return b.team == "friend").size()
		out["retry_won"] = bool(_fight_out(sim, "careful", max_s).won)
	return out
