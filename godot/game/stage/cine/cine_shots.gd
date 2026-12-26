extends RefCounted
## The cinematics as data (storyboards in docs/briefs/cinematics.md). Every number is a STARTING VALUE; cine_test.gd checks lengths, framing and the hand back.
##
## cinematic: {enter, leave: "lid" (the eyelid) | "ease" (the camera travels), shots: [...]}
## shot:
##   dur    seconds
##   clip   [from, to] in ticks from the event (negative = what was recorded, positive = what the copied world does next); no clip = a living still at the last tick shown
##   curve  exponent of the clip's clock (1 = steady, <1 = slows down towards the end)
##   on     the actor in the middle of the picture; `with` (optional) shares it: the centre is `mix` of the way to that actor
##   from   what azimuth 0 points at: "face" (the camera stands in front of the actor's face) or an actor (it stands on the side of that actor)
##   az, el degrees [start, end]; el is the height angle
##   dist   [start, end] in body heights of the actor; `m` true = metres
##   fit    with `with`: the distance is at least this many times the gap between the two
##   up     [start, end] height of the look point, in body heights of the actor (metres when `m`)
##   fov    lens in degrees
##   pair   a far actor: the camera looks between it and `on` with the longest lens that holds both
##   back   with `pair`: the camera stands at least this share of their gap behind `on`
##   blend  seconds the camera takes to come from the shot before (0 = a cut, behind the eyelid)
##   A cinematic with `scene` ("pass", "nest", "home") is staged (cine_scene.gd): its shots are in the plan of the scene, metres, x right, z ahead. The place comes from the
##   marks of the valley (the nest, the raider mound, the giant's post), never from coordinates. No eyelid between shots: they are cut.
##   lens, at  [[t, x, y, z], ...] where the camera is and where it looks, soft at every key; track [who, 1/s]: it looks at them instead; walk {actor: legs of its way}: who has
##          none is not in the shot; quake [from, to] how hard the giant's feet are felt; flinch how much the creature starts at each one; shell the egg of the evolution
##   flow  true: the camera does not stop at its keys; fov may be keys [[t, degrees], ...]; haze [from m, full at m, how thick 0..1]: only of this shot; world true: everybody else as the
##          world has them (the last shot before play); a leg with egg: true is measured from the stolen egg; a leg {real: "player" | "thief" | "friend", end, v, or: [x, z, yaw]} ends where the world has them; stolen: the egg is gone
##   fill [energy, right, up, ahead of the giant's head] or fill_at [energy, x, y, z] the light on the side we see; dim share of the sun, shade share of the ambient light, on the bodies only (the land has its own light): a dark shape against a bright distance; blink  true: this cut is behind the eyelid; born (evolve) when the body shows in the breaking egg; backlit [name, metres, how much higher]: near it, the sun behind it
##   cues   [{t, do: [actor, act of cine_acts.gd, seconds it is old already]} | {t, pose: [actor, {channel: value}, looks at]} | {t, glide: [actor, {channel: [to, seconds]}]} | {t, kick: [actor, {channel: blow}]} (cine_pose.gd) | {t, act: [actor, action]} | {t, sfx: [sound, actor, volume, pitch]} | {t, shake: metres} | {t, dust: actor}]

const LIST := {
	# The game begins here (A262, A263; storyboard: docs/evidence/cinematics/storyboard2-opening.jpg). x east, z north of the nest. Nothing is said: whose egg it was, who has it, where it goes,
	# what else there is, and that you were just born. It ends in the player's own camera with the thief in sight. Call: cine.play("opening") at the first control.
	"opening": {"enter": "lid", "leave": "ease", "ease": 0.9, "scene": "opening", "shots": [
		# Four eggs in a nest, one bigger. A brother sleeps on the rim.
		{"dur": 1.1, "on": "shell", "lens": [[0, 0.35, 0.95, -2.6]], "at": [[0, -0.05, 0.3, 0.7]], "fov": 42, "shell": "egg",
			"walk": {"sib": [{"t": [0, 1], "from": [1.75, 1.0], "to": [1.75, 1.0], "yaw": [60, 60], "up": 0.18}]},
			"cues": [{"t": 0.0, "pose": ["sib", {"root.lift": -0.3, "head.yaw": 1.0, "head.pitch": -0.4, "tail.yaw": 1.0, "tail.curl": 0.8, "lids": 1.0}]}, {"t": 0.3, "pose": ["sib", {"body.inflate": 0.05}]},
				{"t": 0.9, "sfx": ["grass-rustle", "thief", 0.5, 0.8]}]},
		# Striped spines come up behind the rim, then a head. It looks at the eggs.
		{"dur": 1.2, "on": "thief", "lens": [[0, 0.1, 0.74, -0.6], [1.2, 0.12, 0.8, -0.5]], "at": [[0, 0.25, 0.42, 1.2], [1.2, 0.2, 0.52, 1.2]], "fov": 40,
			"walk": {"thief": [{"t": [0, 0.95], "from": [0.75, 3.7], "to": [0.42, 1.95], "yaw": [168, 162], "ease": [0.05, 0.5]}]},
			"cues": [{"t": 0.0, "pose": ["thief", {"root.lift": -0.34, "head.pitch": -0.35, "eyes.aim": 1.0, "tail.pitch": -0.4}, "egg"]}, {"t": 0.3, "pose": ["thief", {"root.lift": 0.0, "head.pitch": 0.1}]}, {"t": 0.75, "pose": ["thief", {"head.aim": 0.7, "head.pitch": 0.0}]}]},
		# In profile: the tusks open, go under the end egg, close. It comes up standing in them.
		{"dur": 1.5, "on": "thief", "lens": [[0, 0.72, 0.98, -0.42]], "at": [[0, 0.02, 0.36, 0.95], [0.8, 0.02, 0.36, 0.95], [1.5, 0.03, 0.5, 0.95]], "fov": 48,
			"walk": {"thief": [{"t": [0.0, 0.5], "from": [0, 1.42], "to": [0, 1.07], "yaw": [180, 180], "ease": [0.2, 0.4], "egg": true}]},
			"cues": [{"t": 0.0, "do": ["thief", "tusk"]}, {"t": 0.1, "sfx": ["idle", "thief", 0.5, 0.55]}, {"t": 0.74, "sfx": ["hit", "thief", 0.5, 1.5]}]},
		# It goes out of the picture with it. An open hollow; the big one still there.
		{"dur": 0.9, "on": "shell", "stolen": true, "lens": [[0, 0.5, 1.0, -2.2]], "at": [[0, 0.7, 0.42, 1.2], [0.9, 1.1, 0.42, 1.2]], "fov": 40, "shell": "egg",
			"walk": {"thief": [{"t": [0, 0.9], "from": [0.9, 2.15], "to": [3.0, 2.75], "yaw": [-74, -72], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]}, {"t": 0.15, "sfx": ["grass-rustle", "thief", 0.7, 0.9]}]},
		# Over the ridge, the camera backing off before it.
		{"dur": 1.0, "on": "thief", "stolen": true, "lens": [[-0.4, 22.0, 1.75, 9.6], [1.4, 26.2, 1.75, 12.0]], "at": [[-0.4, 19.3, 0.45, 10.9], [1.4, 23.5, 0.45, 13.3]], "fov": 40, "flow": true,
			"walk": {"thief": [{"t": [0, 1.0], "from": [19.9, 11.3], "to": [22.15, 12.6], "yaw": [-60, -60], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]}]},
		# The camera stays on the crest: the stream, their mound, the others. Then it lifts and turns: the mound on the right, and on the left the cut in the wall of the valley.
		{"dur": 2.2, "on": "thief", "stolen": true, "flow": true, "lens": [[0, 21.0, 3.0, 11.0], [1.15, 20.0, 8.0, 10.4], [2.1, 1.0, 25.0, 2.0]], "at": [[0, 53.0, 0.0, 30.5], [1.15, 54.0, 0.0, 34.0], [2.1, 38.0, 3.0, 72.0]], "fov": [[0, 30], [0.9, 30], [2.0, 48]],
			"walk": {"thief": [{"t": [0, 2.2], "from": [38, 22.8], "to": [43.0, 25.7], "yaw": [-60, -60], "ease": [0.01, 0.01]}], "giant": [{"t": [0, 1], "from": [6.0, 174], "to": [6.0, 174], "yaw": [88, 88]}]},
			"cues": [{"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]}]},
		# Between the cliffs, against the light: something as tall as the trees. It walks across the gap and lifts its neck.
		{"dur": 2.0, "on": "giant", "stolen": true, "lens": [[0, 9.0, 20.0, 8.0], [2.0, 9.0, 20.5, 9.0]], "at": [[0, 3.4, 7.0, 174.0], [2.0, 2.2, 7.4, 174.0]], "fov": 11.5, "haze": [168.0, 300.0, 0.85], "dim": 0.0, "shade": 0.45, "quake": [0.12, 0.12],
			"walk": {"giant": [{"t": [0, 2.0], "from": [3.4, 174], "to": [0.4, 174], "yaw": [88, 88], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["giant", {"head.pitch": -0.1}]}, {"t": 0.7, "glide": ["giant", {"head.pitch": [0.5, 1.1]}]}]},
		# The big one cracks.
		{"dur": 0.8, "on": "shell", "stolen": true, "lens": [[0, 1.0, 0.85, -2.5], [0.8, 0.95, 0.84, -2.4]], "at": [[0, 0.0, 0.42, 0.0]], "fov": 30, "shell": "hatch", "born": 0.55,
			"walk": {"player": [{"t": [0, 1], "from": [0, 0.0], "to": [0, 0.0], "yaw": [-60, -60], "up": 0.05}]},
			"cues": [{"t": 0.0, "pose": ["player", {"root.lift": -0.3, "head.pitch": 0.2, "lids": 1.0}]}, {"t": 0.12, "sfx": ["hit", "shell", 0.7, 1.7]}, {"t": 0.52, "sfx": ["hit", "shell", 0.9, 1.4]}]},
		# You stand up in it, and there it goes.
		{"dur": 0.4, "on": "player", "world": true, "stolen": true, "lens": [[0, -1.7, 1.75, -3.5], [1.3, -1.7, 1.8, -3.7]], "at": [[0, 1.9, 0.45, 3.0]], "fov": 48,
			"walk": {"player": [{"real": "player", "end": 1.3, "turn": 1.7, "or": [0, 0, -45]}], "thief": [{"real": "thief", "end": 1.3, "v": 2.6, "or": [12.1, 7.0, -60]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"root.lift": -0.1, "head.pitch": 0.1, "eyes.aim": 1.0, "head.aim": 0.5}, "thief_head"]}, {"t": 0.05, "pose": ["player", {"root.lift": 0.0, "head.pitch": 0.35, "head.aim": 0.9, "eyes.wide": 0.6}]},
				{"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]}, {"t": 0.3, "sfx": ["idle", "player", 0.5, 1.4]}, {"t": 0.6, "pose": ["player", {"head.aim": 0.0, "eyes.aim": 0.0, "eyes.wide": 0.0, "head.pitch": 0.0}]}]},
	]},
	# A later raid (storyboard of round 3: docs/evidence/cinematics/storyboard-egg.jpg; the thief of the opening since round 6). x east, z north of the nest.
	"egg": {"enter": "lid", "leave": "lid", "scene": "nest", "shots": [
		# The eggs. The parent, near and large, looks back at them once and goes.
		{"dur": 1.2, "on": "player", "lens": [[0, 0.35, 0.95, -2.3]], "at": [[0, 0.0, 0.36, 0.7]], "fov": 40,
			"walk": {"player": [{"t": [0.35, 1.7], "from": [1.35, -0.15], "to": [2.5, 1.35], "yaw": [-36, -38], "ease": [0.3, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"head.aim": 0.9, "eyes.aim": 1.0, "head.pitch": 0.1}, "egg"]}, {"t": 0.3, "pose": ["player", {"head.aim": 0.0, "eyes.aim": 0.0, "head.pitch": 0.2}]}]},
		# Striped spines come up behind the rim, then a head. It looks at the eggs.
		{"dur": 1.2, "on": "thief", "lens": [[0, 0.1, 0.74, -0.6], [1.2, 0.12, 0.8, -0.5]], "at": [[0, 0.25, 0.42, 1.2], [1.2, 0.2, 0.52, 1.2]], "fov": 40,
			"walk": {"thief": [{"t": [0, 0.95], "from": [0.75, 3.7], "to": [0.42, 1.95], "yaw": [168, 162], "ease": [0.05, 0.5]}]},
			"cues": [{"t": 0.0, "pose": ["thief", {"root.lift": -0.36, "head.pitch": -0.6, "eyes.aim": 1.0, "tail.pitch": -0.4}, "egg"]}, {"t": 0.3, "pose": ["thief", {"root.lift": -0.1, "head.pitch": 0.0}]}, {"t": 0.5, "pose": ["thief", {"root.lift": 0.04, "root.pitch": 0.06, "head.pitch": 0.12}]},
				{"t": 0.8, "pose": ["thief", {"head.aim": 0.7, "head.pitch": 0.0}]}]},
		# In profile: the tusks open, go under the end egg, close. It comes up standing in them.
		{"dur": 1.5, "on": "thief", "lens": [[0, 0.72, 0.98, -0.42]], "at": [[0, 0.02, 0.36, 0.95], [0.8, 0.02, 0.36, 0.95], [1.5, 0.03, 0.5, 0.95]], "fov": 48,
			"walk": {"thief": [{"t": [0.0, 0.5], "from": [0, 1.42], "to": [0, 1.07], "yaw": [180, 180], "ease": [0.2, 0.4], "egg": true}]},
			"cues": [{"t": 0.0, "do": ["thief", "tusk"]}, {"t": 0.1, "sfx": ["idle", "thief", 0.5, 0.55]}, {"t": 0.74, "sfx": ["hit", "thief", 0.5, 1.5]}]},
		# The first picture again, and nothing moves in it but the thief: an open hollow.
		{"dur": 1.2, "on": "thief", "stolen": true, "lens": [[0, 0.35, 0.95, -2.3]], "at": [[0, 0.0, 0.36, 0.7]], "fov": 40,
			"walk": {"thief": [{"t": [0, 1.2], "from": [0.5, 2.15], "to": [3.1, 2.95], "yaw": [-74, -72], "ease": [0.01, 0.01]}]}, "cues": [{"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]}]},
		# Too late: the head comes up, and it calls.
		{"dur": 1.4, "on": "player", "stolen": true, "lens": [[0, 0.7, 0.95, -1.5], [1.4, 0.74, 0.95, -1.38]], "at": [[0, 1.75, 0.6, 1.2]], "fov": 42,
			"walk": {"player": [{"t": [0, 1], "from": [1.0, 0.75], "to": [1.0, 0.75], "yaw": [-66, -62]}], "thief": [{"t": [0, 1.4], "from": [5.2, 5.4], "to": [8.4, 7.3], "yaw": [-60, -60], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"head.pitch": 0.05, "eyes.aim": 1.0, "eyes.wide": 0.3}, "thief_head"]}, {"t": 0.15, "pose": ["player", {"eyes.wide": 1.0, "head.pitch": 0.35, "tail.pitch": 0.5, "root.lift": 0.04}]}, {"t": 0.0, "pose": ["thief", {"head.pitch": 0.15}]},
				{"t": 0.55, "pose": ["player", {"jaw.open": 0.9, "jaw.tremble": 0.05, "head.pitch": 0.6, "body.inflate": 0.05}]}, {"t": 0.6, "sfx": ["aggro", "player", 0.8, 1.2]}]},
	]},

	"bite": {"enter": "lid", "leave": "ease", "shots": [
		{"dur": 1.2, "clip": [-8, -1], "curve": 0.8, "on": "player", "with": "foe", "mix": 0.5, "fit": 1.7, "from": "foe", "az": [80, 72], "el": [12, 10], "dist": [3.8, 3.4], "up": [0.55, 0.55], "fov": 42},
		{"dur": 0.6, "clip": [-1, 0], "on": "player", "with": "foe", "mix": 0.5, "fit": 1.6, "from": "foe", "az": [72, 68], "el": [10, 9], "dist": [3.4, 3.1], "up": [0.55, 0.55], "fov": 42, "blend": 0.3,
			"cues": [{"t": 0.42, "sfx": ["hit", "player", 0.75, 0.7]}, {"t": 0.42, "shake": 0.04}]},
		{"dur": 1.6, "on": "player", "from": "face", "az": [40, 26], "el": [5, 9], "dist": [3.0, 2.6], "up": [0.6, 0.68], "fov": 42, "blend": 0.6,
			"cues": [{"t": 0.25, "act": ["player", "roar"]}, {"t": 0.5, "sfx": ["aggro", "player", 0.7, 1.15]}]},
	]},
	# The rough pass of round 3 (storyboard-giant.jpg). z goes towards the giant's post. The rock is twice as high as the creature (cine_scene.gd _dress); the giant comes from the right behind it. Every camera is on
	# the creature's side of it but the peek and what the giant sees.
	"giant": {"enter": "lid", "leave": "lid", "scene": "pass", "shots": [
		# The pebbles jump. It stops dead, the head up, the eye wide. It is going left, as in the next one.
		{"dur": 1.2, "on": "player", "lens": [[0, 1.75, 0.46, -2.7], [1.2, 1.75, 0.46, -2.55]], "at": [[0, 1.7, 0.46, 0.0]], "fov": 36, "fill_at": [3.0, 0.6, 2.6, -4.6], "quake": [0.35, 0.6],
			"walk": {"player": [{"t": [0, 0.5], "from": [2.35, -0.55], "to": [1.75, -0.5], "yaw": [84, 84], "ease": [0.01, 0.35]}], "giant": [{"t": [0, 1.3], "from": [30, 12], "to": [27.7, 11.5], "yaw": [100, 100], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "do": ["player", "startle"]}]},
		# Then it bolts, and flattens itself behind the rock. The giant is only a shaking of the ground.
		{"dur": 1.2, "on": "player", "lens": [[0, 0.75, 0.6, -3.1], [1.2, 0.45, 0.56, -2.9]], "at": [[0, 0.95, 0.5, -0.4], [0.8, 0.3, 0.5, -0.3]], "fov": 42, "fill_at": [3.0, 0.6, 2.6, -4.6], "quake": [0.6, 0.9],
			"walk": {"player": [{"t": [0, 0.7], "from": [1.75, -0.5], "to": [0.0, -0.55], "yaw": [84, 90], "ease": [0.01, 0.35]}], "giant": [{"t": [0, 1.3], "from": [26, 11], "to": [23.7, 10.6], "yaw": [102, 102], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "do": ["player", "press"]}]},
		# The place is empty. One hoof comes down in it.
		{"dur": 1.4, "on": "player", "lens": [[0, -0.5, 0.5, -2.9], [1.4, -0.45, 0.5, -2.8]], "at": [[0, -0.1, 0.75, 1.0], [0.25, -0.1, 0.75, 1.0], [1.1, 0.95, 0.75, 1.0]], "fov": 46, "fill_at": [3.0, 0.6, 2.6, -4.6], "quake": [1.0, 1.0], "flinch": 1.0,
			"walk": {"player": [{"t": [0, 1], "from": [-0.1, -0.55], "to": [-0.1, -0.55], "yaw": [-84, -84]}], "giant": [{"t": [0.15, 1.35], "from": [11.2, 3.7], "to": [6.8, 3.55], "yaw": [95, 96], "ease": [0.15, 0.3]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"root.lift": -0.24, "head.pitch": -0.3, "tail.pitch": -0.5, "shiver": 0.6, "eyes.wide": 1.0}]}]},
		# All the way up. It has stopped; it chews.
		{"dur": 1.5, "on": "giant", "lens": [[0, 0.9, 0.36, -2.7]], "at": [[0, 0.6, 1.6, 6.0], [0.2, 0.6, 1.6, 6.0], [1.35, -1.2, 6.6, 6.0]], "fov": 58, "quake": [0.0, 0.0],
			"walk": {"player": [{"t": [0, 1], "from": [0.05, -0.5], "to": [0.05, -0.5], "yaw": [-84, -84]}], "giant": [{"t": [0, 0.7], "from": [3.6, 6.5], "to": [2.6, 6.4], "yaw": [96, 100], "ease": [0.01, 0.6]}]},
			"cues": [{"t": 0.0, "pose": ["giant", {"chew": 1.0}]}, {"t": 0.0, "pose": ["player", {"root.lift": -0.24, "head.pitch": -0.3, "tail.pitch": -0.5, "shiver": 0.6}]}]},
		# From its side: a rock. Then the top of a head beside it, and one eye.
		{"dur": 1.3, "on": "player", "lens": [[0, 0.35, 0.62, 3.6]], "at": [[0, 0.86, 0.6, -0.5]], "fov": 14, "dim": 0.6,
			"walk": {"player": [{"t": [0.05, 0.75], "from": [0.05, -0.6], "to": [0.6, -0.6], "yaw": [-84, -84], "ease": [0.3, 0.5]}], "giant": [{"t": [0, 1], "from": [2.6, 6.4], "to": [2.6, 6.4], "yaw": [100, 100]}]},
			"cues": [{"t": 0.0, "do": ["player", "peek", 0.1]}]},
		# Its head in profile at the height of its jaw. It chews; it stops, the lips meet; and then, slowly, it looks. Nothing moves.
		{"dur": 3.2, "on": "giant_head", "lens": [[0, -4.4, 6.9, 0.0]], "at": [[0, -1.9, 7.5, 6.0]], "fov": 27, "dim": 0.0, "fill": [16.0, -3.0, 2.0, -4.3],
			"walk": {"player": [{"t": [0, 1], "from": [0.62, -0.6], "to": [0.62, -0.6], "yaw": [-84, -84]}], "giant": [{"t": [0, 1], "from": [2.6, 6.4], "to": [2.6, 6.4], "yaw": [100, 100]}]},
			"cues": [{"t": 0.0, "pose": ["giant", {"chew": 1.0}]}, {"t": 0.75, "pose": ["giant", {"chew": 0.0}]}, {"t": 0.95, "pose": ["giant", {"eyes.aim": 1.0}, [-1.6, 5.0, -2.0]]},
				{"t": 1.0, "glide": ["giant", {"head.aim": [0.9, 1.2]}]}, {"t": 2.7, "kick": ["giant", {"lids": 1.4}]}]},
		# What it sees: a rock, and beside it something very small, that ducks.
		{"dur": 1.0, "on": "player", "lens": [[0, -3.6, 8.5, 7.4]], "at": [[0, 0.1, 1.6, 0.0]], "fov": 25, "dim": 0.45,
			"walk": {"player": [{"t": [0.35, 0.75], "from": [0.7, -0.5], "to": [-0.35, -0.45], "yaw": [-84, -84], "ease": [0.2, 0.5]}], "giant": [{"t": [0, 1], "from": [2.6, 6.4], "to": [2.6, 6.4], "yaw": [100, 100]}]},
			"cues": [{"t": 0.0, "do": ["player", "duck"]}, {"t": 0.0, "pose": ["giant", {"head.aim": 0.9}, [-1.6, 5.0, -2.0]]}]},
		# It was not worth the trouble. A small thing, a big thing, and the pass.
		{"dur": 1.5, "on": "giant", "lens": [[0, 1.7, 0.7, -3.4], [1.5, 1.75, 0.8, -3.6]], "at": [[0, 0.1, 2.7, 6.0]], "fov": 56, "quake": [0.7, 0.6],
			"walk": {"player": [{"t": [0, 1], "from": [1.45, -0.7], "to": [1.45, -0.7], "yaw": [-20, -10]}], "giant": [{"t": [0, 1.5], "from": [2.0, 7.4], "to": [1.2, 10.05], "yaw": [34, 16], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["giant", {"head.aim": 0.0}]}, {"t": 0.0, "pose": ["player", {"root.lift": -0.2, "head.aim": 0.4, "eyes.aim": 1.0}, "giant_head"]}, {"t": 0.4, "pose": ["player", {"root.lift": 0.02, "head.aim": 0.8, "head.pitch": 0.35}]},
				{"t": 0.3, "sfx": ["death", "giant", 0.5, 0.5]}]},
	]},

	# The last picture of the alpha (A266.1), after "giant" and before the end card. The giant goes on through its pass; the camera goes up between the cliffs and over them, and for the first
	# time there is an outside: the island as it is planned, kilometres of it, and a plume of sand that travels. Call: cine.play("beyond") when "giant" has finished; false in a fight.
	"beyond": {"enter": "lid", "leave": "lid", "scene": "beyond", "shots": [
		{"dur": 7.4, "on": "giant", "flow": true, "level": true, "keep": 7.3, "haze": [260.0, 9000.0, 0.85, 0.5, Color(0.78, 0.70, 0.64)], "fov": [[0, 44], [2.0, 44], [5.2, 46]],
			"lens": [[0, 0.5, 1.0, 145.0], [1.3, 1.2, 4.0, 145.5], [3.4, 6.0, 70.0, 148.0], [5.2, 8.0, 131.0, 150.0], [7.4, 8.0, 137.0, 151.0]],
			"at": [[0, 1.8, 4.5, 175.0], [1.3, 2.4, 6.5, 185.0], [3.4, 0.0, 45.0, 500.0], [5.2, -80.0, 50.0, 1800.0], [7.4, -100.0, 60.0, 1800.0]],
			"walk": {"giant": [{"t": [-1.0, 7.4], "from": [9.35, 171.0], "to": [2.2, 179.4], "yaw": [44, 36], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["giant", {"head.pitch": 0.15}]}, {"t": 5.6, "sfx": ["aggro", "giant", 0.35, 0.28]}]},
	]},

	# The first friend (A263.3; storyboard: docs/evidence/cinematics/storyboard2-friend.jpg). x right, z from the player into the herd's nest (its middle at z 5.3). The leader accepts, another
	# of the herd comes along. Call: cine.play("first_friend") when the last phrase lands.
	"first_friend": {"enter": "lid", "leave": "lid", "scene": "herd", "shots": [
		# Apart: a small one in front of four big ones, that look at it.
		{"dur": 1.1, "on": "player", "lens": [[0, 4.4, 0.95, 1.6], [1.1, 4.3, 0.95, 1.65]], "at": [[0, 0.0, 0.6, 3.0]], "fov": 44, "dim": 0.6,
			"walk": {"player": [{"t": [0, 1], "from": [0, 0.9], "to": [0, 0.9], "yaw": [0, 0]}], "leader": [{"t": [0, 1], "from": [0, 5.2], "to": [0, 5.2], "yaw": [180, 180]}],
				"friend": [{"t": [0, 1], "from": [2.0, 7.4], "to": [2.0, 7.4], "yaw": [-160, -160]}], "herd1": [{"t": [0, 1], "from": [-2.2, 7.6], "to": [-2.2, 7.6], "yaw": [150, 150]}], "herd2": [{"t": [0, 1], "from": [4.0, 6.8], "to": [4.0, 6.8], "yaw": [-120, -120]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"head.aim": 0.6, "eyes.aim": 1.0}, "leader_head"]}, {"t": 0.0, "pose": ["leader", {"head.pitch": 0.35, "root.lift": 0.04}]}, {"t": 0.0, "pose": ["friend", {"head.pitch": 0.25}]}, {"t": 0.0, "pose": ["herd1", {"head.pitch": 0.2}]}, {"t": 0.0, "pose": ["herd2", {"head.pitch": 0.3}]},
				{"t": 0.4, "kick": ["friend", {"root.lift": -0.12, "head.pitch": 0.2}]}, {"t": 0.6, "pose": ["leader", {"head.pitch": 0.5, "root.pitch": 0.04}]}, {"t": 0.75, "pose": ["player", {"body.inflate": 0.06, "root.lift": -0.05}]}]},
		# Its last notes.
		{"dur": 1.0, "on": "player", "lens": [[0, 1.5, 0.75, 2.9]], "at": [[0, 0.0, 0.54, 0.4]], "fov": 32, "dim": 0.55,
			"walk": {"player": [{"t": [0, 1], "from": [0, 0.4], "to": [0, 0.4], "yaw": [0, 0]}]},
			"cues": [{"t": 0.0, "do": ["player", "phrase"]}, {"t": 0.12, "sfx": ["idle", "player", 0.6, 1.3]}, {"t": 0.5, "sfx": ["idle", "player", 0.6, 1.55]}]},
		# It has heard. A blink, the lids come down, the head tips, a breath goes out.
		{"dur": 1.0, "on": "leader", "lens": [[0, 1.3, 0.85, 3.0], [1.0, 1.2, 0.83, 3.12]], "at": [[0, 0.0, 0.7, 4.75]], "fov": 30, "dim": 0.6,
			"walk": {"leader": [{"t": [0, 1], "from": [0, 5.3], "to": [0, 5.3], "yaw": [180, 180]}], "herd1": [{"t": [0, 1], "from": [-2.2, 7.6], "to": [-2.2, 7.6], "yaw": [150, 150]}], "friend": [{"t": [0, 1], "from": [2.0, 7.4], "to": [2.0, 7.4], "yaw": [-160, -160]}]},
			"cues": [{"t": 0.0, "do": ["leader", "hears"]}, {"t": 0.0, "pose": ["friend", {"head.pitch": 0.2}]}, {"t": 0.0, "pose": ["herd1", {"head.pitch": 0.15}]}, {"t": 0.85, "sfx": ["idle", "leader", 0.5, 0.6]}]},
		# It comes out to it with the head low.
		{"dur": 1.0, "on": "leader", "lens": [[0, 3.7, 0.72, 2.6], [1.0, 3.4, 0.72, 2.55]], "at": [[0, 0.0, 0.5, 2.7]], "fov": 36, "dim": 0.6,
			"walk": {"player": [{"t": [0, 1], "from": [0, 1.4], "to": [0, 1.4], "yaw": [0, 0]}], "leader": [{"t": [0, 1.0], "from": [0, 4.6], "to": [0, 3.7], "yaw": [180, 180], "ease": [0.05, 0.3]}],
				"herd1": [{"t": [0, 1], "from": [-2.2, 7.6], "to": [-2.2, 7.6], "yaw": [150, 150]}], "friend": [{"t": [0, 1], "from": [1.6, 7.0], "to": [1.6, 7.0], "yaw": [-160, -160]}]},
			"cues": [{"t": 0.0, "pose": ["leader", {"head.pitch": -0.35, "root.lift": -0.04, "lids": 0.2}]}, {"t": 0.0, "pose": ["player", {"eyes.aim": 1.0, "head.aim": 0.5, "eyes.wide": 0.4}, "leader_head"]}, {"t": 0.5, "pose": ["player", {"eyes.wide": 0.0, "root.lift": -0.05, "head.pitch": -0.1}]},
				{"t": 0.1, "sfx": ["grass-rustle", "leader", 0.6, 0.8]}]},
		# A nose on a brow. Both eyes shut, and for a moment nothing moves.
		{"dur": 1.1, "on": "leader", "lens": [[0, 2.0, 0.68, 2.5], [1.1, 1.9, 0.67, 2.5]], "at": [[0, 0.0, 0.52, 2.5]], "fov": 30, "dim": 0.6,
			"walk": {"player": [{"t": [0, 1], "from": [0, 1.74], "to": [0, 1.74], "yaw": [0, 0]}], "leader": [{"t": [0, 1], "from": [0, 3.27], "to": [0, 3.27], "yaw": [180, 180]}]},
			"cues": [{"t": 0.0, "do": ["player", "touch", 0.05]}, {"t": 0.0, "do": ["leader", "touched"]}, {"t": 0.5, "sfx": ["idle", "leader", 0.4, 0.75]}, {"t": 0.56, "sfx": ["idle", "player", 0.35, 1.2]}]},
		# The leader looks round at its own. One of them comes; the rest go back to the grass.
		{"dur": 1.1, "on": "friend", "lens": [[0, -1.6, 1.15, -0.3]], "at": [[0, 1.05, 0.5, 4.2]], "fov": 42, "shade": 1.5,
			"walk": {"player": [{"t": [0, 1], "from": [0.95, 1.5], "to": [0.95, 1.5], "yaw": [-4, -4]}], "leader": [{"t": [0, 1], "from": [-0.9, 4.5], "to": [-0.9, 4.5], "yaw": [150, 150]}], "friend": [{"t": [0, 1.1], "from": [1.75, 5.0], "to": [1.45, 3.75], "yaw": [166, 172], "ease": [0.05, 0.1]}],
				"herd1": [{"t": [0, 1], "from": [-2.2, 7.8], "to": [-2.2, 7.8], "yaw": [110, 110]}], "herd2": [{"t": [0, 1], "from": [4.0, 7.6], "to": [4.0, 7.6], "yaw": [-70, -70]}]},
			"cues": [{"t": 0.0, "pose": ["leader", {"head.pitch": 0.05, "head.yaw": -0.3}]}, {"t": 0.15, "pose": ["leader", {"head.yaw": -0.9}]}, {"t": 0.0, "pose": ["friend", {"head.pitch": 0.1}]}, {"t": 0.0, "pose": ["herd1", {"head.pitch": 0.0}]}, {"t": 0.25, "pose": ["herd1", {"head.pitch": -1.0}]},
				{"t": 0.0, "pose": ["herd2", {"head.pitch": 0.1}]}, {"t": 0.45, "pose": ["herd2", {"head.pitch": -1.0}]}, {"t": 0.0, "pose": ["player", {"head.aim": 0.7, "eyes.aim": 1.0}, "friend_head"]}, {"t": 0.35, "sfx": ["idle", "herd1", 0.4, 0.85]}, {"t": 0.6, "sfx": ["idle", "herd2", 0.4, 1.0]}, {"t": 0.85, "sfx": ["idle", "friend", 0.5, 1.1]}]},
		# And they go. Each looks at the other once.
		{"dur": 1.4, "on": "friend", "lens": [[0, 3.9, 1.3, 1.1], [1.4, 3.9, 1.35, 0.9]], "at": [[0, 0.1, 0.45, 1.5], [1.4, 1.0, 0.45, 1.45]], "fov": 36, "dim": 0.65,
			"walk": {"player": [{"t": [0, 1.4], "from": [-0.7, 1.0], "to": [0.9, 0.85], "yaw": [-96, -96], "ease": [0.01, 0.01]}], "friend": [{"t": [0, 1.4], "from": [-0.6, 2.25], "to": [1.0, 2.1], "yaw": [-96, -96], "ease": [0.01, 0.01]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"head.pitch": 0.15}, "friend_head"]}, {"t": 0.0, "pose": ["friend", {"head.pitch": 0.05}, "player_head"]}, {"t": 0.2, "pose": ["player", {"head.aim": 0.75, "eyes.aim": 1.0}]}, {"t": 0.65, "pose": ["friend", {"head.aim": 0.5}]}, {"t": 0.85, "pose": ["player", {"head.aim": 0.0, "eyes.aim": 0.0, "tail.pitch": 0.3}]}]},
	]},

	"evolve": {"enter": "lid", "leave": "lid", "scene": "home", "shots": [
		# The body it leaves lies down to sleep: its eye shuts, and the picture with it.
		{"dur": 0.9, "on": "old", "lens": [[0, 1.0, 0.95, -2.7]], "at": [[0, 0.0, 0.56, 0.0]], "fov": 28,
			"walk": {"old": [{"t": [0, 1], "from": [0.1, 0.1], "to": [0.1, 0.1], "yaw": [125, 125], "up": 0.1}]}, "cues": [{"t": 0.0, "do": ["old", "curl"]}]},
		# It opens on an egg, warm inside, and the family round it, one head after the other.
		{"dur": 1.3, "on": "egg", "blink": true, "lens": [[0, -0.35, 0.85, -3.5], [1.3, -0.3, 0.85, -3.3]], "at": [[0, 0.0, 0.55, 0.0]], "fov": 38, "shell": "egg",
			"walk": {"kin0": [{"t": [0, 1], "from": [1.5, 0.35], "to": [1.5, 0.35], "yaw": [98, 98]}], "kin1": [{"t": [0, 1], "from": [-1.45, 0.75], "to": [-1.45, 0.75], "yaw": [-122, -122]}]},
			"cues": [{"t": 0.0, "do": ["kin0", "lean_in"]}, {"t": 0.0, "do": ["kin1", "watch"]}]},
		# The camera of the first shot. A crack runs round it, a piece falls, the top comes off, and the body stands up out of the lower half.
		{"dur": 2.0, "on": "egg", "lens": [[0, 1.0, 0.95, -2.7]], "at": [[0, 0.0, 0.56, 0.0]], "fov": 28, "shell": "hatch", "born": 0.55, "walk": {"player": [{"t": [0, 1], "from": [0, 0.24], "to": [0, 0.24], "yaw": [152, 152], "up": 0.12}]},
			"cues": [{"t": 0.0, "do": ["player", "hatch"]}, {"t": 0.12, "sfx": ["hit", "egg", 0.7, 1.7]}, {"t": 0.4, "sfx": ["hit", "egg", 0.8, 1.5]}, {"t": 0.8, "sfx": ["hit", "egg", 1.0, 1.2]}]},
		# What is new on it, against the light.
		{"dur": 0.8, "on": "player", "backlit": ["new_part", 1.5, 0.16], "fov": 33, "shell": "bowl",
			"walk": {"player": [{"t": [0, 1], "from": [0, 0.0], "to": [0, 0.0], "yaw": [165, 165], "up": 0.12}]}, "cues": [{"t": 0.0, "pose": ["player", {"head.pitch": 0.2}]}, {"t": 0.1, "pose": ["player", {"body.inflate": 0.06}]}]},
		# It stands among them, and only the heads turn: there is the way out.
		{"dur": 1.6, "on": "player", "lens": [[0, 0.7, 0.85, -2.9], [1.6, 0.75, 0.9, -3.1]], "at": [[0, 0.0, 0.72, 4.0]], "fov": 36, "shell": "bowl",
			"walk": {"player": [{"t": [0, 1], "from": [0.2, 0.0], "to": [0.2, 0.0], "yaw": [-40, -40], "up": 0.12}], "kin0": [{"t": [0, 1], "from": [1.75, 0.9], "to": [1.75, 0.9], "yaw": [70, 70]}], "kin1": [{"t": [0, 1], "from": [-2.1, 2.2], "to": [-2.1, 2.2], "yaw": [-80, -80]}]},
			"cues": [{"t": 0.0, "pose": ["player", {"head.pitch": 0.1}]}, {"t": 0.0, "pose": ["kin0", {"head.aim": 0.7, "eyes.aim": 1.0, "root.lift": -0.06}, "player_head"]}, {"t": 0.0, "pose": ["kin1", {"head.aim": 0.4, "eyes.aim": 1.0, "head.pitch": -0.3}, "player_head"]},
				{"t": 0.25, "pose": ["player", {"head.pitch": 0.4, "head.aim": 0.8, "eyes.aim": 1.0, "tail.pitch": 0.3}, [0, 12, 60]]}, {"t": 0.4, "sfx": ["aggro", "player", 0.6, 0.9]}, {"t": 0.9, "pose": ["kin1", {"head.pitch": 0.2, "head.aim": 0.7}, [0, 10, 60]]}]},
	]},

	"mound": {"enter": "lid", "leave": "lid", "shots": [
		{"dur": 1.8, "clip": [-6, 5], "curve": 0.9, "on": "mound", "from": "player", "az": [38, 30], "el": [7, 8], "dist": [8.0, 7.2], "m": true, "up": [1.1, 0.9], "fov": 46,
			"cues": [{"t": 0.95, "sfx": ["hit", "mound", 0.9, 0.6]}, {"t": 0.95, "shake": 0.07}, {"t": 0.95, "dust": "mound"}, {"t": 1.25, "sfx": ["death", "mound", 0.7, 0.6]}]},
		{"dur": 2.4, "clip": [5, 29], "on": "mound", "from": "player", "az": [30, 12], "el": [9, 16], "dist": [7.2, 9.0], "m": true, "up": [0.8, 0.6], "fov": 48, "blend": 0.9,
			"cues": [{"t": 1.1, "act": ["player", "roar"]}, {"t": 1.3, "sfx": ["aggro", "player", 0.6, 1.15]}]},
	]},
}

static func length(id: String) -> float:
	var s := 0.0
	for shot in LIST[id].shots:
		s += float(shot.dur)
	return s

## The furthest tick after the event a cinematic shows (0: it needs no copied world).
static func future(id: String) -> int:
	var n := 0
	for shot in LIST[id].shots:
		if shot.has("clip"):
			n = maxi(n, int(shot.clip[1]))
	return n
