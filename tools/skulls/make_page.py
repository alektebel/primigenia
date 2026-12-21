"""Builds build/parts-review/craneos-reales/index.html (Spanish) from the renders. Usage:
  python3 -I tools/skulls/make_page.py <renders_dir> <out_dir> <evidence_dir>"""
import sys, os, shutil, subprocess
from PIL import Image
R, O, EV = sys.argv[1:4]
os.makedirs(O, exist_ok=True)
SK = [
 ("cougar", "Puma (cat)", "Merodeador", "Hueso: el cráneo entero como cabeza, se lee al instante como gato y la mandíbula abre sobre el cóndilo. Con piel: la cabeza queda lisa y sin rasgos; al abrir la boca asoman astillas de hueso en el morro y el casquete de la nariz parece un gancho. Mandíbula separada de forma irregular (fragmentos en el borde de los dientes)."),
 ("coyote", "Coyote", "Garfio", "Hueso: el mejor de los seis, hocico largo y dientes legibles, parece un lobo muerto viviente. Con piel: el perfil del hocico largo es convincente y la mandíbula con piel abre bien; los dientes quedan como astillas sueltas y la punta de la nariz sale como un gancho."),
 ("beaver", "Castor", "Cría", "Hueso: el incisivo enorme dice «roedor» desde lejos, es el cráneo que más se distingue del generado. Con piel: queda un bulto liso con un diente; el cráneo real es muy ancho y la cabeza de la cría no lo cubre bien. La mandíbula salió pequeña y rota."),
 ("caribou", "Caribú (sin astas)", "Inicial A (pastor)", "Hueso: cara larga de ciervo con las cuencas vacías, muy distinta de los demás. Con piel: cuña roma sin jaw visible, sirve como cabeza de pastor. Se quitaron las astas a mano; la mandíbula del archivo es una tira fina y la rama trasera quedó pegada al cráneo."),
 ("bear", "Oso", "Rondo", "Hueso: pequeño frente al cuerpo ancho de Rondo, el cráneo queda casi escondido. Con piel: cabeza redonda sin carácter, la boca apenas se ve; la forma de oso se pierde bajo la piel."),
 ("bighorn", "Muflón / borrego cimarrón", "Espinodo", "El archivo no trae mandíbula: se usa nuestra mandíbula generada (look «caballo») ajustada al cráneo. Los cuernos y casi todo el cráneo quedan dentro del cuerpo de Espinodo: se ve casi sólo la punta del hocico. No demuestra nada; este cráneo necesita un cuerpo de cabeza pequeña."),
]
def sz(src, dst, w=560, crop=None):
    im = Image.open(src).convert("RGB")
    if crop: im = im.crop(crop)
    if im.width > w: im = im.resize((w, int(im.height * w / im.width)))
    im.save(dst, quality=80)
import json
GAR = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "garfio_lines.json")))
gh = ['<section id="garfio"><h2>Garfio: elige cráneo</h2><p>Garfio con el cuerpo jorobado nuevo. Mismo tamaño y misma posición para todos; cada cráneo en hueso (izquierda) y con piel (derecha). La primera fila es la boca generada que tiene hoy.</p>']
def stillg(name, cap):
    sz(f"{R}/gk_{name}/side.jpg", f"{O}/garfio/{name}_side.jpg", 520, crop=(60, 170, 460, 470))
    sz(f"{R}/gk_{name}/head_open.jpg", f"{O}/garfio/{name}_open.jpg", 520)
    return name
os.makedirs(os.path.join(O, "garfio"), exist_ok=True)
for key, title in [("old", "Hoy: boca generada (lobo)")] + [(k, t) for k, t in GAR["order"]]:
    if key == "old":
        stillg("old", "")
        gh.append(f'<h3>{title}</h3><video controls loop muted preload="none" poster="garfio-old-poster.jpg" width="480"><source src="garfio-old.mp4" type="video/mp4"></video><div class="row"><figure><img src="garfio/old_side.jpg" alt="hoy perfil"></figure><figure><img src="garfio/old_open.jpg" alt="hoy abierta"></figure></div>')
        continue
    for t in ("bone", "skin"):
        stillg(f"{key}_{t}", "")
    gh.append(f'<h3>{title}</h3><video controls loop muted preload="none" poster="garfio-{key}-poster.jpg" width="960" style="max-width:100%"><source src="garfio-{key}.mp4" type="video/mp4"></video>'
              f'<div class="row"><figure><img src="garfio/{key}_bone_side.jpg" alt="hueso perfil"><figcaption>hueso, perfil</figcaption></figure><figure><img src="garfio/{key}_bone_open.jpg" alt="hueso abierta"><figcaption>hueso, abierta</figcaption></figure>'
              f'<figure><img src="garfio/{key}_skin_side.jpg" alt="piel perfil"><figcaption>con piel, perfil</figcaption></figure><figure><img src="garfio/{key}_skin_open.jpg" alt="piel abierta"><figcaption>con piel, abierta</figcaption></figure></div>'
              f'<p class="line"><b>Qué falla:</b> {GAR["lines"][key]}</p>')
gh.append("</section>")
html = []
for a, title, host, line in SK:
    d = os.path.join(O, a); os.makedirs(d, exist_ok=True)
    for t in ("old", "bone", "skin"):
        for v in ("three_quarter", "side", "front", "head_open", "head_closed"):
            sz(f"{R}/{a}_{t}/{v}.jpg", f"{d}/{t}_{v}.jpg", 560)
        box = (0, 100, 360, 400) if a == "bighorn" else (0, 0, 360, 300)
        sz(f"{R}/{a}_{t}/side.jpg", f"{d}/{t}_game.jpg", 360, crop=box)
    def fig(src, cap): return f'<figure><img src="{a}/{src}" alt="{cap}"><figcaption>{cap}</figcaption></figure>'
    html.append(f"""<section><h2>{title} <small>sobre {host}</small></h2>
<p class="cap">Izquierda: la boca generada de hoy · centro: hueso · derecha: con piel. Giro de cabeza con la mandíbula abriendo y cerrando.</p>
<div class="row">{fig('old_three_quarter.jpg','hoy, tres cuartos')}{fig('bone_three_quarter.jpg','hueso, tres cuartos')}{fig('skin_three_quarter.jpg','con piel, tres cuartos')}</div>
<div class="row">{fig('old_head_open.jpg','hoy, abierta')}{fig('bone_head_open.jpg','hueso, abierta')}{fig('skin_head_open.jpg','con piel, abierta')}</div>
<div class="row">{fig('old_side.jpg','hoy, perfil')}{fig('bone_side.jpg','hueso, perfil')}{fig('skin_side.jpg','con piel, perfil')}</div>
<div class="row">{fig('old_front.jpg','hoy, frente')}{fig('bone_front.jpg','hueso, frente')}{fig('skin_front.jpg','con piel, frente')}</div>
<h3>Distancia de juego (recorte a tamaño real, 360 px)</h3>
<div class="row small">{fig('old_game.jpg','hoy')}{fig('bone_game.jpg','hueso')}{fig('skin_game.jpg','con piel')}</div>
<p class="line"><b>Qué falla:</b> {line}</p></section>""")
for f in ("deform-coyote.jpg", "deform-beaver.jpg"):
    shutil.copy(os.path.join(EV, f), O)
for i in range(1, 7):
    sz(os.path.join(EV, f"inventario_{i}.jpg"), f"{O}/inventario_{i}.jpg", 1500)
tpl = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "page_template.html")).read()
open(os.path.join(O, "index.html"), "w").write(tpl.replace("%%GARFIO%%", "\n".join(gh)).replace("%%SKULLS%%", "\n".join(html)))
print("page written")
