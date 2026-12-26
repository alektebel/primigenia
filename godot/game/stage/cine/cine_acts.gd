extends RefCounted
## The acting, one piece at a time (docs/briefs/cinematics.md, round 3). Each act is judged alone on plain ground (tests/cine_acts_film.gd) and then used by a shot with
## {"t": when, "do": [actor, act]}. Every number is a STARTING VALUE judged on the frame sheets.
##
## act: {who, dur, walk (the way it takes alone, as in cine_shots.gd; a shot gives its own), lens, at, fov (the camera when it is filmed alone), marks, cues}
## cue: {t, to: {channel: value} (springs of cine_pose.gd), look: a name or [x, y, z] of the plan (null = nowhere), glide: {channel: [to, seconds]}, kick: {channel: blow}, rest: true, act: an action of the
##       creature's own, egg: "reach" (the mouth goes for it) | "take" (the jaws have it)}
## What is due at t 0 is the pose the act OPENS on: at a cut nobody sees the way to it (cine_puppet.gd `settle`).
## The order inside an act is the craft: the eyes first, then the head, the body after it, the tail last.

const HERE := [{"t": [0, 1], "from": [0, 0], "to": [0, 0], "yaw": [0, 0]}]
const SIDE := {"lens": [[0, 2.3, 0.6, 1.0]], "at": [[0, 0.0, 0.4, 0.0]], "fov": 27}

const LIST := {
	# ------------------------------------------------------------------------------------------------ the starter
	"startle": {"who": "starter", "dur": 1.4, "walk": [{"t": [0, 0.5], "from": [0, -0.6], "to": [0, 0], "yaw": [0, 0], "ease": [0.01, 0.35]}],
		"cues": [{"t": 0.42, "to": {"eyes.wide": 1.0, "root.lift": 0.05, "head.pitch": 0.5, "root.lunge": -0.25, "tail.pitch": 0.45}, "kick": {"root.lift": 0.35}},      # and then nothing moves: the freeze
			{"t": 0.7, "to": {"head.yaw": -0.2}}]},
	"crouch": {"who": "starter", "dur": 1.6, "marks": {"giant_head": [5, 7, 7]},
		"cues": [{"t": 0.2, "look": "giant_head", "to": {"eyes.aim": 1.0, "eyes.wide": 0.6, "head.aim": 0.7}},
			{"t": 0.35, "to": {"root.lift": -0.36, "root.pitch": -0.05, "head.pitch": -0.35, "tail.pitch": -0.7}}]},
	"press": {"who": "starter", "dur": 1.6, "walk": [{"t": [0, 0.7], "from": [0, -1.6], "to": [0, 0], "yaw": [0, 0], "ease": [0.01, 0.4]}],
		"cues": [{"t": 0.0, "to": {"root.lift": -0.05, "head.pitch": 0.0, "eyes.wide": 1.0, "tail.pitch": 0.1}},
			{"t": 0.55, "to": {"root.lift": -0.24, "head.pitch": -0.35, "tail.pitch": -0.5}},                    # down, the tail in
			{"t": 0.9, "to": {"shiver": 0.6}}]},
	"peek": {"who": "starter", "dur": 2.2, "rock": true, "marks": {"giant_head": [6, 7, 5]},
		"walk": [{"t": [0.25, 0.65], "from": [0, 0], "to": [0.0, 0.42], "yaw": [0, 0], "ease": [0.3, 0.5]}],
		"cues": [{"t": 0.0, "look": "giant_head", "to": {"root.lift": -0.24, "head.pitch": -0.3, "tail.pitch": -0.5, "eyes.aim": 1.0, "eyes.wide": 0.6, "shiver": 0.3}},
			{"t": 0.3, "to": {"root.lift": -0.14, "head.pitch": 0.15, "eyes.wide": 1.0, "shiver": 0.0}},        # the top of the head and one eye; then it does not move
			{"t": 1.0, "kick": {"lids": 1.4}},
			{"t": 1.8, "to": {"root.lift": -0.3, "head.pitch": -0.5, "shiver": 0.6}}]},
	"duck": {"who": "starter", "dur": 1.0, "walk": [{"t": [0.35, 0.75], "from": [0, 0.42], "to": [0, 0.0], "yaw": [0, 0], "ease": [0.2, 0.5]}], "marks": {"giant_head": [6, 7, 5]},
		"cues": [{"t": 0.0, "look": "giant_head", "to": {"root.lift": -0.14, "head.pitch": 0.15, "eyes.aim": 1.0, "eyes.wide": 1.0}},
			{"t": 0.3, "to": {"root.lift": -0.3, "head.pitch": -0.5, "tail.pitch": -0.6}}]},
	"flinch": {"who": "starter", "dur": 1.2,
		"cues": [{"t": 0.0, "to": {"root.lift": -0.34, "head.pitch": -0.3, "tail.pitch": -0.7}},
			{"t": 0.5, "kick": {"root.lift": -0.5, "head.pitch": -0.7, "lids": 1.6, "tail.pitch": -0.4}}]},
	"look_up": {"who": "starter", "dur": 2.2, "marks": {"giant_head": [3, 8, 6]},
		"cues": [{"t": 0.0, "to": {"root.lift": -0.3, "head.pitch": -0.3}},
			{"t": 0.35, "look": "giant_head", "to": {"eyes.aim": 1.0, "eyes.wide": 0.9}},
			{"t": 0.55, "to": {"head.aim": 1.0, "head.pitch": 0.5}},
			{"t": 0.9, "to": {"root.lift": -0.12, "root.pitch": 0.12}}]},
	"back_away": {"who": "starter", "dur": 2.0, "marks": {"giant_head": [1, 7, 8]}, "walk": [{"t": [0.35, 1.9], "from": [0, 0.5], "to": [0, -0.7], "yaw": [0, 0], "ease": [0.3, 0.4]}],
		"cues": [{"t": 0.0, "look": "giant_head", "to": {"eyes.aim": 1.0, "eyes.wide": 1.0, "head.aim": 0.9, "head.pitch": 0.2, "root.lift": -0.16, "root.pitch": 0.1, "tail.pitch": -0.6}}]},
	"relief": {"who": "starter", "dur": 2.0, "marks": {"giant_head": [-7, 7, 12]},
		"cues": [{"t": 0.0, "look": "giant_head", "to": {"root.lift": -0.34, "head.aim": 0.3, "eyes.aim": 1.0, "eyes.wide": 0.6, "shiver": 0.2}},
			{"t": 0.4, "to": {"shiver": 0.0, "head.aim": 0.8, "head.pitch": 0.35}},
			{"t": 0.65, "to": {"root.lift": 0.04, "tail.pitch": 0.1, "body.inflate": 0.05}},
			{"t": 1.3, "to": {"body.inflate": -0.03, "root.lift": 0.0, "eyes.wide": 0.0}, "kick": {"lids": 1.3}}]},
	# ------------------------------------------------------------------------------------------------ the giant
	"heavy_walk": {"who": "giant", "dur": 6.0, "walk": [{"t": [0, 6.0], "from": [0, -6], "to": [0, 6], "yaw": [0, 0], "ease": [0.01, 0.01]}],
		"lens": [[0, 17, 1.6, 2]], "at": [[0, 0, 4.0, 0]], "fov": 46, "cues": [{"t": 0.0, "to": {"head.pitch": -0.1}}]},
	"weight": {"who": "giant", "dur": 5.0, "lens": [[0, 9, 1.6, 15]], "at": [[0, 0, 4.9, 0]], "fov": 42,
		"cues": [{"t": 0.3, "to": {"root.side": 1.3, "root.roll": 0.06, "root.lift": -0.03}}, {"t": 0.7, "to": {"head.roll": -0.15, "tail.yaw": 0.4}},
			{"t": 2.6, "to": {"root.side": -1.2, "root.roll": -0.055}}, {"t": 3.0, "to": {"head.roll": 0.1, "tail.yaw": -0.4}}]},
	"chew": {"who": "giant", "dur": 4.0, "lens": [[0, 5.2, 7.6, 8.6]], "at": [[0, 0.1, 7.75, 5.0]], "fov": 28, "cues": [{"t": 0.0, "to": {"chew": 1.0}}]},
	"chew_stops": {"who": "giant", "dur": 3.4, "marks": {"player": [-5.0, 4.0, 11]}, "lens": [[0, -5.6, 7.3, 7.6]], "at": [[0, 0.0, 7.55, 5.0]], "fov": 34,
		"cues": [{"t": 0.0, "to": {"chew": 1.0}},
			{"t": 1.0, "to": {"chew": 0.0}},                                                    # the jaw comes up and the lips meet
			{"t": 1.15, "look": "player", "to": {"eyes.aim": 1.0}},                              # the eye finds it; only then the head comes round
			{"t": 1.2, "glide": {"head.aim": [0.9, 1.25]}},
			{"t": 2.75, "kick": {"lids": 1.5}}]},
	"face": {"who": "giant", "dur": 2.6, "marks": {"player": [3.2, 0.4, 7.5]}, "lens": [[0, 5.5, 4.0, 8.0]], "at": [[0, 0.3, 7.4, 4.9]], "fov": 24,
		"cues": [{"t": 0.0, "to": {"chew": 1.0}}, {"t": 0.5, "to": {"chew": 0.0}, "look": "player"}, {"t": 0.9, "to": {"head.aim": 1.0, "body.inflate": 0.03}}]},
	"slow_turn": {"who": "giant", "dur": 5.0, "marks": {"player": [9, 0.4, 8]}, "lens": [[0, 11, 2.0, 12]], "at": [[0, 0.8, 5.2, 2.5]], "fov": 38,
		"cues": [{"t": 0.4, "look": "player", "to": {"head.aim": 1.0}}, {"t": 0.9, "to": {"root.yaw": 0.06, "tail.yaw": -0.5}}, {"t": 3.4, "to": {"head.aim": 0.0, "root.yaw": 0.0, "tail.yaw": 0.0}}]},
	"settle": {"who": "giant", "dur": 4.0, "lens": [[0, 15, 1.8, 4]], "at": [[0, 0, 4.2, 0]], "fov": 46,
		"cues": [{"t": 0.3, "to": {"body.inflate": 0.05, "root.lift": 0.012, "head.pitch": 0.12}}, {"t": 1.7, "to": {"body.inflate": -0.03, "root.lift": -0.035, "head.pitch": -0.2}},
			{"t": 2.1, "to": {"tail.pitch": -0.2}, "kick": {"lids": 1.4}}]},
	"roar": {"who": "giant", "dur": 3.0, "lens": [[0, 5.6, 6.6, 9.6]], "at": [[0, 0.1, 7.7, 4.7]], "fov": 32,
		"cues": [{"t": 0.3, "to": {"body.inflate": 0.05, "head.pitch": -0.2}}, {"t": 1.0, "to": {"head.pitch": 0.35, "jaw.open": 1.0, "jaw.tremble": 0.05}}, {"t": 2.3, "to": {"jaw.open": 0.0, "head.pitch": 0.0, "body.inflate": -0.03, "jaw.tremble": 0.0}}]},
	# ------------------------------------------------------------------------------------------------ the scout. Its forelegs carry it: it takes the egg with its mouth, as a
	# hyena or a fox does: the muzzle goes down over the middle of the egg, both jaws round it, and up. The jaws stay as open as the egg is thick.
	"snatch": {"who": "scout", "dur": 2.6, "egg": 0.27,
		"walk": [{"t": [0, 1], "from": [0, 0.72], "to": [0, 0.72], "yaw": [180, 180]}],       # it stands there from the start, about a head's length back: only the neck goes
		"lens": [[0, 2.1, 0.5, -0.95]], "at": [[0, 0.0, 0.42, 0.18]], "fov": 26,
		"cues": [{"t": 0.0, "look": "egg", "to": {"eyes.aim": 1.0, "head.aim": 0.7, "root.lift": -0.04, "head.pitch": 0.1, "tail.pitch": 0.2}},
			{"t": 0.2, "egg": "reach", "back": 0.2, "to": {"root.lift": -0.16, "head.aim": 0.0, "head.pitch": -0.2, "head.reach": 1.0}},      # the neck goes out and down; the shut muzzle stops at the shell and smells it
			{"t": 0.75, "to": {"jaw.open": 0.66}, "back": 0.24},                                  # opens in front of it; not all the way while the head is still up: the throat's skin folds into the mouth
			{"t": 1.0, "back": 0.0},                                                             # over its near end
			{"t": 1.06, "to": {"jaw.open": 0.95}},                                                # wider than the egg as the head tips down on it
			{"t": 1.12, "egg": "take", "to": {"jaw.open": 0.71}},                                 # and the jaws come down on the shell
			{"t": 1.5, "to": {"head.reach": 0.0, "root.lift": 0.02, "root.pitch": 0.06, "head.pitch": 0.1}, "look": null},      # up with it
			{"t": 2.0, "to": {"head.yaw": 0.35, "root.pitch": 0.0}}]},
	# The thief of the opening: an Espinodo. Two tusks and no jaw: they open sideways, go under the egg from its side, and close on it as two hands do; it comes up standing in them.
	"tusk": {"who": "thief", "dur": 1.8, "egg": 0.24, "lean": 0.6,
		"walk": [{"t": [0.0, 0.5], "from": [0, 1.42], "to": [0, 1.09], "yaw": [180, 180], "ease": [0.2, 0.4]}],
		"lens": [[0, 2.3, 0.7, -0.5]], "at": [[0, 0.0, 0.42, 0.35]], "fov": 32,
		"cues": [{"t": 0.0, "look": "egg", "to": {"eyes.aim": 1.0, "head.aim": 0.5, "tail.pitch": 0.2, "jaw.open": 0.35}},
			{"t": 0.02, "egg": "reach", "back": 0.2, "to": {"root.pitch": -0.08, "root.lift": 0.01, "head.aim": 0.0, "head.reach": 1.0, "jaw.open": 1.25}},     # both tusks out, and the head down behind them
			{"t": 0.3, "back": 0.0},                                                             # under it
			{"t": 0.72, "egg": "take", "kick": {"head.pitch": 0.1}},                              # they close; it stops a moment, and has it
			{"t": 0.98, "to": {"head.reach": 0.0, "root.lift": 0.02, "root.pitch": 0.05, "head.pitch": 0.12, "eyes.aim": 0.0}, "look": null}]},
	# ------------------------------------------------------------------------------------------------ the first friend. No filmed animal stands behind these four: they are made from written
	# notes (docs/briefs/cinematics.md round 5 and 6): two animals of different kinds, the wary one comes with its head low, noses first, eyes half shut.
	"phrase": {"who": "starter", "dur": 1.0,
		"cues": [{"t": 0.0, "to": {"body.inflate": 0.07, "head.pitch": 0.3, "root.lift": -0.03}},
			{"t": 0.08, "to": {"head.pitch": 0.65, "jaw.open": 0.75, "body.inflate": 0.02}}, {"t": 0.32, "to": {"jaw.open": 0.12, "head.pitch": 0.5}},
			{"t": 0.46, "to": {"head.pitch": 0.8, "jaw.open": 0.9, "jaw.tremble": 0.04, "lids": 0.45, "tail.pitch": 0.4}},
			{"t": 0.86, "to": {"jaw.open": 0.0, "jaw.tremble": 0.0, "head.pitch": 0.35, "lids": 0.0, "body.inflate": -0.02}}]},
	"hears": {"who": "rondo", "dur": 1.4,
		"cues": [{"t": 0.0, "to": {"head.pitch": 0.35, "root.lift": 0.03}}, {"t": 0.12, "kick": {"lids": 1.5}},      # it takes it in
			{"t": 0.32, "to": {"head.roll": 0.35, "head.pitch": 0.12}},                          # the head tips
			{"t": 0.5, "to": {"lids": 0.25, "root.lift": 0.0}}, {"t": 0.7, "to": {"body.inflate": -0.035, "head.pitch": 0.0}}]},      # and the breath goes
	"touch": {"who": "starter", "dur": 1.1,
		"cues": [{"t": 0.0, "to": {"head.pitch": 0.35, "root.lunge": -0.1, "root.lift": 0.0}}, {"t": 0.06, "to": {"head.pitch": -0.72, "root.lunge": 0.05, "root.lift": -0.18}}, {"t": 0.42, "to": {"head.pitch": -0.66, "root.lift": -0.17}}, {"t": 0.4, "to": {"lids": 1.0}}, {"t": 0.7, "to": {"body.inflate": -0.02}}]},
	"touched": {"who": "rondo", "dur": 1.1,
		"cues": [{"t": 0.0, "to": {"head.pitch": 0.4, "root.lift": 0.0, "lids": 0.2}}, {"t": 0.3, "to": {"lids": 1.0}}, {"t": 0.6, "to": {"body.inflate": -0.03}}]},
	# ------------------------------------------------------------------------------------------------ the evolution
	"curl": {"who": "starter", "dur": 0.9,
		"cues": [{"t": 0.0, "to": {"root.lift": -0.3, "head.yaw": 1.0, "head.pitch": -0.25, "tail.yaw": 1.0, "tail.curl": 0.8}},      # it lies already, the head round to the tail
			{"t": 0.45, "to": {"lids": 1.0, "head.pitch": -0.5}}, {"t": 0.5, "to": {"body.inflate": 0.05}}]},
	"hatch": {"who": "starter", "dur": 2.0,
		"cues": [{"t": 0.0, "to": {"root.lift": -0.42, "head.pitch": 0.3, "lids": 1.0, "tail.pitch": 0.6}},
			{"t": 0.65, "glide": {"root.lift": [0.05, 0.65]}},                                   # up through the open shell
			{"t": 1.1, "glide": {"head.pitch": [0.05, 0.4]}},
			{"t": 1.4, "to": {"lids": 0.0, "eyes.wide": 0.6}, "kick": {"root.roll": 0.5}}]},
	"stand": {"who": "starter", "dur": 2.2,
		"cues": [{"t": 0.0, "to": {"root.lift": -0.44, "head.pitch": -0.7, "lids": 1.0, "tail.pitch": -0.5}}, {"t": 0.5, "to": {"root.lift": -0.05, "root.pitch": 0.1}},
			{"t": 0.75, "to": {"head.pitch": 0.45, "tail.pitch": 0.3}}, {"t": 1.1, "to": {"lids": 0.0, "eyes.wide": 0.5, "root.lift": 0.0, "root.pitch": 0.0}, "kick": {"root.roll": 0.4}}]},
	"call": {"who": "starter", "dur": 1.6,
		"cues": [{"t": 0.1, "to": {"body.inflate": 0.06, "head.pitch": 0.1, "root.lift": -0.06}}, {"t": 0.45, "to": {"head.pitch": 0.75, "root.lift": 0.05, "jaw.open": 0.9, "jaw.tremble": 0.06, "tail.pitch": 0.6, "lids": 0.4}},
			{"t": 1.25, "to": {"jaw.open": 0.0, "jaw.tremble": 0.0, "head.pitch": 0.2, "body.inflate": -0.03, "lids": 0.0, "root.lift": 0.0}}]},
	"lean_in": {"who": "starter", "dur": 1.6, "marks": {"egg": [0, 0.5, 1.3]},
		"cues": [{"t": 0.0, "look": "egg", "to": {"eyes.aim": 1.0, "head.aim": 0.4, "head.pitch": 0.25}}, {"t": 0.3, "to": {"eyes.wide": 0.4, "root.lift": -0.08, "head.pitch": -0.35, "head.aim": 0.7, "tail.pitch": 0.3}}]},
	"watch": {"who": "starter", "dur": 1.6, "marks": {"egg": [0, 0.5, 1.3]},
		"cues": [{"t": 0.0, "look": "egg", "to": {"eyes.aim": 1.0, "head.aim": 0.5, "root.lift": -0.12, "tail.yaw": 0.5}}, {"t": 0.7, "to": {"head.roll": 0.5, "head.pitch": -0.2}}]},
}
