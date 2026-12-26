extends RefCounted
## The herd leader's call as sound (review-feel F2): one pitch per answer key 1-4 (do mi sol do'), sung by the project's own voice (song_voice.gd), and a sour
## buzz for a wrong key. Pure functions: the same samples every time, so the tests read their pitch offline. Everything on screen stays: nobody needs the sound.

const Voice := preload("res://audio/song_voice.gd")
const LANES := [0, 2, 3, 5]            # of the 8-note voice: ratios 1, 5/4, 3/2, 2
const BODY_KG := 10.0                  # STARTING VALUE: a tonic of 341 Hz, inside what a laptop speaker plays (owner's ear, nobody has heard it yet)
const NOTE_MS := 260                   # STARTING VALUE: shorter than STEP_S, so two notes never blur
const STEP_S := 0.32                   # s from one note of the call to the next; the glyphs over the bar light up with it
const WRONG := "note-wrong"

static func file(key: int) -> String:
	return "note-%d" % clampi(key, 0, 3)

static func hz(key: int) -> float:
	return Voice.lane_hz(8, LANES[clampi(key, 0, 3)], Voice.tonic_hz(BODY_KG))

static func samples(key: int) -> PackedFloat32Array:
	return Voice.render({"voice_n": 8, "mass": BODY_KG}, LANES[clampi(key, 0, 3)], NOTE_MS)

## Two low tones a semitone apart, sagging: it beats against itself and belongs to no note of the call.
static func wrong_samples() -> PackedFloat32Array:
	var n := Voice.RATE * 300 / 1000
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var k := float(i) / n
		var f := hz(0) * 0.5 * (1.0 - 0.18 * k)
		a += f / Voice.RATE
		b += f * 16.0 / 15.0 / Voice.RATE
		out[i] = 0.3 * (_reed(a) + _reed(b)) * minf(i / 200.0, 1.0) * pow(1.0 - k, 1.5)
	return out

static func _reed(turns: float) -> float:
	var x := TAU * turns
	return 0.6 * (sin(x) + 0.5 * sin(2.0 * x) + 0.33 * sin(3.0 * x) + 0.25 * sin(4.0 * x))

static func stream(name: String) -> AudioStreamWAV:
	var s := wrong_samples() if name == WRONG else samples(int(name.trim_prefix("note-")))
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = Voice.RATE
	w.data = data
	return w
