extends RefCounted
## Test and evidence harness: a real Creature on flat ground, the G73 controller, the action layer and a
## ScriptedFeed standing in for the C world (no GDExtension needed).

const Morph := preload("res://locomotion/loco_morphology.gd")
const Ctl := preload("res://locomotion/loco_controller.gd")
const Adapter := preload("res://locomotion/loco_rig_adapter.gd")
const BodyMap := preload("res://actions/action_body_map.gd")
const Layer := preload("res://actions/action_layer.gd")
const Feed := preload("res://actions/action_feed.gd")
const Data := preload("res://actions/data/../action_data.gd")
const Rig := preload("res://actions/action_rig.gd")
const Scripted := preload("res://actions/test/scripted_feed.gd")
const Cards := preload("res://devtools/arena/beat_cards.gd")      # the card's mouth measure (lip gap, head length) is the one the tests use

var c
var desc: Dictionary
var morph
var ctl
var map
var layer
var feed
var sf
var dist := 4.0
var target_h := 1.2
var acc := 0.0
var sim_t := 0.0
var sig: Dictionary = {}
var ctx_extra: Dictionary = {}
var layer_on := true
var impacts: Array = []          # sim times of action_event("impact")
var events: Array = []
var pos := Vector3.ZERO
var yaw := 0.0
var vel := Vector3.ZERO
var speed_override := 0.0
var _raw: Dictionary
var eat_t0 := -1                    # sf.tick at which the scripted C eat action began (-1: not eating)
var food_pos := Vector3.ZERO
var genome_override: Dictionary = {}   # a body that is not a seed or a game/data file (the canon and zoo builds): set before build()

static func load_raw() -> Dictionary:
	return Data.load_all("res://actions/data")

static func load_all_from(dir: String) -> Dictionary:
	return Data.load_all(dir)

func build(parent: Node, seed_name: String, raw: Dictionary) -> void:
	_raw = raw
	c = Creature.new()
	parent.add_child(c)
	var seeds: Dictionary = Creature.seeds()
	if not genome_override.is_empty():
		c.load_genome(genome_override)
	elif seeds.has(seed_name):
		c.load_genome(seeds[seed_name])
	else:
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % seed_name.to_lower())))
	desc = Adapter.loco_describe(c, 1.0)
	morph = Morph.analyse(desc)
	ctl = Ctl.new(morph, func(_x, _z): return 0.0)
	ctl.reset(Vector3.ZERO, 0.0)
	map = BodyMap.from_rig(c, desc, morph)
	layer = Layer.new()
	layer.setup(map, raw, c, 0)
	layer.action_event.connect(func(n: String, d: Dictionary) -> void:
		events.append([sim_t, n, d])
		if n == "impact":
			impacts.append(sim_t))
	feed = Feed.new()
	sf = Scripted.new()
	sf.pos = [Vector2(0, 0), Vector2(0, dist)]
	sf.face = [Vector2(0, 1), Vector2(0, -1)]

func ctx() -> Dictionary:
	var tgt := {"id": 1, "pos": Vector3(0, 0, dist), "radius": 0.6, "height": target_h}
	var d := {"sig": sig.get(0, {}), "tick": sf.tick, "alpha": acc / 0.1, "pos": pos, "yaw": yaw, "speed": speed_override, "vel": vel, "target": tgt, "beat_phase": 0, "mode": ""}
	if eat_t0 >= 0:
		d["eat"] = {"mode": "act", "t": sf.tick - eat_t0, "target": 1, "kind": "carcass", "pos": food_pos}
	d.merge(ctx_extra, true)
	return d

## One rendered frame of dt seconds. The scripted C world ticks every 0.1 s.
func frame(dt: float) -> void:
	acc += dt
	var fresh: Dictionary = {}
	while acc >= 0.1 - 1e-9:
		acc -= 0.1
		sf.step()
		sig = feed.read(sf.prev, sf.cur, 0.0)
		fresh = sig
	var alpha := acc / 0.1
	sig = feed.read(sf.prev, sf.cur, alpha)
	# the feed delivers marks and events once, with the first read of a tick: keep them for this frame
	if not fresh.is_empty():
		for id in sig:
			if fresh.has(id):
				sig[id].events = fresh[id].events
				sig[id].marks = fresh[id].marks
	sim_t += dt
	ctl.step(dt, pos, yaw, vel)
	if layer_on:
		layer.update(dt, ctx())
		layer.apply(ctl.pose, dt)
	Adapter.loco_apply(c, ctl.pose, desc)
	if layer_on:
		Rig.apply_parts(c, ctl.pose.act)

func run(seconds: float, dt := 1.0 / 60.0) -> void:
	var n := int(round(seconds / dt))
	for i in n:
		frame(dt)

func soles() -> PackedVector3Array:
	var out := PackedVector3Array()
	for j in desc.leg_ids.size():
		out.append(c.legs[desc.leg_ids[j]].foot.global_position)
	return out

func bone_rotations() -> Array:
	var out := []
	for b in c.skeleton.get_bone_count():
		# mouth v3: the jaw is a bone but not a spine bone; its snap is a mouth action, not body motion (the spine speed limits do not apply to it)
		out.append(Quaternion.IDENTITY if b == int(c.jaw_bone) else c.skeleton.get_bone_pose_rotation(b))
	return out

func mouth_world() -> Vector3:
	return layer._mouth_world

## One bite of `ticks` wind-up ticks on entity 0, frame by frame (1/60 s), the HIT delivered in the last wind-up tick as the C world does. Returns the numbers of the mouth:
## {has_jaw, head_len, max_gap, share, t_first, t_full, hit_gap, after_max, wind_s, rows}; times in seconds from the first frame of the bite. Lip gap: BeatCards.lip_gap.
func jaw_bite(ticks: int) -> Dictionary:
	layer.idle_on = false
	sf.end_fight()
	run(0.3)
	sf.in_fight = true
	sf.begin(0, 0)
	sf.step()
	sf.fighters[0].plen = ticks
	sf.fighters[0]["wticks"] = ticks          # C reports the ticks the move runs with (a foe's bite winds up longer than the table, A222)
	var jp: Dictionary = Cards.jaw_part(c)
	var rows := []
	var hit_i := -1
	var sent := false
	var n := 0
	while n < 2400:
		n += 1
		var f: Dictionary = sf.fighters[0]
		if not sent and f.phase == 1 and f.ptick == f.plen - 1:
			sf.event(1, 0, 1, 0, 9.0)
			sent = true
		frame(1.0 / 60.0)
		var gap := Cards.lip_gap(jp.hooks.jaw) if not jp.is_empty() else 0.0
		if sent and hit_i < 0 and layer.paused():
			hit_i = rows.size()          # the first frame of the hit-pause: the frame the damage lands
		rows.append({"t": n / 60.0, "gap": gap})
		if sent and int(sf.fighters[0].move) < 0 and hit_i >= 0 and n > 20:
			break
	var out := {"has_jaw": not jp.is_empty(), "head_len": Cards.head_len(layer), "max_gap": 0.0, "share": 0.0, "t_first": -1.0, "t_full": -1.0, "hit_gap": -1.0, "after_max": 0.0, "hit_i": hit_i, "rows": rows.size(), "wind_s": ticks * 0.1}
	if jp.is_empty() or hit_i < 0:
		return out
	var mx := 0.0
	for i in hit_i:
		mx = maxf(mx, float(rows[i].gap))
	for i in range(hit_i, rows.size()):
		out.after_max = maxf(out.after_max, float(rows[i].gap))
	for i in rows.size():
		if out.t_first < 0.0 and rows[i].gap >= 0.1 * mx:
			out.t_first = rows[i].t
		if out.t_full < 0.0 and rows[i].gap >= 0.95 * mx:
			out.t_full = rows[i].t
	out.max_gap = mx
	out.share = mx / maxf(out.head_len, 0.01)
	out.hit_gap = rows[hit_i].gap
	return out

func jaw_node():
	for e in c.parts:
		if e.hooks.has("jaw") and e.hooks.jaw is Node3D:
			return e.hooks.jaw
	return null

func free_all() -> void:
	c.queue_free()
