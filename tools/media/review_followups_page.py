"""The page of tools/media/review_followups.py (Spanish, plain words). Stills go as JPG to docs/evidence/review-followups and are copied,
with the walk clips, next to the page so that it opens from disk."""
import re
import shutil
import subprocess
from pathlib import Path

VIEW = {"side": "de lado", "q3": "tres cuartos", "front": "de frente", "game": "a la distancia del juego", "rear": "desde atrás",
        "low": "a ras de suelo"}


def build(work: Path, ev: Path, page: Path):
    media = page / "media"
    for d in (ev, media):
        d.mkdir(parents=True, exist_ok=True)

    def still(name):
        src = work / "img" / f"{name}.jpg"
        dst = ev / f"{name}.jpg"
        subprocess.run(["magick", str(src), "-resize", "720x", "-strip", "-quality", "82", str(dst)], check=True)
        shutil.copy(dst, media / dst.name)
        return f"media/{name}.jpg"

    def fig(name, cap):
        return f'<figure><img src="{still(name)}" alt="{cap}" loading="lazy"><figcaption>{cap}</figcaption></figure>'

    def video(name, cap):
        for f in (f"{name}.mp4", f"{name}_poster.jpg"):
            shutil.copy(work / "walk" / f, media / f)
        return (f'<figure><video src="media/{name}.mp4" poster="media/{name}_poster.jpg" controls loop muted autoplay playsinline></video>'
                f"<figcaption>{cap}</figcaption></figure>")

    def row(items, cols):
        return f'<div class="row" style="--n:{cols}">{"".join(items)}</div>'

    def before_after(before, after, views):
        out = []
        for v in views:
            out.append(row([fig(f"{before}_{v}", f"Antes, {VIEW[v]}"), fig(f"{after}_{v}", f"Ahora, {VIEW[v]}")], 2))
        return "".join(out)

    ace = [
        "<h2>1. El señuelo del Acechalunas</h2>",
        "<p>El farol ya no cuelga bajo la barriga: sale de la frente en un tallo fino que se arquea hacia delante, como el del pez rape, y la bola "
        "queda delante de la cara, por encima de las pinzas. Se balancea un poco con la cabeza y sigue brillando de noche.</p>",
        "<p class='rec'><b>Mi recomendación: bola al 65 %.</b> Al 50 % casi se pierde a la distancia del juego; al 80 % compite con la cabeza.</p>",
        before_after("ace_before", "ace_65", ["side", "q3", "front", "game"]),
        "<h3>Andando</h3>", row([video("ace_before", "Antes"), video("ace_after", "Ahora (65 %)")], 2),
        "<h3>Tamaños de la bola</h3>",
    ]
    for v in ("side", "q3", "front"):
        ace.append(row([fig(f"ace_head{b}_{v}", f"{b} %, {VIEW[v]}") for b in (50, 65, 80)], 3))
    ace.append(row([fig(f"ace_{b}_game", f"{b} %, a la distancia del juego") for b in (50, 65, 80)], 3))
    ace += ["<h3>De noche</h3>", row([fig("ace_nightbefore_q3", "Antes"), fig("ace_night_q3", "Ahora")], 2),
            "<p class='note'>La bola brilla pero no ilumina lo que tiene alrededor (tampoco lo hacía antes). A pleno sol se ve blanca, sin el tono "
            "verdoso.</p>"]

    esp = [
        "<h2>2. La cola del Espinodo</h2>",
        "<p>Cola larga que se afina, con la maza bien separada de la grupa y unas púas cortas en la base. Al rugir, ahora levanta la cola por encima "
        "del lomo. Es solo apariencia: todavía no pega con la maza ni hacen daño las púas (eso es la tarea de reglas).</p>",
        "<p class='rec'><b>Mi recomendación: la de 1,0 (aplicada).</b> La de 0,7 todavía parece corta; la de 1,3 se ve muy bien de lado pero en la "
        "isla sobresale mucho del sitio que ocupa de verdad el animal.</p>",
        before_after("esp_before", "esp_10", ["side", "q3", "front", "rear", "game"]),
        "<h3>Andando</h3>", row([video("esp_before", "Antes"), video("esp_after", "Ahora (1,0)")], 2),
        "<h3>Amenaza (rugido)</h3>", row([fig("esp_roarbefore_side", "Antes, de lado"), fig("esp_roar_side", "Ahora, de lado")], 2),
        row([fig("esp_roarbefore_q3", "Antes, tres cuartos"), fig("esp_roar_q3", "Ahora, tres cuartos")], 2),
        "<h3>Tres largos (0,7 · 1,0 · 1,3 veces el cuerpo)</h3>",
    ]
    for v in ("side", "q3", "rear", "game"):
        esp.append(row([fig(f"esp_{k}_{v}", f"{k[0]},{k[1]}, {VIEW[v]}") for k in ("07", "10", "13")], 3))
    esp.append("<p class='note'>Al rugir se ve una placa plana bajo la mandíbula: ya pasaba antes y es cosa de la boca.</p>")
    esp.append("<p class='note'>En el jabalí el mazo todavía se hunde un poco en el suelo al morder lejos, encogerse y mandar a casa "
               "(8–15 cm; antes eran 27–31 cm).</p>")
    esp += ["<h3>Espinodo jabalí (guardado, no sale en el juego)</h3>",
            row([fig("espj_before_side", "Antes"), fig("espj_after_side", "Ahora")], 2)]

    nud = [
        "<h2>3. Nudillos: color y manos</h2>",
        "<p>Ya no es una silueta negra, y las patas de delante acaban en manos cerradas: los dedos se doblan hacia debajo, el peso va sobre los "
        "nudillos, tiene un pulgar corto y uñas pequeñas. Las patas de atrás siguen siendo pies.</p>",
        "<p class='rec'><b>Mi recomendación: «lomo plateado» (aplicado).</b> Es la que mejor se lee a distancia sin salirse de colores de animal. "
        "«Rojizo» es la más cálida pero el lomo destaca menos; «ceniza» contrasta mucho y los brazos vuelven a quedar casi negros.</p>",
        before_after("nud_before", "nud_plata", ["side", "q3", "front", "game"]),
        "<h3>Las manos de cerca</h3>",
    ]
    for v in ("side", "q3", "low"):
        nud.append(row([fig(f"nud_handbefore_{v}", f"Antes, {VIEW[v]}"), fig(f"nud_handafter_{v}", f"Ahora, {VIEW[v]}")], 2))
    nud += ["<h3>Andando</h3>", row([video("nud_before", "Antes"), video("nud_after", "Ahora")], 2), "<h3>Tres colores</h3>"]
    for v in ("side", "q3", "front", "game"):
        nud.append(row([fig(f"nud_{k}_{v}", f"{n}, {VIEW[v]}") for k, n in (("plata", "Lomo plateado"), ("rojizo", "Rojizo"), ("ceniza", "Ceniza"))], 3))
    nud.append("<p class='note'><b>Fallo que ya estaba y no he arreglado:</b> en el vídeo de andar, las patas de atrás se quedan estiradas hacia "
               "atrás y no dan pasos (igual en el «antes»). Es del movimiento, no del aspecto; hace falta una tarea aparte.</p>")
    nud.append("<p class='note'>Siguen ahí sus dos bracitos pequeños de agarrar junto al hombro: son otra pieza y no los he tocado.</p>")

    html = f"""<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Repaso: señuelo, cola y manos</title>
<style>
body{{margin:0;background:#15191d;color:#e8e6e1;font:16px/1.5 system-ui,sans-serif}}main{{max-width:1240px;margin:0 auto;padding:24px}}
h2{{margin-top:56px;border-top:1px solid #39424a;padding-top:24px}}.row{{display:grid;grid-template-columns:repeat(var(--n),1fr);gap:10px;margin:10px 0}}
figure{{margin:0}}img,video{{width:100%;display:block;border-radius:6px}}figcaption{{font-size:13px;color:#aab4bc;padding:4px 2px}}
.rec{{background:#22302a;border-radius:6px;padding:10px 14px}}.note{{color:#aab4bc;font-size:14px}}a{{color:#9fd0ff}}
@media(max-width:700px){{.row{{grid-template-columns:1fr}}}}
</style><main><h1>Repaso de tu revisión: tres arreglos de aspecto</h1>
<p>Nada de esto cambia cómo juega: solo cómo se ve. <a href="#s1">Señuelo</a> · <a href="#s2">Cola</a> · <a href="#s3">Nudillos</a></p>
<section id="s1">{''.join(ace)}</section><section id="s2">{''.join(esp)}</section><section id="s3">{''.join(nud)}</section></main></html>"""
    (page / "index.html").write_text(html)

    refs = re.findall(r'(?:src|poster)="([^"]+)"', html)
    missing = [r for r in refs if not (page / r).is_file()]
    size = sum(f.stat().st_size for f in page.rglob("*") if f.is_file())
    print(f"page {page / 'index.html'}: {len(refs)} src/poster, missing {len(missing)} {missing}, {size / 1e6:.1f} MB")
    if missing:
        raise SystemExit(1)
