#!/usr/bin/env python3
"""Owner page for the eyes: build/parts-review/ojos/index.html (Spanish). Before = a detached worktree of integrate/all-fixes, after = this tree.

  python3 tools/media/ojos.py run [--only rondo zanco] [--workers 2] [--before /home/diego/Desarrollo/cpore-wt/eyes-base]
  python3 tools/media/ojos.py page
Renders with godot/devtools/tools/ojos.gd (software GL, Xvfb, Dummy audio). Frames are deleted after each video is encoded.
"""
import argparse, json, os, random, shutil, signal, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/ojos"
FR = REPO / "build/parts-review/ojos_frames"
EVID = REPO / "docs/evidence/parts-all/ojos"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SCRIPT = "res://devtools/tools/ojos.gd"
CODEX = "/home/diego/Desarrollo/cpore-wt/eyes-codex"
FPS = 30
FRAMES = 180
HALF = (800, 900)
# gid, slug, name, has eyes
ROSTER = [("rondo", "rondo", "Rondo"), ("zanco", "zanco", "Zanco"), ("espinodo", "espinodo", "Espinodo"), ("garfio", "garfio", "Garfio"),
          ("acechalunas", "acechalunas", "Acechalunas"), ("babosa", "babosa", "Babosa"), ("brujula", "brujula", "Brújula"),
          ("corona", "corona", "Corona"), ("merodeador", "merodeador", "Merodeador"), ("hatchling", "hatchling", "Cría"),
          ("starters/a_grazer", "inicial-a", "Inicial A (pastor)"), ("starters/b_runner", "inicial-b", "Inicial B (corredor)"),
          ("starters/c_sprawler", "inicial-c", "Inicial C (reptante)"), ("starters/d_knuckle", "inicial-d", "Inicial D (nudillos)"),
          ("starters/e_first", "inicial-e", "Inicial E (primer bucle)")]
NOEYES = {"brujula", "corona"}
KINDS = [("ojo", "ojo clásico"), ("tallo", "ojo de tallo"), ("eye_stalk", "antena")]
PUPILS = [("round", "redonda"), ("slit", "rendija vertical"), ("bar", "barra horizontal"), ("w", "en W")]
STILLS = [("front", "de frente"), ("side", "de lado"), ("three_quarter", "tres cuartos"), ("game", "a distancia de juego (recorte)")]


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


def free_display():
    while True:
        n = random.randint(300, 900)
        if not any(os.path.exists(p) for p in (f"/tmp/.X11-unix/X{n}", f"/tmp/.X{n}-lock")):
            return n


def run_job(job, tag, tree, procs):
    jf = FR / f"{tag}.job.json"
    jf.parent.mkdir(parents=True, exist_ok=True)
    jf.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", "3000", "xvfb-run", "-n", str(free_display()), "-s", "-screen 0 1280x720x24", GODOT,
           "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(Path(tree) / "godot"), "--script", SCRIPT, "--", str(jf)]
    import shlex
    # Godot's log is capped at 50 MB (a runaway log filled the disk once): the pipe closes and godot gets SIGPIPE.
    sh = " ".join(shlex.quote(c) for c in cmd) + " 2>&1 | head -c 50000000 > " + shlex.quote(str(FR / f"{tag}.log"))
    p = subprocess.Popen(["bash", "-o", "pipefail", "-c", sh], env=env, start_new_session=True)
    procs.append(p)
    rc = p.wait()
    if rc != 0 or "SCRIPT ERROR" in (FR / f"{tag}.log").read_text():
        raise RuntimeError(f"{tag} failed ({rc}), see {FR / (tag + '.log')}")


def have_frames(d, n):
    return len(list(Path(d).glob("*.jpg"))) >= n


def render(e, trees, procs):
    gid, slug = e[0], e[1]
    futs = []
    for side, tree in trees.items():
        d = FR / slug / side
        if not (d / "video" / f"{FRAMES - 1:04d}.jpg").exists():
            futs.append(("video", side, tree, dict(id=gid, segment="video", out=str(d / "video"), frames=FRAMES, size=list(HALF))))
        if not (d / "stills" / "game.jpg").exists():
            futs.append(("stills", side, tree, dict(id=gid, segment="stills", out=str(d / "stills"), frames=1, size=[1600, 900])))
    for side, tree in {"before": trees["before"], "codex": CODEX, "after": str(REPO)}.items():
        d = FR / slug / side
        if not (d / "round2" / "tq_alert.jpg").exists():
            futs.append(("round2", side, tree, dict(id=gid, segment="round2", out=str(d / "round2"), frames=1, size=[1200, 750])))
    return futs


def font(size=30):
    f = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip()
    return ImageFont.truetype(f or "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf", size)


def encode(e):
    gid, slug, name = e
    out = OUT / f"{slug}.mp4"
    d = FR / slug
    ff = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip()
    labs = []
    for i, t in enumerate(("antes", "ahora")):
        p = FR / f"lab-{slug}-{i}.txt"
        p.write_text(t, encoding="utf-8")
        labs.append(p)
    chain = ("[0:v][1:v]hstack=inputs=2," +
             ",".join(f"drawtext=fontfile={ff}:textfile={labs[i]}:x={i * HALF[0]}+({HALF[0]}-text_w)/2:y=20:fontsize=40:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=8" for i in range(2)) +
             ",format=yuv420p")
    cmd = ["ffmpeg", "-v", "error", "-y", "-framerate", str(FPS), "-i", f"{d}/before/video/%04d.jpg", "-framerate", str(FPS), "-i", f"{d}/after/video/%04d.jpg",
           "-filter_complex", chain, "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "27", "-movflags", "+faststart", "-r", str(FPS), str(out)]
    subprocess.run(cmd, check=True)
    Image.open(d / "after/video/0000.jpg").save(OUT / f"{slug}-poster.jpg", quality=85)
    return out


def stills(e):
    gid, slug, name = e
    d = FR / slug
    for side in ("before", "after"):
        for k, _ in STILLS:
            im = Image.open(d / side / "stills" / f"{k}.jpg")
            im.thumbnail((800, 450))
            im.convert("RGB").save(OUT / f"{slug}-{side}-{k}.jpg", quality=86)
    for side in ("before", "after"):
        m = d / side / "stills" / "metrics.json"
        if m.exists():
            shutil.copy(m, OUT / f"{slug}-{side}.metrics.json")
    # evidence sheet: 2 rows (before / after) x 4 stills
    w, h = 640, 360
    f = font(22)
    sheet = Image.new("RGB", (w * 4, (h + 34) * 2), (26, 28, 31))
    dr = ImageDraw.Draw(sheet)
    for r, side in enumerate(("before", "after")):
        y = r * (h + 34)
        dr.text((10, y + 4), f"{name} / {'antes' if side == 'before' else 'ahora'}", font=f, fill=(240, 240, 240))
        for i, (k, lab) in enumerate(STILLS):
            im = Image.open(d / side / "stills" / f"{k}.jpg").resize((w, h)) if k != "game" else Image.open(d / side / "stills" / f"{k}.jpg").resize((w, h))
            sheet.paste(im, (i * w, y + 34))
    EVID.mkdir(parents=True, exist_ok=True)
    sheet.save(EVID / f"{slug}.jpg", quality=86)


def round2(e):
    gid, slug, name = e
    d = FR / slug
    w, h = 520, 325
    f = font(22)
    cols = [("before", "antes (all-fixes)"), ("codex", "Codex"), ("after", "ahora")]
    rows = [("front_rest", "de frente, en reposo"), ("front_alert", "de frente, alerta"), ("tq_rest", "tres cuartos, en reposo"), ("tq_alert", "tres cuartos, alerta")]
    sh = Image.new("RGB", (w * 3, 34 + (h + 0) * len(rows)), (26, 28, 31))
    dr = ImageDraw.Draw(sh)
    for c, (side, lab) in enumerate(cols):
        dr.text((c * w + 8, 4), f"{name} · {lab}", font=f, fill=(240, 240, 240))
        for r, (k, _) in enumerate(rows):
            im = Image.open(d / side / "round2" / f"{k}.jpg").convert("RGB").resize((w, h))
            sh.paste(im, (c * w, 34 + r * h))
    sh.save(OUT / f"ronda2-{slug}.jpg", quality=85)
    EVID.mkdir(parents=True, exist_ok=True)
    sh.save(EVID / f"ronda2-{slug}.jpg", quality=85)
    for side in ("before", "codex", "after"):
        m = d / side / "round2" / "metrics.json"
        if m.exists():
            shutil.copy(m, OUT / f"{slug}-{side}.r2metrics.json")


def tiles(tree, procs, workers):
    futs = []
    for k, _ in KINDS:
        for pu, _ in PUPILS:
            d = FR / "strip" / f"{k}-{pu}"
            if not (d / "tile.jpg").exists():
                futs.append((f"strip-{k}-{pu}", dict(id="strip", segment="tile", kind=k, pupil=pu, out=str(d), frames=1, size=[640, 480])))
    return futs


def strip_image():
    w, h = 480, 360
    f = font(22)
    sheet = Image.new("RGB", (w * 4 + 140, (h + 30) * 3 + 40), (26, 28, 31))
    dr = ImageDraw.Draw(sheet)
    for i, (pu, lab) in enumerate(PUPILS):
        dr.text((140 + i * w + 8, 6), f"pupila {lab}", font=f, fill=(240, 240, 240))
    for r, (k, klab) in enumerate(KINDS):
        y = 40 + r * (h + 30)
        dr.text((6, y + h // 2 - 30), klab.replace(" (", "\n("), font=font(18), fill=(200, 220, 255))
        for i, (pu, _) in enumerate(PUPILS):
            im = Image.open(FR / "strip" / f"{k}-{pu}" / "tile.jpg").resize((w, h))
            sheet.paste(im, (140 + i * w, y))
    sheet.save(OUT / "familia.jpg", quality=88)
    shutil.copy(OUT / "familia.jpg", EVID / "familia.jpg")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "page"])
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--workers", type=int, default=2)
    ap.add_argument("--before", default="/home/diego/Desarrollo/cpore-wt/eyes-base")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    FR.mkdir(parents=True, exist_ok=True)
    EVID.mkdir(parents=True, exist_ok=True)
    trees = {"before": a.before, "after": str(REPO)}
    if a.cmd == "run":
        procs = []

        def stop(*_):
            for p in procs:
                try:
                    os.killpg(p.pid, signal.SIGTERM)
                except Exception:
                    pass
            os._exit(1)
        signal.signal(signal.SIGTERM, stop)
        pool = ThreadPoolExecutor(a.workers)
        fs = []
        for tag, job in tiles(REPO, procs, a.workers):
            fs.append(pool.submit(run_job, job, tag, REPO, procs))
        for f in fs:
            f.result()
        strip_image()
        log("strip done")
        for e in ROSTER:
            if a.only and e[1] not in a.only or e[1] in NOEYES:
                continue
            jobs = render(e, trees, procs)
            fs = [pool.submit(run_job, job, f"{e[1]}-{side}-{seg}", tree, procs) for seg, side, tree, job in jobs]
            for f in fs:
                f.result()
            stills(e)
            round2(e)
            encode(e)
            shutil.rmtree(FR / e[1], ignore_errors=True)
            log("done", e[1])
            page()
    page()


def page():
    notes = json.loads((OUT / "notes.json").read_text()) if (OUT / "notes.json").exists() else {}
    secs, nav = [], []
    for i, (gid, slug, name) in enumerate(ROSTER, 1):
        nav.append(f'<a href="#c{i}">{i}: {name}</a>')
        s = [f'<section id="c{i}"><h2><span>{i}</span>{name}</h2>']
        if slug in NOEYES:
            s.append('<p class="pending">Esta criatura es un cuerpo radial: no tiene ojos, así que no hay nada que comparar.</p></section>')
            secs.append("\n".join(s)); continue
        if not (OUT / f"{slug}.mp4").exists():
            s.append('<p class="pending">Aún se está generando.</p></section>')
            secs.append("\n".join(s)); continue
        s.append(f'<video controls loop muted playsinline preload="none" poster="{slug}-poster.jpg" data-src="{slug}.mp4"></video>')
        s.append('<div class="grid">')
        for side, lab in (("before", "antes"), ("after", "ahora")):
            for k, kl in STILLS:
                s.append(f'<figure><img loading="lazy" src="{slug}-{side}-{k}.jpg" alt="{name}, {lab}, {kl}"><figcaption>{lab} · {kl}</figcaption></figure>')
        s.append('</div>')
        mm = OUT / f"{slug}-after.metrics.json"
        if mm.exists():
            m = json.loads(mm.read_text())
            r = ", ".join(f"{x['ratio']:.2f}" for x in m["eyes"] if x["ratio"] > 0)
            s.append(f'<p class="facts"><b>Tamaño del ojo / cabeza (diámetro del globo sobre diámetro de la cabeza):</b> {r}</p>')
        if notes.get(slug):
            s.append(f'<p class="note">{notes[slug]}</p>')
        s.append("</section>")
        secs.append("\n".join(s))
    css = """body{margin:0;background:#17191c;color:#e8e8e6;font:16px/1.45 system-ui,sans-serif}
header{padding:18px 24px 6px;max-width:1400px;margin:auto}h1{margin:0 0 4px;font-size:26px}p.lead{margin:0 0 10px;color:#aab}
nav{position:sticky;top:0;z-index:10;background:#101214ee;padding:10px 24px;border-bottom:1px solid #333;display:flex;flex-wrap:wrap;gap:6px 14px}
nav a{color:#9cc4ff;text-decoration:none;white-space:nowrap}
section{padding:24px;border-bottom:1px solid #2a2d31;max-width:1400px;margin:auto;scroll-margin-top:56px}
h2{margin:0 0 12px;font-size:22px}h3{margin:18px 0 6px}h2 span{color:#8fb;margin-right:8px}
video{width:100%;max-width:1200px;display:block;background:#000;border-radius:6px}
img.fam{width:100%;max-width:1400px;border-radius:6px}
.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin-top:12px;max-width:1400px}
figure{margin:0}figure img{width:100%;border-radius:4px;display:block}figcaption{font-size:13px;color:#99a}
.facts{margin:10px 0 0;color:#ccd}.note{margin:8px 0 0;color:#e9d7a0;max-width:1100px}.pending{color:#889}
@media(max-width:900px){.grid{grid-template-columns:repeat(2,1fr)}}"""
    fam = '<section id="familia"><h2>Los ojos nuevos, en la misma cabeza</h2><img class="fam" src="familia.jpg" alt="Tipos de ojo y de pupila"><p class="facts">Misma cabeza (la de la Cría), cada tipo de ojo con cada pupila. La pupila en W no se puede pedir desde el genoma (solo auto, redonda, rendija, barra): aquí se fuerza el mismo material que usa Babosa.</p></section>' if (OUT / "familia.jpg").exists() else ""
    r2 = '<section id="ronda2"><h2>Segunda ronda</h2><p class="facts">Tres columnas por criatura: <b>antes</b> (integrate/all-fixes), <b>Codex</b> (su rama tal cual) y <b>ahora</b>. Filas: de frente y tres cuartos, en reposo y en alerta (el ojo viejo no tiene alerta: se repite el reposo). Cambios de esta ronda: los párpados en reposo tapan ~16 % del ojo (antes 50 %); cada ojo vuelve a su sitio del genoma; el globo de Zanco y Babosa recupera su tamaño. Los cuernos que atraviesan el ojo en Garfio, Merodeador e Inicial A ya lo hacían en el original.</p>' + "".join(f'<h3>{n}</h3><img class="fam" loading="lazy" src="ronda2-{sl}.jpg" alt="Segunda ronda, {n}">' for (g, sl, n) in ROSTER if sl not in NOEYES and (OUT / f"ronda2-{sl}.jpg").exists()) + '</section>'
    abiertos = '<section id="abiertos"><h2>Una duda para ti: párpados más abiertos</h2><img class="fam" src="parpados-abiertos.jpg" alt="Antes, después y después con párpados más abiertos"><p class="facts">Ahora, en reposo, los párpados tapan la mitad del ojo (50 %). Es la medida de la regla nueva, pero hace caras serias o cansadas (Rondo, Inicial A). Aquí, a la derecha, la misma cabeza con la abertura al 63 % (solo cambian dos números en eye_looks.gd). No lo he aplicado: es decisión tuya.</p></section>' if (OUT / "parpados-abiertos.jpg").exists() else ""
    js = """<script>
const io=new IntersectionObserver(es=>{es.forEach(en=>{if(en.isIntersecting){const v=en.target;if(!v.src){v.src=v.dataset.src;v.preload='metadata';}io.unobserve(v);}})},{rootMargin:'600px'});
document.querySelectorAll('video[data-src]').forEach(v=>io.observe(v));
</script>"""
    intro = (notes.get("_intro") or "")
    html = (f'<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Ojos: antes y después</title>'
            f'<style>{css}</style><header><h1>Ojos: antes y después</h1><p class="lead">Ojos nuevos (cuenca, párpados, pupilas por especie, ojos de tallo). Cada vídeo: la cabeza gira despacio, parpadea tres veces y al final abre los ojos (alerta). A la izquierda cómo estaba, a la derecha cómo queda. {intro}</p></header>'
            f'<nav><a href="#ronda2">segunda ronda</a><a href="#familia">familia de ojos</a><a href="#abiertos">párpados abiertos</a>{"".join(nav)}</nav>{r2}{fam}{abiertos}' + "\n".join(secs) + js + "</html>")
    (OUT / "index.html").write_text(html)


if __name__ == "__main__":
    main()
