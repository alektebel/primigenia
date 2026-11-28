extends RefCounted
## The voice of the song lab (docs/plans/loop-lab.md section 7). One shared lane -> Hz function on a major pentatonic, a glottal pulse through two
## formant resonators (audio.md 4.1), and the note log that agents read in place of their ears.
##
## `render()` is a pure function: the same arguments give the same samples, so it runs under `--audio-driver Dummy` and tests check its pitch offline.
## Playing it (AudioStreamGenerator on a 3D player at the mouth) is `play()`; nothing in the C world depends on it.

const RATE := 24000
## Pentatonic degrees 1 2 3 5 6 over one octave and a half: 1 2 3 5 6 1' 2' 3' (just ratios).
const RATIOS := [1.0, 9.0 / 8.0, 5.0 / 4.0, 3.0 / 2.0, 5.0 / 3.0, 2.0, 9.0 / 4.0, 5.0 / 2.0]
const LOG_RING := 256

## Which scale degree a lane sings: 3 notes = degrees 1-3-5 (do, mi, sol), 5 notes = the pentatonic, 8 notes = the pentatonic and a half.
static func degrees(voice_n: int) -> Array:
	if voice_n <= 3:
		return [0, 2, 3]
	if voice_n <= 5:
		return [0, 1, 2, 3, 4]
	return [0, 1, 2, 3, 4, 5, 6, 7]

## F0 of the tonic from the body mass: 220 Hz x (M / 30 kg)^-0.40, then the individual's +-6 % (`seed_pct` in -1..1).
static func tonic_hz(mass_kg: float, seed_pct := 0.0) -> float:
	return 220.0 * pow(maxf(mass_kg, 0.5) / 30.0, -0.40) * (1.0 + 0.06 * clampf(seed_pct, -1.0, 1.0))

## Mass of a combat profile (radius_cm; 0 = the legacy 0.6 m body): 30 kg at 60 cm, growing with the cube.
static func mass_of(profile: Dictionary) -> float:
	var r := float(profile.get("radius_cm", 0))
	if r <= 0.0:
		r = 60.0
	return 30.0 * pow(r / 60.0, 3.0)

## The throat pulse's amplitude for a lane: 0.2 for the lowest, 1.0 for the highest, so a higher lane lifts the head higher (LT11).
static func pulse_amp(voice_n: int, lane: int) -> float:
	return 0.2 + 0.8 * float(clampi(lane, 0, voice_n - 1)) / float(maxi(voice_n - 1, 1))

static func lane_hz(voice_n: int, lane: int, tonic: float) -> float:
	var d: Array = degrees(voice_n)
	return tonic * float(RATIOS[int(d[clampi(lane, 0, d.size() - 1)])])

## voice = {voice_n, mass, seed_pct}. Returns mono samples at RATE for `ms` milliseconds of lane `lane`.
static func render(voice: Dictionary, lane: int, ms: int) -> PackedFloat32Array:
	var n := maxi(1, ms * RATE / 1000)
	var out := PackedFloat32Array()
	out.resize(n)
	var mass := float(voice.get("mass", 30.0))
	var f0 := lane_hz(int(voice.get("voice_n", 3)), lane, tonic_hz(mass, float(voice.get("seed_pct", 0.0))))
	# tract length 0.17 m x (M/70)^(1/3): the formants of a quarter-wave tube, F1 = c / 4L, F2 = 3 F1
	var tract := 0.17 * pow(maxf(mass, 0.5) / 70.0, 1.0 / 3.0)
	var f1 := 350.0 / (4.0 * tract)
	var f2 := 3.0 * f1
	var r1 := _Res.new(f1, 0.8, RATE)
	var r2 := _Res.new(f2, 0.7, RATE)
	var phase := 0.0
	var atk := float(RATE) * 0.012
	var rel := float(RATE) * 0.04
	for i in n:
		var t := float(i) / float(RATE)
		var f := f0 * (1.0 + 0.004 * sin(TAU * 5.5 * t))      # a small vibrato
		phase += f / float(RATE)
		var x := TAU * phase
		var g := cos(x) + 0.30 * cos(2.0 * x + 0.5) + 0.08 * cos(3.0 * x + 1.0)     # a smooth glottal pulse: the fundamental dominates
		var y := 0.72 * g + 0.20 * r1.step(g) + 0.10 * r2.step(g)
		var env := minf(1.0, float(i) / atk) * minf(1.0, float(n - i) / rel)
		out[i] = 0.5 * y * env
	return out

## Positive-going zero crossings per second of `s`: the pitch the tests compare with the lane's Hz.
static func zero_crossing_hz(s: PackedFloat32Array) -> float:
	var first := -1
	var last := -1
	var count := 0
	for i in range(1, s.size()):
		if s[i - 1] < 0.0 and s[i] >= 0.0:
			if first < 0:
				first = i
			last = i
			count += 1
	if count < 2:
		return 0.0
	return float(count - 1) * float(RATE) / float(last - first)

class _Res:
	extends RefCounted
	var a1 := 0.0
	var a2 := 0.0
	var b0 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	func _init(freq: float, bw_q: float, rate: int) -> void:
		var w := TAU * freq / float(rate)
		var r := exp(-w / (2.0 * maxf(bw_q, 0.1)))
		a1 = -2.0 * r * cos(w)
		a2 = r * r
		b0 = 1.0 - r
	func step(x: float) -> float:
		var y := b0 * x - a1 * y1 - a2 * y2
		y2 = y1
		y1 = y
		return y

# --- playing it ------------------------------------------------------------------------------------------

## Plays a rendered note on `player` (an AudioStreamPlayer3D with an AudioStreamGenerator stream). Returns the samples pushed.
static func play(player: Node, voice: Dictionary, lane: int, ms: int) -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var samples := render(voice, lane, ms)
	if player.stream == null or not (player.stream is AudioStreamGenerator):
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = float(RATE)
		gen.buffer_length = 1.0
		player.stream = gen
	if not player.playing:
		player.play()
	var pb = player.get_stream_playback()
	if pb == null:
		return 0
	var frames := PackedVector2Array()
	frames.resize(samples.size())
	for i in samples.size():
		frames[i] = Vector2(samples[i], samples[i])
	var room: int = int(pb.get_frames_available())
	if room < frames.size():
		frames.resize(maxi(room, 0))
	pb.push_buffer(frames)
	return frames.size()

# --- the note log ------------------------------------------------------------------------------------------

## Every note that is sung or played: {tick, ms, who, kind, lane, hz, judge}. `kind` is "sung" (the creature's phrase), "press" (the player's key)
## or "judged" (event 39/1: one per event, with the target lane and the judgement). The ring keeps the last LOG_RING lines; the CSV is appended.
class NoteLog:
	extends RefCounted
	var ring: Array = []
	var csv_path := "user://song_log.csv"
	var write_csv := true
	var _opened := false
	func add(line: Dictionary) -> void:
		ring.append(line)
		if ring.size() > LOG_RING:
			ring.pop_front()
		if write_csv:
			_append(line)
	func lines_of(kind: String) -> Array:
		var out: Array = []
		for l in ring:
			if str(l.kind) == kind:
				out.append(l)
		return out
	func _append(l: Dictionary) -> void:
		var f: FileAccess = FileAccess.open(csv_path, FileAccess.READ_WRITE if (_opened and FileAccess.file_exists(csv_path)) else FileAccess.WRITE)
		if f == null:
			return
		if _opened:
			f.seek_end()
		else:
			f.store_line("tick,ms,who,kind,lane,hz,judge")
			_opened = true
		f.store_line("%d,%d,%d,%s,%d,%.2f,%s" % [int(l.tick), int(l.ms), int(l.who), str(l.kind), int(l.lane), float(l.hz), str(l.judge)])
		f.close()
