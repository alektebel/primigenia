"""Where each clip of the page starts in the recording, and what A, B and C are. Times are frames of the movie (30 a second), found from the marks and events of record.gd's log."""


def mark(name, off=0):
    return lambda r: r.marks[name] + off


def play(name, after, off=0, rate=None, nth=0):
    """The nth time the game plays `name` after a mark."""
    def at(r):
        hits = [p["f"] for p in r.rows if p["k"] == "play" and p["name"] == name and p["f"] >= r.marks[after] and (rate is None or abs(p["r"] - rate) < 0.01)]
        return hits[nth] + off
    return at


def bite(after, nth, off):
    """The nth bite of the player that lands and does not kill."""
    def at(r):
        return [t["f"] for t in r.rows if t["k"] == "tick" and t["f"] >= r.marks[after] and any(e[0] == 1 and e[1] == 0 and e[3] == 0 for e in t["ce"]) and not any(e[0] == 7 for e in t["ce"])][nth] + off
    return at


def miss(after, nth, off):
    """The nth bite of the player that reaches nobody: it starts one (event 31), and no hit of the player (combat event 1, fighter 0) comes before its next."""
    def at(r):
        ticks = [t for t in r.rows if t["k"] == "tick" and t["f"] >= r.marks[after]]
        starts = [t["f"] for t in ticks if any(e[0] == 31 for e in t["se"])]
        hits = [t["f"] for t in ticks if any(e[0] == 1 and e[1] == 0 and e[3] == 0 for e in t["ce"])]
        out = [s for s, n in zip(starts, starts[1:] + [10 ** 9]) if not any(s <= h < min(n, s + 25) for h in hits)]
        return out[nth] + off
    return at


# id, name on the page, start, seconds, silent: the moment itself makes no sound today (steps and birds may be heard in the clip)
MOMENTS = [dict(zip(("id", "name", "at", "s", "silent"), m)) for m in [
    ("01-nido", "El nido, al empezar", mark("first_key", -15), 5.4, False),
    ("02-huevo", "Se llevan el huevo", mark("control"), 3, True),
    ("03-nacer", "Naces", mark("evolve", -5), 3, True),
    ("04-pasos", "Pasos: andar y correr", mark("steps_run", -100), 6.6, False),
    ("05-aviso", "El ladrón avisa antes de atacar", play("click", "fight1", -40, 1.5), 3.4, False),
    ("06-muerdes", "Muerdes y aciertas", bite("fight2", 1, -45), 4, False),
    ("07-fallas", "Muerdes y fallas", miss("fight2", 2, -24), 3, True),
    ("08-herida", "Te hieren", mark("hurt", -60), 4, False),
    ("09-esquivas", "Esquivas", play("dodge", "fight2", -40), 3, False),
    ("10-muere", "Muere un enemigo", play("death", "fight1", -60), 4, False),
    ("11-monticulo", "El montículo recibe mordiscos y se rompe", mark("mound_broken", -150), 7, False),
    ("12-llama", "Un Rondo llama", play("note-2", "steps_end", -40), 3.2, False),
    ("13-cantas", "Respondes: bien y mal", mark("answer_wrong", -10), 6, False),
    ("14-amigo", "Se une un amigo", mark("friend", -75), 5, False),
    ("15-coges", "Creador: coges una pieza", mark("part_pick", -36), 3, False),
    ("16-colocas", "Creador: la colocas", mark("part_drop", -45), 3.2, False),
    ("17-no-puedes", "Creador: no puedes pagarla", mark("cannot_pay_press", -25), 3.2, False),
    ("18-evolucionas", "Evolucionas", mark("done_pressed", -30), 6, False),
    ("19-gigante-lejos", "La llamada del gigante, de lejos", mark("hatched", 8), 5.4, True),
    ("20-gigante-cerca", "El paso del gigante, cerca", mark("giant_near", 2), 3.7, True),
    ("21-mueres", "Mueres y vuelves", mark("dead", -45), 6, False),
    ("22-fin", "La tarjeta final", mark("prologue_done", 2), 5, True),
]]

for _m in MOMENTS:       # filmed after the end card: from the `tail` recording when the long one stopped before them
    _m["tail"] = _m["id"][:2] in ("08", "20", "21")

NOTE_GAIN = 3.7      # the new notes sit 3.7 dB lower in their files (make_candidates.py NOTE_LUFS): with this the three are level


def notes(kind):
    return {"swap": dict([("note-%d" % k, "note-%s-%d" % (kind, k)) for k in range(4)] + [("note-wrong", "note-%s-wrong" % kind)]), "gain_db": NOTE_GAIN}


def giant(file=None):
    # The call comes from the giant at the pass, 172 m from the nest, with its own reach (booth.gd `far`): the game's own players are silent beyond 100 m, so today nothing would be heard.
    v = {"extra": [{"after": 6, "name": "aggro", "p": [5.0, 50.0, -174.0], "v": 3.0, "r": 0.5 if file is None else 1.0, "far": True}]}
    if file:
        v["swap"] = {"aggro": file}
    return v


# The letters are shuffled on purpose: today's sound is not always the same letter. The key is in docs/briefs/sound-ear-result.md, never on the page.
ROWS = [
    {"id": "mordisco", "name": "El mordisco", "at": bite("fight2", 1, -45), "s": 6, "own": ["hit"], "versions": {
        "A": {"swap": {"hit": "bite-c"}}, "B": {}, "C": {"swap": {"hit": "bite-b"}}}},
    {"id": "canto", "name": "El canto de la manada", "at": play("note-2", "steps_end", -30), "s": 7, "own": ["note-0", "note-1", "note-2", "note-3", "note-wrong"], "versions": {
        "A": {}, "B": notes("c"), "C": notes("b")}},
    {"id": "gigante", "name": "La llamada del gigante", "at": mark("hatched", 6), "s": 7.7, "versions": {
        "A": giant("giant-b"), "B": giant("giant-c"), "C": giant()}},
]
