extends RefCounted
## Player stand-ins for the bond tests: a perfect bot per bonding style (it knows the rules and plays them well), a bot that does nothing, and a bot that does
## the wrong thing. They drive the same sim through the same calls as the keys: sim.player_ctrl for movement and attacks, sim.bonding.on_key() for keys.
## Each returns {bonded, seconds, outcome, ticks}. `seconds` is the attempt clock of the bond (the time to bond, from J).

const Factory := preload("res://lab/blobs/core/factory.gd")
const U := preload("res://lab/blobs/core/brain_util.gd")
const DT := 1.0 / 60.0

## A quiet arena: one wild blob 14 m north of you, the bonding style on, no auto restart.
static func arena(style: String, seed_value := 5, kit := "biter", n_foes := 1, foe_brain := "wild") -> Dictionary:
	var made := Factory.make("melee", kit, "ground", seed_value, "bite_only", foe_brain, n_foes)
	var sim = made.sim
	sim.auto_reset = false
	sim.tuning.set_value("gift.classic", 1)                      # the stage 3 tests play the earlier gift rules; the three-step gift is tested in test_blob_lab_befriend.gd
	sim.bonding.set_style(style)
	return {"made": made, "sim": sim, "bc": sim.bonding}

static func result(sim, ticks: int) -> Dictionary:
	var bc = sim.bonding
	var o: Dictionary = bc.last
	return {"bonded": bool(o.get("bonded", false)), "seconds": float(o.get("seconds", -1.0)), "outcome": o, "ticks": ticks, "running": not bc.att.is_empty()}

static func run_until_done(sim, step_fn: Callable, max_s: float) -> Dictionary:
	var bc = sim.bonding
	var n := 0
	while n < int(max_s * 60.0):
		if bc.att.is_empty() and n > 0:
			break
		step_fn.call(n)
		sim.step(DT)
		sim.clear_events()
		n += 1
	return result(sim, n)

# ---- song -----------------------------------------------------------------------------------------------------------------

## err: seconds added to every press (0 = exact). mode: "perfect" | "idle" | "wrong_lane".
## fit: keep each press inside the Good window of its own note (a crowded note has a narrower one).
static func song(sim, mode := "perfect", err := 0.0, max_s := 120.0, fit := false) -> Dictionary:
	var bc = sim.bonding
	bc.start()
	return run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		if att.is_empty() or mode == "idle":
			return
		for n in att.round.ans:
			var tp: float = float(n.t) + (minf(err, 0.9 * float(n.gw)) if fit else err)
			if not n.has("pressed") and n.res == "" and tp >= float(att.t) and tp < float(att.t) + DT:
				n["pressed"] = true
				var lane: int = int(n.lane) if mode != "wrong_lane" else 1 - int(n.lane)
				bc.on_key(str(lane + 1), tp), max_s)

# ---- mirror ---------------------------------------------------------------------------------------------------------------

const MIRROR_KEY := {"hop": "1", "bow": "2", "spin": "3", "left": "q", "right": "e"}

static func mirror(sim, mode := "perfect", max_s := 120.0) -> Dictionary:
	var bc = sim.bonding
	bc.start()
	var st := {"last": -9.0}
	return run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		if att.is_empty() or mode == "idle":
			return
		if str(att.ph) == "copy" and float(att.ph_t) - float(st.last) > 0.5 and int(att.i) < att.seq.size():
			var want: String = att.seq[int(att.i)]
			var k: String = MIRROR_KEY[want]
			if mode == "wrong":
				k = MIRROR_KEY[["hop", "bow", "spin", "left", "right"][(["hop", "bow", "spin", "left", "right"].find(want) + 1) % 5]]
			st.last = att.ph_t
			bc.on_key(k, bc.now(0.5))
		if str(att.ph) != "copy":
			st.last = -9.0, max_s)

# ---- gift -----------------------------------------------------------------------------------------------------------------

## A small walker: moves the player to `target` (gait 0 inside 14 m of the wild, run outside) and says when it is there.
static func walk_to(sim, w, target: Vector2, force_gait := -1, face = null) -> bool:
	var p = sim.player
	var d: Vector2 = target - p.pos
	if d.length() < 0.35:
		sim.player_ctrl = {"face": face} if face != null else {}
		return true
	var gait := 1 if p.pos.distance_to(w.pos) > 14.0 else 0
	if force_gait >= 0:
		gait = force_gait
	sim.player_ctrl = {"move": d.normalized(), "gait": gait}
	if face != null:
		sim.player_ctrl["face"] = face
	return false

static func gift(sim, mode := "perfect", max_s := 160.0) -> Dictionary:
	var bc = sim.bonding
	var w = sim.blobs[1]
	var st := {"s": "food", "wait": 0.0, "gifts": 0, "drops": 0}
	bc.start()
	return run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		if att.is_empty():
			sim.player_ctrl = {}
			return
		if mode == "idle":
			return
		if mode == "sprint":                                  # build a little trust standing still, then sprint at it
			if float(att.trust) >= 8.0:
				st["rush"] = true
			if not st.has("rush"):
				var side: Vector2 = w.pos + Vector2(8.5, 0)
				if walk_to(sim, w, side):
					sim.player.yaw = 0.0
			else:
				sim.player_ctrl = {"move": (w.pos - sim.player.pos).normalized(), "gait": 2}
			return
		var f = bc.food
		var cf: float = bc.style().comfort(bc, att)
		if OS.get_environment("BOND_TRACE") != "" and int(_n) % 60 == 0:
			print("t=%.0f st=%s trust=%.1f cf=%.1f player=%s w=%s posture=%s food=%s mood=%s" % [att.t, st.s, att.trust, cf, sim.player.pos.snappedf(0.1), w.pos.snappedf(0.1), att.posture, str(f.state) if f != null else "-", w.mood])
		match st.s:
			"food":
				if f == null:
					return
				if str(f.state) == "carried":
					st.s = "side"
				elif sim.player.pos.distance_to(f.pos) < 1.5:
					sim.player_ctrl = {}
					bc.on_key("e", 0.0)
					st.s = "side"
				else:
					walk_to(sim, w, f.pos)
			"side":
				var sign := 1.0 if sim.player.pos.x >= w.pos.x else -1.0
				var spot: Vector2 = w.pos + Vector2(sign * (cf + 0.5), 0.0)
				if walk_to(sim, w, spot, -1, 0.0 if sign > 0.0 else PI):
					st.wait += DT
					var cap: float = bc.sim.tuning.get_f("gift.wait_cap") if int(att.gifts) == 0 else 100.0
					if float(att.trust) >= minf(cap, 100.0) - 0.5 or st.wait > 12.0 or (int(att.gifts) > 0 and st.wait > 1.0):
						st.s = "close"
						st.wait = 0.0
			"close":
				var sign2 := 1.0 if sim.player.pos.x >= w.pos.x else -1.0
				var q: Vector2 = w.pos + Vector2(sign2 * cos(0.96), -sin(0.96)) * (cf - 0.2)
				if walk_to(sim, w, q, 0):
					bc.on_key("e", 0.0)
					var away0: Vector2 = (sim.player.pos - w.pos).normalized()
					st["retreat"] = sim.player.pos + away0 * 6.0
					st.s = "back"
			"back":
				walk_to(sim, w, st.retreat, 0)
				if f != null and str(f.state) == "eaten" or att.eating:
					st.s = "wait_eat"
			"wait_eat":
				sim.player_ctrl = {}
				if bc.food != null and str(bc.food.state) == "ground":
					st.s = "food"
				elif bc.food != null and str(bc.food.state) == "dropped" and not att.eating:
					st.s = "food"
		, max_s)

# ---- playfight ------------------------------------------------------------------------------------------------------------

static func playfight(sim, mode := "perfect", max_s := 120.0) -> Dictionary:
	var bc = sim.bonding
	var w = sim.blobs[1]
	bc.start()
	return run_until_done(sim, func(_n):
		var att: Dictionary = bc.att
		var p = sim.player
		if att.is_empty() or mode == "idle":
			sim.player_ctrl = {}
			return
		var u: Vector2 = U.to(p, w)
		var g: float = sim.gap(p, w)
		var face := atan2(u.x, u.y)
		if mode == "hard":                                    # always the biggest move, always at it
			var ctrl := {"move": u if g > 1.0 else Vector2.ZERO, "gait": 1, "face": face}
			if g < 2.5:
				ctrl["fire"] = 0
			sim.player_ctrl = ctrl
			return
		match str(att.ph):
			"engage":
				var ctrl2 := {"face": face, "gait": 0}
				if g > 1.0:
					ctrl2["move"] = u
				if w.move != "" and w.phase == 1 and p.move == "" and g < 1.7 and float(att.t) - float(att.last_attack) < 0.25:
					ctrl2["fire"] = 0
				sim.player_ctrl = ctrl2
			"back":
				sim.player_ctrl = {"move": (-u if g < 4.0 else Vector2.ZERO), "face": face, "gait": 0}
			_:
				sim.player_ctrl = {"move": u if g > 1.0 else Vector2.ZERO, "face": face, "gait": 1}
		, max_s)
