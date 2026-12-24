extends RefCounted
## What the look tuner can edit, in plain Spanish. Text is Spanish (the source language); look_strings.gd has the English.
## Mouth ranges are MouthLooks.RANGES (the documented safe ranges); nothing here invents a range for a mouth parameter.
const Looks := preload("res://creature/mouth_looks.gd")
const PP := preload("res://creature/part_proportions.gd")
const Ex := preload("res://creature/exemplars.gd")

## The 15 review creatures, in the owner's order. id = res://game/data/<id>.json; swap = the skull look shown when "boca nueva" is on for a creature
## whose own mouth is another part (preview only: the game draws that part); look = the look of a creature whose mouth part is `fauces`.
const ROSTER := [
	{"id": "rondo", "gname": "Rondo", "name": "Rondo", "swap": "bear", "look": ""},
	{"id": "zanco", "gname": "Zanco", "name": "Zanco", "swap": "horse", "look": ""},
	{"id": "espinodo", "gname": "Espinodo", "name": "Espinodo", "swap": "", "look": "boar"},
	{"id": "garfio", "gname": "Garfio", "name": "Garfio", "swap": "", "look": "wolf"},
	{"id": "acechalunas", "gname": "Acechalunas", "name": "Acechalunas", "swap": "croc", "look": ""},
	{"id": "babosa", "gname": "Babosa", "name": "Babosa", "swap": "rodent", "look": ""},
	{"id": "brujula", "gname": "Brujula", "name": "Brújula", "swap": "", "look": "", "radial": true},
	{"id": "corona", "gname": "Corona", "name": "Corona", "swap": "", "look": "", "radial": true},
	{"id": "merodeador", "gname": "Merodeador", "name": "Merodeador", "swap": "", "look": "cat"},
	{"id": "hatchling", "gname": "Hatchling", "name": "Cría", "swap": "rodent", "look": ""},
	{"id": "starters/a_grazer", "gname": "Starter A: Grazer-hunter", "name": "Inicial A (pastor)", "swap": "horse", "look": ""},
	{"id": "starters/b_runner", "gname": "Starter B: Lean runner", "name": "Inicial B (corredor)", "swap": "wolf", "look": ""},
	{"id": "starters/c_sprawler", "gname": "Starter C: Armoured sprawler", "name": "Inicial C (reptante)", "swap": "croc", "look": ""},
	{"id": "starters/d_knuckle", "gname": "Starter D: Knuckle-walker", "name": "Inicial D (nudillos)", "swap": "bear", "look": ""},
	{"id": "starters/e_first", "gname": "Starter E: First loop", "name": "Inicial E (primer bucle)", "swap": "", "look": "starter"},
]
## The look a creature wears when the owner has chosen nothing: the game's own (MouthLooks.BY_NAME), else the preview skull of the roster.
static func default_wear(gname: String) -> String:
	if Looks.BY_NAME.has(gname):
		return str(Looks.BY_NAME[gname])
	for r in ROSTER:
		if r["gname"] == gname:
			return str(r["swap"] if r["swap"] != "" else r["look"])
	return "starter"
const MOUTH_PARTS := ["pico", "romo", "jaw_nipper"]

const LOOK_ES := {"starter": "inicial", "wolf": "lobo", "cat": "gato", "croc": "cocodrilo", "horse": "caballo", "boar": "jabalí",
	"rodent": "roedor", "bear": "oso", "beak": "pico"}

# ---------------------------------------------------------------- (a) mouth: key, label, hint (from the PARAMS comments), kind
## kind: "f" float slider, "i" integer slider, "enum" dropdown, "col" colour, "skull" dropdown.
const MOUTH_GROUPS := [
	{"title": "Forma del hocico", "fields": [
		["length", "Largo del hocico", "Cuánto se alarga el hocico por delante de las muelas; la bisagra y la mejilla no se mueven.", "f"],
		["width", "Ancho del hocico", "Ancho de todo el hocico (sin la mejilla).", "f"],
		["taper", "Afinado de la punta", "Cuánto se estrecha el frente: 0 paralelo, 0,5 la punta mide la mitad que el fondo.", "f"],
		["bulb", "Bulto tras la punta", "Ensanche justo detrás de la punta (nariz de cocodrilo, hocico de caballo).", "f"],
		["depth", "Altura del hocico", "Grosor vertical del hocico: plano de cocodrilo 0,4; caballo 1,4.", "f"],
		["tilt", "Inclinación del hocico", "Cabeceo del hocico contra la cabeza: el caballo mira abajo, el jabalí arriba (radianes).", "f"],
		["scale", "Tamaño de toda la boca", "Tamaño de la boca entera frente a la cabeza (roedor pequeña, caballo y oso grande).", "f"],
	]},
	{"title": "Mandíbula y mejilla", "fields": [
		["jaw_depth", "Profundidad de la mandíbula", "Altura de la mandíbula inferior por delante de la rama.", "f"],
		["corner", "Esquina de la mandíbula", "Altura de la esquina de atrás de la mandíbula (ángulo del maxilar, el músculo masetero): 0 mandril, 1 oso o gato grande.", "f"],
		["cheek", "Ancho de la mejilla", "Anchura de la mejilla sobre las muelas de atrás.", "f"],
		["under", "Largo de la mandíbula inferior", "Mandíbula inferior entre la superior: menos de 1 normal, 1 borde con borde, más de 1 mordida de bulldog.", "f"],
		["gape", "Apertura máxima", "Cuánto se abre la mandíbula como mucho, en radianes (herbívoros poco, gatos y cocodrilos mucho).", "f"],
		["mand_depth", "Grosor del hueso de la mandíbula", "Altura del hueso a media mandíbula / largo de la mandíbula (hiena 0,29; caballo 0,18).", "f"],
		["mand_back", "Final de la mandíbula", "Dónde acaba la mandíbula por detrás: más cerca de la bisagra, la rama sube recta (caballo).", "f"],
		["mand_chin", "Altura del mentón", "Altura en el mentón / altura a media mandíbula.", "f"],
		["mand_cor", "Altura de la apófisis coronoides", "Punta de la rama sobre la fila de dientes / largo de la mandíbula.", "f"],
		["mand_vee", "Apertura en V de la mandíbula", "Ancho de la mandíbula en el mentón / ancho detrás (la V vista desde abajo).", "f"],
		["mand_con", "Altura de la bisagra", "Bisagra (cóndilo) sobre la fila de dientes / largo de la mandíbula (hiena 0,23; caballo 0,47).", "f"],
		["smile", "Sonrisa", "Curva de la línea de dientes: positivo las comisuras suben (sonrisa), negativo caen.", "f"],
	]},
	{"title": "Dientes", "fields": [
		["canine", "Largo del colmillo", "Largo de los colmillos. 0 = sin colmillos (caballo, roedor).", "f"],
		["curve", "Curva del colmillo", "Cuánto se curvan hacia atrás los colmillos (gato 0,65; lobo 0,4).", "f"],
		["canine_w", "Grosor del colmillo", "Grosor de los colmillos.", "f"],
		["tusk", "Colmillos hacia fuera", "Colmillos girados hacia fuera y arriba, por encima de los labios (jabalí).", "f"],
		["incisor", "Largo de los incisivos", "Largo de los dientes delanteros. Roedor 0,6.", "f"],
		["incisors", "Pares de incisivos", "Pares de incisivos en el frente de cada mandíbula.", "i"],
		["cheek_teeth", "Muelas por lado", "Muelas por lado y mandíbula.", "i"],
		["cheek_size", "Tamaño de las muelas", "Altura de las muelas.", "f"],
		["cheek_kind", "Forma de las muelas", "Cono, cuchilla (carnicero) o bloque plano (moler).", "enum"],
		["cheek_from", "Dónde empiezan las muelas", "Dónde arranca la fila de muelas, como fracción de la mandíbula (un hueco antes es el diastema).", "f"],
		["beak", "Borde de pico", "Borde córneo en el frente de las dos mandíbulas (sustituye a los dientes de delante; usar con incisivos 0 y colmillo 0).", "f"],
	]},
	{"title": "Labios y nariz", "fields": [
		["lip", "Labios", "Cuánto tapan los labios los dientes en reposo.", "f"],
		["nose_kind", "Forma de la nariz", "Forma de la almohadilla de la nariz: perro, oso, pequeña, gato, disco, caballo o cocodrilo.", "nose"],
		["nose", "Tamaño de la nariz", "Tamaño de la almohadilla de la nariz (0 ninguna).", "f"],
	]},
	{"title": "Colores", "fields": [
		["gum", "Color de la encía", "Color de la encía y el interior de la boca.", "col"],
		["tooth_col", "Color del diente", "Esmalte común, o un color propio (el roedor lo tiene naranja).", "col"],
		["nose_col", "Color de la nariz", "Color de la almohadilla de la nariz.", "col"],
	]},
	{"title": "Base", "fields": [
		["skull", "Cráneo de partida", "Qué cráneo se deforma: mandril (hocico de simio) o perro (cráneo de perro).", "skull"],
		["open", "Apertura de reposo", "Un buen ángulo de boca abierta para fotos, en radianes (no deforma nada).", "f"],
	]},
]
const CHEEK_KINDS := ["cono", "cuchilla", "bloque plano"]

static func mouth_range(key: String) -> Vector2:
	var r: Array = Looks.RANGES[key]
	return Vector2(float(r[0]), float(r[1]))

static func mouth_step(key: String, kind: String) -> float:
	if kind == "i":
		return 1.0
	var r := mouth_range(key)
	return .005 if (r.y - r.x) < .6 else .01

# ---------------------------------------------------------------- (b) per-species multipliers
## [part type, key, label, hint, min, max, step, built-in default when SPECIES_LOOK does not name it, kind ("f" or "b" switch)]
const SPECIES_FIELDS := [
	["ojo", "scale", "Tamaño del ojo", "Multiplicador del ojo de esta especie, después de la regla de proporciones.", .4, 2.5, .01, 1.0, "f"],
	["ojo", "lift", "Altura del ojo", "Sube el ojo sobre la cabeza (en radios del ojo). Merodeador lo tiene tapado bajo la joroba.", -.5, 1.0, .01, 0.0, "f"],
	["cuerno", "scale", "Largo del cuerno", "Multiplicador del largo del cuerno de esta especie.", .4, 2.5, .01, 1.0, "f"],
	["cresta", "scale", "Tamaño de la cresta", "Multiplicador de la cresta de esta especie.", .4, 2.5, .01, 1.0, "f"],
	["cresta", "web", "Membrana de la cresta", "Cuánta membrana une las púas de la cresta (0 sin membrana).", 0.0, 1.0, .05, 1.0, "f"],
	["cresta", "dark", "Cresta oscura", "Interruptor: la cresta es oscura en lugar de hueso.", 0.0, 1.0, 1.0, 0.0, "b"],
	["cresta", "straight", "Cresta recta", "Interruptor: púas rectas en lugar de curvadas.", 0.0, 1.0, 1.0, 0.0, "b"],
	["romo", "scale", "Tamaño del romo", "Multiplicador del bulto de la frente (romo) de esta especie.", .4, 2.5, .01, 1.0, "f"],
	["jaw_nipper", "scale", "Tamaño de las pinzas", "Multiplicador de las pinzas de la mandíbula (jaw_nipper) de esta especie.", .4, 2.5, .01, 1.0, "f"],
]

# ---------------------------------------------------------------- (c) proportion rules per part family
## A family: title (Spanish), what (one line), items: [name, label, hint, min, max, step, kind] kind "s" scalar, "r" range min/max pair.
const FAMILY_EYE := "ojos"
static func family_of(type: String, category := "") -> String:
	if type == "ojo":
		return "ojo"
	if type == "fauces":
		return "fauces"
	if category == "legs" or type in ["pata", "zanca", "pezuna", "leg_sprinter"]:
		return "patas"
	if type == "eye_stalk" or type == "tallo":
		return "tallo"
	if PP.SIZE_CLAMP.has(type):
		return "size:" + type
	if PP.FIT.has(type):
		return "fit:" + type
	return ""

static func family_title(fam: String) -> String:
	if fam.begins_with("size:") or fam.begins_with("fit:"):
		return "Familia «%s»" % fam.substr(fam.find(":") + 1)
	return {"ojo": "Familia «ojos»", "fauces": "Familia «boca de cráneo»", "patas": "Familia «patas y pies»", "tallo": "Familia «ojos de tallo»"}.get(fam, fam)

## The sliders of one family.
static func family_items(fam: String) -> Array:
	match fam:
		"ojo":
			return [
				["EYE_FRAC", "Tamaño del ojo (proporción)", "Diámetro del globo como parte del diámetro de la cabeza, en la cabeza de referencia.", .1, .5, .005, "s"],
				["EYE_ALLOMETRY", "Cuánto bajan los ojos en cabezas grandes", "0 = misma proporción siempre; más = las cabezas grandes tienen el ojo proporcionalmente menor.", 0.0, .6, .01, "s"],
				["EYE_MIN", "Ojo más pequeño permitido", "Suelo de la proporción: nunca un guisante que nadie encuentre.", .08, .3, .005, "s"],
				["EYE_MAX", "Ojo más grande permitido", "Techo de la proporción: nunca un ojo de insecto (salvo que la especie pida más).", .2, .6, .005, "s"],
			]
		"fauces":
			return [
				["MOUTH_WIDTH_FRAC", "Ancho del hocico en la cabeza", "Ancho del hocico como parte del diámetro de la cabeza donde se une.", .5, 1.0, .005, "s"],
				["MOUTH_WIDTH_RANGE", "Rango permitido del ancho", "Mínimo y máximo de esa proporción, pase lo que pase con el tamaño.", .4, 1.0, .005, "r"],
			]
		"patas":
			return [
				["LEG_W_OVER_TORSO", "Grosor de la pata / tronco", "Grosor de la pata como parte del diámetro del tronco en la cadera (mínimo y máximo).", .03, .6, .005, "r"],
				["FOOT_CLAMP", "Tamaño del pie (mín. y máx.)", "El pie crece con el peso que carga; esto limita cuánto.", .5, 2.0, .01, "r"],
			]
		"tallo":
			return [
				["FIT.tallo.len", "Largo del tallo / cabeza", "Largo del tallo ocular medido en anchos de cabeza (mínimo y máximo).", .2, 5.0, .05, "r"],
				["FIT.eye_stalk.len", "Largo del tallo (pieza eye_stalk)", "Igual para la pieza eye_stalk.", .2, 5.0, .05, "r"],
				["FIT.eye_stalk.wid", "Ancho del tallo (pieza eye_stalk)", "Ancho del tallo en anchos de cabeza (mínimo y máximo).", .05, 1.5, .01, "r"],
				["STALK_EYE_MULT", "Tamaño del ojo del tallo", "El globo del tallo es esta vez un ojo normal de la misma cabeza.", 1.0, 4.0, .05, "s"],
			]
	if fam.begins_with("size:"):
		var t := fam.substr(5)
		return [["SIZE_CLAMP." + t, "Tamaño de «%s»" % t, "Mínimo y máximo del tamaño del gen: la altura dibujada es una parte de la cabeza.", .05, 2.0, .01, "r"]]
	if fam.begins_with("fit:"):
		var t := fam.substr(4)
		var out: Array = []
		var rule: Dictionary = PP.FIT[t]
		var ref: String = {"D": "diámetro de la cabeza donde se monta", "B": "diámetro máximo del cuerpo", "L": "largo del cuerpo"}[rule["ref"]]
		for k in ["len", "wid"]:
			if rule.has(k):
				var top := maxf(2.0, snappedf(rule[k].y * 2.0, .1))   # twice the built-in ceiling: room to experiment, no 6-body-width spines
				out.append(["FIT.%s.%s" % [t, k], ("Largo de «%s»" if k == "len" else "Ancho de «%s»") % t, ("Largo" if k == "len" else "Ancho") + " medido en %s (mínimo y máximo)." % ref, 0.0, top, .02, "r"])
		return out
	return []

static func prop_default(name: String):
	if name.begins_with("SIZE_CLAMP."):
		return PP.SIZE_CLAMP[name.substr(11)]
	if name.begins_with("FIT."):
		var p := name.split(".")
		return PP.FIT[p[1]][p[2]]
	var gs: GDScript = PP
	return gs.get_script_constant_map()[name]
