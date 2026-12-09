extends RefCounted
## Builds the pieces of the lab without any node: data, tuning, registry and a sim with a style, a mode and a first fight. The lab scene and the tests use it.

const Data := preload("res://lab/blobs/core/data.gd")
const Tuning := preload("res://lab/blobs/core/tuning.gd")
const Registry := preload("res://lab/blobs/core/registry.gd")
const Sim := preload("res://lab/blobs/core/sim.gd")

const STYLE_ORDER := ["duel", "melee", "target", "softlock"]      # F1..F4
const BRAIN_ORDER := ["dummy", "brawler", "skirmisher", "ranged", "coward"]
const MODE_ORDER := ["ground", "fly", "canopy", "dig", "swim", "climb"]      # M cycles in this order, then any other mode file
const KIT_ORDER := ["bite_only", "biter", "charger", "spitter", "tail", "fire", "custom"]

static func make(style_id := "melee", player_kit := "biter", mode_id := "ground", seed_value := 1, foe_kit := "bite_only", foe_brain := "brawler", n_foes := 1) -> Dictionary:
	var data := Data.new()
	data.load_all()
	var tuning := Tuning.new(data)
	var reg := Registry.new()
	reg.load_all()
	var sim := Sim.new(data, tuning, reg)
	sim.seed_it(seed_value)
	sim.config.player_kit = player_kit
	sim.config.foe_kit = foe_kit
	sim.config.foe_brain = foe_brain
	sim.config.n_foes = n_foes
	sim.style = reg.get_item("styles", style_id)
	sim.mode = reg.get_item("modes", mode_id)
	sim.reset_fight()
	return {"sim": sim, "data": data, "tuning": tuning, "registry": reg}

static func kit_ids(data) -> Array:
	var out: Array = []
	for k in KIT_ORDER:
		if data.kits.has(k):
			out.append(k)
	for k in data.kit_order:
		if k not in out:
			out.append(k)
	return out
