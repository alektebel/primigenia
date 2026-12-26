extends SceneTree
# A263.2 (docs/briefs/opening-rules.md): the opening is a chase that a first-timer often wins and can lose. The real valley and the real C world, no frames.
# Three kinds of player, each a set of STARTING VALUES (nobody has been measured): how long until the first step, how far off they aim, how often they stop to look, from
# how near they try to click the scout and how often the click finds it. Caught = the egg falls before the scout is inside its mound.
#   godot --headless --path godot --script res://game/tests/opening_chase_test.gd [-- runs=60 trace]
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")
const Setup := preload("res://game/stage/stage_setup.gd")
const Profile := preload("res://game/stage/profile.gd")
const V_ATTACK := 5
const V_HEADING := 3
const LIMIT := 900
#               first step s   aim error deg  re-aims every s  stops to look  clicks from m  click finds it  sprints   must catch
const PLAYERS := {
	"first-timer": {"react": [3.0, 9.0], "aim": 35.0, "every": 1.5, "stop": 0.20, "click_m": 8.0, "hit": 0.5, "sprint": 0.0, "band": [0.50, 0.85]},
	"used to games": {"react": [1.5, 4.0], "aim": 20.0, "every": 0.8, "stop": 0.05, "click_m": 14.0, "hit": 0.7, "sprint": 0.0, "band": [0.85, 1.0]},
	"practised": {"react": [0.5, 1.5], "aim": 8.0, "every": 0.4, "stop": 0.0, "click_m": 20.0, "hit": 0.9, "sprint": 1.0, "band": [0.95, 1.0]},
}
# How it is counted (coordinator, 2026-12-26): a first-timer's band is judged on the three seeds together. With 60 runs a seed at about 80 % one seed moves by some 5 points from chance alone
# (sqrt(.8 * .2 / 60)), so 85 against 88 on one seed says nothing. Per seed only a wide guard, for a seed that is broken. STARTING VALUES.
const TOGETHER := ["first-timer"]
const SEED_GUARD := [0.40, 0.95]
var all_runs := {}                 # who -> [caught, runs] over the seeds
var runs := 60
var trace := false
var failed := 0
var w: CporeWorld

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed += 0 if ok else 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("runs="):
			runs = int(a.substr(5))
		trace = trace or a == "trace"
	var manifest := Profile.load_json("res://game/data/parts.json")
	var player := Profile.from_studio(Profile.load_json("res://game/data/starters/e_first.json"), manifest)
	for seed_n in [1, 7, 42]:
		var entry: Dictionary = Cache.build(Cache.game_params(seed_n, "greybox"), CporeTerrain.new(), "", false)
		var data := Data.new()
		data.setup(entry, false)
		w = CporeWorld.new()
		w.set_field(entry)
		w.reset({"terrain": 2})
		var setup: Dictionary = Setup.build(data, seed_n, player.profile, Setup.garfio_profile(manifest), true, w, true, false, {}, true)
		setup["pointer"] = 1
		_start(setup, seed_n)
		for who: String in PLAYERS:
			_level(who, PLAYERS[who], setup, seed_n)
	for who: String in all_runs:
		var got: float = float(all_runs[who][0]) / all_runs[who][1]
		check(got >= PLAYERS[who].band[0] and got <= PLAYERS[who].band[1], "chase, the three seeds together, %s: caught %d of %d (%.0f %%; asked %.0f to %.0f)" % [who, all_runs[who][0], all_runs[who][1], got * 100.0, PLAYERS[who].band[0] * 100.0, PLAYERS[who].band[1] * 100.0])
	quit(1 if failed else 0)

func _mound(s: Dictionary) -> Dictionary:
	return s.nests.filter(func(n): return String(n.kind) == "raider")[0]

## The hand-over from the film: at tick 0 the player looks at the thief. And who never moves loses the egg.
func _start(setup: Dictionary, seed_n: int) -> void:
	w.reset(setup)
	var s: Dictionary = w.state()
	var me: Dictionary = s.entities[0]
	var e: Dictionary = s.entities[_thief(s)]
	var off := absf(rad_to_deg(Vector2(float(me.fx), float(me.fz)).angle_to(Vector2(float(e.x) - float(me.x), float(e.z) - float(me.z)))))
	check(off < 1.0, "start seed=%d: the player looks at the thief at tick 0 (%.3f degrees off)" % [seed_n, off])
	var t := 0
	while int(_mound(s).raid_kind) == 2 and t < LIMIT:
		w.step({})
		s = w.state()
		t += 1
	check(int(_mound(s).eggs_held) == 1 and t < LIMIT, "start seed=%d: who stands still loses the egg, at %.1f s" % [seed_n, t / 10.0])

func _thief(s: Dictionary) -> int:
	return int(range(1, s.entities.size()).filter(func(i): return (int(_mound(s).raiders) >> (i - 1)) & 1)[0])

func _level(who: String, p: Dictionary, setup: Dictionary, seed_n: int) -> void:
	var caught := []
	var bites := []
	var back := 0
	var deaths := 0
	for k in runs:
		w.reset(setup)
		var r := _chase(p, hash([who, seed_n, k]))
		if r.t >= 0:
			caught.append(r.t / 10.0)
		if r.bite >= 0.0:
			bites.append(r.bite)
		deaths += int(r.dead)
		back += int(r.near)
	caught.sort()
	bites.sort()
	var share := float(caught.size()) / runs
	var line := "chase seed=%d %s: caught %d of %d (%.0f %%), after %s; first bite on it in %d runs, median %.1f s; dead %d, caught within 20 m of the mound %d" % [seed_n, who, caught.size(), runs, share * 100.0,
		"-" if caught.is_empty() else "%.1f s (median), %.1f to %.1f" % [caught[caught.size() / 2], caught[0], caught[-1]], bites.size(), bites[bites.size() / 2] if not bites.is_empty() else -1.0, deaths, back]
	var band: Array = SEED_GUARD if who in TOGETHER else p.band
	check(share >= band[0] and share <= band[1], line)
	var sum: Array = all_runs.get(who, [0, 0])
	all_runs[who] = [sum[0] + caught.size(), sum[1] + runs]

func _chase(p: Dictionary, seed_n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var s: Dictionary = w.state()
	var thief := _thief(s)
	var hp := float(s.entities[thief].hp)
	var bite := -1.0
	var wait := rng.randf_range(p.react[0], p.react[1]) * 10.0
	var aim_at := 0
	var click_at := 0
	var order := {}
	var clicked := false
	for t in LIMIT:
		var m := _mound(s)
		var me: Dictionary = s.entities[0]
		var e: Dictionary = s.entities[thief]
		var to := Vector2(float(e.x) - float(me.x), float(e.z) - float(me.z))
		if trace and t % 20 == 0:
			print("   t=%d me (%.0f,%.0f) scout (%.0f,%.0f) %.1f m active %d" % [t, me.x, me.z, e.x, e.z, to.length(), s.active])
		if bite < 0.0 and float(e.hp) < hp:
			bite = t / 10.0
		if int(m.food_left) == 1:
			return {"bite": bite, "t": t, "dead": false, "near": Vector2(float(m.food_x) - float(m.x), float(m.food_z) - float(m.z)).length() < 20.0}
		if int(m.raid_kind) != 2:
			return {"bite": bite, "t": -1, "dead": false, "near": false}
		if bool(me.get("dead", false)) or int(s.respawn_ticks) > 0:
			return {"bite": bite, "t": -1, "dead": true, "near": false}
		order = order if t >= wait else {}
		if int(s.active) >= 0:
			order = {"verb": V_ATTACK, "target": int(s.active) + 1, "move": 0} if t % 6 == 0 else {}
		elif t >= wait and not clicked:
			if t >= aim_at:
				aim_at = t + int(p.every * 10.0)
				var dir := to.normalized().rotated(deg_to_rad(rng.randf_range(-p.aim, p.aim)))
				order = {} if rng.randf() < p.stop else {"verb": V_HEADING, "hx": int(dir.x * 32767.0), "hz": int(dir.y * 32767.0), "sprint": 0}
				if order.is_empty():
					order = {"verb": 1}
			if to.length() <= p.click_m and t >= click_at:
				click_at = t + 10
				if rng.randf() < p.hit:                  # the order runs after it by itself from here
					clicked = true
					order = {"verb": V_ATTACK, "target": thief, "move": 0, "sprint": 0}
		elif clicked:
			order = {}
		w.set_run(p.sprint > 0.0 and t >= wait)
		w.step(order)
		s = w.state()
	return {"bite": bite, "t": -1, "dead": false, "near": false}
