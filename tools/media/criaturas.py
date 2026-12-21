#!/usr/bin/env python3
"""Creature review page: one creature at a time, skull mouths ON, size heuristic applied (round 3).

  python3 tools/media/criaturas.py run [--only rondo zanco] [--workers 4]   # render, encode, write the page, creature by creature, resumable
  python3 tools/media/criaturas.py page                                      # only rebuild the page from what exists

Output: build/parts-review/criaturas/index.html (+ NN-slug.mp4, NN-slug.jpg), frames in _frames/ (git-ignored, never commit videos).
The contact sheets are copied to docs/evidence/parts-all/criaturas/. Rendered by the game itself (devtools/tools/criaturas.gd, software GL).
Resumable: frames that exist are skipped, a finished video (right duration) is not encoded again.
Facts need build/r3/before.csv and after.csv (godot/creature/tools/proportions_all.gd, switch off / on).
"""
import argparse, csv, json, os, random, shutil, signal, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/criaturas"
FR = OUT / "_frames"
EVID = REPO / "docs/evidence/parts-all/criaturas"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SCRIPT = "res://devtools/tools/criaturas.gd"
FPS = 30
W, H = 1920, 1080
SEG = {"turn": 240, "walk": 120, "head": 180, "pair": 150}   # 8 s, 4 s, 6 s, 5 s
SEG_ES = {"turn": "giro completo", "walk": "caminando", "head": "cabeza (boca cerrada, luego abierta)", "headr": "centro, de cerca", "pair": "cabeza: como está | con cráneo"}
LOOK_ES = {"starter": "inicial", "wolf": "lobo", "cat": "gato", "croc": "cocodrilo", "horse": "caballo", "boar": "jabalí",
           "rodent": "roedor", "bear": "oso", "beak": "pico"}

# n, genome id, slug, name, own mouth part (Spanish), swap look (None: one version) , why, note
ROSTER = [
    ("rondo", "rondo", "Rondo", "romo (bulto de la nariz)", "bear", "herbívoro pesado de cabeza ancha: hocico ancho y romo de oso (el de caballo le queda largo como un oso hormiguero)"),
    ("zanco", "zanco", "Zanco", "pico", "horse", "zancudo de cuello largo y cabeza fina: hocico largo y fino de caballo"),
    ("espinodo", "espinodo", "Espinodo", "fauces", None, ""),
    ("garfio", "garfio", "Garfio", "fauces", None, ""),
    ("acechalunas", "acechalunas", "Acechalunas", "pinzas (jaw_nipper)", "croc", "emboscador nocturno: mandíbulas largas y planas de cocodrilo"),
    ("babosa", "babosa", "Babosa", "ninguna (no tiene boca propia)", "rodent", "pequeña y blanda, de morro corto: cráneo de roedor"),
    ("brujula", "brujula", "Brújula", "romo central (cuerpo radial, sin cabeza)", None, ""),
    ("corona", "corona", "Corona", "romo central (cuerpo radial, sin cabeza)", None, ""),
    ("merodeador", "merodeador", "Merodeador", "fauces", None, ""),
    ("hatchling", "hatchling", "Cría", "pico", "rodent", "cría pequeña de cabeza redonda: cráneo de roedor"),
    ("starters/a_grazer", "inicial-a", "Inicial A (pastor)", "romo", "horse", "pastor con pezuñas: cráneo de caballo"),
    ("starters/b_runner", "inicial-b", "Inicial B (corredor)", "pico", "wolf", "corredor de patas largas: hocico largo y estrecho de lobo"),
    ("starters/c_sprawler", "inicial-c", "Inicial C (reptante)", "romo", "croc", "reptante de patas abiertas y placas: cráneo de cocodrilo"),
    ("starters/d_knuckle", "inicial-d", "Inicial D (nudillos)", "romo", "bear", "de brazos y nudillos, andar de gorila: hocico ancho de oso"),
    ("starters/e_first", "inicial-e", "Inicial E (primer bucle)", "fauces", None, ""),
]
FAUCES_LOOK = {"espinodo": "boar", "garfio": "wolf", "merodeador": "cat", "starters/e_first": "starter"}
RADIAL = {"brujula", "corona"}
HEAD_DIST = {}   # genome id -> head camera distance in metres, where the default (11 x head ring radius) frames badly


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


def entries():
    out = []
    for i, (gid, slug, name, own, swap, why) in enumerate(ROSTER, 1):
        look = FAUCES_LOOK.get(gid)
        vers = [("como está", "", look)] if swap is None else [("como está", "", None), ("con cráneo", swap, swap)]
        out.append(dict(n=i, gid=gid, slug=slug, name=name, own=own, swap=swap, why=why, versions=vers, look=look, radial=gid in RADIAL))
    return out


def vkey(v):
    return "como" if v[1] == "" else "craneo"


# ------------------------------------------------------------------ rendering

def free_display():
    while True:
        n = random.randint(300, 900)
        if not any(os.path.exists(p) for p in (f"/tmp/.X11-unix/X{n}", f"/tmp/.X{n}-lock")):
            return n


def have(d, n):
    return (Path(d) / f"{n - 1:04d}.jpg").exists() and len(list(Path(d).glob("*.jpg"))) >= n


def run_job(job, tag, procs):
    """One Godot run under its own Xvfb, software GL. Only the process group started here is ever signalled."""
    jf = FR / f"{tag}.job.json"
    jf.parent.mkdir(parents=True, exist_ok=True)
    jf.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", "5400", "xvfb-run", "-n", str(free_display()), "-s", "-screen 0 1280x720x24", GODOT,
           "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script", SCRIPT, "--", str(jf)]
    with open(FR / f"{tag}.log", "w") as lf:
        p = subprocess.Popen(cmd, env=env, stdout=lf, stderr=subprocess.STDOUT, start_new_session=True)
        procs.append(p)
        rc = p.wait()
    if rc != 0:
        raise RuntimeError(f"{tag} failed ({rc})")


def jobs_for(e):
    jobs = []
    for v in e["versions"]:
        k = vkey(v)
        base = {"id": e["gid"], "swap": v[1], "new_mouth": True}
        if e["gid"] in HEAD_DIST:
            base["head_dist"] = HEAD_DIST[e["gid"]]
        for seg in ("turn", "walk", "head"):
            d = FR / e["slug"] / k / seg
            jobs.append((f"{e['slug']}-{k}-{seg}", dict(base, out=str(d), segment=seg, frames=SEG[seg], size=[W, H]), d, SEG[seg]))
        d = FR / e["slug"] / k / "stills"
        jobs.append((f"{e['slug']}-{k}-stills", dict(base, out=str(d), segment="stills", frames=1, size=[960, 540]), d, 6))
        if len(e["versions"]) > 1:
            d = FR / e["slug"] / k / "pair"
            jobs.append((f"{e['slug']}-{k}-pair", dict(base, out=str(d), segment="pair", frames=SEG["pair"], size=[W // 2, H]), d, SEG["pair"]))
    return jobs


def stills_done(d):
    return all((Path(d) / f"{n}.jpg").exists() for n in ("front", "side", "three_quarter", "top", "head_closed", "head_open"))


# ------------------------------------------------------------------ video

def font_file():
    out = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip()
    return out or "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"


def pil_font(size):
    return ImageFont.truetype(font_file(), size)


def duration(p):
    try:
        r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(p)], capture_output=True, text=True)
        return float(r.stdout.strip())
    except Exception:
        return 0.0


def encode_segment(frames_dirs, label, out, crf, sub=None):
    """frames_dirs: one dir (single) or two (hstack). label text drawn small, bottom left."""
    cmd = ["ffmpeg", "-v", "error", "-y"]
    for d in frames_dirs:
        cmd += ["-framerate", str(FPS), "-i", f"{d}/%04d.jpg"]
    ff = font_file()
    lf = FR / ("lab-" + Path(out).stem + ".txt")
    lf.write_text(label, encoding="utf-8")
    chain = "".join(f"[{i}:v]" for i in range(len(frames_dirs))) + (f"hstack=inputs={len(frames_dirs)}," if len(frames_dirs) > 1 else "")
    chain += (f"drawtext=fontfile={ff}:textfile={lf}:x=24:y=h-text_h-24:fontsize=34:fontcolor=white:box=1:boxcolor=black@0.5:boxborderw=10")
    if sub:   # side-by-side: the two versions' names over each half
        for i, s in enumerate(sub):
            sf = FR / ("sub-" + Path(out).stem + f"{i}.txt")
            sf.write_text(s, encoding="utf-8")
            chain += f",drawtext=fontfile={ff}:textfile={sf}:x={i * (W // 2)}+({W // 2}-text_w)/2:y=24:fontsize=44:fontcolor=white:box=1:boxcolor=black@0.5:boxborderw=10"
    chain += ",scale=in_range=pc:out_range=tv,format=yuv420p"
    cmd += ["-filter_complex", chain, "-an", "-c:v", "libx264", "-preset", "medium", "-crf", str(crf), "-pix_fmt", "yuv420p", "-r", str(FPS), str(out)]
    subprocess.run(cmd, check=True)


def build_video(e, crf=25):
    out = OUT / f"{e['n']:02d}-{e['slug']}.mp4"
    expect = sum((SEG["turn"] + SEG["walk"] + SEG["head"]) / FPS for _ in e["versions"]) + (SEG["pair"] / FPS if len(e["versions"]) > 1 else 0)
    if out.exists() and abs(duration(out) - expect) < .5:
        return out
    parts = []
    tmp = FR / e["slug"] / "seg"
    tmp.mkdir(parents=True, exist_ok=True)
    head = f"{e['n']}. {e['name']}"
    for v in e["versions"]:
        k = vkey(v)
        tag = f" · {v[0]}" if len(e["versions"]) > 1 else ""
        for seg in ("turn", "walk", "head"):
            if seg == "walk" and e["radial"]:
                lab = f"{head} · caminando (cuerpo radial: no hay paso, solo se desplaza)"
            elif seg == "head" and e["radial"]:
                lab = f"{head} · centro del cuerpo, de cerca (no tiene cabeza ni boca que abra)"
            else:
                lab = f"{head} · {SEG_ES[seg]}{tag}"
            o = tmp / f"{k}-{seg}.mp4"
            encode_segment([FR / e["slug"] / k / seg], lab, o, crf)
            parts.append(o)
    if len(e["versions"]) > 1:
        o = tmp / "pair.mp4"
        encode_segment([FR / e["slug"] / "como" / "pair", FR / e["slug"] / "craneo" / "pair"], f"{head} · {SEG_ES['pair']}", o, crf, sub=["como está", "con cráneo"])
        parts.append(o)
    lst = tmp / "list.txt"
    lst.write_text("".join(f"file '{p}'\n" for p in parts))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", "-movflags", "+faststart", str(out)], check=True)
    if out.stat().st_size > 9.6e6 and crf < 34:
        out.unlink()
        return build_video(e, crf + 3)
    return out


# ------------------------------------------------------------------ sheet and facts

def build_sheet(e):
    names = [("front", "de frente"), ("side", "de lado"), ("three_quarter", "tres cuartos"), ("top", "desde arriba"), ("head_closed", "cabeza, boca cerrada"), ("head_open", "cabeza, boca abierta")]
    if e["radial"]:
        names[4:] = [("head_closed", "centro, de cerca"), ("head_open", "centro, otro lado")]
    cw, ch = 640, 360
    rows = []
    f = pil_font(22)
    big = pil_font(26)
    sheet = Image.new("RGB", (cw * 3, (ch * 2 + 40) * len(e["versions"])), (28, 30, 33))
    y = 0
    for v in e["versions"]:
        d = FR / e["slug"] / vkey(v) / "stills"
        dr = ImageDraw.Draw(sheet)
        dr.text((12, y + 6), f"{e['n']}. {e['name']} · {v[0]}" + (f" (cráneo: {LOOK_ES.get(v[1], v[1])})" if v[1] else ""), font=big, fill=(240, 240, 240))
        y += 40
        for i, (nm, lab) in enumerate(names):
            im = Image.open(d / f"{nm}.jpg").resize((cw, ch))
            sheet.paste(im, ((i % 3) * cw, y + (i // 3) * ch))
            dr = ImageDraw.Draw(sheet)
            dr.rectangle([(i % 3) * cw, y + (i // 3) * ch, (i % 3) * cw + 8 + len(lab) * 12, y + (i // 3) * ch + 30], fill=(0, 0, 0))
            dr.text(((i % 3) * cw + 6, y + (i // 3) * ch + 3), lab, font=f, fill=(255, 255, 255))
        y += ch * 2
    out = OUT / f"{e['n']:02d}-{e['slug']}.jpg"
    sheet.save(out, quality=88)
    EVID.mkdir(parents=True, exist_ok=True)
    shutil.copy(out, EVID / out.name)
    return out


FIT_RANGES = {}


def load_fit_ranges():
    """The ranges the game uses (part_proportions.gd FIT table), read from the file so the facts never drift from the code."""
    import re
    txt = (REPO / "godot/creature/part_proportions.gd").read_text()
    body = txt[txt.index("const FIT := {"):txt.index("## Spiny parts")]
    for m in re.finditer(r'"(\w+)": \{"ref": "(\w)"(.*?)\}\s*,?', body):
        fam, ref, rest = m.groups()
        rng = {}
        for k in ("len", "wid"):
            mm = re.search(k + r'": Vector2\(([\d.]+), ([\d.]+)\)', rest)
            if mm:
                rng[k] = (float(mm.group(1)), float(mm.group(2)))
        FIT_RANGES[fam] = (ref, rng)


def ratios(csvfile, gid_key):
    rows = [r for r in csv.DictReader(open(csvfile)) if r["creature"] == gid_key and r["side"] == "1"]
    return rows


def metric(row, fam):
    ref, rng = FIT_RANGES[fam]
    out = []
    D = float(row["D"]) if row["D"] else 0
    B = float(row["body_d"])
    L = float(row["body_len"])
    refv = {"D": D, "B": B, "L": L}[ref]
    ez, ex, ey = float(row["ez"]), float(row["ex"]), float(row["ey"])
    if "len" in rng:
        out.append(("alto/largo", ez / refv, rng["len"]))
    if "wid" in rng:
        out.append(("ancho", max(ex, ey) / refv, rng["wid"]))
    return out


def facts(e):
    key = e["gid"].replace("starters/", "starter_")
    before = ratios(REPO / "build/r3/before.csv", key)
    after = ratios(REPO / "build/r3/after.csv", key)
    cand = []
    for i, (b, a) in enumerate(zip(before, after)):
        if b["part"].startswith("LEG:"):
            w0, w1 = float(b["w_over_torso"]), float(a["w_over_torso"])
            lo, hi = .12, .30
            exc = max(w0 / hi, lo / w0)
            cand.append((exc, f"grosor de pata / tronco {w0:.2f} → {w1:.2f}"))
            continue
        if b["part"] in FIT_RANGES:
            for (nm, v0, rg), (_, v1, _) in zip(metric(b, b["part"]), metric(a, a["part"])):
                exc = max(v0 / rg[1], rg[0] / v0)
                cand.append((exc, f"{b['part']} {nm} {v0:.2f} → {v1:.2f} (rango {rg[0]}–{rg[1]})"))
    cand.sort(key=lambda x: -x[0])
    seen, top = set(), []
    for exc, txt in cand:
        k = txt.split(" ")[0] + txt.split(" ")[1]
        if txt in seen:
            continue
        seen.add(txt)
        top.append(txt + ("" if exc > 1.0001 else " · ya estaba dentro"))
        if len(top) == 3:
            break
    g = json.loads((REPO / f"godot/game/data/{e['gid']}.json").read_text())
    from collections import Counter
    c = Counter(p["type"] for p in g.get("parts", []))
    blen = float(before[0]["body_len"]) if before else 0
    parts = ", ".join(f"{k}×{n}" if n > 1 else k for k, n in c.items())
    return {"largo": blen, "partes": parts, "top": top}


# ------------------------------------------------------------------ page

CSS = """body{margin:0;background:#17191c;color:#e8e8e6;font:16px/1.45 system-ui,sans-serif}
header{padding:18px 24px 6px}h1{margin:0 0 4px;font-size:26px}p.lead{margin:0 0 10px;color:#aab}
nav{position:sticky;top:0;z-index:10;background:#101214ee;backdrop-filter:blur(4px);padding:10px 24px;border-bottom:1px solid #333;display:flex;flex-wrap:wrap;gap:6px 14px}
nav a{color:#9cc4ff;text-decoration:none;white-space:nowrap}nav a:hover{text-decoration:underline}nav a.off{color:#667}
section{padding:28px 24px 36px;border-bottom:1px solid #2a2d31;max-width:1400px;margin:auto;scroll-margin-top:56px}
h2{margin:0 0 12px;font-size:22px}h2 span{color:#8fb;margin-right:8px}
video{width:100%;max-width:1280px;display:block;background:#000;border-radius:6px}
img.sheet{width:100%;max-width:1280px;margin-top:14px;border-radius:6px;display:block}
.facts{margin:12px 0 0;color:#ccd;max-width:1280px}.facts b{color:#fff}.facts ul{margin:4px 0 0 18px;padding:0}
.note{margin:10px 0 0;color:#e9d7a0;max-width:1280px;font-style:italic}.pending{color:#889}"""


def page(ents, notes):
    nav, secs = [], []
    for e in ents:
        mp4 = OUT / f"{e['n']:02d}-{e['slug']}.mp4"
        jpg = OUT / f"{e['n']:02d}-{e['slug']}.jpg"
        ready = mp4.exists() and jpg.exists()
        nav.append(f'<a href="#c{e["n"]}"' + ('' if ready else ' class="off"') + f'>{e["n"]}: {e["name"]}</a>')
        s = [f'<section id="c{e["n"]}"><h2><span>{e["n"]}</span>{e["name"]}</h2>']
        if not ready:
            s.append('<p class="pending">Aún se está generando.</p></section>')
            secs.append("\n".join(s))
            continue
        poster = f"{e['n']:02d}-{e['slug']}-poster.jpg"
        s.append(f'<video controls loop muted playsinline preload="none" poster="{poster}" data-src="{mp4.name}"></video>')
        s.append(f'<img class="sheet" loading="lazy" src="{jpg.name}" alt="Hoja de contacto de {e["name"]}">')
        f = json.loads((OUT / f"{e['n']:02d}-{e['slug']}.facts.json").read_text())
        if len(e["versions"]) > 1:
            mouth = f"«como está»: {e['own']}. «con cráneo»: cráneo de {LOOK_ES[e['swap']]} ({e['why']}) — es una vista previa, la criatura no lo tiene."
        elif e["radial"]:
            mouth = "Sin cabeza (cuerpo radial): una sola versión, el cráneo nuevo no le llega."
        else:
            mouth = f"boca: cráneo «{LOOK_ES[e['look']]}» (el que lleva en el juego con la boca nueva)"
        s.append(f'<p class="facts"><b>Largo del cuerpo:</b> {f["largo"]:.2f} m · <b>Partes:</b> {f["partes"]}<br><b>Boca:</b> {mouth}<br>'
                 f'<b>Las tres proporciones más fuera de rango, antes → después de la regla de tamaños:</b><ul>' + "".join(f"<li>{t}</li>" for t in f["top"]) + "</ul></p>")
        if notes.get(e["slug"]):
            s.append(f'<p class="note">Mi lectura: {notes[e["slug"]]}</p>')
        s.append("</section>")
        secs.append("\n".join(s))
    js = """<script>
const vs=document.querySelectorAll('video[data-src]');
const io=new IntersectionObserver(es=>{es.forEach(en=>{if(en.isIntersecting){const v=en.target;if(!v.src){v.src=v.dataset.src;v.preload='metadata';}io.unobserve(v);}})},{rootMargin:'600px'});
vs.forEach(v=>io.observe(v));
</script>"""
    html = (f'<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Criaturas, una a una</title>'
            f'<style>{CSS}</style><header><h1>Criaturas, una a una</h1><p class="lead">Cráneos nuevos puestos y regla de tamaños aplicada a todas las partes. Di «3: …» y hablamos de esa criatura. '
            f'Cada vídeo: giro completo, caminando, cabeza (boca cerrada y abierta)' + ' y, donde hay dos versiones, «como está | con cráneo».</p></header>'
            f'<nav>{"".join(nav)}</nav>' + "\n".join(secs) + js + "</html>")
    (OUT / "index.html").write_text(html)


def finish(e, notes):
    build_video(e)
    sheet = build_sheet(e)
    poster = OUT / f"{e['n']:02d}-{e['slug']}-poster.jpg"
    Image.open(FR / e["slug"] / "como" / "turn" / "0000.jpg").resize((1280, 720)).save(poster, quality=85)
    (OUT / f"{e['n']:02d}-{e['slug']}.facts.json").write_text(json.dumps(facts(e), ensure_ascii=False))


def load_notes():
    p = OUT / "notes.json"
    return json.loads(p.read_text()) if p.exists() else {}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "page"])
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--workers", type=int, default=4)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    FR.mkdir(parents=True, exist_ok=True)
    load_fit_ranges()
    ents = entries()
    sel = [e for e in ents if not a.only or e["slug"] in a.only]
    if a.cmd == "page":
        for e in sel:
            if (FR / e["slug"] / "como" / "turn" / "0000.jpg").exists() and all(stills_done(FR / e["slug"] / vkey(v) / "stills") for v in e["versions"]):
                try:
                    finish(e, load_notes())
                except Exception as ex:
                    log("skip", e["slug"], ex)
        page(ents, load_notes())
        return
    procs = []

    def stop(*_):
        for p in procs:
            try:
                os.killpg(p.pid, signal.SIGTERM)   # only groups started here
            except Exception:
                pass
        os._exit(1)
    signal.signal(signal.SIGTERM, stop)
    pool = ThreadPoolExecutor(a.workers)
    futs = {}
    for e in sel:
        for tag, job, d, n in jobs_for(e):
            if (stills_done(d) if job["segment"] == "stills" else have(d, n)):
                continue
            futs.setdefault(e["slug"], []).append(pool.submit(run_job, job, tag, procs))
    for e in sel:
        for f in futs.get(e["slug"], []):
            f.result()
        log("render done", e["slug"])
        finish(e, load_notes())
        page(ents, load_notes())
        log("on the page:", e["n"], e["name"])
    pool.shutdown()


if __name__ == "__main__":
    main()
