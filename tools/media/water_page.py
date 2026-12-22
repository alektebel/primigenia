#!/usr/bin/env python3
"""Water A/B page for the owner (docs/briefs/water-look.md): build/parts-review/agua/index.html, in Spanish.

Inputs (made by build/water/run_captures.sh with software GL):
  build/parts-review/agua/media/<v>_<view>_<tod>.jpg     A/B pond stills (capture.gd stills)
  build/parts-review/agua/media/clip_<v>/NNNN.jpg         A/B pond clip frames (capture.gd clips) -> clip_<v>.mp4, frames deleted
  build/parts-review/agua/media/split_b_c.jpg             the split screen
  build/water/valley/<v>_<view>_<tod>.jpg                  the real valley pond (valley_shots.gd), copied to agua/valle/
  build/water/valley/<v>_clip/NNNN.jpg                     valley clip frames -> agua/valle/clip_<v>.mp4
Also copies a small set of stills (960 px wide) to docs/evidence/valley/water/ and checks that every src in the page exists.
Usage: python3 tools/media/water_page.py [--notes notes.json]
"""
import html
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PAGE = os.path.join(ROOT, "build", "parts-review", "agua")
MEDIA = os.path.join(PAGE, "media")
VALLE = os.path.join(PAGE, "valle")
VALLEY_SRC = os.path.join(ROOT, "build", "water", "valley")
EVIDENCE = os.path.join(ROOT, "docs", "evidence", "valley", "water")

NAMES = {
    "a": "A · el agua de hoy",
    "b": "B · charca física (absorción, Fresnel, refracción)",
    "c": "C · B + viento, cáusticas, ondas, reflejo de orillas",
    "d": "D · C + corriente (arroyo con flujo)",
}
VIEWS = [("shore", "orilla de cerca"), ("across", "al otro lado"), ("above", "desde arriba"), ("stream", "el arroyo")]
TODS = [("noon", "mediodía"), ("golden", "hora dorada")]
VALLEY_VIEWS = [("orilla", "orilla de cerca"), ("otro_lado", "al otro lado"), ("arriba", "desde arriba"), ("charca_baja", "la charca baja del oeste")]
VALLEY_TODS = [("mediodia", "mediodía"), ("dorada", "hora dorada")]
SOFT = "render por software: en tu tarjeta se verá distinto; el A/B real es tools/water-ab.sh"


def encode(frames_dir, out_mp4, fps=24):
    if not os.path.isdir(frames_dir):
        return os.path.exists(out_mp4)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(fps), "-i", os.path.join(frames_dir, "%04d.jpg"),
                    "-c:v", "libx264", "-crf", "24", "-pix_fmt", "yuv420p", "-vf", "scale=960:-2", "-movflags", "+faststart", out_mp4],
                   check=True)
    shutil.rmtree(frames_dir)
    return True


def rel(path):
    return os.path.relpath(path, PAGE)


def slider(left, right, lname, rname):
    return f'''<div class="cmp" data-split="0.5">
  <img src="{left}" alt="{html.escape(lname)}" loading="lazy">
  <div class="top"><img src="{right}" alt="{html.escape(rname)}" loading="lazy"></div>
  <div class="bar"></div>
  <span class="tag l">{html.escape(lname)}</span><span class="tag r">{html.escape(rname)}</span>
</div>'''


def chosen_section():
    """Round 2 (A253): the chosen water D in the real game, before (A) | after (D). Inputs: build/water/r2 (river_shots.gd, wade_shots.gd,
    valley_shots.gd) and the A noon / golden stills of round 1 in build/water/valley."""
    r2 = os.path.join(ROOT, "build", "water", "r2")
    dst = os.path.join(PAGE, "elegida")
    os.makedirs(dst, exist_ok=True)

    def take(name):
        for src in (os.path.join(r2, name), os.path.join(VALLEY_SRC, name)):
            if os.path.exists(src):
                shutil.copy2(src, os.path.join(dst, name))
                break
        p = os.path.join(dst, name)
        return rel(p) if os.path.exists(p) else None

    def pair(title, before, after, evid):
        a, d = take(before), take(after)
        if not a or not d:
            print("  section: missing pair", before, after)
            return ""
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(dst, after), "-vf", "scale=960:-2", "-q:v", "4",
                        os.path.join(EVIDENCE, f"elegida_{evid}.jpg")], check=True)
        return (f"<h3>{html.escape(title)}</h3>" + slider(a, d, "antes (A)", "ahora (D)")
                + f'<div class="grid2" style="margin-top:8px"><figure><img src="{a}" alt="antes" loading="lazy"><figcaption>antes (A) · render por software</figcaption></figure>'
                + f'<figure><img src="{d}" alt="ahora" loading="lazy"><figcaption>ahora (D) · render por software</figcaption></figure></div>')

    out = [f"""<h2>Elegida: D</h2>
<p>Elegiste la D. Ya es el agua del juego en la calidad alta (tu tarjeta): charcas y mar con el aspecto de C, ríos con la corriente. En la calidad ligera
sigue el agua de antes. <code>CPORE_WATER=a</code> (o <code>b</code>, <code>c</code>) la cambia para comparar. El valle no tiene ríos: allí se ve igual que C.</p>
<div class="soft">Todo esto es render por software (sin tu tarjeta): colores, brillos y reflejos se verán distintos en el juego.</div>"""]
    for view, vname in [("orilla", "La charca del nido"), ("charca_baja", "La charca baja del oeste (medio metro)")]:
        for tod, tname in [("mediodia", "mediodía"), ("dorada", "hora dorada"), ("noche", "noche con luna")]:
            out.append(pair(f"{vname} · {tname}", f"a_{view}_{tod}.jpg", f"d_{view}_{tod}.jpg", f"{view}_{tod}"))
    out.append("<p class='mut'>El valle no tiene ríos. Estos son de la isla grande, donde sí los hay.</p>")
    out.append(pair("Un río de cerca (14 m)", "a_rio_cerca.jpg", "d_rio_cerca.jpg", "rio_cerca"))
    out.append(pair("El mismo río de lejos (170 m)", "a_rio_lejos.jpg", "d_rio_lejos.jpg", "rio_lejos"))
    out.append(pair("Tu criatura metida en la charca baja", "a_vadeo_14.jpg", "d_vadeo_14.jpg", "vadeo"))
    mp4 = os.path.join(dst, "vadeo_d.mp4")
    if encode(os.path.join(r2, "d_wade_clip"), mp4):
        poster = take("d_vadeo_44.jpg") or take("d_vadeo_14.jpg")
        out.append(f'<h3>Vídeo: caminando por la charca baja</h3><figure><video src="{rel(mp4)}" poster="{poster}" controls autoplay muted loop playsinline></video>'
                   '<figcaption>ahora (D) · mediodía · render por software</figcaption></figure>')
    out.append("<h2>Primera ronda (las cuatro variantes, antes de estos retoques)</h2>")
    return "\n".join(out)


def main():
    notes = {}
    if "--notes" in sys.argv:
        with open(sys.argv[sys.argv.index("--notes") + 1], encoding="utf-8") as f:
            notes = json.load(f)
    os.makedirs(VALLE, exist_ok=True)
    os.makedirs(EVIDENCE, exist_ok=True)
    clips = {}
    for v in "abcd":
        mp4 = os.path.join(MEDIA, f"clip_{v}.mp4")
        if encode(os.path.join(MEDIA, f"clip_{v}"), mp4):
            clips[v] = rel(mp4)
    vclips = {}
    for v in "abcd":
        mp4 = os.path.join(VALLE, f"clip_{v}.mp4")
        if encode(os.path.join(VALLEY_SRC, f"{v}_clip"), mp4):
            vclips[v] = rel(mp4)
    for name in os.listdir(VALLEY_SRC) if os.path.isdir(VALLEY_SRC) else []:
        if name.endswith(".jpg"):
            shutil.copy2(os.path.join(VALLEY_SRC, name), os.path.join(VALLE, name))

    def still(v, view, tod):
        p = os.path.join(MEDIA, f"{v}_{view}_{tod}.jpg")
        return rel(p) if os.path.exists(p) else None

    def vstill(v, view, tod):
        p = os.path.join(VALLE, f"{v}_{view}_{tod}.jpg")
        return rel(p) if os.path.exists(p) else None

    chosen = chosen_section()
    out = []
    out.append(f'''<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Agua: elegida D</title>
<style>
:root {{ color-scheme: dark; --bg:#14171a; --fg:#e8e6e1; --mut:#9aa0a6; --acc:#7cc4d8; }}
body {{ background:var(--bg); color:var(--fg); font:16px/1.5 system-ui, sans-serif; margin:0; padding:24px; max-width:1500px; margin:auto; }}
h1 {{ font-size:28px; margin:0 0 6px; }} h2 {{ font-size:22px; margin:40px 0 8px; border-top:1px solid #2a2f35; padding-top:20px; }}
h3 {{ font-size:17px; margin:22px 0 8px; color:var(--acc); }}
.soft {{ background:#3a2a12; color:#ffd9a0; padding:8px 12px; border-radius:6px; display:inline-block; margin:6px 0 14px; }}
.mut {{ color:var(--mut); }} code {{ background:#22272d; padding:1px 5px; border-radius:4px; }}
.grid2 {{ display:grid; grid-template-columns:1fr 1fr; gap:8px; }} .grid4 {{ display:grid; grid-template-columns:repeat(4,1fr); gap:8px; }}
figure {{ margin:0; }} figure img, figure video {{ width:100%; display:block; border-radius:4px; }}
figcaption {{ font-size:13px; color:var(--mut); padding:3px 0 0; }}
.cmp {{ position:relative; overflow:hidden; border-radius:6px; cursor:ew-resize; user-select:none; touch-action:none; max-width:1280px; }}
.cmp img {{ display:block; width:100%; pointer-events:none; }}
.cmp .top {{ position:absolute; inset:0; clip-path:inset(0 0 0 50%); }}
.cmp .bar {{ position:absolute; top:0; bottom:0; left:50%; width:2px; background:#fff; box-shadow:0 0 4px #000; }}
.cmp .tag {{ position:absolute; top:8px; background:rgba(0,0,0,.6); padding:2px 8px; border-radius:4px; font-size:13px; }}
.cmp .tag.l {{ left:8px; }} .cmp .tag.r {{ right:8px; }}
table {{ border-collapse:collapse; }} td, th {{ border-bottom:1px solid #2a2f35; padding:6px 10px; text-align:left; vertical-align:top; }}
.frank {{ margin:4px 0 4px 0; }}
</style></head><body>
<h1>Agua</h1>
<div class="soft">{SOFT}</div>
{chosen}
<p>Cuatro variantes del agua. <b>A</b> era la de antes; la elegida es la D. En el valle se compara con
<code>CPORE_WATER=b</code> (o <code>c</code>, <code>d</code>) al lanzar el juego.</p>
<h3>El A/B de verdad, en tu tarjeta</h3>
<p><code>tools/water-ab.sh</code> abre una charca con orilla, rocas, juncos, un arroyo y dos criaturas (una en la orilla, otra metida en el agua).
Teclas: <b>1–4</b> variante A–D (Mayús+1–4: el lado derecho) · <b>TAB</b> pantalla partida, la línea sigue al ratón · <b>T</b> hora del día
(mediodía, hora dorada, nublado, noche con luna) · <b>W</b> viento · <b>V</b> siguiente vista fija · <b>R</b> una onda · <b>0</b> sin agua ·
<b>H</b> ayuda. Ratón: arrastrar para girar, rueda para acercar. Arriba a la izquierda ves el tiempo de fotograma y el de la GPU en ms:
compara con la tecla 0 (sin agua) para saber cuánto cuesta cada agua. Con TAB la escena se dibuja dos veces: mide con TAB apagado.</p>
''')
    # verdicts
    out.append("<h2>Qué es cada una (y lo que la delata)</h2><table><tr><th>Variante</th><th>Qué lleva</th><th>Lo que parece agua · lo que la delata (en software)</th></tr>")
    what = {
        "a": "Color por profundidad, una banda de espuma, ondas de senos; semitransparente sin refracción.",
        "b": "Absorción por canal según el camino real de la luz en el agua (lo poco profundo se ve claro sobre el fondo, lo hondo verde oscuro), reflejo del cielo con Fresnel, refracción del fondo, dos capas de ondas finas, brillo del sol.",
        "c": "B + viento (rachas que se mueven), cáusticas en el fondo y en las patas, anillos de ondas alrededor de quien camina por el agua, reflejo de las orillas y las criaturas.",
        "d": "C en la charca + el arroyo con flujo: las ondas y la espuma viajan con la corriente, espuma donde el agua toca rocas y orillas.",
    }
    for v in "abcd":
        out.append(f"<tr><td><b>{html.escape(NAMES[v])}</b></td><td>{html.escape(what[v])}</td><td class='frank'>{html.escape(notes.get(v, ''))}</td></tr>")
    out.append("</table>")
    out.append("""<h3>Coste esperado (no se puede medir aquí: lo mides tú con tools/water-ab.sh)</h3>
<table><tr><th></th><th>Por píxel de agua</th><th>Esperado en la RTX</th></tr>
<tr><td>A</td><td>ondas de senos, 4 lecturas del relieve</td><td>casi nada</td></tr>
<tr><td>B</td><td>2 lecturas de ondas, 2 de profundidad, 1 de pantalla, 4 del relieve</td><td>bajo: una pasada transparente, solo donde hay agua</td></tr>
<tr><td>C</td><td>B + 1 de ondas, 2 de cáusticas, hasta 15 de profundidad (reflejo de orillas), 8 fuentes de ondas</td><td>moderado: el reflejo de orillas es lo caro; solo donde hay agua en pantalla</td></tr>
<tr><td>D</td><td>C; el arroyo: 2+2 lecturas con flujo</td><td>como C</td></tr></table>
<p class="mut">Sin cámara de reflejos ni bucles por luz. Llamadas de dibujo: las mismas que hoy (el mismo lago y el mismo arroyo con otro material).</p>""")
    # split
    sp = os.path.join(MEDIA, "split_b_c.jpg")
    if os.path.exists(sp):
        out.append(f'<h2>Así se ve la pantalla partida (TAB)</h2><figure><img src="{rel(sp)}" alt="pantalla partida B | C"><figcaption>B a la izquierda, C a la derecha, hora dorada · {SOFT}</figcaption></figure>')
    # pairs
    for l, r in [("a", "b"), ("b", "c"), ("c", "d")]:
        out.append(f"<h2>{l.upper()} | {r.upper()}</h2><p class='mut'>{html.escape(NAMES[l])} &nbsp;|&nbsp; {html.escape(NAMES[r])} · {SOFT}</p>")
        views = VIEWS if (l, r) == ("c", "d") else VIEWS[:3]
        for view, vname in views:
            for tod, tname in TODS:
                a, b = still(l, view, tod), still(r, view, tod)
                if not a or not b:
                    continue
                out.append(f"<h3>{vname} · {tname}</h3>")
                out.append(slider(a, b, l.upper(), r.upper()))
                out.append(f'<div class="grid2" style="margin-top:8px"><figure><img src="{a}" alt="{l}" loading="lazy"><figcaption>{l.upper()}</figcaption></figure>'
                           f'<figure><img src="{b}" alt="{r}" loading="lazy"><figcaption>{r.upper()}</figcaption></figure></div>')
    # clips
    if clips:
        out.append(f"<h2>Vídeos: orilla de cerca, una criatura metida en el agua</h2><p class='mut'>Mediodía, sin viento; a mitad del vídeo algo sale a la superficie (onda). {SOFT}</p><div class='grid2'>")
        for v in "abcd":
            if v in clips:
                out.append(f'<figure><video src="{clips[v]}" autoplay muted loop playsinline></video><figcaption>{html.escape(NAMES[v])}</figcaption></figure>')
        out.append("</div>")
    # the real valley
    out.append(f"<h2>La charca de verdad del valle (lo que verás en la alfa)</h2><p>La charca del nido está en (0, 40) m: unos 12 m de ancho y 9 m de hondo, paredes empinadas. Al oeste hay una charca baja de medio metro. Mismas variantes, sin cambiar el terreno ni la simulación. <span class='soft'>{SOFT}</span></p>")
    for view, vname in VALLEY_VIEWS:
        for tod, tname in VALLEY_TODS:
            imgs = [(v, vstill(v, view, tod)) for v in "abcd"]
            imgs = [(v, p) for v, p in imgs if p]
            if not imgs:
                continue
            out.append(f"<h3>{vname} · {tname}</h3>")
            pa, pc = dict(imgs).get("a"), dict(imgs).get("c")
            if pa and pc:
                out.append(slider(pa, pc, "A", "C"))
            out.append('<div class="grid4" style="margin-top:8px">' + "".join(
                f'<figure><img src="{p}" alt="{v}" loading="lazy"><figcaption>{v.upper()}</figcaption></figure>' for v, p in imgs) + "</div>")
    if vclips:
        out.append("<h3>Vídeo en el valle: orilla de cerca, mediodía</h3><div class='grid2'>")
        for v in "abcd":
            if v in vclips:
                out.append(f'<figure><video src="{vclips[v]}" autoplay muted loop playsinline></video><figcaption>{html.escape(NAMES[v])}</figcaption></figure>')
        out.append("</div>")
    out.append("""<script>
for (const c of document.querySelectorAll('.cmp')) {
  const top = c.querySelector('.top'), bar = c.querySelector('.bar');
  const set = (x) => { const r = c.getBoundingClientRect(); const f = Math.min(Math.max((x - r.left) / r.width, 0), 1);
    top.style.clipPath = 'inset(0 0 0 ' + (f * 100) + '%)'; bar.style.left = (f * 100) + '%'; };
  let drag = false;
  c.addEventListener('pointerdown', (e) => { drag = true; c.setPointerCapture(e.pointerId); set(e.clientX); });
  c.addEventListener('pointermove', (e) => { if (drag || e.pointerType === 'mouse') set(e.clientX); });
  c.addEventListener('pointerup', () => { drag = false; });
}
</script></body></html>""")
    page = "\n".join(out)
    with open(os.path.join(PAGE, "index.html"), "w", encoding="utf-8") as f:
        f.write(page)
    missing = [s for s in re.findall(r'(?:src|data-src|poster)="([^"]+)"', page) if not os.path.exists(os.path.join(PAGE, s))]
    total = sum(os.path.getsize(os.path.join(dp, fn)) for dp, _, fns in os.walk(PAGE) for fn in fns)
    # evidence: a small set, 960 px wide
    picks = [os.path.join(MEDIA, f"{v}_{view}_noon.jpg") for v in "abcd" for view in ("shore", "across")]
    picks += [os.path.join(MEDIA, "split_b_c.jpg"), os.path.join(MEDIA, "d_stream_noon.jpg"), os.path.join(MEDIA, "c_stream_noon.jpg")]
    picks += [os.path.join(VALLE, f"{v}_{view}_mediodia.jpg") for v in "abcd" for view in ("orilla", "otro_lado")]
    for p in picks:
        if os.path.exists(p):
            name = ("valle_" if p.startswith(VALLE) else "ab_") + os.path.basename(p)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", p, "-vf", "scale=960:-2", "-q:v", "4", os.path.join(EVIDENCE, name)], check=True)
    print(f"page {os.path.join(PAGE, 'index.html')}: {len(re.findall('src=', page))} sources, {len(missing)} missing, {total / 1e6:.1f} MB")
    for m in missing:
        print("  missing:", m)
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
