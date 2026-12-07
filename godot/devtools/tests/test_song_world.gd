extends RefCounted
# The open-world song duel (docs/briefs/song-world.md): the species song table, which creatures take the duel and which keep the old 1-4 beat UI, the highway's
# motion limits, and the new animation files (and their fallbacks for bodies without a jaw, mouth, crest or tail). The C rules are in tests/test_song.c (LT9).

const SongDuel := preload("res://ui/song_duel.gd")
const Highway := preload("res://ui/song_highway.gd")
const Data := preload("res://actions/action_data.gd")

class FakeStage extends Node:
	var cur := {}
	var acc := 0.0

func _ent(species: int, x: float, extra := {}) -> Dictionary:
	var e := {"species": species, "x": x, "z": 0.0, "dead": false, "family": false, "hidden": false, "bonded": false, "hostile": false, "radius_cm": 60}
	e.merge(extra, true)
	return e

func run(t) -> void:
	var voices: Array = CporeWorld.song_voices()
	t.eq(voices.size(), 8, "the song table has a row per defined species")
	for sp in 8:
		t.eq(bool(voices[sp].sings), sp <= 4, "species %d %s a song (Babosa, Brujula and Corona keep the old 1-4 beat UI)" % [sp, "has" if sp <= 4 else "has no"])
	t.eq([int(voices[0].beat_ms), int(voices[0].notes)], [600, 3], "Rondo sings 3 notes at 600 ms (LL-1)")
	t.eq([int(voices[1].beat_ms), int(voices[1].notes), int(voices[1].gem)], [400, 4, 3], "Zanco sings 4 notes at 400 ms with a dance gem")
	t.eq(int(voices[2].gem), 4, "Espinodo wants a show-off gem")
	t.check(bool(voices[3].all_gems), "Garfio, the heckler, has star gems only")
	for sp in 5:
		var m: Array = CporeWorld.song_motif(7, sp)
		t.eq(m.size(), int(voices[sp].notes), "species %d motif has its notes" % sp)
		t.eq(CporeWorld.song_motif(7, sp), m, "species %d motif is a pure function of (seed, species)" % sp)
	t.eq(CporeWorld.song_motif(7, 6).size(), 0, "a species with no song has no motif")
	# which creatures take the duel
	var duel = SongDuel.new()
	var st := FakeStage.new()
	st.cur = {"entities": [_ent(0, 0.0), _ent(0, 9.0), _ent(5, 5.0), _ent(1, 4.0, {"dead": true}), _ent(0, 6.0, {"family": true}), _ent(0, 7.0), _ent(1, 12.0), _ent(1, 30.0)],
		"nests": [{"kind": "home", "members": []}, {"kind": "grazer", "members": [5]}]}
	duel.stage = st
	duel.voices = voices
	t.check(duel.has_song(1), "a Rondo sings")
	t.check(not duel.has_song(2), "a Babosa has no song: the old beat UI")
	t.check(not duel.has_song(3), "a carcass does not sing")
	t.check(not duel.has_song(4), "own-species kin joins on U, no song")
	t.check(not duel.has_song(5), "a grazer-nest member bonds through the nest's own beats")
	t.eq(duel.candidate(-1), 1, "Tab or B picks the nearest calm singer inside 16 m (the Zanco at 12 m is farther than the Rondo at 9 m)")
	t.eq(duel.candidate(6), 6, "a selected singer within reach is the one")
	t.eq(duel.candidate(7), 1, "a selected singer out of reach (30 m) falls back to the nearest")
	st.cur.entities[1]["hostile"] = true
	t.eq(duel.candidate(-1), 6, "a hostile creature is not offered a song")
	duel.free()
	st.free()
	# the highway: Emil limits (nothing moves for more than 250 ms, the pad presses to 0.97) and a road that narrows toward the top
	t.check(Highway.PRESS_MS <= 250.0 and Highway.BURST_MS <= 250.0, "pad press and hit flash are 250 ms or less")
	t.check(Highway.ease_out(0.5) > 0.5 and Highway.ease_out(0.0) == 0.0 and Highway.ease_out(1.0) == 1.0, "motion eases out")
	var hw = Highway.new()
	hw.size = Vector2(1280, 720)
	t.check(hw._pers(0.0) == 1.0 and hw._pers(1.0) < 0.4, "the road narrows to the horizon")
	t.check(absf(hw._y_of(0.0) - hw._hit_y()) < 0.01 and absf(hw._y_of(1.0) - hw._top_y()) < 0.01, "the window spans the hit line to the top")
	t.check(hw._x_of(0.0, 1.0) > hw._x_of(0.0, 0.0) - 1.0 and hw._x_of(2.0, 1.0) < hw._x_of(2.0, 0.0) + 1.0, "lanes converge")
	hw.free()
	# the animations and their fallbacks
	var acts := Data.load_all("res://actions/data")
	for id in ["listen", "dance_step", "show_off", "throat_pulse", "sing_stance", "mirror", "bond_hop"]:
		t.check(acts.has(id), "action file %s loads and validates" % id)
	var plain: Dictionary = Data.resolve(acts.show_off, ["jaw", "mouth", "tail"])
	var crest: Dictionary = Data.resolve(acts.show_off, ["jaw", "mouth", "tail", "crest"])
	var puff := func(a: Dictionary) -> float:
		var v := 0.0
		for tr in a.tracks:
			if tr.ch == "body.inflate":
				for k in tr.keys:
					v = maxf(v, float(k[2]))
		return v
	t.check(puff.call(plain) > puff.call(crest), "a body with no crest, wings or sacs puffs more in the show-off (the fallback)")
	var no_mouth: Dictionary = Data.resolve(acts.throat_pulse, [])
	var has_jaw := false
	for tr in no_mouth.tracks:
		if tr.ch == "jaw.open":
			has_jaw = true
	t.check(not has_jaw, "a body with no mouth pulses with its whole body, not its jaw")
	var jawless: Dictionary = Data.resolve(acts.throat_pulse, ["mouth"])
	var head := 0.0
	for tr in jawless.tracks:
		if tr.ch == "head.pitch":
			for k in tr.keys:
				head = maxf(head, float(k[2]))
	t.check(head > 1.2, "a mouth with no jaw throws the head further")
