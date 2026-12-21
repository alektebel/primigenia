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
    "rondo": "Una bola verde con cara de hipopótamo y patas cortas: de lado y de lejos ya no se parece al animal de antes. Mal: a 11,8 m casi no tiene rasgos. Tras tus comentarios: el cuerpo es una bola algo más pequeña para que el paso vuelva a ser el de antes (ver arriba).",
    "zanco": "El único bípedo y lo más alto del valle: anda como un ave y se equilibra. Mal: el paso es corto y algo rígido, el abanico de la cola se ve arrugado y el pico, ya ajustado a la cabeza, queda pequeño.",
    "espinodo": "Ancho y plano, con pinzas pequeñas al frente y un fleco de púas por los lados: desde arriba es una estrella. Mal: de lado es una cuña baja y las púas casi no se ven. Tras tus comentarios: el cuerpo sube un poco y las patas se estrechan para que el paso no sea un trote nervioso (ver arriba).",
    "garfio": "Joroba alta y cabeza baja, pero al andar parece una bestia agachada de patas largas, no una hiena. Mal: la cola tuvo que subir para pasar la prueba de acciones, así que la pendiente hacia la grupa quedó corta, y la melena es solo un fleco.",
}
TITLES = {"rondo": "Rondo", "zanco": "Zanco", "espinodo": "Espinodo", "garfio": "Garfio"}
SCENE = {"rondo": "herd", "zanco": "zanco", "espinodo": "raid", "garfio": "garfio"}
SCENE_TXT = {"rondo": "la manada de 4", "zanco": "el grupo de 4", "espinodo": "el nido de 5 (0,7 · 0,7 · 1,0 · 1,0 · 1,4)", "garfio": "solo"}

CHANGES = """<h2>0. Cambios tras tus comentarios</h2>
<p class="line">Resumen: Rondo corría peor porque la bola grande lo hizo pasar de 739 a 1375 kg y cruzó la línea de 800 kg (cuerpo «columnar» muy pesado): el código le quitó el trote y el galope y lo dejó en un paso corto y nervioso. Rondo vuelve a las patas de antes y a un cuerpo redondo que no cruza esa línea. Espinodo tenía las patas tan abiertas y el cuerpo tan bajo que cada paso medía 14 cm a 9 pasos por segundo; ahora levanta el cuerpo y cierra algo las patas. Todo es aspecto: no se ha tocado el núcleo.</p>
<p>Las velocidades de los vídeos son las que el juego da a un animal salvaje de 0,6 m de radio: caminar 1,15 m/s y huir o perseguir 2,9 m/s (en el zoo salen 1,15 y 2,75). Medido con el esqueleto real del juego en el circuito llano del zoo.</p>

<h3>0.1 Rondo: antes de main | lo que viste | arreglado</h3>
<table><tr><th></th><th>main</th><th>lo que viste</th><th>arreglado</th></tr>
<tr><td>masa (kg) / altura de cadera (m)</td><td>739 / 0,57</td><td><b>1375</b> / 0,46</td><td>729 / 0,54</td></tr>
<tr><td>modo de andar al correr (2,75 m/s)</td><td>trote con vuelo (13 % en el aire)</td><td>«amble» sin vuelo</td><td>trote con vuelo (13 %)</td></tr>
<tr><td>caminar 1,15 m/s: zancada (m) / pasos por s</td><td>0,62 / 1,84</td><td>0,56 / 2,06</td><td>0,64 / 1,79</td></tr>
<tr><td>caminar: balanceo del cuerpo (cm) / patinar del pie (cm, media y p95)</td><td>3,4 / 0 y 0</td><td><b>7,8</b> / 0,11 y 1,12</td><td>2,7 / 0 y 0</td></tr>
<tr><td>correr 2,75 m/s: zancada (m) / pasos por s</td><td>1,68 / 1,63</td><td><b>0,70 / 3,96</b></td><td>1,57 / 1,75</td></tr>
<tr><td>correr: balanceo (cm) / patinar (media y p95, cm)</td><td>17,4 / 1,2 y 6,5</td><td>8,6 / 0,15 y 1,4</td><td>12,8 / 0,7 y 3,1</td></tr>
<tr><td>pies que cruzan la línea media</td><td>0,2 % (pies casi juntos)</td><td>0 %</td><td>0 %</td></tr>
<tr><td>separación de los pies a cada lado (m)</td><td>0,00 a 0,29</td><td>0,12 en camino</td><td>0,09 en camino</td></tr></table>
<p>Qué lo empeoró: (1) la masa: la bola con radio hasta 0,62 pesa casi el doble, supera 800 kg con la robustez alta y el controlador lo trata como un animal columnar que nunca vuela: zancada de 0,70 m a 4 pasos por segundo al correr, contra 1,68 m a 1,6 de antes; (2) patas más cortas y gruesas (el pie 0,3 en lugar de 0,6 bajo la cadera) y la pata más ancha (pista de 1,03 m contra 0,80), que enseña el muslo como una placa. Qué se restauró: las patas de main tal cual (posición, ángulo, grosor, rodilla, pie) y el cuerpo redondo reducido al 76 % de radio y 90 % de largo, para quedar en 729 kg (por debajo de 800, con margen del 9 %). Se conserva la cabeza hundida y el cuerpo de bola; se pierde que sea tan grande.</p>
<figure><video data-src="media/cambios-rondo-walk.mp4" controls loop muted playsinline preload="none"></video><figcaption>Rondo camina: antes | lo que viste | arreglado</figcaption></figure>
<figure><video data-src="media/cambios-rondo-gallop.mp4" controls loop muted playsinline preload="none"></video><figcaption>Rondo corre: antes | lo que viste | arreglado</figcaption></figure>

<h3>0.2 Espinodo: lo que viste | arreglado | arreglado y más lento (propuesta)</h3>
<p>Lo raro, medido: al andar daba pasos de 14 cm (antes 44 cm) a 9 pasos por segundo (antes 2,6), con los pies a 0,48 m del eje (patas muy abiertas), el cuerpo a 0,26 m del suelo, y sin balanceo medible. El cuerpo bajo con las patas en abanico deja a la pata sin alcance hacia delante; el controlador la agita. Arreglo con datos de aspecto: cuerpo 0,2 m más alto, patas más rectas y con apertura moderada.</p>
<table><tr><th></th><th>main</th><th>lo que viste</th><th>arreglado</th><th>propuesta (×0,6)</th></tr>
<tr><td>caminar: m/s</td><td>1,15</td><td>1,15</td><td>1,15</td><td><b>0,69</b></td></tr>
<tr><td>caminar: zancada (m) / pasos por s</td><td>0,44 / 2,6</td><td>0,14 / 9,1</td><td>0,34 / 3,3</td><td>0,35 / 2,0</td></tr>
<tr><td>correr: m/s</td><td>2,75</td><td>2,75</td><td>2,75</td><td><b>1,69</b></td></tr>
<tr><td>correr: zancada (m) / pasos por s</td><td>0,51 / 5,3</td><td>0,30 / 9,2</td><td>0,40 / 6,9</td><td>0,40 / 4,2</td></tr></table>
<p><b>Velocidad (regla del juego, no la he tocado).</b> Los cuatro animales de Rondo a Garfio van por la ley de Froude con radio 0,6 m: caminar sqrt(0,24 · 9,81 · 0,56 · 0,6) · 0,6 · 2,16 = 1,15 m/s y huir/perseguir sqrt(1,5 · 9,81 · 0,56 · 0,6) · 0,6 · 2,16 = 2,88 m/s (stage_world.c, wild_k 0,6 y jog_k 2,16). La cifra «4» de la tabla de especies no los mueve (la usan las especies a partir de la 6: estrella, babosa, radial). En el nido el radio sale ×0,7 / 1,0 / 1,4 (42, 60 y 84 cm) y la velocidad varía con la raíz del radio (0,84×, 1×, 1,18×).</p>
<p><b>Propuesta: caminar 0,7 m/s, huir o perseguir 1,7 m/s</b> (0,6 de lo actual). Razón: el cuerpo arreglado mide 0,31 m de cadera a 0,65 de escala; a 1,15 m/s su número de Froude es 0,43 (un trote), y a 2,9 m/s 2,7 (galope). A 0,7 m/s es 0,16 (paso de lagarto o de puercoespín) y a 1,7 m/s 0,95, y los animales bajos y pesados de ese tamaño (erizo hasta unos 1,8 m/s, puercoespín unos 3 m/s en carrera máxima) están ahí. Cambiarlo es una regla y un reparto de velocidades: p. ej. un factor propio de la especie en la tabla; no es cosa mía. Los vídeos de la derecha usan solo un cambio de vista previa en el zoo: <b>velocidad propuesta, no está en el juego</b>.</p>
<figure><video data-src="media/cambios-espinodo-walk.mp4" controls loop muted playsinline preload="none"></video><figcaption>Espinodo camina (los 3 a la vez: lo que viste, arreglado, propuesta; la de la derecha NO está en el juego)</figcaption></figure>
<figure><video data-src="media/cambios-espinodo-gallop.mp4" controls loop muted playsinline preload="none"></video><figcaption>Espinodo corre (igual)</figcaption></figure>

<h3>0.3 Espinodo jabalí y Espinodo plano: los dos se quedan</h3>
<p>En el juego sigue el diseño plano (<code>espinodo.json</code>). El del hocico de jabalí de main está guardado aparte, solo para dibujar, en <code>godot/game/data/espinodo_jabali.json</code> (nombre «Espinodo jabalí»): no está en la tabla de especies, ni en ningún reparto, ni se ha tocado el núcleo. Para que sea una segunda especie de verdad hace falta (decisión tuya): una fila nueva en la tabla de especies del núcleo (nombre, velocidad, comportamiento, botín), su lugar en las listas de aparición, la entrada en <code>SPECIES_BODY</code> y <code>SPECIES_SCALE</code> de la isla, y volver a medir la huella de la simulación (primer encargo y e2e). Hoy el jabalí anda con el paso de main (pasos de 0,44 m), algo que el plano ya iguala en parte tras el arreglo.</p>
<figure><video data-src="media/cambios-jabali-walk.mp4" controls loop muted playsinline preload="none"></video><figcaption>Los dos Espinodo caminando, misma escala</figcaption></figure>
<figure><video data-src="media/cambios-jabali-gallop.mp4" controls loop muted playsinline preload="none"></video><figcaption>Los dos Espinodo corriendo</figcaption></figure>

<h3>0.4 Inicial: más pequeño (hoja de decisión)</h3>
<p>Solo vista previa: la ficha del inicial (<code>starters/e_first.json</code>) no se ha tocado, ni su hash del primer encargo. Silueta lateral y frontal a escala del juego, con barra de 1 m: Rondo, Zanco, Espinodo, Garfio y el inicial al 100, 90, 80 y 70 %.</p>
STARTER_IMGS
<table><tr><th></th><th>100 %</th><th>90 %</th><th>80 %</th><th>70 %</th></tr>
<tr><td>largo / alto / ancho del cuerpo (m)</td><td>1,49 / 1,17 / 0,58</td><td>1,34 / 1,05 / 0,52</td><td>1,19 / 0,93 / 0,46</td><td>1,04 / 0,82 / 0,40</td></tr>
<tr><td>radio de simulación (cm), si el cuerpo se reduce de verdad</td><td>64</td><td>58</td><td>51</td><td>45</td></tr>
<tr><td>velocidad de caminar relativa (raíz del radio)</td><td>1,00</td><td>0,95</td><td>0,89</td><td>0,84</td></tr>
<tr><td>alcance del huevo/nido (radio + 1,35 m)</td><td>1,99 m</td><td>1,93 m</td><td>1,86 m</td><td>1,80 m</td></tr></table>
<p>Lo que cambiaría en las reglas, hasta donde lo he podido leer (sin cambiar nada): el radio de simulación sale de la huella del cuerpo en el genoma (<code>Profile.body_radius_cm</code>: mitad del mayor entre el largo en z y dos veces el radio mayor, entre 40 y 400 cm). Si el inicial se encoge de verdad, la colisión, la ley de Froude del paso (la velocidad sube con la raíz del radio), el alcance al nido y el contacto de los ataques (se mide desde la superficie del otro) se encogen con él, y el hash del primer encargo cambia. Los marcadores de selección y el radio de recogida tienen un suelo de 0,6 m (<code>maxf(0.6, ...)</code>), así que bajo 60 cm no se hacen más pequeños. Mi lectura no cubre cómo encuadra la cámara: no lo he verificado. Si solo se hace más pequeño el aspecto (como los salvajes, con una escala en <code>island.gd</code>), nada de lo anterior cambia, pero el cuerpo y su huella dejan de coincidir. Estos vídeos usan esa escala de vista previa con la velocidad real del juego (los pies pueden patinar un poco).</p>
INICIAL_VIDEOS
<p>Garfio no se ha tocado: ni sus datos ni su cabeza.</p>"""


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
    for f in ("lineup-side.jpg", "lineup-front.jpg", "borrador1-lineup-side.jpg", "borrador1-lineup-front.jpg", "zanco-pico-antes-despues.jpg", "starter-sizes-side.jpg", "starter-sizes-front.jpg"):
        if (SP1 / f).exists():
            shutil.copy(SP1 / f, MEDIA / f)
    for sid in LINES:
        pair(SCENE[sid], MEDIA / f"valle-{sid}.jpg")
    pair("all", MEDIA / "valle-todos.jpg")
    parts = []
    imgs = img("media/starter-sizes-side.jpg", "Vista lateral", True) + img("media/starter-sizes-front.jpg", "Vista frontal", True)
    vids = "".join(video(f"media/cambios-inicial-{k}.mp4", f"Inicial al {k} % junto a Garfio (misma cámara)") for k in (100, 90, 80, 70))
    parts.append(CHANGES.replace("STARTER_IMGS", imgs).replace("INICIAL_VIDEOS", vids))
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
