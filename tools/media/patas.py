#!/usr/bin/env python3
"""Legs and feet review page (owner 2026-12-21): the Corredor's zanca leg before | after, the three feet A/B/C, Zanco, Reptante's toe edges.

  python3 tools/media/patas.py run [--only corredor variantes zanco reptante] [--workers 2]   # render + encode, resumable
  python3 tools/media/patas.py page                                                            # rebuild index.html from what exists

Output: build/parts-review/patas/index.html (+ videos, git-ignored, never commit videos); contact sheets copied to docs/evidence/parts-all/patas/.
Rendered by the game itself (devtools/tools/patas.gd, software GL under xvfb, silent). Frames that exist are skipped.
"""
import argparse, json, os, random, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/patas"
FR = OUT / "_frames"
EVID = REPO / "docs/evidence/parts-all/patas"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SCRIPT = "res://devtools/tools/patas.gd"
FPS = 30
SZ = [720, 450]
N = {"turn": 90, "walk": 120, "run": 120, "feet_side": 90, "feet_front": 90}
# (key, segment, froude, label)
SEGS = {"turn": ("turn", .22), "walk": ("walk", .22), "run": ("walk", .8), "feet_side": ("feet_side", .22), "feet_front": ("feet_front", .22)}
FORM_ES = {0: "A · avestruz / emú", 1: "B · zarpa de guepardo", 2: "C · pezuña de berrendo"}


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


def free_display():
    while True:
        n = random.randint(300, 900)
        if not any(os.path.exists(p) for p in (f"/tmp/.X11-unix/X{n}", f"/tmp/.X{n}-lock")):
            return n


def run_job(job, tag, procs):
    jf = FR / f"{tag}.job.json"
    jf.parent.mkdir(parents=True, exist_ok=True)
    jf.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", "3000", "xvfb-run", "-n", str(free_display()), "-s", "-screen 0 1280x720x24", GODOT,
           "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script", SCRIPT, "--", str(jf)]
    with open(FR / f"{tag}.log", "w") as lf:
        p = subprocess.Popen(cmd, env=env, stdout=lf, stderr=subprocess.STDOUT, start_new_session=True)
        procs.append(p)
        rc = p.wait()
    bad = "SCRIPT ERROR" in (FR / f"{tag}.log").read_text(errors="ignore")
    if rc != 0 or bad:
        raise RuntimeError(f"{tag} failed (rc {rc}, script error {bad}): see {FR / (tag + '.log')}")


def have(d, n):
    return (Path(d) / f"{n - 1:04d}.jpg").exists()


# the versions: (key, label, extra job keys)
OLD = ("antes", "antes", {"legacy": True})
NEW = ("despues", "después", {})
VARS = [(f"f{i}", FORM_ES[i], {"form": i}) for i in range(3)]

CASES = {
    "corredor": ("starters/b_runner", "Corredor (Inicial B)", [OLD, NEW], ["turn", "walk", "run", "feet_side", "feet_front", "stills"]),
    "variantes": ("starters/b_runner", "Corredor con cada pie", VARS, ["walk", "feet_side", "feet_front", "stills"]),
    "zanco": ("zanco", "Zanco", [OLD, NEW], ["turn", "walk", "stills"]),
    "reptante": ("starters/c_sprawler", "Reptante (Inicial C)", [("antes", "antes", {"pata_old": True}), NEW], ["feet_side", "feet_front", "stills"]),
    "rondo": ("rondo", "Rondo (otra criatura con pata)", [("antes", "antes", {"pata_old": True}), NEW], ["stills"]),
}


def jobs(case):
    gid, name, versions, segs = CASES[case]
    out = []
    for key, label, extra in versions:
        for s in segs:
            d = FR / case / key / s
            if s == "stills":
                out.append((f"{case}-{key}-stills", dict(id=gid, out=str(d), segment="stills", frames=1, size=[960, 640], **extra), d, "stills"))
            else:
                seg, fr = SEGS[s]
                out.append((f"{case}-{key}-{s}", dict(id=gid, out=str(d), segment=seg, frames=N[s], size=SZ, froude=fr, **extra), d, N[s]))
    return out


def cmd_run(args):
    procs = []
    todo = []
    for case in args.only or CASES:
        if case not in CASES:
            continue
        for tag, job, d, n in jobs(case):
            done = (Path(d) / "anat_34.jpg").exists() if n == "stills" else have(d, n)
            if not done:
                todo.append((tag, job))
    log(len(todo), "jobs")
    def go(t):
        log("start", t[0])
        run_job(t[1], t[0], procs)
        log("done", t[0])
    try:
        with ThreadPoolExecutor(args.workers) as ex:
            list(ex.map(go, todo))
    finally:
        for p in procs:
            if p.poll() is None:
                os.killpg(p.pid, 15)
    cmd_encode(args)


def font_file():
    out = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip()
    return out or "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"


def encode(dirs, labels, out, fps, crf=26):
    if out.exists():
        return
    ff = font_file()
    cmd = ["ffmpeg", "-v", "error", "-y"]
    for d in dirs:
        cmd += ["-framerate", str(fps), "-i", f"{d}/%04d.jpg"]
    parts = []
    for i, lab in enumerate(labels):
        lf = FR / f"lab-{out.stem}-{i}.txt"
        lf.write_text(lab, encoding="utf-8")
        parts.append(f"[{i}:v]drawtext=fontfile={ff}:textfile={lf}:x=(w-text_w)/2:y=16:fontsize=26:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=8[v{i}]")
    ins = "".join(f"[v{i}]" for i in range(len(dirs)))
    tail = (f"{ins}hstack=inputs={len(dirs)}," if len(dirs) > 1 else f"{ins}") + "scale=in_range=pc:out_range=tv,format=yuv420p"
    cmd += ["-filter_complex", ";".join(parts) + ";" + tail, "-an", "-c:v", "libx264", "-preset", "medium", "-crf", str(crf), "-pix_fmt", "yuv420p", str(out)]
    subprocess.run(cmd, check=True)


# videos on the page: (file stem, title, case, segment, versions' dirs from that case, fps, note)
def videos():
    v = []
    for case, rows in (("corredor", [("turn", "Giro completo", 30), ("walk", "Caminando, de lado", 30), ("walk", "Caminando, de lado, a mitad de velocidad", 15),
                                     ("run", "Corriendo, de lado", 30), ("run", "Corriendo, de lado, a mitad de velocidad", 15),
                                     ("feet_side", "Los pies plantándose, de lado (mitad de velocidad)", 15), ("feet_front", "Los pies plantándose, de frente (mitad de velocidad)", 15)]),
                       ("variantes", [("walk", "Caminando, de lado", 30), ("feet_side", "Pies de lado (mitad de velocidad)", 15), ("feet_front", "Pies de frente (mitad de velocidad)", 15)]),
                       ("zanco", [("turn", "Giro completo", 30), ("walk", "Caminando, de lado", 30)]),
                       ("reptante", [("feet_side", "Los pies caminando, de lado (mitad de velocidad)", 15), ("feet_front", "Los pies caminando, de frente (mitad de velocidad)", 15)])):
        vers = CASES[case][2]
        for seg, title, fps in rows:
            stem = f"{case}-{seg}-{fps}"
            v.append(dict(stem=stem, case=case, seg=seg, title=title, fps=fps, versions=vers))
    return v


def cmd_encode(args):
    OUT.mkdir(parents=True, exist_ok=True)
    for v in videos():
        dirs = [FR / v["case"] / k / v["seg"] for k, _, _ in v["versions"]]
        if not all(have(d, N[v["seg"]]) for d in dirs):
            continue
        out = OUT / f"{v['stem']}.mp4"
        poster = OUT / f"{v['stem']}.jpg"
        try:
            encode(dirs, [lab for _, lab, _ in v["versions"]], out, v["fps"])
            if not poster.exists():
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(out), "-vf", "select=eq(n\\,%d)" % (N[v["seg"]] // 3), "-frames:v", "1", "-q:v", "4", str(poster)], check=True)
        except Exception as ex:
            log("encode failed", v["stem"], ex)


def sheet(case, name, keys, labels, out):
    """One image per still: the versions side by side, with a caption bar."""
    ims = []
    for k in keys:
        d = FR / case / k[0] / "stills"
        p = d / f"{name}.jpg"
        if not p.exists():
            return None
        ims.append(Image.open(p).convert("RGB"))
    w, h = ims[0].size
    s = Image.new("RGB", (w * len(ims), h))
    for i, im in enumerate(ims):
        s.paste(im, (i * w, 0))
    s.save(out, quality=84)
    return out


STILLS = [("side", "de lado"), ("front", "de frente"), ("low34", "tres cuartos, a ras de suelo"), ("foot_side", "el pie de lado"), ("foot_front", "el pie de frente"),
          ("foot_top", "el pie desde arriba"), ("under", "la planta del pie"), ("game", "a la distancia del juego"),
          ("anat_side", "la pata sola, de lado"), ("anat_front", "la pata sola, de frente"), ("anat_34", "la pata sola, tres cuartos")]


def cmd_page(args):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "stills").mkdir(exist_ok=True)
    EVID.mkdir(parents=True, exist_ok=True)
    notes = json.loads((REPO / "tools/media/patas_notes.json").read_text()) if (REPO / "tools/media/patas_notes.json").exists() else {}
    html = ["""<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Patas y pies: Corredor, Zanco, Reptante</title>
<style>body{font:16px/1.5 system-ui,sans-serif;background:#16181d;color:#e8e8e8;margin:0 auto;max-width:1480px;padding:16px}
h1{font-size:26px}h2{font-size:21px;margin-top:40px;border-top:1px solid #333;padding-top:16px}h3{font-size:17px;margin:22px 0 6px}
video,img{width:100%;border-radius:6px;background:#000;display:block}.note{color:#bbb;margin:4px 0 14px}.honest{color:#f0d68a}
table{border-collapse:collapse;margin:10px 0}td,th{border:1px solid #444;padding:4px 10px;text-align:right}th{background:#262a33}td:first-child,th:first-child{text-align:left}
.fail{color:#ff8a80;font-weight:bold}.ok{color:#9be29b}nav a{color:#9cc2ff;margin-right:14px}</style><body>
<h1>Patas y pies</h1><p class="note">Todo se ve en el propio juego (render por software, sin sonido). Los vídeos se cargan al llegar a ellos; usa los controles para pausar o ir cuadro a cuadro. Cada vídeo muestra «antes | después».</p>
<nav><a href="#corredor">1 Corredor</a><a href="#variantes">2 Los tres pies</a><a href="#zanco">3 Zanco</a><a href="#reglas">4 Reglas</a><a href="#reptante">5 Reptante</a><a href="#rondo">5b Rondo</a></nav>"""]
    n = [0]

    def vid(v):
        mp4 = OUT / f"{v['stem']}.mp4"
        if not mp4.exists():
            return f"<p class='note'>(vídeo pendiente: {v['title']})</p>"
        n[0] += 1
        return (f"<h3>{n[0]}. {v['title']}</h3><video data-src='{v['stem']}.mp4' poster='{v['stem']}.jpg' controls loop muted playsinline preload='none'></video>")

    def section(sid, title, case, text):
        html.append(f"<h2 id='{sid}'>{title}</h2>")
        html.append(text)
        for v in videos():
            if v["case"] == case:
                html.append(vid(v))
        keys = CASES[case][2]
        html.append("<h3>Imágenes fijas</h3>")
        for name, es in STILLS:
            out = OUT / "stills" / f"{case}-{name}.jpg"
            if sheet(case, name, keys, [k[1] for k in keys], out):
                shutil.copy(out, EVID / f"{case}-{name}.jpg")
                n[0] += 1
                html.append(f"<h3>{n[0]}. {es} · {' | '.join(k[1] for k in keys)}</h3><img loading='lazy' src='stills/{case}-{name}.jpg'>")

    section("corredor", "1. Corredor (Inicial B): antes | después", "corredor", notes.get("corredor", ""))
    section("variantes", "2. Los tres pies en el Corredor: A | B | C", "variantes", notes.get("variantes", ""))
    section("zanco", "3. Zanco: antes | después", "zanco", notes.get("zanco", ""))
    html.append("<h2 id='reglas'>4. Reglas de patas</h2>" + notes.get("reglas", "<p class='note'>(pendiente)</p>"))
    section("reptante", "5. Reptante: bordes de los dedos", "reptante", notes.get("reptante", ""))
    section("rondo", "5b. Otra criatura con la misma pata: Rondo", "rondo", notes.get("rondo", ""))
    html.append("""<script>const io=new IntersectionObserver(es=>es.forEach(e=>{const v=e.target;if(e.isIntersecting){if(!v.src)v.src=v.dataset.src;v.play().catch(()=>{})}else v.pause()}),{rootMargin:'200px'});document.querySelectorAll('video').forEach(v=>io.observe(v));</script></body></html>""")
    (OUT / "index.html").write_text("\n".join(html), encoding="utf-8")
    log("page", OUT / "index.html")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "encode", "page"])
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--workers", type=int, default=2)
    a = ap.parse_args()
    {"run": cmd_run, "encode": cmd_encode, "page": cmd_page}[a.cmd](a)
