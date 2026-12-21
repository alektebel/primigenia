#!/usr/bin/env python3
"""Ear review page for the owner (Spanish): the look family turning (the old flat ear first), then every creature that has ears, before | after.

  python3 tools/media/orejas.py run [--only family rondo ...] [--workers 3]   # render, encode, write the page; resumable
  python3 tools/media/orejas.py page                                          # only rebuild the page from what exists

Output: build/parts-review/orejas/index.html (+ videos, stills), frames in _frames/ (git-ignored, never commit videos).
Contact sheets are copied to docs/evidence/parts-all/orejas/ (JPG). Rendered by the game itself (devtools/tools/orejas.gd, software GL, silent).
"""
import argparse, html, json, os, random, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/orejas"
FR = OUT / "_frames"
EVID = REPO / "docs/evidence/parts-all/orejas"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SCRIPT = "res://devtools/tools/orejas.gd"
FPS = 30

LOOKS = ["old", "round", "pointed", "long", "leaf", "small", "droop", "tufted"]
LOOK_ES = {"old": "ANTES: disco plano", "round": "redonda (oso, ratón)", "pointed": "puntiaguda (lobo, zorro)", "long": "larga (liebre, burro)",
           "leaf": "hoja ancha (fénec, murciélago)", "small": "pequeña y baja (nutria, hipopótamo)", "droop": "caída (sabueso, cabra)", "tufted": "con pincel (lince)"}

# n, genome id, slug, name, look, why (Spanish)
ROSTER = [
    ("rondo", "rondo", "Rondo", "small", "herbívoro pesado de cabeza ancha: la oreja pequeña y baja de un hipopótamo o un rinoceronte"),
    ("zanco", "zanco", "Zanco", "long", "zancudo de cuello largo y cabeza fina: la oreja larga y blanda de un okapi o un burro"),
    ("acechalunas", "acechalunas", "Acechalunas", "leaf", "emboscador nocturno que caza por el oído: la oreja ancha de un murciélago o un fénec"),
    ("starters/a_grazer", "inicial-a", "Inicial A (pastor)", "round", "el inicial generalista: la oreja redonda y amable de un oso o un ratón (es también la oreja por defecto de lo que se crea en el nido)"),
    ("starters/b_runner", "inicial-b", "Inicial B (corredor)", "pointed", "corredor de patas largas: la oreja recta y puntiaguda de un lobo o un galgo"),
    ("canon/atalaya", "atalaya", "Atalaya", "pointed", "centinela del crepúsculo, inmóvil en su repisa: la oreja alerta y recta de un ciervo o un zorro"),
    ("canon/hondero", "hondero", "Hondero", "tufted", "cazador del borde del cañón: la oreja con pincel de un caracal o un lince"),
    ("canon/lanudo", "lanudo", "Lanudo", "droop", "pastor lanudo de la meseta helada: la oreja caída de una oveja o una cabra"),
    ("canon/odrero", "odrero", "Odrero", "leaf", "animal del desierto que carga su agua: la oreja grande y ancha de un fénec (suelta calor)"),
    ("canon/saltarroca", "saltarroca", "Saltarroca", "round", "saltador de rocas que come líquenes: la oreja redonda y erguida de un salto de roca o una pika"),
]

LINES = json.load(open(REPO / "tools/media/orejas_lines.json")) if (REPO / "tools/media/orejas_lines.json").exists() else {"looks": {}, "creatures": {}}


def free_display():
    while True:
        n = random.randint(300, 900)
        if not any(os.path.exists(p) for p in (f"/tmp/.X11-unix/X{n}", f"/tmp/.X{n}-lock")):
            return n


def run_job(job, tag):
    """One Godot run under its own Xvfb, software GL. Only the process group started here is ever signalled."""
    jf = FR / f"{tag}.job.json"
    jf.parent.mkdir(parents=True, exist_ok=True)
    jf.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", "3000", "xvfb-run", "-n", str(free_display()), "-s", "-screen 0 1280x720x24", GODOT,
           "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script", SCRIPT, "--", str(jf)]
    with open(FR / f"{tag}.log", "w") as lf:
        p = subprocess.Popen(cmd, env=env, stdout=lf, stderr=subprocess.STDOUT, start_new_session=True)
        rc = p.wait()
    if rc != 0:
        raise RuntimeError(f"{tag} failed ({rc})")


def count(d):
    return len(list(Path(d).glob("*.jpg"))) if Path(d).exists() else 0


def font(size):
    f = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip() or "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"
    return ImageFont.truetype(f, size)


def label(im, text, size=22):
    d = ImageDraw.Draw(im)
    f = font(size)
    w = d.textlength(text, font=f)
    d.rectangle((6, 6, 18 + w, 14 + size), fill=(0, 0, 0))
    d.text((12, 8), text, fill=(255, 255, 255), font=f)
    return im


def encode(frames_dir_pattern, out, crf=23):
    if Path(out).exists():
        return
    tmp = str(out) + ".tmp.mp4"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", frames_dir_pattern, "-c:v", "libx264", "-pix_fmt", "yuv420p",
                    "-crf", str(crf), "-preset", "medium", "-movflags", "+faststart", tmp], check=True)
    os.replace(tmp, out)


def compose(dirs, labels, out_dir, n, cols):
    """Frame k of every dir tiled `cols` per row with labels -> out_dir/%04d.jpg."""
    out_dir.mkdir(parents=True, exist_ok=True)
    for k in range(n):
        o = out_dir / f"{k:04d}.jpg"
        if o.exists():
            continue
        ims = [label(Image.open(Path(d) / f"{k:04d}.jpg").convert("RGB"), t) for d, t in zip(dirs, labels)]
        w, h = ims[0].size
        rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGB", (w * cols, h * rows))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % cols) * w, (i // cols) * h))
        sheet.save(o, quality=90)


# ------------------------------------------------------------------ family

def family(workers):
    n = 120
    jobs = []
    for lk in LOOKS:
        d = FR / "family" / lk
        job = {"id": "family", "segment": "turn", "frames": n, "size": [480, 480], "out": str(d), "old": lk == "old", "look": "" if lk == "old" else lk, "ear_size": .5}
        jobs.append((f"family-{lk}", job, d, n))
    with ThreadPoolExecutor(workers) as ex:
        list(ex.map(lambda j: run_job(j[1], j[0]) if count(j[2]) < j[3] else None, jobs))
    comp = FR / "family" / "grid"
    compose([j[2] for j in jobs], [LOOK_ES[lk] for lk in LOOKS], comp, n, 4)
    encode(str(comp / "%04d.jpg"), OUT / "familia.mp4")
    Image.open(comp / "0030.jpg").save(OUT / "familia-poster.jpg", quality=88)
    EVID.mkdir(parents=True, exist_ok=True)
    # contact sheet of the family: three views per look
    still_jobs = []
    for lk in LOOKS:
        d = FR / "family" / "stills" / lk
        job = {"id": "family", "segment": "stills", "views": ["front", "three_quarter", "side", "back", "top"], "size": [480, 480], "out": str(d),
               "old": lk == "old", "look": "" if lk == "old" else lk, "ear_size": .5}
        still_jobs.append((f"family-stills-{lk}", job, d))
    with ThreadPoolExecutor(workers) as ex:
        list(ex.map(lambda j: run_job(j[1], j[0]) if not (j[2] / "top.jpg").exists() else None, still_jobs))
    views = ["front", "three_quarter", "side", "back", "top"]
    sheet = Image.new("RGB", (480 * len(views) // 2, 480 * len(LOOKS) // 2))
    for r, lk in enumerate(LOOKS):
        for i, v in enumerate(views):
            sheet.paste(Image.open(FR / "family" / "stills" / lk / f"{v}.jpg").resize((240, 240)), (i * 240, r * 240))
    sheet.save(OUT / "familia-hoja.jpg", quality=88)
    shutil.copy(OUT / "familia-hoja.jpg", EVID / "familia-hoja.jpg")


# ------------------------------------------------------------------ creatures

def creature(e, workers):
    gid, slug = e[0], e[1]
    base = FR / slug
    jobs = []
    for ver in ("antes", "despues"):
        old = ver == "antes"
        common = {"id": gid, "old": old}
        d = base / ver / "turn"
        jobs.append((f"{slug}-{ver}-turn", dict(common, segment="turn", frames=120, size=[720, 540], out=str(d)), d, 120))
        d = base / ver / "stills"
        jobs.append((f"{slug}-{ver}-stills", dict(common, segment="stills", views=["front", "side", "back", "top", "three_quarter"], size=[720, 540], out=str(d)), d, 5))
        d = base / ver / "game"
        jobs.append((f"{slug}-{ver}-game", dict(common, segment="stills", views=["game_head"], size=[1920, 1080], out=str(d)), d, 1))
    d = base / "despues" / "states"
    jobs.append((f"{slug}-states", {"id": gid, "old": False, "segment": "states", "frames": 240, "size": [960, 540], "out": str(d)}, d, 240))
    with ThreadPoolExecutor(workers) as ex:
        list(ex.map(lambda j: run_job(j[1], j[0]) if count(j[2]) < j[3] else None, jobs))
    comp = base / "pair"
    compose([base / "antes" / "turn", base / "despues" / "turn"], ["ANTES", "DESPUÉS"], comp, 120, 2)
    encode(str(comp / "%04d.jpg"), OUT / f"{slug}-giro.mp4")
    Image.open(comp / "0030.jpg").save(OUT / f"{slug}-poster.jpg", quality=88)
    sd = base / "despues" / "states"
    names = ["quieta (aleteos)", "corriendo (orejas atrás)", "alerta (orejas adelante)", "herida (orejas pegadas)"]
    lab = base / "states-lab"
    lab.mkdir(exist_ok=True)
    for k in range(240):
        o = lab / f"{k:04d}.jpg"
        if not o.exists():
            label(Image.open(sd / f"{k:04d}.jpg").convert("RGB"), names[k // 60], 26).save(o, quality=90)
    encode(str(lab / "%04d.jpg"), OUT / f"{slug}-estados.mp4")
    # stills: before row, after row
    views = ["front", "side", "back", "top"]
    sheet = Image.new("RGB", (360 * 4, 270 * 2))
    for r, ver in enumerate(("antes", "despues")):
        for i, v in enumerate(views):
            sheet.paste(Image.open(base / ver / "stills" / f"{v}.jpg").resize((360, 270)), (i * 360, r * 270))
    sheet.save(OUT / f"{slug}-vistas.jpg", quality=88)
    # game distance: crop the head, before | after, 2x the native size
    crops = []
    for ver in ("antes", "despues"):
        im = Image.open(base / ver / "game" / "game_head.jpg")
        w, h = im.size
        crops.append(im.crop((w // 2 - 240, h // 2 - 180, w // 2 + 240, h // 2 + 180)).resize((720, 540), Image.LANCZOS))
    g = Image.new("RGB", (1440, 540))
    g.paste(label(crops[0], "ANTES (distancia del juego, recorte)"), (0, 0))
    g.paste(label(crops[1], "DESPUÉS"), (720, 0))
    g.save(OUT / f"{slug}-juego.jpg", quality=90)
    EVID.mkdir(parents=True, exist_ok=True)
    big = Image.new("RGB", (1440, 540 + 540))
    big.paste(Image.open(OUT / f"{slug}-vistas.jpg").resize((1440, 540)), (0, 0))
    big.paste(g, (0, 540))
    big.save(EVID / f"{slug}.jpg", quality=86)


# ------------------------------------------------------------------ page

def vid(src, poster, caption):
    return (f'<figure><video data-src="{src}" poster="{poster}" preload="none" muted loop playsinline controls></video>'
            f'<figcaption>{html.escape(caption)}</figcaption></figure>')


def page():
    L = LINES
    parts = []
    parts.append("""<!doctype html><html lang="es"><meta charset="utf-8"><title>Orejas nuevas</title>
<style>body{font:16px/1.5 system-ui,sans-serif;max-width:1500px;margin:24px auto;padding:0 16px;background:#16181a;color:#e8e8e8}
h1,h2{font-weight:600}h2{margin-top:44px;border-top:1px solid #444;padding-top:18px}video,img{max-width:100%;display:block;background:#000}
figure{margin:14px 0}figcaption{color:#aaa;font-size:14px}.n{color:#9ab}.lin{background:#222;padding:8px 12px;border-left:3px solid #6a8}
table{border-collapse:collapse}td,th{border:1px solid #444;padding:4px 10px;font-size:14px}</style><body>
<h1>Orejas nuevas</h1>
<p>Antes cada oreja era un disco plano de otro color pegado a la cabeza, a veces enorme. Ahora es una oreja de verdad: pabellón con grosor y borde enrollado,
con cuenco (cara de dentro y de fuera), uno o dos pliegues, la abertura del oído como una zona oscura, y un montículo que sale de la piel de la cabeza.
Siete formas de una misma construcción, cada criatura con la suya según el animal que es. Solo cambia el aspecto: la simulación no lee nada nuevo.</p>
<h2><span class="n">1.</span> La familia de orejas (primero, el disco plano de antes)</h2>""")
    parts.append(vid("familia.mp4", "familia-poster.jpg", "Giro de la cabeza con la oreja moviéndose. Arriba a la izquierda, la de antes; después las siete formas nuevas."))
    parts.append('<img loading="lazy" src="familia-hoja.jpg" alt="familia: delante, tres cuartos, lado, detrás, arriba">')
    parts.append("<p>Columnas: de frente, tres cuartos, de lado, por detrás, desde arriba. Filas: antes, redonda, puntiaguda, larga, hoja ancha, pequeña, caída, con pincel.</p>")
    for lk in LOOKS:
        t = L["looks"].get(lk)
        if t:
            parts.append(f'<p class="lin"><b>{html.escape(LOOK_ES[lk])}</b>: {html.escape(t)}</p>')
    n = 2
    for e in ROSTER:
        slug, name, look, why = e[1], e[2], e[3], e[4]
        if not (OUT / f"{slug}-giro.mp4").exists():
            continue
        parts.append(f'<h2><span class="n">{n}.</span> {html.escape(name)}: oreja {html.escape(LOOK_ES[look])}</h2><p>{html.escape(why)}.</p>')
        parts.append(vid(f"{slug}-giro.mp4", f"{slug}-poster.jpg", "La cabeza girando, antes | después, con el movimiento suave de las orejas."))
        parts.append(vid(f"{slug}-estados.mp4", f"{slug}-poster.jpg", "Después: quieta (aleteos y giros sueltos), corriendo (atrás), alerta (adelante), herida (pegadas)."))
        parts.append(f'<img loading="lazy" src="{slug}-vistas.jpg" alt="vistas">')
        parts.append("<p>Fila de arriba antes, fila de abajo después: de frente, de lado, por detrás, desde arriba.</p>")
        parts.append(f'<img loading="lazy" src="{slug}-juego.jpg" alt="distancia del juego">')
        t = L["creatures"].get(slug)
        if t:
            parts.append(f'<p class="lin">{html.escape(t)}</p>')
        n += 1
    parts.append("""<script>
const io=new IntersectionObserver(es=>{for(const e of es){const v=e.target;if(e.isIntersecting){if(!v.src)v.src=v.dataset.src;v.play().catch(()=>{});}else v.pause();}},{rootMargin:"200px"});
document.querySelectorAll("video").forEach(v=>io.observe(v));
</script></body></html>""")
    (OUT / "index.html").write_text("\n".join(parts))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "page"])
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--workers", type=int, default=3)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    FR.mkdir(parents=True, exist_ok=True)
    if a.cmd == "run":
        if not a.only or "family" in a.only:
            family(a.workers)
            page()
        for e in ROSTER:
            if a.only and e[1] not in a.only and e[0] not in a.only:
                continue
            creature(e, a.workers)
            page()
    page()


if __name__ == "__main__":
    main()
