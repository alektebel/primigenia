#!/usr/bin/env python3
"""Measurement table for the owner page (Spanish): real mandibles | ours before | ours now. python3 -I tools/media/mandibula_table.py OURS_OLD.json OURS_NEW.json OUT.html"""
import json, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
meas = json.load(open(REPO / "tools/eval/looks/jaw-measured.json"))["specimens"]
rules = json.load(open(REPO / "tools/eval/looks/jaw.json"))
old = {i["look"]: i["numbers"] for i in json.load(open(sys.argv[1]))["items"] if i["cfg"] == "natural" and i["tier"] == "high"}
new = {i["look"]: i["numbers"] for i in json.load(open(sys.argv[2]))["items"] if i["cfg"] == "natural" and i["tier"] == "high"}
ES = {"depth_mid_over_length": "profundidad del cuerpo a mitad / largo", "depth_chin_over_mid": "profundidad en la barbilla / a mitad (se estrecha hacia delante)",
      "ramus_height_over_length": "altura de la rama / largo", "ramus_width_over_length": "anchura de la rama / largo", "ramus_angle_deg": "ángulo de la rama (grados)",
      "coronoid_above_row_over_length": "apófisis coronoides sobre la fila de dientes / largo", "condyle_above_row_over_length": "cóndilo (bisagra) sobre la fila de dientes / largo",
      "condyle_u": "posición del cóndilo (0 barbilla, 1 atrás)", "body_fraction": "cuerpo con dientes / largo", "rami_span_over_length": "separación entre las dos ramas / largo",
      "v_angle_deg": "ángulo de la V vista desde abajo (grados)"}
TYPE_ES = {"carnivore": "carnívoro", "herbivore": "herbívoro", "reptile": "reptil"}
looks = ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear"]
LN = {"starter": "inicial", "wolf": "lobo", "cat": "gato", "croc": "cocodrilo", "horse": "caballo", "boar": "jabalí", "rodent": "roedor", "bear": "oso"}
h = ['<p>Rango real = mínimo y máximo de las mandíbulas medidas de ese tipo (carnívoro: hiena; herbívoro: caballo; reptil: T. rex), ensanchado 15 % (25 % con un solo ejemplar). '
     'Cada celda de la mirada: <b>antes → ahora</b>; en rojo lo que queda fuera del rango de su tipo. El roedor se compara con herbívoros y el gato con carnívoros (no había mandíbula de roedor ni de felino utilizable).</p>',
     '<table><tr><th>medida</th><th>carnívoro</th><th>herbívoro</th><th>reptil</th>' + "".join(f"<th>{LN[l]}</th>" for l in looks) + "</tr>"]
for r in rules["rules"]:
    k = r["measure"]
    row = f"<tr><td>{ES[k]}</td>" + "".join(f"<td>{r['limits'][t]['lo']} – {r['limits'][t]['hi']}</td>" for t in ("carnivore", "herbivore", "reptile"))
    for l in looks:
        lim = r["limits"][rules["look_type"][l]]
        def cell(v):
            ok = v is not None and lim["lo"] <= v <= lim["hi"]
            return (f"{v:g}" if v is not None else "–"), ok
        a, aok = cell(old[l][k])
        b, bok = cell(new[l][k])
        row += f'<td><span style="color:{"#7c7" if aok else "#e77"}">{a}</span> → <span style="color:{"#7c7" if bok else "#e77"}">{b}</span></td>'
    h.append(row + "</tr>")
h.append("</table><h3>Mandíbulas reales medidas</h3><table><tr><th>modelo</th><th>animal</th><th>licencia</th><th>uso</th></tr>")
for m in meas:
    h.append(f"<tr><td>{m['title']} ({m['author']})</td><td>{m['animal']}</td><td>{m['licence']}</td><td>{'solo medido' if m['use'] == 'measured only' else 'medidas derivadas, con crédito'}</td></tr>")
h.append("</table>")
Path(sys.argv[3]).write_text("".join(h))
