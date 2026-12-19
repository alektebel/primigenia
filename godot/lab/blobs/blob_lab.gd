extends Node3D
## The blob lab: red and blue capsules fight under switchable fight styles with all 15 moves of the game's table. Grey-box, GDScript only, no C core,
## no creature rig. Launch:  godot --path godot -- --blob-lab[=<style>[:<kit>[:<mode>]]]      Keys: press ? in the lab (help page) or read the README.
## Plug-ins: styles/ modes/ foes/ bonds/ (scripts), moves/ kits/ data/tunables/ (data). See README.md.

const Factory := preload("res://lab/blobs/core/factory.gd")
const Marks := preload("res://lab/blobs/core/marks.gd")
const Experience := preload("res://lab/blobs/core/experience.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const View := preload("res://lab/blobs/view/view3d.gd")
const Hud := preload("res://lab/blobs/view/hud.gd")
const ChaseCamera := preload("res://game/player/chase_camera.gd")
const CameraSettings := preload("res://game/player/camera_settings.gd")
const PlayerInput := preload("res://game/player/player_input.gd")
const BondView := preload("res://lab/blobs/view/bond_view.gd")
const BondAudio := preload("res://lab/blobs/view/bond_audio.gd")
const ImpactFx := preload("res://lab/blobs/view/impact_fx.gd")

var sim
var data
var tuning
var registry
var marks
var view
var hud
var bond_view
var bond_audio
var fx                           # view/impact_fx.gd: the impact pass you see and hear (squash, burst, numbers, camera, sound)
var cam: Camera3D
var chase
var pin
var settings := {}
var style = null
var ui := "none"                 # none | help | picker | reasons | text
var tune_i := 0
var last_slot := 0
var combo_t0 := 0.0
var popups: Array = []
var last_mark := ""
var text_buf := ""
var why_sel: Array = []
var picker_i := 0
var edges := {}                  # one-shot controls collected from key events, consumed by the next physics tick
var fire_buf := -1
var fire_buf_t := 0.0
var frame_ms: Array = []
var args := ""                   # the part after --blob-lab=
var card_shown := false          # the result card panel (Enter toggles it; it opens by itself when a fight ends)
var _card_seen := 0
var headless := false            # tests: no camera or HUD
var input_fight := -1            # the fight (sim.fight.count) in which the player gave any input: a key, a click, a held move key
var idle_cards := 0              # fights in a row that ended with no input at all (their card is not saved; the lab restarts by itself once, then waits)
var _orbit_moved := false
var hover_foe := -1             # the foe under the mouse (pointer style): the HUD says how strong it is next to the cursor
const START_HEIGHT_DEG := 14.0  # camera/height setting (degrees more elevation than the close band): you look down at the shapes on the ground. Starting value
const START_DISTANCE := 1.3     # camera/distance setting (x the zoom curve). Starting value
const START_ZOOM := 0.2         # ChaseCamera z: 0 close band, 0.15 the old chase band (A54), 0.4 wide. Starting value; the owner decides

func _ready() -> void:
	if args == "":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--blob-lab="):
				args = a.substr(11)
	var parts := args.split(":")
	var exp_id := ""
	var exp_var := ""
	if parts.size() > 0 and parts[0] == "x":                                         # --blob-lab=x:<experience id>
		exp_var = parts[2] if parts.size() > 2 else ""
		exp_id = parts[1] if parts.size() > 1 and parts[1] != "" else "duelist"
		parts = PackedStringArray([])
	var style_id: String = parts[0] if parts.size() > 0 and parts[0] != "" else "melee"
	var kit_id: String = parts[1] if parts.size() > 1 and parts[1] != "" else "biter"
	var mode_id: String = parts[2] if parts.size() > 2 and parts[2] != "" else "ground"
	var foe_mode_id: String = parts[3] if parts.size() > 3 else ""                  # 4th part: the foes' mode (stage 2)
	var bond_id: String = parts[4] if parts.size() > 4 else ""                      # 5th part: a bonding style (song mirror gift playfight), with a wild blob
	if bond_id == "" and foe_mode_id in ["song", "mirror", "gift", "playfight", "copy"]:     # --blob-lab=melee:biter:ground:song (the stage 3 form) still works
		bond_id = foe_mode_id
		foe_mode_id = ""
	var made := Factory.make(style_id, kit_id, mode_id, int(Time.get_ticks_msec()) % 100000 + 1, "bite_only", "wild" if bond_id != "" else "brawler")
	sim = made.sim
	data = made.data
	tuning = made.tuning
	registry = made.registry
	if sim.style == null:
		sim.style = registry.get_item("styles", "melee")
	if sim.mode == null:
		sim.mode = registry.get_item("modes", "ground")
	var mkit: String = sim.mcall(sim.mode, "kit_id", [], "")
	if parts.size() > 2 and parts[1] == "" and mkit != "":
		sim.set_kit(sim.player, mkit)
		sim.config.player_kit = mkit
	style = sim.style
	marks = Marks.new()
	marks.build = _build_id()
	data.load_experiences(marks.experiences_dir())
	if exp_id != "":
		if exp_var != "" and data.experiences.has(exp_id + exp_var):          # --blob-lab=x:titan_angry:2 is the variant preset titan_angry2
			exp_id += exp_var
		if not Experience.apply(sim, exp_id, false, self):
			last_mark = "no experience called '%s' (F6..F11 and Shift+Tab pick one)" % exp_id
		style = sim.style
	if bond_id != "":
		sim.bonding.set_style(bond_id)
	if foe_mode_id != "" and registry.get_item("modes", foe_mode_id) != null:        # --blob-lab=style:kit:mode:foemode:bond
		_apply_foe_mode(foe_mode_id)
	elif bond_id != "":
		_sync_wild()
	if headless:
		return
	process_priority = 10
	view = View.new()
	view.name = "View"
	add_child(view)
	view.build(sim)
	bond_view = BondView.new()
	bond_view.name = "BondView"
	add_child(bond_view)
	bond_view.build(self)
	bond_audio = BondAudio.new()
	bond_audio.name = "BondAudio"
	add_child(bond_audio)
	fx = ImpactFx.new()
	fx.name = "ImpactFx"
	add_child(fx)
	fx.build(self)
	view.fx = fx
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.current = true
	cam.far = 400.0
	add_child(cam)
	settings = CameraSettings.defaults()
	settings["camera/height"] = START_HEIGHT_DEG
	settings["camera/distance"] = START_DISTANCE
	chase = ChaseCamera.new(1.6, PI, func(x, z): return Arena.ground_y(x, z))
	chase.set_zoom(_start_zoom(), true)          # the game's chase camera, one notch out of the close band so the foe and the shapes are in view (wheel zooms)
	chase.cut()
	pin = PlayerInput.new()
	pin.limit = 1000.0
	pin.view_yaw = chase.view_yaw
	pin.lock_frame_fn = func(): return style.frame_yaw(sim, sim.player)
	var layer := CanvasLayer.new()
	layer.name = "HudLayer"
	add_child(layer)
	hud = Hud.new()
	hud.lab = self
	layer.add_child(hud)
	_camera_update(0.0)

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _build_id() -> String:
	var v := OS.get_environment("CPORE_BUILD")
	return v if v != "" else "blob-lab-1"

# ---- labels used by the HUD ------------------------------------------------------------------------------------------------

func style_label() -> String:
	return "%s - %s" % [style.id, style.title()]

## True when the movement mode of your blob owns `key` ("Space", "X", "Q", "E"): its panel line names it, so the fight style does not use it.
func mode_names(key: String) -> bool:
	return key in sim.mcall(sim.mode_of(sim.player), "keys", [], [])

## The key lines at the bottom of the screen: only keys that are true right now. While a bond attempt runs its own keys come first (they win over the
## attack keys, Q / E and the gift E); a mode that owns Space or Q / E (mode_names) takes the dash and the dodge off the style's lines.
func hint_lines() -> Array:
	var out: Array = []
	var bs = sim.bonding.style()
	var running: bool = bs != null and not sim.bonding.att.is_empty()
	var lines: Array = style.help()
	if running:
		out.append_array(bs.help())
		if not lines.is_empty():
			out.append("Not named above: " + str(lines[0]))
	else:
		for l in lines:
			var t := str(l)
			if mode_names("Space"):
				t = t.replace("Space dash (cooldown, no invulnerability unless tuned)", "Space is the mode's key here (no dash)").replace("Space dash", "Space (the mode's key, no dash)")
			if mode_names("Q"):
				t = t.replace("Q / E dodge left / right of the foe line", "Q / E lean (the mode's keys, no dodge)")
			out.append(t)
		if bs != null and sim.bonding.claims_key("e"):
			out.append("E: pick up / drop the gift food (the bond's key, not a dodge or lean)")
		if bs != null and sim.bonding.style_id == "song":
			out.append("L: song guide.  1 and 2 are the notes once a bond runs (J); until then they attack")
	if sim.exp_id != "":
		out.append("Experience %s: F6 duelist  F7 brawler  F8 hunter  F10 pack leader  F11 jaws  Shift+Tab cycles  Enter result card  F5 saves it   ` scenario list  F12 / Shift+F12 next / previous scenario" % sim.exp_id)
		for r in sim.rules_on():
			for l in r.help():
				out.append(str(l))
	else:
		out.append("Experiences (whole fights): F6 duelist  F7 brawler  F8 hunter  F10 pack leader  F11 jaws  (Shift+Tab cycles, Enter result card)   ` scenario list  F12 / Shift+F12 next / previous scenario")
	out.append("K kit  Shift+K foe kit  O foe brain  P/Shift+P foes  I friend  Shift+I foe in next mode  Z foe size (Shift+Z yours)  M mode  Shift+M foes' mode  C counters  R restart")
	out.append("N bond style  J bond  F5 save pick  G good  B off  V cannot tell  Y words  ? help   . impact on / off (hit-stop, knockback, shake, sounds, foes that move)")
	return out

func mode_label() -> String:
	return "%s" % sim.mode.title()

func tune_keys() -> Array:
	var mid := ""
	var p = sim.player
	if p != null and last_slot < p.kit.size():
		mid = str(p.kit[last_slot])
	var prefixes: Array = []
	for r in sim.rules:
		prefixes.append(r.id)
	prefixes.append_array([sim.mode.id, str(sim.config.foe_mode), str(sim.config.foe_brain), "impact"])
	var keys: Array = tuning.keys_for(style.id, mid, prefixes)
	if sim.bonding.style_id != "":                       # the bonding style's numbers come first, then the shared bond.* ones
		var extra: Array = []
		for pre in [sim.bonding.style_id + ".", "bond."]:
			for k in data.tunable_order:
				if k.begins_with(pre):
					extra.append(k)
		keys = extra + keys
	return keys

func tune_key() -> String:
	var k := tune_keys()
	if k.is_empty():
		return ""
	tune_i = clampi(tune_i, 0, k.size() - 1)
	return k[tune_i]

# ---- switching -----------------------------------------------------------------------------------------------------------------

func set_style(id: String) -> void:
	var s = registry.get_item("styles", id)
	if s == null or s == style:
		return
	style = s
	sim.style = s
	for b in sim.blobs:
		s.reset(sim, b)
	_combo_changed()
	last_mark = "style: %s" % id

func cycle_style(dir: int) -> void:
	var ids: Array = Factory.STYLE_ORDER.duplicate()                   # Tab cycles the four of F1..F4; pointer comes with its experience (F12)
	var i := ids.find(style.id)
	set_style(ids[posmod(i + dir, ids.size())])

func cycle_kit(foe: bool, dir: int = 1) -> void:
	var ids: Array = Factory.kit_ids(data)
	var cur: String = sim.config.foe_kit if foe else sim.config.player_kit
	var nxt: String = ids[posmod(ids.find(cur) + dir, ids.size())]
	if foe:
		sim.config.foe_kit = nxt
		sim.apply_foe_config()
	else:
		sim.config.player_kit = nxt
		sim.set_kit(sim.player, nxt)
		for b in sim.blobs:
			if b.team == "friend":
				sim.set_kit(b, nxt)
	_combo_changed()
	sim.reset_fight()

func cycle_brain() -> void:
	var ids: Array = Factory.BRAIN_ORDER.duplicate()
	for id in registry.ids("foes"):
		if id not in ids and id != "friend":
			ids.append(id)
	var i := ids.find(sim.config.foe_brain)
	sim.config.foe_brain = ids[posmod(i + 1, ids.size())]
	sim.apply_foe_config()
	_combo_changed()

func _mode_ids() -> Array:
	return registry.ordered("modes", Factory.MODE_ORDER)

## M: your next movement mode (your kit follows it when the mode has one: fly -> flyer ...). Shift+M: the foes' next mode (their kit and brain follow).
func cycle_mode(foe := false) -> void:
	var ids: Array = _mode_ids()
	if ids.is_empty():
		return
	if foe:
		_apply_foe_mode(ids[posmod(ids.find(sim.config.foe_mode) + 1, ids.size())])
	else:
		set_my_mode(ids[posmod(ids.find(sim.mode.id) + 1, ids.size())])
	_combo_changed()

## Shift+I: one more foe, in the mode after the last foe's (so up to four foes of mixed modes), with that mode's kit and brain.
func _add_foe_next_mode() -> void:
	var ids: Array = _mode_ids()
	var mix: Array = sim.config.foe_mix
	var last: String = str(mix[-1]) if not mix.is_empty() else str(sim.config.foe_mode)
	sim.config.n_wild = 1 if sim.bonding.style_id != "" else 0
	sim.add_foe_in(ids[posmod(ids.find(last) + 1, ids.size())])
	_combo_changed()
	last_mark = "foes: " + ", ".join(sim.config.foe_mix)

func set_my_mode(id: String) -> void:
	sim.set_player_mode(id)
	var kit: String = sim.mcall(sim.mode, "kit_id", [], "")
	if kit != "":
		sim.config.player_kit = kit
		sim.set_kit(sim.player, kit)
		for b in sim.blobs:
			if b.team == "friend":
				sim.set_kit(b, kit)
	last_mark = "mode: %s" % id

func _apply_foe_mode(id: String) -> void:
	var m = registry.get_item("modes", id)
	if m == null:
		return
	sim.config.foe_mode = id
	sim.config.foe_mix = []
	var mk: String = sim.mcall(m, "kit_id", [], "")
	var mb: String = sim.mcall(m, "foe_brain", [], "")
	if mk != "":
		sim.config.foe_kit = mk
	sim.config.foe_brain = mb if mb != "" else ("brawler" if sim.config.foe_brain in ["flyer", "burrower", "percher"] else sim.config.foe_brain)
	sim.apply_foe_config()
	_sync_wild()
	last_mark = "foe mode: %s" % id

## With a bonding style on: foes that stand on the ground are wild blobs (stage 3); foes in another mode (or mixed modes) stay what they are and one extra
## wild blob walks the ground beside them. Always restarts the fight.
func _sync_wild() -> void:
	var on: bool = sim.bonding.style_id != ""
	var ground: bool = str(sim.config.foe_mode) == "ground" and (sim.config.foe_mix as Array).is_empty()
	sim.config.n_wild = 1 if (on and not ground) else 0
	if on and ground:
		sim.config.foe_brain = "wild"
		sim.apply_foe_config()
	elif sim.config.foe_brain == "wild":
		sim.config.foe_brain = "brawler"
		sim.apply_foe_config()
	sim.reset_fight()

func cycle_size(player := false) -> void:
	var sizes := ["small", "medium", "large"]
	var key := "player_size" if player else "foe_size"
	sim.config[key] = sizes[(sizes.find(sim.config[key]) + 1) % 3]
	_combo_changed()
	sim.reset_fight()

func _combo_changed() -> void:
	combo_t0 = sim.time

func combo_ctx() -> Dictionary:
	return {"style": style.id, "kit": sim.config.player_kit, "foe_kit": sim.config.foe_kit, "foe_brain": sim.config.foe_brain, "mode": sim.mode.id, "foe_mode": str(sim.config.foe_mode) if (sim.config.foe_mix as Array).is_empty() else "+".join(sim.config.foe_mix),
			"n_foes": int(sim.config.n_foes), "seconds_played": snappedf(sim.time - combo_t0, 0.1), "numbers_changed": tuning.over.duplicate(),
			"outcome": sim.outcome(), "counters": sim.counters_on, "seed": sim.seed_value,
			"bond": sim.bonding.style_id, "bond_outcome": sim.bonding.last.duplicate(),
			"experience": sim.exp_id, "scenario": sim.scenario_id, "impact": sim.impact.on_i(), "card": sim.last_card.duplicate(true)}.merged(style.card_extra(sim))

## The reasons of B: the bond ones while a bonding style is on screen.
func why_list() -> Array:
	return marks.WHY_BOND if sim.bonding.style_id != "" else marks.WHY

func mark(verdict: String, why: Array = [], text: String = "") -> void:
	var names: Array = []
	var list := why_list()
	for i in why:
		names.append(list[int(i) - 1])
	if marks.write(combo_ctx(), verdict, names, text):
		last_mark = "marked %s%s" % [verdict, (" (" + ", ".join(names) + ")") if not names.is_empty() else ""]
	else:
		last_mark = "could not write the marks file"

## The experience on key slot `i` (F6 F7 F8 F10 F11 = 0..4): the shipped five come first in data.experience_order.
func _exp_at(i: int) -> String:
	var o: Array = data.experience_order
	return str(o[i]) if i < o.size() else ""

## F6.. / Shift+F6..: the whole preset, or only its rules, style and numbers (the kit, foes and friends stay).
func apply_experience(id: String, rules_only: bool) -> void:
	if id == "" or not Experience.apply(sim, id, rules_only, self):
		last_mark = "no such experience"
		return
	style = sim.style
	tune_i = 0
	card_shown = false
	last_mark = "experience: %s%s" % [id, " (rules and numbers only)" if rules_only else ""]
	if view != null:
		_reset_cam()

## A button of the result panel: "retry" restarts the fight, "stronger" sends you to get stronger.
func card_button(id: String) -> void:
	note_input()
	if id == "stronger" and sim.scenario_id != "titan_angry":
		get_stronger()
	else:
		sim.reset_fight()

## "Get stronger" after a loss: the loop scenario restarts with the friends you have made; anywhere else a calm creature walks in (the copy bond is switched on if no bond is) and
## what you befriend stays with you through the retries.
func get_stronger() -> void:
	if sim.scenario_id != "loop":
		if sim.bonding.style_id == "":
			sim.bonding.set_style("copy")
		sim.config.n_wild = maxi(int(sim.config.n_wild), 1)
		sim.config["carry"] = true
	sim.reset_fight()
	last_mark = "get stronger: click a calm creature to befriend it (copy: repeat its moves, gift: fruit); friends stay for the next try"

## The scenario picker (` list, F12 next, Shift+F12 previous): scenario `i` of data.scenario_order starts, the list closes.
func start_scenario(i: int) -> void:
	ui = "none"
	var order: Array = data.scenario_order
	if i < 0 or i >= order.size():
		return
	apply_experience(str(order[i]), false)
	if view == null:
		return

func step_scenario(dir: int) -> void:
	var order: Array = data.scenario_order
	if order.is_empty():
		return
	var i: int = order.find(sim.scenario_id)
	start_scenario(0 if i < 0 else posmod(i + dir, order.size()))

## F5: the fight on screen as a new experience file in user://blob_lab/experiences/ (it joins the Shift+Tab cycle).
func save_experience() -> String:
	var e := Experience.capture(sim, "saved " + Time.get_datetime_string_from_system())
	var id := Experience.save(marks.experiences_dir(), e)
	if id == "":
		last_mark += "  (could not save the experience)"
		return ""
	data.load_experiences(marks.experiences_dir())
	last_mark += "  + experience " + id
	return id

## . : the impact pass on / off (hit-stop, knockback, squash, shake, numbers, sounds, foes that move, the opening, the reacting HUD). One key, so the owner can A/B it.
func toggle_impact() -> void:
	tuning.set_value("impact.on", 1.0 - float(tuning.get_i("impact.on")))
	last_mark = "impact %s" % ("ON" if sim.impact.on() else "off")
	if not sim.impact.on():
		Engine.time_scale = 1.0

func save_pick() -> String:
	var path: String = tuning.save_pick(marks.picks_dir(), style.id, sim.config.player_kit, sim.player.kit)
	last_mark = ("saved pick " + path.get_file()) if path != "" else "could not save the pick"
	return path

func load_newest_pick() -> void:
	var d := DirAccess.open(marks.picks_dir())
	if d == null:
		last_mark = "no picks saved yet"
		return
	var files: Array = []
	for f in d.get_files():
		if f.ends_with(".json"):
			files.append(f)
	files.sort()
	if files.is_empty():
		last_mark = "no picks saved yet"
		return
	var pick: Dictionary = tuning.load_pick(marks.picks_dir() + "/" + files[-1])
	if pick.is_empty():
		last_mark = "could not read the pick"
		return
	if pick.has("style"):
		set_style(str(pick.style))
	last_mark = "loaded " + files[-1]

# ---- per frame -----------------------------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if sim == null or headless:
		return
	fire_buf_t -= dt
	if sim.freeze > 0.0:                          # hit pause: keep the pressed keys for the next tick
		sim.step(dt)
		return
	var ctrl := {}
	if ui == "none" and sim.player.alive:
		ctrl = _read_controls()
	sim.player_ctrl = ctrl
	var before: float = sim.time
	sim.step(dt)
	for e in sim.events:
		if e.type == "hit":
			var att = sim.blob_by_id(e.att)
			if e.dmg > 0.0 and sim.impact.on() and fx != null:
				continue                                       # impact on: the number pops at the contact point (view/impact_fx.gd)
			var txt = "%d" % int(round(e.dmg)) if e.dmg > 0.0 else {"avoid": "dodged", "negate": "blocked", "reduce": "blocked"}.get(e.effect, "0")
			if e.effect in ["interrupt", "break", "guard_break"]:
				txt += " " + str(e.effect)
			if not (e.get("tags", []) as Array).is_empty():
				txt += "  " + ", ".join(e.tags)
			var col := Color(1, 0.55, 0.45) if att != null and att.team == "foe" else Color(0.6, 0.85, 1.0)
			popups.append({"text": txt, "pos": e.pos, "age": 0.0, "color": col, "size": 18, "life": 0.9, "h": 2.2})
	if fx != null:
		fx.on_events(sim.events)
	for e in sim.events:
		if e.type == "bond_end":
			marks.write_bond(e.outcome, sim.scenario_id, int(sim.config.n_friends))
	for e in sim.events:
		if e.type == "sound" and bond_audio != null:
			bond_audio.play(e)
	sim.clear_events()
	_check_card()
	if sim.fight.count != _seen_fight:
		_seen_fight = sim.fight.count
	for p in popups:
		p.age += dt
	popups = popups.filter(func(p): return p.age < float(p.get("life", 0.9)))

var _seen_fight := 0

## A fight just ended: print the result card, append it to fights.jsonl, show the panel.
func _check_card() -> void:
	if sim.card_seq == _card_seen:
		return
	_card_seen = sim.card_seq
	card_shown = true
	var c: Dictionary = sim.last_card
	print(card_text(c))
	var had: bool = input_fight == int(sim.fight.count)
	if had:
		idle_cards = 0
		sim.auto_reset = true
		if not marks.write_fight(c):
			last_mark = "could not write fights.jsonl"
	else:                                      # nobody played this fight (the owner's Duelist and Brawler sessions saved 100+ of these): no record, and no endless restarts
		idle_cards += 1
		sim.auto_reset = idle_cards <= 1
		last_mark = "no input in this fight: its card is not saved%s" % ("" if sim.auto_reset else " (waiting: press any key or R)")

## Any key or click of the player (not a restart) counts as input in the fight on screen.
func note_input() -> void:
	input_fight = int(sim.fight.count)
	idle_cards = 0
	sim.auto_reset = true

## The result card as plain lines (printed, and drawn by the HUD).
static func card_lines(c: Dictionary) -> Array:
	if c.is_empty():
		return ["no fight finished yet"]
	var out: Array = []
	out.append("%s  %s  %.1f s  (seed %s)" % [str(c.get("scenario", "")) if str(c.get("scenario", "")) != "" else c.get("experience", "?"), "WON" if c.get("won", false) else "LOST", float(c.get("seconds", 0.0)), str(c.get("seed", "?"))])
	if c.has("lead"):
		out.append("%s.  %s" % [str(c.lead), str(c.reason)])
	out.append("hits given %d / taken %d    damage given %.0f / taken %.0f" % [int(c.hits_given), int(c.hits_taken), float(c.dmg_given), float(c.dmg_taken)])
	out.append("foe attacks %d   avoidable %d   avoided %d" % [int(c.foe_attacks), int(c.avoidable), int(c.avoided)])
	out.append("no attack of yours in progress %.1f s   sprinting %.1f s   moved %.0f m   longest dry spell %.1f s" % [float(c.idle_s), float(c.sprint_s), float(c.distance), float(c.longest_dry_s)])
	var parts: Array = []
	var rc: Dictionary = c.get("rules", {})
	for k in rc:
		parts.append("%s %s" % [k, str(rc[k])])
	if not parts.is_empty():
		out.append(", ".join(parts))
	if int(c.get("impact", 0)) == 1:
		out.append("impact ON   best hit counter x%d   openings %d (used %d)" % [int(c.get("best_combo", 0)), int(c.get("openings", 0)), int(c.get("opening_hits", 0))])
	elif c.has("impact"):
		out.append("impact off")
	return out

static func card_text(c: Dictionary) -> String:
	return "FIGHT CARD: " + " | ".join(card_lines(c))

func _read_controls() -> Dictionary:
	var s: Dictionary = pin.sample()
	var ctrl := {"move": Vector2.ZERO, "gait": 1}
	if style.id == "pointer":
		var cg = _cursor_ground()
		if cg != null:
			ctrl["cursor"] = cg
	if int(s.get("verb", 0)) == PlayerInput.VERB_HEADING:
		ctrl.move = Vector2(float(s.hx), float(s.hz)).normalized()
		note_input()
		ctrl.gait = 2 if int(s.get("run", 0)) == 1 else (0 if int(s.get("walk", 0)) == 1 else 1)
	elif int(s.get("walk", 0)) == 1:
		ctrl.gait = 0
	if fire_buf >= 0 and fire_buf_t > 0.0:
		ctrl.fire = fire_buf
		fire_buf = -1
	for k in edges:
		ctrl[k] = edges[k]
	edges.clear()
	ctrl.hold = Input.is_physical_key_pressed(KEY_F)
	ctrl.slot_held = [Input.is_physical_key_pressed(KEY_1), Input.is_physical_key_pressed(KEY_2), Input.is_physical_key_pressed(KEY_3), Input.is_physical_key_pressed(KEY_4)]
	ctrl.up = Input.is_physical_key_pressed(KEY_SPACE)                 # mode keys: Space up / jump, X down / dig / dive, Q E lean
	ctrl.down = Input.is_physical_key_pressed(KEY_X)
	var lean_e: bool = Input.is_physical_key_pressed(KEY_E) and not sim.bonding.claims_key("e")      # a key the bond is using is not also a lean
	var lean_q: bool = Input.is_physical_key_pressed(KEY_Q) and not sim.bonding.claims_key("q")
	ctrl.lean = (1.0 if lean_e else 0.0) - (1.0 if lean_q else 0.0)
	return ctrl

func _process(dt: float) -> void:
	if sim == null or headless:
		return
	var t0 := Time.get_ticks_usec()
	_interpolate()
	hover_foe = -1
	if style.id == "pointer" and cam != null and ui == "none":
		var mp := get_viewport().get_mouse_position()
		hover_foe = ray_pick(sim, cam.project_ray_origin(mp), cam.project_ray_normal(mp))
	if fx != null:
		fx.frame(dt)
	_camera_update(dt)
	view.sync()
	bond_view.sync()
	frame_ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	if frame_ms.size() > 600:
		frame_ms.pop_front()

func _reset_cam() -> void:
	chase.reset_behind()
	chase.set_zoom(_start_zoom())

## The camera's start zoom: the lab's, or the scenario's own (the titans zoom out: `cam_zoom` in the preset).
func _start_zoom() -> float:
	return float(sim.scenario.get("cam_zoom", START_ZOOM)) if sim != null else START_ZOOM

## Blobs are stepped at 60 Hz; what is drawn (and what the camera follows) is interpolated by the physics fraction, so a 144 Hz screen is smooth.
func _interpolate() -> void:
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	for b in sim.blobs:
		b.draw_pos = b.prev_pos.lerp(b.pos, f)
		b.draw_yaw = b.prev_yaw + Shapes.angle_diff(b.prev_yaw, b.yaw) * f

func _camera_update(dt: float) -> void:
	var p = sim.player
	var info: Dictionary = style.camera(sim, p)
	var enemy = null
	if bool(info.fighting) and info.enemy != null:
		enemy = {"x": info.enemy.x, "z": info.enemy.y}
	CameraSettings.apply(chase, settings)
	var dp: Vector2 = p.draw_pos
	chase.top_speed = tuning.get_f("global.run_mps") * p.size_k
	var vp := get_viewport().get_visible_rect().size
	var r: Dictionary = chase.update({"x": dp.x, "z": dp.y, "yaw": p.draw_yaw, "speed": p.vel.length(), "vx": p.vel.x, "vz": p.vel.y}, enemy, bool(info.fighting) and enemy != null, dt, vp.x / maxf(vp.y, 1.0))
	cam.fov = chase.fov_base + float(r.fov_add)
	cam.position = r.position
	cam.look_at(r.aim)
	if fx != null and fx.on():                                          # impact on: trauma shake (offset and roll) and the zoom punch on top of the chase camera
		var sh: Dictionary = fx.camera()
		cam.position += cam.global_transform.basis * (sh.offset as Vector3)
		cam.rotate_object_local(Vector3(0, 0, 1), float(sh.roll))
		cam.fov += float(sh.fov_add)
	pin.view_yaw = chase.view_yaw

# ---- input ---------------------------------------------------------------------------------------------------------------------------

var _orbit_btn := 0

func _input(ev: InputEvent) -> void:
	if sim == null or headless:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN and ui == "none":
			note_input()
		_mouse_button(mb)
		return
	if ev is InputEventMouseMotion:
		if _orbit_btn != 0:
			_orbit_moved = true
			chase.orbit_active = true
			chase.orbit((ev as InputEventMouseMotion).relative.x, (ev as InputEventMouseMotion).relative.y)
			if pin.frame_yaw != null:
				pin.frame_yaw = chase.view_yaw
		return
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k: InputEventKey = ev
	var fight_before: int = int(sim.fight.count)
	var handled := _ui_key(k)
	if sim.fight.count == fight_before and k.physical_keycode != KEY_ESCAPE:
		note_input()                                                  # any key (not one that restarted the fight) is input
	if handled:
		get_viewport().set_input_as_handled()
		return
	if _lab_key(k):
		get_viewport().set_input_as_handled()

func _mouse_button(e: InputEventMouseButton) -> void:
	if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and ui == "none" and hud != null and (sim.fight.state == "won" or sim.fight.state == "lost"):
		for b in hud.layout_card():                                           # the result panel's buttons take the click
			if (b.rect as Rect2).has_point(e.position):
				card_button(str(b.id))
				return
	if ui == "scenarios":                                                      # the list takes the clicks while it is open
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and hud != null:
			hud.layout_scenarios()
			for i in hud.scenario_rows.size():
				if (hud.scenario_rows[i] as Rect2).has_point(e.position):
					start_scenario(i)
					break
		return
	if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
		chase.zoom(-1.0)
	elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
		chase.zoom(1.0)
	elif style.right_click_moves() and e.button_index == MOUSE_BUTTON_RIGHT:           # pointer: right click = move there (layout 0) or dash (layout 1); the camera drag is the middle button
		if ui == "none":
			var g = _ground_at(e.position)
			if style.layout(sim) == 1:
				if g != null:
					edges["rmb_down" if e.pressed else "rmb_up"] = {"pos": g}
			elif e.pressed and g != null:
				edges["move_to"] = g
	elif e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_MIDDLE:
		var bit := 1 if e.button_index == MOUSE_BUTTON_RIGHT else 2
		if e.pressed:
			if e.button_index == MOUSE_BUTTON_MIDDLE and _copying():
				edges["mmb"] = true                                        # the copy bond's fallback for a spin (the camera drag still works)
			_orbit_btn |= bit
			chase.orbit_active = true
		else:
			_orbit_btn &= ~bit
			chase.orbit_active = _orbit_btn != 0
			if e.button_index == MOUSE_BUTTON_MIDDLE and not _copying() and not (style.right_click_moves() and _orbit_moved):
				_reset_cam()
		if e.pressed:
			_orbit_moved = false
	elif e.button_index == MOUSE_BUTTON_LEFT and ui == "none":
		if style.id == "pointer":
			var g = _ground_at(e.position)
			if g != null:
				var ev := {"pos": g, "pick": ray_pick(sim, cam.project_ray_origin(e.position), cam.project_ray_normal(e.position))}
				edges["lmb_down" if e.pressed else "lmb_up"] = ev
		elif e.pressed:
			var g2 = _ground_at(e.position)
			if g2 != null:
				edges["pick_pos"] = g2

## A copy attempt runs on the pointer style: the middle button is a gesture (the spin) as well as the camera.
func _copying() -> bool:
	return style.id == "pointer" and sim.bonding.style_id == "copy" and not sim.bonding.att.is_empty()

## The ground point under a screen position (null when the ray does not reach it).
func _ground_at(p: Vector2) -> Variant:
	var o := cam.project_ray_origin(p)
	var n := cam.project_ray_normal(p)
	if absf(n.y) > 0.001:
		var t := -o.y / n.y
		if t > 0.0:
			var hit := o + n * t
			return Vector2(hit.x, hit.z)
	return null

func _cursor_ground() -> Variant:
	if cam == null or headless:
		return null
	return _ground_at(get_viewport().get_mouse_position())

## The foe (blob id, -1 none) whose body the mouse ray goes through: the nearest to the camera whose axis (a vertical line over its feet) is within its radius + 0.25 m of the ray.
static func ray_pick(sim, o: Vector3, n: Vector3) -> int:
	var best := -1
	var best_t := 1e9
	for e in sim.blobs:
		if e.team != "foe" or not e.alive or e.passive or sim.hidden(e):
			continue
		var a := Vector3(e.pos.x, e.ground_y + e.z, e.pos.y)
		var h: float = e.height()
		var w := a - o
		# the closest point of the segment (a + up s, s in 0..h) to the ray o + n t
		var c := n.y                                    # n . up
		var den := 1.0 - c * c
		var sv := 0.0
		if den > 1e-6:
			sv = clampf((c * n.dot(w) - w.y) / den, 0.0, h)
		var q := a + Vector3.UP * sv
		var t := maxf((q - o).dot(n), 0.0)
		var dist := (o + n * t).distance_to(q)
		if dist < e.r + 0.25 and t < best_t:
			best_t = t
			best = e.id
	return best

func _ui_key(k: InputEventKey) -> bool:
	match ui:
		"scenarios":
			var n: int = data.scenario_order.size()
			var c: int = k.physical_keycode
			var d := _digit(k)
			if c == KEY_0 or c == KEY_KP_0:
				d = 10
			if c == KEY_ESCAPE or c == KEY_QUOTELEFT:
				ui = "none"
			elif c == KEY_UP or c == KEY_W:
				picker_i = posmod(picker_i - 1, maxi(n, 1))
			elif c == KEY_DOWN or c == KEY_S:
				picker_i = posmod(picker_i + 1, maxi(n, 1))
			elif c == KEY_ENTER or c == KEY_KP_ENTER:
				start_scenario(picker_i)
			elif d >= 1 and d <= n:
				start_scenario(d - 1)
			return true
		"help":
			if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_QUESTION or k.physical_keycode == KEY_H:
				ui = "none"
			return true
		"picker":
			_picker_key(k)
			return true
		"reasons":
			var d := _digit(k)
			if d >= 1 and d <= 6:
				if d in why_sel:
					why_sel.erase(d)
				else:
					why_sel.append(d)
			elif k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
				mark("off", why_sel)
				ui = "none"
			elif k.physical_keycode == KEY_ESCAPE:
				ui = "none"
			return true
		"text":
			if k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
				if text_buf.strip_edges() != "":
					mark("note", [], text_buf.strip_edges())
				ui = "none"
			elif k.physical_keycode == KEY_ESCAPE:
				ui = "none"
			elif k.physical_keycode == KEY_BACKSPACE:
				text_buf = text_buf.left(maxi(0, text_buf.length() - 1))
			elif k.unicode >= 32 and text_buf.length() < 120:
				text_buf += char(k.unicode)
			return true
	return false

func _digit(k: InputEventKey) -> int:
	var c: int = k.physical_keycode
	if c >= KEY_1 and c <= KEY_9:
		return c - KEY_0
	if c >= KEY_KP_1 and c <= KEY_KP_9:
		return c - KEY_KP_0
	return -1

func _picker_key(k: InputEventKey) -> void:
	var n: int = sim.data.move_order.size()
	var c: int = k.physical_keycode
	if c == KEY_UP or c == KEY_W:
		picker_i = posmod(picker_i - 1, n)
	elif c == KEY_DOWN or c == KEY_S:
		picker_i = posmod(picker_i + 1, n)
	elif c == KEY_U or c == KEY_ESCAPE or c == KEY_ENTER:
		ui = "none"
	elif c == KEY_BACKSPACE:
		pass
	else:
		var d := _digit(k)
		if d >= 1 and d <= 4:
			sim.data.kits["custom"][d - 1] = sim.data.move_order[picker_i]
			_custom_changed()
	if c == KEY_BACKSPACE:
		for i in range(3, -1, -1):
			if sim.data.kits["custom"][i] != "":
				sim.data.kits["custom"][i] = ""
				break
		_custom_changed()

func _custom_changed() -> void:
	if sim.config.player_kit == "custom":
		sim.set_kit(sim.player, "custom")

func _lab_key(k: InputEventKey) -> bool:
	var c: int = k.physical_keycode
	var shift := k.shift_pressed
	if k.keycode == KEY_QUESTION or c == KEY_H:
		ui = "help"
		return true
	var bk := _bond_key_name(k)
	if bk != "" and sim.bonding.on_key(bk, sim.bonding.now(Engine.get_physics_interpolation_fraction())):
		return true                                  # a key the bonding style is using right now (1 2 Q E L ...): it does not reach the fight
	match c:
		KEY_N: cycle_bond(-1 if shift else 1); return true
		KEY_J: toggle_bond(); return true
		KEY_F1: set_style(Factory.STYLE_ORDER[0]); return true
		KEY_F2: set_style(Factory.STYLE_ORDER[1]); return true
		KEY_F3: set_style(Factory.STYLE_ORDER[2]); return true
		KEY_F4: set_style(Factory.STYLE_ORDER[3]); return true
		KEY_TAB:
			if shift:
				apply_experience(Experience.next_id(data, sim.exp_id, 1), false)
			else:
				cycle_style(1)
			return true
		KEY_F6: apply_experience(_exp_at(0), shift); return true
		KEY_F7: apply_experience(_exp_at(1), shift); return true
		KEY_F8: apply_experience(_exp_at(2), shift); return true
		KEY_F10: apply_experience(_exp_at(3), shift); return true
		KEY_F11: apply_experience(_exp_at(4), shift); return true
		KEY_F12: step_scenario(-1 if shift else 1); return true                  # next / previous scenario (the picker order)
		KEY_QUOTELEFT:                                                            # the key left of 1 (the `): the scenario list
			ui = "scenarios"
			picker_i = maxi(0, data.scenario_order.find(sim.scenario_id))
			return true
		KEY_ENTER, KEY_KP_ENTER: card_shown = not card_shown; return true
		KEY_PERIOD: toggle_impact(); return true
		KEY_K: cycle_kit(shift); return true
		KEY_U: ui = "picker"; return true
		KEY_O: cycle_brain(); return true
		KEY_P:
			if shift:
				sim.remove_foe()
			else:
				sim.add_foe()
			_combo_changed()
			return true
		KEY_I:
			if shift:
				_add_foe_next_mode()
			else:
				sim.add_friend()
			return true
		KEY_Z: cycle_size(shift); return true
		KEY_M: cycle_mode(shift); return true
		KEY_C: sim.counters_on = not sim.counters_on; _combo_changed(); last_mark = "counters %s" % ("on" if sim.counters_on else "off"); return true
		KEY_R: sim.reset_fight(); return true
		KEY_F5: save_pick(); save_experience(); return true
		KEY_F9: load_newest_pick(); return true
		KEY_G: mark("good"); return true
		KEY_V: mark("unsure"); return true
		KEY_B: why_sel = []; ui = "reasons"; return true
		KEY_Y: text_buf = ""; ui = "text"; return true
		KEY_ESCAPE: get_tree().quit(); return true
		KEY_HOME: _reset_cam(); return true
		KEY_T: edges["cycle_target"] = true; return true
		KEY_SPACE:
			if not mode_names("Space"):                      # a mode that uses Space (take off, climb, jump, stick) takes it from the style's dash
				edges["dash"] = true
			edges["jump"] = true
			return true
		KEY_X: edges["act"] = true; return true
		KEY_F:
			if style.id == "pointer":
				tuning.set_value("pointer.ground_move", float((tuning.get_i("pointer.ground_move") + 1) % 3))
				last_mark = "ground click: " + style.variant(sim)
				return true
		KEY_L:
			if style.id == "pointer":                                  # the pointer's mouse layout: 1 left moves / attacks and right dashes, 0 the old one (a bond style's L is answered before this)
				tuning.set_value("pointer.layout", 1.0 - float(tuning.get_i("pointer.layout")))
				last_mark = "mouse layout %d: %s" % [tuning.get_i("pointer.layout"), "left click moves or attacks, right click dashes" if tuning.get_i("pointer.layout") == 1 else "left click attacks or lunges, right click moves"]
				return true
		KEY_Q:
			if not mode_names("Q"):
				edges["dodge"] = -1
			return true
		KEY_E:
			if not mode_names("E"):
				edges["dodge"] = 1
			return true
		KEY_0: _tune_reset(); return true
		KEY_PAGEUP: _tune_pick(-1); return true
		KEY_PAGEDOWN: _tune_pick(1); return true
		KEY_KP_SUBTRACT: _tune_change(-1); return true
		KEY_KP_ADD: _tune_change(1); return true
	if k.keycode == KEY_BRACKETLEFT or c == KEY_BRACKETLEFT:
		_tune_pick(-1)
		return true
	if k.keycode == KEY_BRACKETRIGHT or c == KEY_BRACKETRIGHT:
		_tune_pick(1)
		return true
	if k.keycode == KEY_MINUS or c == KEY_MINUS:
		_tune_change(-1)
		return true
	if k.keycode == KEY_EQUAL or k.keycode == KEY_PLUS or c == KEY_EQUAL:
		_tune_change(1)
		return true
	var d := _digit(k)
	if style.id == "pointer" and d >= 7 and d <= 9:            # live toggles of the pointer style: 7 cursor aims, 8 charge, 9 swipe
		var key: String = "pointer." + ["aim_cursor", "charge_on", "swipe_on"][d - 7]
		tuning.set_value(key, 1.0 - float(tuning.get_i(key)))
		last_mark = "%s %s" % [key.get_slice(".", 1), "ON" if tuning.get_i(key) == 1 else "off"]
		return true
	if d == 5 or d == 6:                              # call rule: 5 all on my target, 6 back to me
		edges["call"] = "focus" if d == 5 else "back"
		return true
	if d >= 1 and d <= 4:
		last_slot = d - 1
		fire_buf = d - 1
		fire_buf_t = 0.2
		return true
	return false

func _bond_key_name(k: InputEventKey) -> String:
	var d := _digit(k)
	if d >= 1:
		return str(d)
	match k.physical_keycode:
		KEY_Q: return "q"
		KEY_E: return "e"
		KEY_L: return "l"
	return ""

## N: off, then each bonding style. The first press also puts wild blobs in the arena (foe brain wild) and restarts the fight.
func cycle_bond(dir: int) -> void:
	var was: String = sim.bonding.style_id
	var only: Array = sim.scenario.get("bond_cycle", [])                       # the loop scenario: N switches between copy and gift only
	var id: String
	if not only.is_empty():
		id = str(only[posmod(only.find(was) + dir, only.size())])
		sim.bonding.set_style(id)
		_combo_changed()
		last_mark = "bond: %s" % id
		return
	id = sim.bonding.cycle(dir)
	if id != "" and (was == "" or sim.bonding.wild_blobs().is_empty()):
		_sync_wild()
	elif id == "":
		sim.config.n_wild = 0
	_combo_changed()
	last_mark = "bond: %s" % (id if id != "" else "off")

## J: start a bonding attempt with the nearest wild blob, or stop the one that runs.
func toggle_bond() -> void:
	if not sim.bonding.att.is_empty():
		sim.bonding.stop()
	else:
		sim.bonding.start()

func _tune_pick(dir: int) -> void:
	var keys := tune_keys()
	if keys.is_empty():
		return
	tune_i = posmod(tune_i + dir, keys.size())

func _tune_change(dir: int) -> void:
	var key := tune_key()
	if key != "":
		tuning.nudge(key, dir)

func _tune_reset() -> void:
	var key := tune_key()
	if key != "":
		tuning.set_value(key, tuning.default_of(key))
