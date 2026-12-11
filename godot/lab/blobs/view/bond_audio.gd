extends Node
## Two simple generated tones for the song (do and mi), a knock for the count-in, a pop for a gift. Plain sine with a short decay, built as AudioStreamWAV
## (16-bit, mono), so nothing is loaded from disk. The lab is silent under test (the dummy audio driver); play() is a no-op without a tree.

const RATE := 22050
var players: Array = []
var streams := {}
var next := 0

func _ready() -> void:
	streams = {0: _tone(261.63, 0.45), 1: _tone(329.63, 0.45), -1: _tone(110.0, 0.08, 0.5), -2: _tone(196.0, 0.15), -3: _tone(392.0, 0.12), -4: _tone(150.0, 0.1), -5: _tone(520.0, 0.18),
			-6: _tone(300.0, 0.12), -7: _tone(660.0, 0.08), -8: _tone(140.0, 0.25), -9: _tone(440.0, 0.3), -10: _tone(784.0, 0.35), -11: _tone(120.0, 0.2)}      # copy: step, dash, bow, spin, yes, no
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		players.append(p)

func _tone(freq: float, secs: float, vol := 0.8) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var env := minf(1.0, t / 0.01) * exp(-t * 7.0 / secs)
		var v := sin(TAU * freq * t) * env * vol
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

## `e` is a sim event {type: "sound", lane: 0 do | 1 mi | -1 knock | -2..-5 other, who}.
func play(e: Dictionary) -> void:
	if players.is_empty() or not is_inside_tree():
		return
	var s = streams.get(int(e.lane), null)
	if s == null:
		return
	var p: AudioStreamPlayer = players[next % players.size()]
	next += 1
	p.stream = s
	p.play()
