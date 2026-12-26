#!/usr/bin/env python3
"""Lower-jaw review page: before | after for each mouth look on its natural creature. Software GL, silent, niced, resumable.

  python3 tools/media/mandibula.py run [--only cat pastor] [--workers 3]
  python3 tools/media/mandibula.py page          # rebuild the page from what exists

Output: build/parts-review/mandibula/index.html (+ videos, stills); the stills are copied to docs/evidence/parts-valley/C/jaw/ (JPG).
Before = the round-4 lower jaw (MOUTH_OLDJAW=1, the same build), after = the jaw redesigned from measured mandibles.
Videos are never committed.
"""
import argparse, json, os, random, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/mandibula"
FR = OUT / "_frames"
EVID = REPO / "docs/evidence/parts-valley/C/jaw"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
FPS = 24
FRAMES = 120
STILLS = ["front", "side", "quarter", "open_quarter", "low_side_open", "below", "below_open"]
STILL_ES = {"front": "de frente", "side": "de lado", "quarter": "tres cuartos", "open_front": "abierta, de frente", "open_quarter": "abierta, tres cuartos",
            "low_side": "lado, desde abajo, cerrada", "low_side_open": "lado, desde abajo, abierta", "below": "desde abajo, cerrada", "below_open": "desde abajo, abierta",
            "game_quarter": "distancia de juego (3/4)", "game_side": "distancia de juego (lado)"}
# key, creature id, swap, title, look
ROSTER = [
    ("pastor", "starters/a_grazer", "horse", "Inicial A, el pastor (caballo)", "horse"),
    ("cat", "merodeador", "", "Merodeador (gato)", "cat"),
    ("wolf", "garfio", "", "Garfio (lobo)", "wolf"),
    ("boar", "espinodo", "", "Espinodo (jabalí)", "boar"),
    ("starter", "starters/e_first", "", "Inicial E (inicial)", "starter"),
    ("bear", "rondo", "bear", "Rondo con cráneo de oso", "bear"),
    ("horse", "zanco", "horse", "Zanco con cráneo de caballo", "horse"),
    ("croc", "acechalunas", "croc", "Acechalunas con cráneo de cocodrilo", "croc"),
    ("rodent", "hatchling", "rodent", "Cría con cráneo de roedor", "rodent"),
]
VERDICT = json.loads((Path(__file__).with_name("mandibula_verdicts.json")).read_text()) if Path(__file__).with_name("mandibula_verdicts.json").exists() else {}


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


def job(tag, out, gid, swap, seg, frames, size, old, cam=None):
    out.mkdir(parents=True, exist_ok=True)
    jf = FR / f"{tag}.json"
    jf.parent.mkdir(parents=True, exist_ok=True)
    spec = {"out": str(out), "id": gid, "segment": seg, "swap": swap, "new_mouth": True, "frames": frames, "size": size}
    if cam:
        spec["cam"] = cam
    jf.write_text(json.dumps(spec))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1", CPORE_NEW_MOUTH="1")
    if old:
        env["MOUTH_OLDJAW"] = "1"
    disp = random.randint(300, 900)
    cmd = ["nice", "-n", "10", "timeout", "3600", "xvfb-run", "-n", str(disp), "-s", "-screen 0 1280x720x24", GODOT, "--rendering-driver", "opengl3",
           "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script", "res://devtools/tools/criaturas.gd", "--", str(jf)]
    with open(FR / f"{tag}.log", "w") as lf:
        rc = subprocess.run(cmd, env=env, stdout=lf, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        raise RuntimeError(f"{tag} failed {rc}")


WORKERS = 3


def render_one(entry):
    key, gid, swap, title, look = entry
    tasks = []
    for ver, old in (("antes", True), ("ahora", False)):
        base = FR / key / ver
        if not (base / "stills" / "below_open.jpg").exists():
            tasks.append((f"{key}-{ver}-stills", base / "stills", gid, swap, "dientes_stills", 1, [960, 540], old))
        if not (base / "game" / "game_side.jpg").exists():
            tasks.append((f"{key}-{ver}-game", base / "game", gid, swap, "game", 1, [1920, 1080], old))
        d = base / "video"
        if not (OUT / f"{key}.mp4").exists() and len(list(d.glob("*.jpg"))) < FRAMES:
            tasks.append((f"{key}-{ver}-video", d, gid, swap, "dientes", FRAMES, [960, 540], old))
    with ThreadPoolExecutor(WORKERS) as ex:
        for f in [ex.submit(job, *t) for t in tasks]:
            f.result()
    mp4 = OUT / f"{key}.mp4"
    if not mp4.exists():
        cmd = ["nice", "-n", "10", "ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", str(FR / key / "antes/video/%04d.jpg"),
               "-framerate", str(FPS), "-i", str(FR / key / "ahora/video/%04d.jpg"), "-filter_complex", "[0:v][1:v]hstack=inputs=2",
               "-c:v", "libx264", "-crf", "29", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(mp4)]
        subprocess.run(cmd, check=True)
        poster = FR / key / "ahora/video/0000.jpg"
    # evidence stills
    EVID.mkdir(parents=True, exist_ok=True)
    for ver in ("antes", "ahora"):
        for n in STILLS:
            shutil.copy(FR / key / ver / "stills" / f"{n}.jpg", EVID / f"{key}-{ver}-{n}.jpg")
        for n in ("game_quarter", "game_side"):
            shutil.copy(FR / key / ver / "game" / f"{n}.jpg", EVID / f"{key}-{ver}-{n}.jpg")
    log("done", key)


def render_omni():
    """Stills of the starter with its current mouth (left, 'antes') and with the omnivore look (right, 'ahora'); also the cat and the rest are re-shot elsewhere."""
    for ver, swap in (("antes", ""), ("ahora", "omnivore")):
        base = FR / "omni" / ver
        if not (base / "stills" / "below_open.jpg").exists():
            job(f"omni-{ver}-stills", base / "stills", "starters/e_first", swap, "dientes_stills", 1, [960, 540], False)
        if not (base / "game" / "game_side.jpg").exists():
            job(f"omni-{ver}-game", base / "game", "starters/e_first", swap, "game", 1, [1920, 1080], False)


HYENA_GID = "res://creature/tools/fixtures/garfio_hump.json"
HYENA_VARIANTS = [("wolf", "Actual (lobo)"), ("hyena", "A · hiena"), ("hyena_heavy", "B · hiena, mandíbula y cara más pesadas"), ("hyena_sabre", "C · hiena, colmillos de sable")]


def render_hyena():
    """Garfio's humped body with four mouths (its current wolf look and three hyena looks): rotating+opening video each, same-scale stills, one 2x2 mp4."""
    for look, _ in HYENA_VARIANTS:
        base = FR / "hyena" / look
        if not (base / "stills" / "below_open.jpg").exists():
            job(f"hy-{look}-stills", base / "stills", HYENA_GID, look, "dientes_stills", 1, [960, 540], False)
        if not (base / "game" / "game_side.jpg").exists():
            job(f"hy-{look}-game", base / "game", HYENA_GID, look, "game", 1, [1920, 1080], False)
        d = base / "video"
        if not (OUT / "garfio_hyena.mp4").exists() and len(list(d.glob("*.jpg"))) < FRAMES:
            job(f"hy-{look}-video", d, HYENA_GID, look, "dientes", FRAMES, [960, 540], False)
    mp4 = OUT / "garfio_hyena.mp4"
    if not mp4.exists():
        ins = []
        for look, _ in HYENA_VARIANTS:
            ins += ["-framerate", str(FPS), "-i", str(FR / "hyena" / look / "video/%04d.jpg")]
        fc = "[0:v]scale=800:-2[a];[1:v]scale=800:-2[b];[2:v]scale=800:-2[c];[3:v]scale=800:-2[d];[a][b][c][d]xstack=inputs=4:layout=0_0|w0_0|0_h0|w0_h0[o]"
        subprocess.run(["nice", "-n", "10", "ffmpeg", "-y", "-loglevel", "error"] + ins + ["-filter_complex", fc, "-map", "[o]", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "26", str(mp4)], check=True)


def hyena_section():
    if not (OUT / "garfio_hyena.mp4").exists():
        return ""
    def strip(name, sub="stills"):
        cells = "".join(f'<figure><img loading="lazy" src="_frames/hyena/{l}/{sub}/{name}.jpg" alt="{t}"><figcaption>{t}</figcaption></figure>' for l, t in HYENA_VARIANTS)
        return f'<div class="strip">{cells}</div>'
    cr = (FR.parent / "hyena_notes.html").read_text() if (FR.parent / "hyena_notes.html").exists() else ""
    return (f'<section id="garfio"><h2>Garfio: tres cráneos</h2>{cr}'
            f'<video controls muted loop preload="none" poster="_frames/hyena/hyena/video/0000.jpg" src="garfio_hyena.mp4"></video>'
            f'<p class="cap">arriba izquierda: actual · arriba derecha: A · abajo izquierda: B · abajo derecha: C (cuerpo con joroba de Garfio, la mandíbula se abre)</p>'
            f'<h3>De perfil, a la misma escala</h3>{strip("side")}<h3>Tres cuartos, abierta</h3>{strip("open_quarter")}'
            f'<h3>Distancia de juego</h3>{strip("game_side", "game")}</section>')


def top_section():
    def pr(key, names, left, right, d=""):
        out = ""
        for n in names:
            sub = "game" if n.startswith("game") else "stills"
            out += (f'<figure><figcaption>{STILL_ES[n]}</figcaption><div class="pair"><img loading="lazy" src="_frames/{key}/{left}/{sub}/{n}.jpg" alt="{left}">'
                    f'<img loading="lazy" src="_frames/{key}/{right}/{sub}/{n}.jpg" alt="{right}"></div></figure>')
        return out
    cat = pr("cat", ["front", "side", "quarter", "open_front", "open_quarter"], "antes", "ahora")
    pas = pr("pastor", ["side", "open_quarter", "game_side"], "antes", "ahora")
    bear = pr("bear", ["side", "open_quarter", "game_side"], "antes", "ahora")
    omni = pr("omni", ["front", "side", "quarter", "open_quarter", "game_side"], "antes", "ahora") if (FR / "omni/ahora/stills/front.jpg").exists() else "<p>(sin fotos todavía)</p>"
    note = (FR.parent / "changes_notes.html").read_text() if (FR.parent / "changes_notes.html").exists() else ""
    return (f'<section id="cambios"><h2>Cambios tras tus comentarios</h2>{note}'
            f'<h3>Merodeador: colmillos (izquierda: antes · derecha: ahora)</h3>{cat}'
            f'<h3>Plantilla de dientes para herbívoros y omnívoros (muelas anchas, bajas y romas en fila): el pastor (izquierda: antes, derecha: ahora)</h3>{pas}'
            f'<h3>Rondo, la plantilla de origen (izquierda: mandíbula anterior, derecha: ahora)</h3>{bear}'
            f'<h3>Inicial E: boca actual (izquierda) · boca omnívora (derecha)</h3>{omni}</section>')


def page(table_html=""):
    OUT.mkdir(parents=True, exist_ok=True)
    secs = []
    n = 0
    for key, gid, swap, title, look in ROSTER:
        if not (OUT / f"{key}.mp4").exists():
            continue
        n += 1
        base = FR / key
        poster = f"_frames/{key}/ahora/video/0000.jpg"
        def pair(name):
            return (f'<figure><figcaption>{STILL_ES[name]}</figcaption><div class="pair"><img loading="lazy" src="_frames/{key}/antes/' +
                    ("game/" if name.startswith("game") else "stills/") + f'{name}.jpg" alt="antes"><img loading="lazy" src="_frames/{key}/ahora/' +
                    ("game/" if name.startswith("game") else "stills/") + f'{name}.jpg" alt="ahora"></div></figure>')
        stills = "".join(pair(s) for s in STILLS + ["game_quarter", "game_side"])
        v = VERDICT.get(key, "")
        secs.append(f'<section id="{key}"><h2>{n}. {title} <small>(mirada: {look})</small></h2><p class="v">{v}</p>'
                    f'<video controls muted loop preload="none" poster="{poster}" src="{key}.mp4"></video><p class="cap">izquierda: antes · derecha: ahora</p>'
                    f'<details open><summary>fotos fijas (antes | ahora)</summary>{stills}</details></section>')
    html = f'''<!doctype html><html lang="es"><meta charset="utf-8"><title>Mandíbula inferior: antes | ahora</title>
<style>body{{font:16px/1.5 system-ui,sans-serif;max-width:1200px;margin:2rem auto;padding:0 1rem;background:#16181d;color:#e8e6df}}
h1{{font-size:1.5rem}}h2{{margin-top:2.5rem;border-top:1px solid #333;padding-top:1rem}}small{{color:#9aa}}video{{width:100%;background:#000}}
.pair{{display:grid;grid-template-columns:1fr 1fr;gap:4px}}.pair img{{width:100%}}figure{{margin:1rem 0}}figcaption{{color:#9aa;font-size:.9rem}}
.v{{color:#d9c98a}}.cap{{color:#9aa;margin:.2rem 0 1rem}}table{{border-collapse:collapse;font-size:.9rem}}td,th{{border:1px solid #333;padding:2px 8px;text-align:left}}
.strip{{display:grid;grid-template-columns:repeat(4,1fr);gap:4px}}.strip img{{width:100%}}nav a{{margin-right:1rem;color:#9cf}}</style>
<h1>Mandíbula inferior, rediseñada con medidas de mandíbulas reales</h1>
<p>Cada mirada sobre su criatura natural, antes y ahora (misma versión del juego; «antes» es la mandíbula de la ronda anterior). Solo es aspecto: la simulación no lee nada de esto.</p>
<nav><a href="#garfio">Garfio: tres cráneos</a><a href="#cambios">cambios tras tus comentarios</a>{"".join(f'<a href="#{k}">{t}</a>' for k, _, _, t, _ in ROSTER if (OUT / f"{k}.mp4").exists())}<a href="#reglas">reglas</a></nav>
{hyena_section()}{top_section()}{"".join(secs)}
<section id="reglas"><h2>Medidas: mandíbulas reales · la nuestra</h2>{table_html}</section></html>'''
    (OUT / "index.html").write_text(html)
    log("page", OUT / "index.html", n, "looks")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "page"])
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--workers", type=int, default=3)
    a = ap.parse_args()
    global WORKERS
    WORKERS = a.workers
    table = (OUT / "measures-table.html").read_text() if (OUT / "measures-table.html").exists() else ""
    if a.cmd == "run":
        if a.only and "hyena" in a.only:
            render_hyena()
            page(table)
            return
        if a.only and "omni" in a.only:
            render_omni()
            page(table)
            return
        todo = [e for e in ROSTER if not a.only or e[0] in a.only]
        for e in todo:   # one look at a time keeps the page order; parts of one look run side by side
            render_one(e)
            page(table)
    else:
        page(table)


if __name__ == "__main__":
    main()
