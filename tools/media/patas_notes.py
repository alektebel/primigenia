#!/usr/bin/env python3
"""Writes tools/media/patas_notes.json (the Spanish text of build/parts-review/patas/index.html) from the final eval table.
  python3 tools/media/patas_notes.py [build/eval-looks/legs-final.json]"""
import json, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
ev = json.loads(Path(sys.argv[1] if len(sys.argv) > 1 else REPO / "build/eval-looks/legs-final.json").read_text())

def cell(c):
    v = c["value"]
    t = ("%.3g" % v) if isinstance(v, (int, float)) else "n/a"
    return f"<td class='{'ok' if c['ok'] else 'fail'}'>{'ok' if c['ok'] else 'FALLA'} {t}</td>"

cols = [k for k in ev["table"][0] if k != "rule"]
head = "<tr><th>regla</th>" + "".join(f"<th>{c.replace('/', ' · ')}</th>" for c in cols) + "</tr>"
rows = ""
why = {r["id"]: r["why"] for r in ev["rules"]}
for line in ev["table"]:
    rows += f"<tr title=\"{why[line['rule']]}\"><td>{line['rule']}</td>" + "".join(cell(line[c]) for c in cols) + "</tr>"
reglas = ("<p class='note'>Medidas sobre las mallas construidas y sobre una marcha (a paso y a carrera, en llano y en cuesta del 12 %). «antes» es la pata vieja de zanca: "
          "falla las reglas de palo (adelgazamiento), de talón y de pie de alambre, que es lo que se quería. Pasa el cursor sobre una regla para ver de dónde sale el rango. "
          "Las reglas son un filtro, no el juez: lo decide lo que se ve.</p><table>" + head + rows + "</table>")
notes = {
 "corredor": """<p class='note'><b>Antes:</b> dos palos finos y parejos con nudillos, acabados en un manojo de cuatro púas finas (un pie de pollo en miniatura) que no puede cargar ni empujar a un corredor.
<b>Después:</b> muslo grueso bajo el flanco que se afina deprisa hacia la rodilla, pantorrilla alta, un cordón (tendón de Aquiles) hasta un talón levantado, caña larga y ligera con escamas por delante y un pie de ratite (avestruz / emú): tres dedos gruesos hacia delante sobre almohadillas anchas, el central grande con uña roma.
La longitud de los huesos, la posición de la rodilla y del pie, la velocidad y el agarre son los de siempre: solo cambia la forma.</p>
<p class='honest'><b>Recomendado: A (ratite).</b> El Corredor tiene dos patas, cuello largo y cola de contrapeso: anda erguido como un ave corredora, y con solo dos pies el peso por pie es el mayor de la lista, así que necesita la planta más ancha (la regla da .12 del cuadrado del tamaño por pie, como el emú). La zarpa (B) y la pezuña (C) son de cuadrúpedos.</p>
<p class='honest'><b>Dónde sigue mal:</b> de frente la caña se ve muy fina y el pie grande encima, como una piruleta; el muslo no puede engordar más porque el ajuste de la pata limita el muslo a 1,6 veces la rodilla; las uñas oscuras enseñan anillos de crecimiento del material de queratina (parecen rayas); los dedos no se abren al pisar ni el talón da resorte (eso costaría llamadas de dibujo: no se hizo).</p>""",
 "variantes": """<p class='note'>El mismo Corredor con cada pie; el tamaño del pie sale de la presión que pide el cuerpo (superficie de apoyo = K × (volumen por pata)^(2/3), K del avestruz, el guepardo y el berrendo).</p>
<ul><li><b>A · avestruz / emú</b>: la más creíble para un bípedo: tres dedos anchos con almohadilla y uña roma. Sigue pareciendo algo grande de frente.</li>
<li><b>B · zarpa de guepardo</b>: cuatro dedos juntos con almohadillas y una almohadilla central; se lee como zarpa de gato, pero en una pata tan larga parece un guante; las garras apenas se ven a la distancia del juego.</li>
<li><b>C · pezuña de berrendo</b>: dos pezuñas con espolones; limpia y legible de lado, pero oscura y pesada (como botas); en tamaño de juego los espolones casi no se ven.</li></ul>""",
 "zanco": """<p class='note'>Zanco lleva la misma pata (pie A). <b>Qué se ve:</b> talón levantado, caña larga y un pie ancho en lugar del manojo de púas. <b>Dónde sigue mal:</b> sigue siendo un zanco: el grosor de la pata lo fija la proporción con el torso (clamp de round 3), así que el muslo en forma de muslo de pollo casi no se nota, y el pie queda grande frente a una pata tan larga.</p>""",
 "reglas": reglas,
 "reptante": """<p class='note'>El pie del Reptante gusta: no se rediseña. Misma palma, mismas posiciones, largos, abanico, almohadillas y garras; solo los bordes de los dedos. <b>Qué estaba áspero:</b> cada dedo eran dos elipsoides con un pliegue duro donde se cruzan; la garra arrancaba con un escalón seco; cuerpos de 9 lados con facetas visibles; sin piel entre las bases de los dedos.
<b>Qué cambió:</b> cada dedo es un solo sólido redondeado (nudillo, vientre algo plano sobre la almohadilla); una vaina de piel con un anillo de cutícula saca la garra de la punta; una membrana baja une las bases de los dedos; más lados en palma y dedos.</p>
<p class='note'>Las proporciones de la pata no cambian: largo del pie sobre ancho de la pata 4,18 → 4,10 / 4,51 → 4,42 / 4,11 → 4,06 / 3,79 → 3,77 (Reptante, Rondo, Garfio, Nudillos); ancho del pie y alto casi iguales (±1,5 %). Triángulos del pie y la pata: 2.168 → 2.399 (alto), 669 → 624 (bajo), presupuesto 2.500 / 800.</p>
<p class='honest'><b>Dónde sigue mal:</b> las garras siguen algo facetadas de cerca; la membrana entre dedos casi no se ve desde arriba; la almohadilla roja sigue siendo un disco plano; la unión entre la pierna y el pie no se tocó.</p>""",
 "rondo": """<p class='note'>La misma pata en Rondo, para ver que el cambio no depende de un solo animal. Misma lectura: bordes más suaves, la garra sale de una vaina; nada cambia de tamaño ni de sitio.</p>"""
}
(REPO / "tools/media/patas_notes.json").write_text(json.dumps(notes, ensure_ascii=False, indent=1), encoding="utf-8")
print("notes written")
