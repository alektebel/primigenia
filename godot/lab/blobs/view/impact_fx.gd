extends Node
## The impact pass, the part you see and hear (docs/briefs/blob-lab-impact.md, LAB-4). Nothing here changes the fight: it reads the events core/impact.gd makes
## ({impact, swing, dodge, opening}) and the blobs, and draws or plays. Naive on purpose (A229, function first): squash and stretch springs, a burst of small
## balls, an arc or a streak on the ground, damage numbers, camera trauma, a kill slow motion, short sounds, the health-bar chunk that drains.
## The lab owns one of these (lab.fx). With impact off every call is a no-op, nothing is drawn and Engine.time_scale is 1.
## Sounds: the project's own (res://audio/sounds/ hit hurt death dodge spit click) are reused; the lunge whoosh, the heavy thump and the opening ping are generated here.

const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const Blob := preload("res://lab/blobs/core/blob.gd")

const SPRING_K := 900.0          # omega 30 rad/s: a bounce every 0.21 s
const SPRING_C := 21.0           # damping ratio 0.35: two visible bounces, then still
const POOL := 64
const GOLD := Color(1.0, 0.82, 0.15)
const RATE := 22050

var lab
var sim
var trauma := 0.0
var zoom := 0.0                  # 0..1, the zoom punch (decays in 0.25 s)
var slow_until_ms := 0
var target_pulse := 0.0          # 0..1: the target ring pulses on each bite
var springs := {}                # blob id -> {sv: [x, v], sf: [x, v], phase: int, move: String}
var bars := {}                   # blob id -> {last, trail, hold, from, drain, shake}
var parts: Array = []            # {node, vel: Vector3, life, max}
var trails: Array = []           # {kind, a, b, yaw, r, arc, t, life}
var combo_pop := 0.0             # seconds since the hit counter last grew
var last_combo := 0
var rng := RandomNumberGenerator.new()          # the view's own: never the sim's
var pool: Array = []
var pool_i := 0
var players: Array = []
var streams := {}
var next_player := 0
var t_now := 0.0

func build(l) -> void:
	lab = l
	sim = l.sim
	rng.seed = 12345
	_make_sounds()
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func on() -> bool:
	return sim != null and sim.impact.on()

func f(name: String) -> float:
	return sim.tuning.get_f("impact." + name)

# ---- events -------------------------------------------------------------------------------------------------------------------

func on_events(events: Array) -> void:
	if not on():
		return
	for e in events:
		match str(e.type):
			"impact": _impact(e)
			"swing": _swing(e)
			"dodge":
				_pop("DODGE", e.pos, Color(0.5, 0.95, 1.0), 17, 0.9)
				_play("dodge", 1.0, 0.8)
			"friend_hit":                                               # a small green pop where a friend bit
				_pop("bite", e.pos, Color(0.4, 1.0, 0.5), 15, 0.5, 1.6)
			"friend_weak":                                              # a friend under 25 %: a sound (the "!" is drawn by the HUD)
				_play("hurt", 1.6, 0.9)
			"quake":                                                    # the titan lands a foot, a bite or hits a rock
				trauma = minf(trauma + 0.5 * float(e.k), 1.0)
				_play("thump", 0.6, 1.0)
			"step":
				trauma = minf(trauma + sim.tuning.get_f("titan.shake_k"), 1.0)
				_play("thump", 0.45, 0.5)
			"titan_attack":
				_play("click", 0.7, 0.8)
			"opening":                                                  # fix 1: loud. A big gold OPEN over the foe, a two-note chime, the ring below shrinks over the window
				var o = sim.blob_by_id(int(e.id))
				if o != null:
					_pop("OPEN", o.pos, GOLD, 36, 1.0, o.height() + 0.4)
				_play("open", 1.0, 1.0)
				trauma = minf(trauma + 0.12, 1.0)

func _impact(e: Dictionary) -> void:
	var att = sim.blob_by_id(int(e.att))
	var d = sim.blob_by_id(int(e.def))
	if d == null:
		return
	var cls := str(e.cls)
	var big: bool = cls != "light"
	# squash and stretch: the victim squashes and wobbles back (the spring), the attacker stretches toward it
	var k := f("squash")
	if k > 0.0:
		_spring(d.id).sv[0] = (0.6 if cls == "lunge" else (0.5 if big else 0.35)) * k
		_spring(d.id).sv[1] = 0.0
		if att != null:
			_spring(att.id).sf[0] = 0.3 * k
			_spring(att.id).sf[1] = 0.0
	# flash is the sim's (impact.flash_ms); the burst of balls at the contact point in the victim's colour
	var n := int(f("burst_n"))
	var cp: Vector2 = e.pos
	var base := Vector3(cp.x, Arena.ground_y(cp.x, cp.y) + d.height() * 0.55, cp.y)
	var dir: Vector2 = e.dir
	for i in n:
		var sp := rng.randf_range(2.0, 5.0) * (1.5 if big else 1.0)
		var side := rng.randf_range(-1.0, 1.0)
		var v := Vector3(dir.x * sp * 0.7 + dir.y * side * sp * 0.6, rng.randf_range(1.5, 4.0), dir.y * sp * 0.7 - dir.x * side * sp * 0.6)
		_particle(base, v, d.color() if i % 3 != 0 else Color(1, 1, 1), rng.randf_range(0.3, 0.5))
	# a brief arc for a bite, a streak for a lunge
	if att != null:
		if cls == "lunge":
			trails.append({"kind": "streak", "a": att.pos - dir * 3.0, "b": att.pos + dir * 0.3, "t": sim.time, "life": 0.25})
		else:
			trails.append({"kind": "arc", "a": att.pos, "yaw": att.yaw, "r": maxf(att.r + 1.2, 1.2), "t": sim.time, "life": 0.18, "col": Color(1, 1, 1)})
	# the damage number at the contact point: bigger and yellow for charged, red for damage to you
	if f("numbers") > 0.0 and float(e.dmg) > 0.0:
		var col := Color(1, 1, 1)
		var size := 18
		if bool(e.to_player):
			col = Color(1.0, 0.25, 0.2)
			size = 24
		elif bool(e.charged) or big:
			col = Color(1.0, 0.9, 0.2)
			size = 30 if bool(e.charged) else 26
		_pop("%d" % int(round(float(e.dmg))), cp, col, size, 0.6, d.height() * 0.8)
	# the camera: trauma, a zoom punch on a heavy hit, slow motion on a kill
	var involved: bool = (att != null and att == sim.player) or d == sim.player
	if involved:
		var tr := f("trauma_heavy") if big else f("trauma_light")
		if bool(e.to_player):
			tr = maxf(tr, f("trauma_hurt"))
		trauma = minf(trauma + tr, 1.0)
		if big:
			zoom = 1.0
		if bool(e.kill) and f("slowmo_s") > 0.0:
			slow_until_ms = Time.get_ticks_msec() + int(f("slowmo_s") * 1000.0)
	if att == sim.player:
		target_pulse = 1.0
	# the health bar: a heavy hit shakes it
	var b := _bar(d)
	if big:
		b.shake = 0.25
	# sound
	if bool(e.kill):
		_play("death", 1.0, 1.0)
	elif bool(e.to_player):
		_play("hurt", 1.0, 1.0)
	else:
		_play("hit", 0.75 if cls == "lunge" else (0.85 if big else 1.1), 1.0)
	if big:
		_play("thump", 1.0, 1.0)

func _swing(e: Dictionary) -> void:
	var id := str(e.move)
	var b = sim.blob_by_id(int(e.id))
	if b == null:
		return
	if bool(e.foe):
		_play("click", 1.5, 0.45)                           # a foe's wind-up tick
		return
	match id:
		"lunge", "leap":
			_play("whoosh", 1.0, 0.9)
			var st: Dictionary = b.rs.get("pt", {})
			var a: Dictionary = st.get("act", {}) if st.get("act", null) != null else {}
			if id == "lunge" and a.has("dir"):
				trails.append({"kind": "streak", "a": b.pos, "b": b.pos + (a.dir as Vector2) * minf(float(a.left), 8.0), "t": sim.time, "life": 0.3})
			if k_on():
				var sf: Array = _spring(b.id).sf
				sf[0] = 0.35 * f("squash")
				sf[1] = 0.0
		"spit":
			_play("spit", 1.0, 0.8)

func k_on() -> bool:
	return f("squash") > 0.0

# ---- per frame ----------------------------------------------------------------------------------------------------------------

func frame(dt: float) -> void:
	if not on():
		if Engine.time_scale != 1.0:
			Engine.time_scale = 1.0
		trauma = 0.0
		zoom = 0.0
		return
	t_now += dt
	trauma = maxf(trauma - f("trauma_decay") * dt, 0.0)
	zoom = maxf(zoom - dt / 0.25, 0.0)
	target_pulse = maxf(target_pulse - dt / 0.2, 0.0)
	combo_pop += dt
	if sim.impact.combo != last_combo:
		if sim.impact.combo > last_combo:
			combo_pop = 0.0
		last_combo = sim.impact.combo
	var ts := f("slowmo_scale") if Time.get_ticks_msec() < slow_until_ms else 1.0
	if Engine.time_scale != ts:
		Engine.time_scale = ts
	_frame_springs(dt)
	_frame_particles(dt)
	_frame_bars(dt)
	trails = trails.filter(func(t): return sim.time - float(t.t) < float(t.life))

func _spring(id: int) -> Dictionary:
	if not springs.has(id):
		springs[id] = {"sv": [0.0, 0.0], "sf": [0.0, 0.0], "phase": 0, "move": ""}
	return springs[id]

func _step_spring(s: Array, dt: float) -> void:
	var n := maxi(1, int(ceil(dt / (1.0 / 120.0))))
	var h := dt / float(n)
	for i in n:
		var a: float = -SPRING_K * float(s[0]) - SPRING_C * float(s[1])
		s[1] = float(s[1]) + a * h
		s[0] = float(s[0]) + float(s[1]) * h

func _frame_springs(dt: float) -> void:
	var k := f("squash")
	for b in sim.blobs:
		var sp := _spring(b.id)
		if k > 0.0 and b.alive:
			if b.move != "":                                        # the attacker stretches as the move turns active and squashes in recovery
				if b.phase == Blob.PH_ACTIVE and (int(sp.phase) != Blob.PH_ACTIVE or str(sp.move) != b.move):
					sp.sf[0] = maxf(float(sp.sf[0]), 0.28 * k)
					sp.sf[1] = 0.0
				elif b.phase == Blob.PH_RECOVERY and int(sp.phase) != Blob.PH_RECOVERY:
					sp.sf[0] = -0.2 * k
					sp.sf[1] = 0.0
			sp.phase = b.phase if b.move != "" else 0
			sp.move = b.move
		_step_spring(sp.sv, dt)
		_step_spring(sp.sf, dt)

## The body of blob `b` for this frame: squash and stretch springs, a foe's wind-up pulling back. Called by view3d after it set scale and position.
func apply_body(b, body: MeshInstance3D, n: Dictionary) -> void:
	if not on() or not b.alive or b.down > 0.0:
		return
	var sp := _spring(b.id)
	var sv: float = float(sp.sv[0]) * 0.6
	var sf: float = float(sp.sf[0])
	var sc := body.scale
	var x := (1.0 + sv * 0.5) * (1.0 - sf * 0.35)
	var y := (1.0 - sv) * (1.0 - sf * 0.35)
	var z := (1.0 + sv * 0.5) * (1.0 + sf)
	body.scale = Vector3(sc.x * clampf(x, 0.5, 1.6), sc.y * clampf(y, 0.5, 1.6), sc.z * clampf(z, 0.5, 1.6))
	body.position.y = float(n.h) * 0.5 * body.scale.y                   # the feet stay on the ground while it squashes
	if sim.impact.opening_left(b) > 0.0:                                 # an open foe leans forward and hangs
		var left: float = sim.impact.opening_left(b)
		var el: float = f("opening_s") - left
		body.rotation_degrees.x = 24.0 * clampf(el / 0.15, 0.0, 1.0) * clampf(left / 0.2, 0.0, 1.0)
		body.position.z += 0.25 * b.r / 0.6
	if b.move != "" and b.phase == Blob.PH_WINDUP and float(b.mv.windup_s) > 0.0:       # the body pulls back before the strike
		var p := clampf(b.t / float(b.mv.windup_s), 0.0, 1.0)
		body.position.z -= (1.0 - pow(1.0 - p, 2.0)) * 0.35 * b.r / 0.6

func _particle(at: Vector3, vel: Vector3, col: Color, life: float) -> void:
	if pool.is_empty():
		for i in POOL:
			var mi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.08
			sph.height = 0.16
			sph.radial_segments = 6
			sph.rings = 3
			mi.mesh = sph
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = m
			mi.visible = false
			lab.view.add_child(mi)
			pool.append(mi)
	var mi: MeshInstance3D = pool[pool_i % POOL]
	pool_i += 1
	for q in parts:
		if q.node == mi:
			parts.erase(q)
			break
	mi.visible = true
	mi.position = at
	mi.scale = Vector3.ONE
	(mi.material_override as StandardMaterial3D).albedo_color = col
	parts.append({"node": mi, "vel": vel, "life": life, "max": life})

func _frame_particles(dt: float) -> void:
	var keep: Array = []
	for q in parts:
		q.life = float(q.life) - dt
		var mi: MeshInstance3D = q.node
		if float(q.life) <= 0.0:
			mi.visible = false
			continue
		q.vel = (q.vel as Vector3) + Vector3(0, -9.0, 0) * dt
		mi.position += (q.vel as Vector3) * dt
		var s := 0.4 + 0.6 * float(q.life) / float(q.max)
		mi.scale = Vector3(s, s, s)
		keep.append(q)
	parts = keep

func _bar(b) -> Dictionary:
	if not bars.has(b.id):
		bars[b.id] = {"last": b.hp, "trail": b.hp, "hold": 0.0, "from": b.hp, "drain": 1.0, "shake": 0.0}
	return bars[b.id]

func _frame_bars(dt: float) -> void:
	var live := {}
	for b in sim.blobs:
		live[b.id] = true
		var s := _bar(b)
		if b.hp < float(s.last) - 0.001:
			s.trail = maxf(float(s.trail), float(s.last))        # the lost chunk stays white ...
			s.hold = 0.12
			s.drain = 0.0
			s.from = s.trail
		elif b.hp > float(s.last) + 0.001:
			s.trail = b.hp
			s.from = b.hp
		s.last = b.hp
		s.shake = maxf(float(s.shake) - dt, 0.0)
		if float(s.hold) > 0.0:
			s.hold = float(s.hold) - dt
		elif float(s.trail) > b.hp:
			s.drain = minf(float(s.drain) + dt / maxf(f("hp_drain_s"), 0.05), 1.0)      # ... then drains in hp_drain_s
			var k: float = 1.0 - pow(1.0 - float(s.drain), 2.0)
			s.trail = lerpf(float(s.from), b.hp, k)
	for id in bars.keys():
		if not live.has(id):
			bars.erase(id)

## What the HUD draws for one health bar: {frac, trail, shake_x, low (0..1 pulse), pulse}
func bar_state(b) -> Dictionary:
	var s := _bar(b)
	var frac := clampf(b.hp / maxf(b.hp_max, 1.0), 0.0, 1.0)
	var low: bool = b.alive and frac < f("vignette_hp")
	return {"frac": frac, "trail": clampf(float(s.trail) / maxf(b.hp_max, 1.0), 0.0, 1.0), "shake": sin(t_now * 90.0) * 5.0 * clampf(float(s.shake) / 0.25, 0.0, 1.0),
			"low": low, "pulse": 0.5 + 0.5 * sin(t_now * 9.0) if low else 0.0}

## The vignette alpha (0 when your health is not low).
func vignette() -> float:
	var p = sim.player
	if not on() or p == null or not p.alive:
		return 0.0
	var frac: float = p.hp / maxf(p.hp_max, 1.0)
	var lim := f("vignette_hp")
	if frac >= lim:
		return 0.0
	return (0.25 + 0.2 * sin(t_now * 7.0)) * clampf(1.0 - frac / lim * 0.6, 0.0, 1.0)

# ---- camera -------------------------------------------------------------------------------------------------------------------

## {offset: Vector3 (camera local), roll: radians, fov_add: degrees}. Shake is trauma squared, capped, scaled by impact.shake (0 = none).
func camera() -> Dictionary:
	if not on():
		return {"offset": Vector3.ZERO, "roll": 0.0, "fov_add": 0.0}
	var k := f("shake") * trauma * trauma
	var t := t_now
	var off := Vector3(sin(t * 47.0 + 1.3), sin(t * 59.0 + 2.1), 0.0) * f("shake_m") * k
	var roll := deg_to_rad(f("shake_deg")) * sin(t * 41.0 + 0.4) * k
	return {"offset": off, "roll": roll, "fov_add": -f("zoom_punch") * zoom * zoom}

# ---- ground shapes (called by view3d inside its shapes mesh) -------------------------------------------------------------------

func draw(view) -> void:
	if not on():
		return
	for t in trails:
		var a := clampf(1.0 - (sim.time - float(t.t)) / float(t.life), 0.0, 1.0)
		if str(t.kind) == "streak":
			var p0: Vector2 = t.a
			var p1: Vector2 = t.b
			view._ribbon(PackedVector2Array([p0, p0.lerp(p1, 0.5)]), Color(1, 1, 1, 0.25 * a), 0.12, false, 0.05)
			view._ribbon(PackedVector2Array([p0.lerp(p1, 0.5), p1]), Color(1, 0.95, 0.6, 0.8 * a), 0.4 * a + 0.1, false, 0.05)
		else:
			var pts := PackedVector2Array()
			var c: Vector2 = t.a
			for i in 13:
				var ang: float = float(t.yaw) - 0.7 + 1.4 * float(i) / 12.0
				pts.append(c + Vector2(sin(ang), cos(ang)) * float(t.r))
			view._ribbon(pts, Color(1, 1, 1, 0.85 * a), 0.16 * a + 0.04, false, 0.06)
	for b in sim.blobs:
		if b.alive and sim.impact.opening_left(b) > 0.0:         # the opening: a gold ring that shrinks onto the foe over the window (when it closes the chance is gone)
			var k: float = clampf(sim.impact.opening_left(b) / maxf(f("opening_s"), 0.05), 0.0, 1.0)
			var pul := 0.5 + 0.5 * sin(t_now * 14.0)
			view._ring(b.pos, b.r + 0.25 + 1.6 * k, Color(GOLD, 0.95), 0.2 + 0.08 * pul)
			view._ring(b.pos, b.r + 0.25, Color(GOLD, 0.5 + 0.3 * pul), 0.08)

## The wedge of a foe wind-up (brief B10): its fill grows over the wind-up, goes orange as it fills and bright in the last impact.wedge_flash_ms. Returns {fill, edge, w}.
func wedge(b, prog: float) -> Dictionary:
	var left: float = float(b.mv.windup_s) - b.t
	if left <= f("wedge_flash_ms") / 1000.0:
		return {"fill": Color(1.0, 0.3, 0.15, 0.62), "edge": Color(1, 1, 1, 1.0), "w": 0.15}
	return {"fill": Color(1.0, lerpf(0.82, 0.5, prog), 0.1, lerpf(0.22, 0.42, prog)), "edge": Color(1.0, lerpf(0.82, 0.55, prog), 0.15, 0.95), "w": 0.09 + 0.02 * prog}

# ---- damage numbers and sounds ---------------------------------------------------------------------------------------------------

func _pop(text: String, at: Vector2, col: Color, size: int, life: float, height := 1.2) -> void:
	lab.popups.append({"text": text, "pos": at, "age": 0.0, "color": col, "size": size, "life": life, "h": height})

func _make_sounds() -> void:
	for n in ["hit", "hurt", "death", "dodge", "spit", "click"]:
		var p := "res://audio/sounds/%s.ogg" % n
		var s: AudioStream = null
		if ResourceLoader.exists(p):
			s = load(p)
		if s == null and FileAccess.file_exists(p):
			s = AudioStreamOggVorbis.load_from_file(p)
		if s != null:
			streams[n] = s
	streams["whoosh"] = _noise_sweep(0.22)
	streams["thump"] = _thump(0.16)
	streams["ping"] = _ping(0.25)
	streams["open"] = _chime(0.5)

func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

func _noise_sweep(secs: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var k := t / secs
		var env := sin(PI * k) * (1.0 - 0.3 * k)
		var a := lerpf(0.05, 0.5, k)                         # a rising low-pass: the whoosh brightens
		lp += (r.randf_range(-1.0, 1.0) - lp) * a
		data.encode_s16(i * 2, int(clampf(lp * env * 1.6, -1.0, 1.0) * 30000.0))
	return _wav(data)

func _thump(secs: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var fr := 90.0 - 45.0 * t / secs
		var v := sin(TAU * fr * t) * exp(-t * 22.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	return _wav(data)

func _ping(secs: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var v := (sin(TAU * 880.0 * t) + 0.5 * sin(TAU * 1320.0 * t)) * exp(-t * 14.0) * minf(1.0, t / 0.004) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	return _wav(data)

## The opening: a rising two-note chime (a fifth apart), distinct from the ping.
func _chime(secs: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var v := 0.0
		for note in [[660.0, 0.0], [990.0, 0.12]]:
			var tt: float = t - float(note[1])
			if tt > 0.0:
				v += (sin(TAU * float(note[0]) * tt) + 0.4 * sin(TAU * float(note[0]) * 2.0 * tt)) * exp(-tt * 7.0) * minf(1.0, tt / 0.004) * 0.45
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	return _wav(data)

func _play(id: String, pitch: float, vol: float) -> void:
	if players.is_empty() or not is_inside_tree() or not streams.has(id):
		return
	var v := f("volume") * vol
	if v <= 0.0:
		return
	var p: AudioStreamPlayer = players[next_player % players.size()]
	next_player += 1
	p.stream = streams[id]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(clampf(v, 0.001, 1.0))
	p.play()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
