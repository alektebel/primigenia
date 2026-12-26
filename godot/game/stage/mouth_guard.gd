extends RefCounted
## The creature that leaves the nest editor can always bite (play notes 2026-12-24). Every task of the prologue needs a bite, and the core takes a body with no mouth, or
## with a head that does not bite (romo, trompa, pinzas, tongue_spring: their mouth stat is 0, so their bite does 0 damage, on the mound too). When an edit takes the last
## head that bites off the body, that edit is undone at once: it is back where it was. No words. play_notes_test.gd play=mouth.

const BITERS := ["fauces", "pico", "jaw_nipper", "beak_crusher", "mandible_shear", "snout_trumpet"]      # core/src/stage_parts.c CP_STAGE_PARTS with mouth > 0; the test asks the core

static func bites(doc: Dictionary) -> bool:
	return doc.get("parts", []).any(func(p): return String(p.type) in BITERS)

## Watch the document model of an open editor. Only a body that could bite is kept from losing it.
static func watch(model) -> void:
	if not bites(model.doc):
		return
	var held: WeakRef = weakref(model)       # the model holds this connection: a lambda that held the model would keep it for ever (0.2 MB each time the creator opens)
	model.changed.connect(func(live: bool) -> void:
		var m = held.get_ref()
		if m != null and not live and not bites(m.doc):
			m.undo())
