#!/usr/bin/env python3
"""Builds build/parts-review/especies-nuevas/index.html (Spanish, numbered sections, lazy muted looping videos with controls) and checks that every
`src` / `data-src` / `href` of the page resolves to an existing file relative to the page. Exit 1 if any is missing.
  python3 tools/media/sp1_page.py
"""
import html, re, shutil, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
PAGE = REPO / "build/parts-review/especies-nuevas"
MEDIA = PAGE / "media"
SP1 = REPO / "build/parts-review/sp1"
VALLEY = {"old": REPO / "build/parts-review/_valley-old", "new": REPO / "build/parts-review/_valley-new"}

# one honest line per species (written after looking at the media)
LINES = {
    "rondo": "Una bola verde con cara de hipopótamo y patas cortas: de lado y de lejos ya no se parece al animal de antes. Mal: a 11,8 m casi no tiene rasgos y al andar los muslos asoman como placas planas bajo la barriga.",
    "zanco": "El único bípedo y lo más alto del valle: anda como un ave y se equilibra. Mal: el paso es corto y algo rígido, el abanico de la cola se ve arrugado y el pico, ya ajustado a la cabeza, queda pequeño.",
    "espinodo": "Ancho y plano, con pinzas pequeñas al frente y un fleco de púas por los lados: desde arriba es una estrella. Mal: de lado es una cuña baja y las púas casi no se ven, y desde arriba las más largas parecen patas.",
    "garfio": "Joroba alta y cabeza baja, pero al andar parece una bestia agachada de patas largas, no una hiena. Mal: la cola tuvo que subir para pasar la prueba de acciones, así que la pendiente hacia la grupa quedó corta, y la melena es solo un fleco.",
}
TITLES = {"rondo": "Rondo", "zanco": "Zanco", "espinodo": "Espinodo", "garfio": "Garfio"}
SCENE = {"rondo": "herd", "zanco": "zanco", "espinodo": "raid", "garfio": "garfio"}
SCENE_TXT = {"rondo": "la manada de 4", "zanco": "el grupo de 4", "espinodo": "el nido de 5 (0,7 · 0,7 · 1,0 · 1,0 · 1,4)", "garfio": "solo"}


def font(n):
    for f in ("/usr/share/fonts/TTF/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"):
        if Path(f).exists():
            return ImageFont.truetype(f, n)
    return ImageFont.load_default()


def pair(name, out):
    """old | new still with captions."""
    a = Image.open(VALLEY["old"] / f"{name}.jpg").convert("RGB")
    b = Image.open(VALLEY["new"] / f"{name}.jpg").convert("RGB")
    im = Image.new("RGB", (a.width + b.width + 6, a.height), (20, 20, 20))
    im.paste(a, (0, 0)); im.paste(b, (a.width + 6, 0))
    d = ImageDraw.Draw(im)
    for x, t in ((8, "ANTES (main)"), (a.width + 14, "AHORA (SP-1)")):
        d.rectangle([x - 4, 6, x + d.textlength(t, font=font(22)) + 6, 38], fill=(0, 0, 0))
        d.text((x, 8), t, font=font(22), fill=(255, 255, 255))
    im.save(out, quality=90)


def video(src, label):
    return (f'<figure><video data-src="{src}" controls loop muted playsinline preload="none"></video>'
            f'<figcaption>{html.escape(label)}</figcaption></figure>')


def img(src, label, wide=False):
    return f'<figure class="{"wide" if wide else ""}"><img loading="lazy" src="{src}" alt="{html.escape(label)}"><figcaption>{html.escape(label)}</figcaption></figure>'


def main():
    MEDIA.mkdir(parents=True, exist_ok=True)
    for f in ("lineup-side.jpg", "lineup-front.jpg", "borrador1-lineup-side.jpg", "borrador1-lineup-front.jpg", "zanco-pico-antes-despues.jpg"):
        if (SP1 / f).exists():
            shutil.copy(SP1 / f, MEDIA / f)
    for sid in LINES:
        pair(SCENE[sid], MEDIA / f"valle-{sid}.jpg")
    pair("all", MEDIA / "valle-todos.jpg")
    parts = []
    sec = 1
    parts.append(f"<h2>{sec}. Siluetas: antes y ahora</h2><p>Negro sobre blanco, a la escala del juego (Espinodo a 0,7, 1,0 y 1,4 como en el nido). Fila de arriba: lo que hay en main. Fila de abajo: esta rama.</p>"
                 + img("media/lineup-side.jpg", "Vista lateral", True) + img("media/lineup-front.jpg", "Vista frontal", True)
                 + '<details><summary>Primer borrador (para comparar)</summary>' + img("media/borrador1-lineup-side.jpg", "Borrador 1, lateral", True)
                 + img("media/borrador1-lineup-front.jpg", "Borrador 1, frontal", True) + "</details>")
    for sid in LINES:
        sec += 1
        t = TITLES[sid]
        block = [f"<h2>{sec}. {t}</h2><p class=\"line\">{html.escape(LINES[sid])}</p>"]
        block.append(f"<h3>{sec}.1 Girando (cuerpo y cabeza), antes a la izquierda y ahora a la derecha</h3>")
        block.append(video(f"media/turn-{sid}-body.mp4", f"{t}: cuerpo") + video(f"media/turn-{sid}-head.mp4", f"{t}: cabeza (primer plano)"))
        block.append(f"<h3>{sec}.2 Andando y corriendo, de lado, en terreno llano</h3>")
        block.append(video(f"media/walk-{sid}.mp4", f"{t}: camina") + video(f"media/gallop-{sid}.mp4", f"{t}: corre"))
        if sid == "zanco":
            block.append("<h3>2.3 El pico, antes y ahora (lado, frente, arriba)</h3>" + img("media/zanco-pico-antes-despues.jpg", "Arriba antes, abajo ahora", True))
        block.append(f"<h3>{sec}.{'4' if sid == 'zanco' else '3'} A distancia de juego (11,8 m): {SCENE_TXT[sid]}</h3>" + img(f"media/valle-{sid}.jpg", f"{t} a 11,8 m, antes y ahora", True))
        parts.append("".join(block))
    sec += 1
    parts.append(f"<h2>{sec}. Todos juntos a 11,8 m</h2>" + img("media/valle-todos.jpg", "Rondo, Zanco, Espinodo y Garfio, antes y ahora", True))
    sec += 1
    parts.append(f"<h2>{sec}. Lo que no se ha comprobado</h2><ul><li>Es el escenario de vista previa (hierba plana), no el valle del juego con terreno y plantas.</li>"
                 "<li>Los vídeos de andar usan el esqueleto real del juego en un circuito llano del zoo; no hay pendientes ni peleas.</li>"
                 "<li>Todo con GL por software: el color y el brillo pueden cambiar en la GPU.</li></ul>")
    css = ("body{font:16px/1.5 system-ui,sans-serif;max-width:1400px;margin:0 auto;padding:16px;background:#15181c;color:#e8e8e8}"
           "h1{font-size:26px}h2{margin-top:40px;border-top:1px solid #444;padding-top:16px}h3{font-size:16px;color:#bbb}"
           "figure{margin:8px 0;display:inline-block;vertical-align:top;max-width:100%}figure.wide{display:block}"
           "video{width:min(100%,1280px);background:#000}img{max-width:100%}figcaption{font-size:13px;color:#aaa}"
           ".line{font-size:18px;color:#fff;background:#243;padding:8px 12px;border-left:4px solid #6c6}summary{cursor:pointer}")
    js = ("const io=new IntersectionObserver(es=>es.forEach(e=>{if(e.isIntersecting){const v=e.target;if(!v.src){v.src=v.dataset.src;}io.unobserve(v);}}),{rootMargin:'200px'});"
          "document.querySelectorAll('video[data-src]').forEach(v=>io.observe(v));")
    page = (f'<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Especies nuevas (SP-1)</title><style>{css}</style></head><body>'
            "<h1>Especies nuevas: Rondo, Zanco, Espinodo y Garfio (SP-1)</h1>"
            "<p>Solo cambia el aspecto: la simulación no se toca. Cada vídeo muestra a la izquierda lo que hay en main y a la derecha la rama nueva.</p>"
            + "".join(parts) + f"<script>{js}</script></body></html>")
    (PAGE / "index.html").write_text(page, encoding="utf-8")
    bad = []
    for m in re.finditer(r'(?:src|data-src|href)="([^"#]+)"', page):
        p = m.group(1)
        if p.startswith(("http", "data:")):
            continue
        if not (PAGE / p).exists():
            bad.append(p)
    print("page", PAGE / "index.html", "links checked, missing:", bad)
    sys.exit(1 if bad else 0)


main()
