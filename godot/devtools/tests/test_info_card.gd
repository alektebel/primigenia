extends RefCounted
# The creature info card (AT-3 part 1): the known-facts store, the card's text per state, the fade, ES and EN.

const Card := preload("res://ui/info_card.gd")
const Facts := preload("res://ui/known_facts.gd")
const Strings := preload("res://ui/strings.gd")

const RONDO := 3
static func info(over := {}) -> Dictionary:
	var d := {"id": 5, "species_id": RONDO, "species": "Rondo", "diet": 0, "temperament": 0, "trust": 40, "bonded": false, "family": false, "old_one": false, "carcass_meat": -1}
	d.merge(over, true)
	return d

func run(t) -> void:
	var game = t.root.get_node_or_null("Game")
	if game != null:
		game.settings["language"] = "en"
	var f := Facts.new()
	# --- the store: each rule learns its fact exactly once
	f.see(RONDO, 40.0, 5.0)
	t.check(f.mask(RONDO) == 0, "far away (40 m) teaches nothing")
	f.see(RONDO, 24.0, 1.0)
	t.check(not f.has(RONDO, Facts.SEEN), "1 s in view is not enough to have seen it")
	t.check(not f.has(RONDO, Facts.TEMPER), "24 m is beyond the temperament range")
	f.see(RONDO, 24.0, 0.6)
	t.check(f.has(RONDO, Facts.SEEN), "seen after 1.5 s within 25 m")
	f.see(RONDO, 18.0, 0.1)
	t.check(f.has(RONDO, Facts.TEMPER), "temperament within 20 m")
	f.ate_near(RONDO, 35.0)
	t.check(not f.has(RONDO, Facts.DIET), "an eat event at 35 m teaches nothing")
	f.ate_near(RONDO, 12.0)
	t.check(f.has(RONDO, Facts.DIET), "an eat event within 30 m teaches the diet")
	t.eq(f.learned_log.size(), 3, "three facts learned, three log entries (no duplicates)")
	t.check(not f.learn(RONDO, Facts.SEEN), "a fact is learned once")
	t.check(not f.understood(RONDO), "not understood before the weakness")
	f.weak_hit(RONDO)
	t.check(f.understood(RONDO), "seen, diet, temperament and weakness: understood")
	# --- card states
	var none := Facts.new()
	var m: Dictionary = Card.build(info(), none)
	t.eq(m.name, "Unknown species", "unseen: Unknown species")
	t.check(m.diet == "?" and m.temper == "?" and m.weak == "?", "unlearned facts read ?")
	t.check(not m.understood and m.friend_kind == "trust" and is_equal_approx(m.trust, 0.4), "trust ring at 40 %")
	var seen := Facts.new()
	seen.learn(RONDO, Facts.SEEN)
	m = Card.build(info(), seen)
	t.check(m.name == "Rondo" and m.diet == "?", "seen: the name shows, the diet still ?")
	seen.learn(RONDO, Facts.DIET | Facts.TEMPER)
	m = Card.build(info(), seen)
	t.check(m.diet == "Herbivore" and m.temper == "Timid", "diet and temperament once learned")
	m = Card.build(info({"diet": 3}), seen)
	t.eq(m.diet, "Scavenger", "a scavenger reads Scavenger")
	t.eq(Strings.t("ic_diet_3"), "Scavenger", "scavenger text")
	m = Card.build(info({"weak_hint": "weak_bright_light"}), seen)
	t.eq(m.weak, "?", "weakness unknown: ?")
	seen.weak_hit(RONDO)
	game_lang(game, "es")
	t.eq(Card.build(info({"weak_hint": "weak_bright_light"}), seen).weak, "la luz intensa", "the weakness hint is translated")
	game_lang(game, "en")
	m = Card.build(info({"weak_hint": "weak_bright_light"}), seen)
	t.check(m.weak == "bright light" and m.understood, "weakness hint shows once learned, and the card says understood")
	m = Card.build(info({"bonded": true}), none)
	t.check(m.friend_kind == "bonded" and m.friend == "Bonded" and m.name == "Rondo" and m.understood, "bonded: Bonded, everything known")
	m = Card.build(info({"family": true}), none)
	t.check(m.friend_kind == "pack" and m.friend == "In your pack", "packmate: In your pack")
	m = Card.build(info({"old_one": true}), none)
	t.check(not m.old_one, "the Old one badge waits until the creature is seen")
	m = Card.build(info({"old_one": true}), seen)
	t.check(m.old_one, "Old one badge for a seen giant")
	t.check(Card.build(info({"carcass_meat": 10}), seen).is_empty(), "a carcass gets no card")
	t.check(Card.build({}, seen).is_empty(), "no target, no card")
	if game != null:
		game.settings["language"] = "es"
	m = Card.build(info(), none)
	t.eq(m.name, "Especie desconocida", "Spanish: especie desconocida")
	m = Card.build(info({"bonded": true}), none)
	t.eq(m.friend, "Vinculado", "Spanish: bonded")
	if game != null:
		game.settings["language"] = "en"
	# --- the fade: 150 ms, ease-out, never from scale 0 (alpha only), and shown within a frame of the target
	var card := Card.new()
	t.root.add_child(card)
	await t.process_frame
	card.set_info(info(), none)
	t.check(card.active(), "active as soon as a target is set")
	card._process(0.075)
	t.check(card.visible and card._alpha > 0.4 and card._alpha < 0.6, "half faded at 75 ms")
	card._process(0.1)
	t.eq(card._alpha, 1.0, "fully in after 150 ms")
	card.set_info(info({"id": 6, "species": "Zancuda", "species_id": 4}), none)
	card._process(0.016)
	t.eq(card._alpha, 1.0, "a new target while open swaps at once, no re-fade")
	t.eq(card.scale, Vector2.ONE, "the card is never scaled")
	card.hide_now = true
	card._process(0.2)
	t.check(not card.visible, "hidden after the fade out when a menu covers it")
	card.hide_now = false
	card.clear()
	card._process(0.2)
	t.check(not card.visible and not card.active(), "no target, no card")
	# --- placement: top-left, clear of the right-hand pack column (x >= viewport - 250)
	card.set_info(info(), none)
	var r: Rect2 = card.card_rect()
	t.check(r.position.x < 40.0 and r.end.x < 400.0 and r.position.y < 40.0, "the card sits top-left")
	card.queue_free()

static func game_lang(game, l: String) -> void:
	if game != null:
		game.settings["language"] = l
