#!/usr/bin/env python3
"""Owner page of the self-collision checker: build/parts-review/colisiones/index.html (Spanish).

  python3 tools/media/colisiones.py pick   [--report build/eval-collide/<label>/report.json] [--n 10]   # choose the worst, write picks.json
  python3 tools/media/colisiones.py render                                                              # stills (2 angles) + a short clip each (software GL)
  python3 tools/media/colisiones.py page                                                                # build the page from picks.json + verdicts.json

Stills also go to docs/evidence/collide/ (JPG). Clips (mp4) stay in build/ (never committed). Frames are deleted after encoding.
verdicts.json (docs/evidence/collide/verdicts.json): {"<id>": {"real": true|false, "nota": "..."}} written by whoever LOOKED at the stills.
"""
import argparse, html, json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
OUT = REPO / "build/parts-review/colisiones"
EVID = REPO / "docs/evidence/collide"
FR = OUT / "_frames"

CLS_ES = {"part-part": "dos partes se atraviesan", "part-body": "una parte atraviesa el cuerpo", "body-body": "el cuerpo se atraviesa a sí mismo",
          "ground": "algo bajo el suelo", "foot-float": "pie en el aire", "mouth": "diente atraviesa piel, labio o mandíbula", "root-gap": "la base de la parte queda fuera de la piel"}


CAP = {"ground": 2, "part-body": 3, "part-part": 2, "body-body": 2, "mouth": 2}


def pick(a):
    rep = json.loads(Path(a.report).read_text())
    seen, out = set(), []
    per_body, per_cls, seen_base = {}, {}, {}
    for f in sorted(rep["faults"], key=lambda f: -f["rel"]):
        a_t = f["a"].split("_")[0].split(".")[0].split("/")[0]
        key = (f["body"], f["cls"], a_t, f["b"].split("_")[0].split("/")[0])
        if key in seen or per_body.get(f["body"], 0) >= 2 or per_cls.get(f["cls"], 0) >= CAP.get(f["cls"], 1) or f["cls"] == "root-gap" or not f["body"].startswith("review:"):
            continue
        # one creature once, even with its swapped look (the same body)
        base = f["body"].split(":")[1]
        if base in seen_base:
            continue
        seen_base[base] = seen_base.get(base, 0) + 1
        per_cls[f["cls"]] = per_cls.get(f["cls"], 0) + 1
        seen.add(key)
        per_body[f["body"]] = per_body.get(f["body"], 0) + 1
        out.append(f)
        if len(out) >= a.n:
            break
    for i, f in enumerate(out, 1):
        f["id"] = f"{i:02d}"
    (REPO / "build/eval-collide/picks.json").write_text(json.dumps(out, indent=1))
    for f in out:
        print(f["id"], f["body"], f["motion"], f["cls"], f["a"], "|", f["b"], f"{f['worst']*100:.1f} cm", "sample", f["i"])


def run_godot(job, name):
    jp = REPO / f"build/eval-collide/render_{name}.json"
    jp.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", "900", "xvfb-run", "-a", GODOT, "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
           "--script", "res://devtools/collide/render_fault.gd", "--", str(jp)]
    subprocess.run(cmd, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def render(a):
    from PIL import Image
    picks = json.loads((REPO / "build/eval-collide/picks.json").read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    EVID.mkdir(parents=True, exist_ok=True)
    for f in picks:
        fid = f["id"]
        name = f"f{fid}"
        d = FR / name
        shutil.rmtree(d, ignore_errors=True)
        d.mkdir(parents=True)
        base = {"body": f["body"], "new_mouth": True, "motion": f["motion"], "a": f["a"], "b": f["b"], "at": f["at"], "out": str(d), "name": name, "frames": [f["i"]]}
        body_case = f["b"] == "body" or f["a"] == "body"
        # two stills: from the side the parts are on and from the other side (body see-through in the second)
        run_godot(dict(base, size=[960, 640], angles=[[0.7, 1.0], [2.5, 0.28 if body_case else 1.0]]), name + "_still")
        for k in (0, 1):
            src = d / f"{name}_{k}_{f['i']:03d}.jpg"
            if src.exists():
                shutil.copy(src, EVID / f"{fid}-{f['body'].replace(':', '_').replace('/', '_')}-{'ab'[k]}.jpg")
                shutil.copy(src, OUT / f"{fid}-{'ab'[k]}.jpg")
        k0, k1 = max(0, f["i"] - 14), f["i"] + 14
        run_godot(dict(base, size=[640, 426], range=[k0, k1], angles=[[1.0, 0.45 if body_case else 1.0]], pitch=0.25), name + "_clip")
        frames = sorted(d.glob(f"{name}_c_*.jpg"))
        if frames:
            lst = d / "list.txt"
            seq = frames + frames[-2:0:-1]     # there and back, so the loop has no jump
            lst.write_text("".join(f"file '{p}'\nduration 0.0333\n" for p in seq))
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst), "-vf", "format=yuv420p", "-c:v", "libx264", "-crf", "30",
                            "-movflags", "+faststart", str(OUT / f"{fid}.mp4")])
            im = Image.open(frames[len(frames) // 2])
            im.save(OUT / f"{fid}.jpg", quality=85)
        shutil.rmtree(d, ignore_errors=True)
        print("rendered", fid)


def page(a):
    picks = json.loads((REPO / "build/eval-collide/picks.json").read_text())
    vp = EVID / "verdicts.json"
    verd = json.loads(vp.read_text()) if vp.exists() else {}
    rep_dir = Path(a.report).parent
    rep = json.loads(Path(a.report).read_text())
    faults = rep["faults"]
    infos = rep["infos"]
    from collections import Counter
    by_cls = Counter(f["cls"] for f in faults)
    per_body = Counter(f["body"] for f in faults)
    named = [i for i in infos if not i["body"].startswith(("rand:", "bank:", "ctl:"))]
    rows = []
    for i in named:
        fs = [f for f in faults if f["body"] == i["body"]]
        top = sorted(fs, key=lambda f: -f["rel"])[:1]
        cell = "limpia" if not top else f"{top[0]['worst']*100:.1f} cm · {html.escape(CLS_ES[top[0]['cls']])} · {html.escape(top[0]['a'])} / {html.escape(top[0]['b'])} ({html.escape(top[0]['motion'])})"
        rows.append(f"<tr><td>{html.escape(i['body'])}</td><td>{len(fs)}</td><td>{cell}</td></tr>")
    nreal = sum(1 for p in picks if verd.get(p['id'], {}).get('real') is True)
    nchk = sum(1 for p in picks if p['id'] in verd)
    cards = []
    for p in picks:
        v = verd.get(p["id"], {})
        tag = "sin revisar" if not v else ("falta real" if v.get("real") else ("sin confirmar a ojo" if v.get("real") is None else "falsa alarma del comprobador"))
        cards.append(f"""<section class="card"><h3>{p['id']} · {html.escape(p['body'])} · {html.escape(p['motion'])}</h3>
<p><b>{html.escape(CLS_ES[p['cls']])}</b>: <code>{html.escape(p['a'])}</code> con <code>{html.escape(p['b'])}</code>, hasta <b>{p['worst']*100:.1f} cm</b>
({p['rel']*100:.2f} % del largo del cuerpo), en {p['over']} de las muestras. Rojo = la primera parte, azul = la segunda, punto amarillo = el peor punto.</p>
<video src="{p['id']}.mp4" poster="{p['id']}.jpg" loop muted autoplay playsinline controls></video>
<div class="st"><img src="{p['id']}-a.jpg" loading="lazy">
<img src="{p['id']}-b.jpg" loading="lazy"></div>
<p class="v">Revisado a ojo: <b>{tag}</b>. {html.escape(v.get('nota', ''))}</p></section>""")
    doc = f"""<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Colisiones de las criaturas consigo mismas</title>
<style>body{{font:16px/1.5 system-ui,sans-serif;max-width:1100px;margin:2rem auto;padding:0 1rem;color:#1d1d1f;background:#faf9f6}}
table{{border-collapse:collapse;width:100%;font-size:14px}}td,th{{border-bottom:1px solid #ddd;padding:4px 8px;text-align:left}}
.card{{background:#fff;border:1px solid #e3e0d8;border-radius:10px;padding:1rem;margin:1.2rem 0}}video{{width:100%;max-width:640px;display:block;border-radius:8px}}
.st{{display:flex;gap:8px;flex-wrap:wrap;margin-top:8px}}.st img{{width:calc(50% - 4px);min-width:300px;border-radius:8px}}code{{background:#f0eee8;padding:0 4px;border-radius:4px}}</style>
<h1>¿Se atraviesan las criaturas a sí mismas?</h1>
<p>El comprobador toma el cuerpo y las partes tal como las dibuja el juego, mueve la criatura (andar, correr, girar, retroceder, cuestas y cada acción) y mira, 30 veces por segundo,
si una parte atraviesa a otra, si una parte atraviesa el cuerpo fuera de su base, si el cuerpo se atraviesa a sí mismo (curvas cerradas, cuello) y si algo queda bajo el suelo.
Mide cuánto se atraviesan (en cm y en % del largo del cuerpo). Cuenta como falta lo que pasa del umbral en dos muestras seguidas. Esta tarea solo construye el instrumento: no arregla nada.</p>
<p><b>Resultado de esta pasada:</b> {len(faults)} faltas en {len(per_body)} de {len(infos)} cuerpos ({', '.join(f'{CLS_ES[k]}: {v}' for k, v in by_cls.most_common())}).
De las {len(picks)} peores, miradas una a una: <b>{nreal} de {nchk} son faltas reales a simple vista</b> (las demás no se aprecian con claridad en la imagen).</p>
<h2>Las criaturas del juego</h2>
<table><tr><th>criatura</th><th>faltas</th><th>la peor</th></tr>{''.join(rows)}</table>
<h2>Las {len(picks)} peores, con vídeo</h2>
{''.join(cards)}
</html>"""
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "index.html").write_text(doc)
    print("page", OUT / "index.html")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["pick", "render", "page"])
    ap.add_argument("--report", default=str(REPO / "build/eval-collide/full/report.json"))
    ap.add_argument("--n", type=int, default=10)
    a = ap.parse_args()
    {"pick": pick, "render": render, "page": page}[a.cmd](a)
