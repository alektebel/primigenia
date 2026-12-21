#!/usr/bin/env python3
"""Turntable videos for owner review: creature parts, mouth candidates, species (before / after).

The owner judges parts and species from rotating videos and contact sheets, not from Blender.
Everything is drawn by the game's own renderer (Godot, software GL, never the GPU) through
godot/devtools/tools/turntable.gd; this script writes the jobs, runs Godot, encodes MP4 (H.264, yuv420p),
builds a contact sheet per video and the page `index.html`.

  python3 tools/media/turntable_parts.py parts   [--only ojo pata ...]      # old / A / B / C side by side, 8 s
  python3 tools/media/turntable_parts.py mouth [--only fauces-1]             # old, PARTS-1 and the skull-branch looks; closed then open
  python3 tools/media/turntable_parts.py species [--only rondo ...]         # BEFORE (main) | AFTER (this branch), body then head
  python3 tools/media/turntable_parts.py index                              # rebuild index.html from manifest.json
  python3 tools/media/turntable_parts.py all                                # everything, then the page
  make parts-turntables                                                     # same as `all`

Output: build/parts-review/turntables/ (git-ignored; do not commit videos). Contact sheets are copied to
docs/evidence/parts-all/turntables/ (`--evidence`, default on).

To add a part: append it to PARTS (names, one Spanish line) and teach `_part_genome` / `_part_frame` in turntable.gd.
To add a species: append to SPECIES and to SCALE in turntable.gd.
Prerequisites for `species`: a worktree of main at --base (default ../turn-base, created with
`git worktree add --detach <path> claude/v0.1-restore`, then copy godot/bin and godot/.godot from this tree).
Prerequisites for `mouth`: the skull branch worktree (read only) at --skull; its committed files (git show HEAD) are overlaid on a scratch copy
of this project under build/parts-review/_mouth-skull-project, the worktree itself is never touched.
"""
import argparse
import html
import json
import os
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "build/parts-review/turntables"
EVIDENCE = REPO / "docs/evidence/parts-all/turntables"
FRAMES_DIR = OUT / "_frames"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SCRIPT = REPO / "godot/devtools/tools/turntable.gd"
FPS = 30

# id: (Spanish, English, what changed, in Spanish)
PARTS = {
    "ojo": ("ojo", "eye", "Cuenca y párpados modelados, iris con textura. A pupila redonda, B rendija vertical, C barra horizontal. Antes: una bola con iris liso."),
    "pata": ("pata de agarre", "grip claw", "Dedos separados, garras con anillos y almohadillas. A, B y C son tres formas de pie distintas."),
    "cuerno": ("cuerno", "horn", "Cuerno con las puntas hacia fuera (en V visto de frente). A, B y C cambian la curva."),
    "fauces": ("fauces", "mouth", "Rechazada: la boca de la ronda PARTS-1 parece una sonrisa de dibujo; el juego sigue dibujando la de antes. A, B y C son esa boca rechazada (ver el vídeo de bocas)."),
    "pua": ("púa", "spine", "Púa con bandas de color y collar de folículo; muy contrastada, ocupada de lejos."),
    "tail_spike": ("pincho de cola", "tail spike", "Pincho con nudo en la base; el nudo es una bola terracota que no sigue el color del cuerpo."),
    "placa": ("placa", "plate", "Placa dorsal con relieve; ninguna especie del valle la lleva todavía."),
    "cresta": ("cresta", "crest", "Cresta con membrana; la membrana apenas se ve en el recién nacido."),
    "romo": ("romo", "boss", "Ahora es un bulto grande sobre la cabeza; se lee como una nuez o casco liso: falta trabajo de forma."),
    "jaw_nipper": ("pinza mandibular", "jaw nipper", "Pinza nueva: la cúpula de piel domina, los dientes no se ven y la barra oscura parece gafas de sol de frente."),
    "tail_hammer": ("maza de cola", "tail hammer", "Más estrecha que las caderas; superficie pálida y abultada, con un grupo de escamas negras."),
    "leg_sprinter": ("pata corredora", "sprinter leg", "Rediseñada: A avestruz (2 dedos), B berrendo (2 pezuñas), C guepardo (4 dedos). Ninguna especie la lleva."),
}
PART_ORDER = list(PARTS)

SPECIES = {
    "rondo": ("Rondo", "Bulto romo grande, ojo nuevo, cresta y dos pies nuevos."),
    "zanco": ("Zanco", "Sin partes nuevas (pico, ojo de tallo, zanca): izquierda y derecha deben verse igual."),
    "espinodo": ("Espinodo", "Ojo nuevo, cuernos en V, 8 púas rayadas, pies y maza de cola; las fauces siguen siendo las de antes."),
    "garfio": ("Garfio", "Ojo, cresta, cuerno, pincho de cola y pies nuevos; fauces de antes."),
    "acechalunas": ("Acechalunas", "Pinza mandibular nueva (más débil que la boca de antes), ojo, 2 crestas, pincho de cola y pies. Las bolas blancas de abajo son los señuelos que ya existían."),
    "babosa": ("Babosa", "Cresta y pies nuevos; el resto igual. Las bolas blancas son los señuelos que ya existían."),
    "brujula": ("Brújula", "Romo (por debajo, no se ve desde arriba) y púas repetidas en cada pliegue."),
    "corona": ("Corona", "Romo por debajo y una púa por pliegue."),
    "hatchling": ("Recién nacido (inicial)", "Ojo y pies nuevos; pico de antes."),
    "merodeador": ("Merodeador (jugador)", "Ojo (sigue tapado por la joroba), cuerno, 3 púas y pies nuevos; fauces de antes."),
}
SPECIES_ORDER = ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "hatchling", "merodeador"]


# ------------------------------------------------------------------ helpers

def font(size, bold=True):
    for name in ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf",):
        for root in ("/usr/share/fonts/TTF", "/usr/share/fonts/dejavu", "/usr/share/fonts/truetype/dejavu"):
            p = Path(root) / name
            if p.exists():
                return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def font_file():
    out = subprocess.run(["fc-match", "DejaVu Sans:bold", "-f", "%{file}"], capture_output=True, text=True).stdout.strip()
    return out or "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


def free_display():
    """Own X display number per run: `xvfb-run -a` races when several runs start together and one run then kills the other's server."""
    import random
    while True:
        n = random.randint(300, 900)
        if not any(os.path.exists(p) for p in (f"/tmp/.X11-unix/X{n}", f"/tmp/.X{n}-lock")):
            return n


def run_godot(project, job, tag, timeout=3600):
    """One Godot run (software GL, silent, niced). Kills only the process group it started."""
    jobfile = FRAMES_DIR / f"{tag}.job.json"
    jobfile.parent.mkdir(parents=True, exist_ok=True)
    jobfile.write_text(json.dumps(job))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "10", "timeout", str(timeout), "xvfb-run", "-n", str(free_display()), "-s", "-screen 0 1280x720x24",
           GODOT, "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(project / "godot"),
           "--script", str(SCRIPT), "--", str(jobfile)]
    logf = open(FRAMES_DIR / f"{tag}.log", "w")
    p = subprocess.Popen(cmd, env=env, stdout=logf, stderr=subprocess.STDOUT, start_new_session=True)
    return p


def wait_all(procs):
    try:
        for tag, p in procs:
            rc = p.wait()
            if rc != 0:
                raise SystemExit(f"godot job {tag} failed ({rc}); see {FRAMES_DIR / (tag + '.log')}")
    except BaseException:
        for _, p in procs:
            try:
                os.killpg(p.pid, signal.SIGTERM)  # only the groups we started
            except ProcessLookupError:
                pass
        raise


def have_frames(d, n):
    return (Path(d) / f"{n - 1:04d}.jpg").exists()


def render(project, jobs, frames, frame_file=None):
    """jobs: list of (tag, outdir, panels, size). Skips finished ones, runs them one after the other."""
    for tag, outdir, panels, size in jobs:
        if all(have_frames(f"{outdir}/p{i}", frames) for i in range(len(panels))):
            log("frames exist", tag)
            continue
        log("render", tag, f"{len(panels)} panels x {frames} frames")
        job = {"out": str(outdir), "frames": frames, "size": list(size), "panels": panels}
        if frame_file:
            job["frame_file"] = str(frame_file)
        wait_all([(tag, run_godot(project, job, tag))])


def draw_text_file(text):
    f = FRAMES_DIR / f"txt{abs(hash(text))}.txt"
    f.write_text(text, encoding="utf-8")
    return f


def scaled_labels(labels, dirs):
    """Add "(escala x0.5)" to a label when Godot had to zoom that panel out to keep a big old part in frame."""
    out = []
    for lab, d in zip(labels, dirs):
        info = Path(d) / "info.json"
        sc = json.loads(info.read_text()).get("scale", 1.0) if info.exists() else 1.0
        out.append(lab if sc > 0.87 else f"{lab}  (escala x{sc:.1f})")
    return out


def encode(inputs, labels, title, out_mp4, fps, width_each, height):
    """inputs: frame dirs (hstack). labels: one per input. title: top bar."""
    cmd = ["ffmpeg", "-v", "error", "-y"]
    for d in inputs:
        cmd += ["-framerate", str(fps), "-i", f"{d}/%04d.jpg"]
    ff = font_file()
    n = len(inputs)
    chain = "".join(f"[{i}:v]" for i in range(n)) + f"hstack=inputs={n}"
    fs_title = max(22, height // 22)
    fs_lab = max(24, height // 18)
    t = draw_text_file(title)
    chain += (f",drawtext=fontfile={ff}:textfile={t}:x=16:y=12:fontsize={fs_title}:fontcolor=white"
              f":box=1:boxcolor=black@0.55:boxborderw=8")
    for i, lab in enumerate(labels):
        lf = draw_text_file(lab)
        chain += (f",drawtext=fontfile={ff}:textfile={lf}:x={i * width_each}+(({width_each}-text_w)/2):y={height}-text_h-14"
                  f":fontsize={fs_lab}:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=8")
    chain += ",scale=in_range=pc:out_range=tv,format=yuv420p"   # JPEG frames are full range: tag it as plain yuv420p
    cmd += ["-filter_complex", chain, "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "24",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out_mp4)]
    subprocess.run(cmd, check=True)


def concat(parts, out_mp4):
    lst = FRAMES_DIR / (Path(out_mp4).stem + ".concat.txt")
    lst.write_text("".join(f"file '{p}'\n" for p in parts))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy",
                    "-movflags", "+faststart", str(out_mp4)], check=True)


def sheet(rows, out_jpg, cell, columns=8):
    """rows: list of (label, framedir, nframes). 8 evenly spaced frames per row."""
    cw, ch = cell
    img = Image.new("RGB", (cw * columns, ch * len(rows)), (20, 22, 26))
    d = ImageDraw.Draw(img)
    f = font(max(14, ch // 11))
    for r, (label, fdir, n) in enumerate(rows):
        for c in range(columns):
            idx = int(c * n / columns)
            im = Image.open(Path(fdir) / f"{idx:04d}.jpg").convert("RGB").resize((cw, ch), Image.LANCZOS)
            img.paste(im, (c * cw, r * ch))
        w = d.textlength(label, font=f)
        d.rectangle([0, r * ch, w + 14, r * ch + int(ch / 8) + 8], fill=(0, 0, 0))
        d.text((6, r * ch + 3), label, font=f, fill=(255, 255, 255))
    img.save(out_jpg, quality=88)
    return out_jpg


def mb(p):
    return Path(p).stat().st_size / 1e6


def manifest_update(section, key, entry):
    import fcntl
    mf = OUT / "manifest.json"
    with open(OUT / ".manifest.lock", "w") as lock:   # parts, mouth and species may run in parallel processes
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = json.loads(mf.read_text()) if mf.exists() else {}
        data.setdefault(section, {})[key] = entry
        mf.write_text(json.dumps(data, indent=1, ensure_ascii=False))


def finish(section, key, title, note, mp4, sheet_jpg, evidence):
    if mb(mp4) > 8:
        log("WARNING", mp4, f"{mb(mp4):.1f} MB over the 8 MB limit")
    if evidence:
        EVIDENCE.mkdir(parents=True, exist_ok=True)
        shutil.copy(sheet_jpg, EVIDENCE / Path(sheet_jpg).name)
    manifest_update(section, key, {"title": title, "note": note, "video": str(Path(mp4).relative_to(OUT)),
                                   "sheet": str(Path(sheet_jpg).relative_to(OUT)), "mb": round(mb(mp4), 2)})
    log("done", section, key, f"{mb(mp4):.2f} MB")


def cleanup(path, keep):
    if not keep:
        shutil.rmtree(path, ignore_errors=True)


# ------------------------------------------------------------------ parts

PART_ZOOM = {"tail_spike": .55, "tail_hammer": .6}   # window multiplier where the bounds are much bigger than the visible part


def part_panels(part, level_new=3):
    new_mouth = part == "fauces"   # the proof tools show the rejected PARTS-1 mouth; the game still draws the old one
    z = PART_ZOOM.get(part, 1.0)
    old = {"kind": "part", "part": part, "variant": 0, "level": 0, "zoom": z}
    return [old] + [{"kind": "part", "part": part, "variant": v, "level": level_new, "new_mouth": new_mouth, "zoom": z} for v in range(3)]


def do_parts(args):
    size = (480, 540)
    for part in args.only or PART_ORDER:
        es, en, note = PARTS[part]
        frames = args.fps * 8 if not args.frames else args.frames
        fdir = FRAMES_DIR / f"part-{part}"
        render(REPO, [(f"part-{part}", fdir, part_panels(part), size)], frames)
        mp4 = OUT / "parts" / f"{part}.mp4"
        mp4.parent.mkdir(parents=True, exist_ok=True)
        title = f"{es} / {en}   (parte sobre el cuerpo inicial)"
        encode([f"{fdir}/p{i}" for i in range(4)], scaled_labels(["antes", "A", "B", "C"], [f"{fdir}/p{i}" for i in range(4)]), title, mp4, args.fps, size[0], size[1])
        sh = sheet([(l, f"{fdir}/p{i}", frames) for i, l in enumerate(["antes", "A", "B", "C"])],
                   OUT / "parts" / f"{part}.jpg", (240, 270))
        finish("parts", part, f"{es} / {en}", note, mp4, sh, args.evidence)
        cleanup(fdir, args.keep_frames)


# ------------------------------------------------------------------ mouth

def prepare_mouth_project(skull):
    """Scratch copy of this project with the committed tree of the skull branch laid over it (git archive HEAD).
    The worktree itself is only read, and only its committed state is used."""
    proj = REPO / "build/parts-review/_mouth-skull-project"
    stamp = proj / ".prepared"
    head = subprocess.run(["git", "-C", str(skull), "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
    if stamp.exists() and stamp.read_text() == head:
        return proj
    log("preparing scratch project for the skull mouths", head[:8])
    shutil.rmtree(proj, ignore_errors=True)
    shutil.copytree(REPO / "godot", proj / "godot", symlinks=True)   # keeps bin/ and .godot of this tree
    tar = subprocess.Popen(["git", "-C", str(skull), "archive", "HEAD", "godot"], stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", str(proj)], stdin=tar.stdout, check=True)
    tar.wait()
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    subprocess.run(["nice", "-n", "10", "timeout", "900", GODOT, "--headless", "--audio-driver", "Dummy", "--path",
                    str(proj / "godot"), "--import"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    stamp.write_text(head)
    return proj


# The skull branch builds eight named looks from real skulls, welded into the head (docs/briefs/mouth-archetypes-result.md).
LOOK_ES = {"starter": "inicial", "wolf": "lobo", "cat": "gato", "croc": "cocodrilo", "horse": "caballo", "boar": "jabalí",
           "rodent": "roedor", "bear": "oso"}
MOUTH_SETS = {
    "bocas-1": ("Bocas nuevas 1: antes, inicial, lobo, gato y cocodrilo", ["starter", "wolf", "cat", "croc"]),
    "bocas-2": ("Bocas nuevas 2: antes, caballo, jabalí, roedor y oso", ["horse", "boar", "rodent", "bear"]),
}
BODY_ES = ["cuerpo inicial", "cuerpo grueso", "cuerpo delgado y largo"]
MOUTH_NOTE = ("Rama art/parts-mouth-skull (commit {head}, solo lectura): ocho looks hechos con cráneos reales y soldados a la cabeza. "
              "El juego todavía dibuja la boca de antes. ")


def mouth_panel(look, jaw, body=0, span=.8):
    if look is None:
        return {"kind": "part", "part": "fauces", "variant": 0, "level": 0, "jaw": jaw, "body": body, "slab": False, "span": span}
    return {"kind": "part", "part": "fauces", "variant": 0, "level": 3, "new_mouth": True, "look": look, "jaw": jaw, "body": body,
            "slab": False, "span": span}


def do_mouth(args):
    frames = args.fps * 8 if not args.frames else args.frames
    skull = Path(args.skull)
    proj = prepare_mouth_project(skull)
    head = subprocess.run(["git", "-C", str(skull), "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    note0 = MOUTH_NOTE.format(head=head)
    for key, (title, looks) in MOUTH_SETS.items():
        if args.only and key not in args.only:
            continue
        names = ["antes"] + [LOOK_ES[l] for l in looks]
        n = len(names)
        size = (1920 // n, 540)
        segs = []
        cam = FRAMES_DIR / f"{key}-camera.json"
        cam.unlink(missing_ok=True)
        for pose, jaw in (("abierta", .6), ("cerrada", 0.0)):   # open first: it decides the shared camera
            fdir = FRAMES_DIR / f"{key}-{pose}"
            panels = [mouth_panel(None, jaw)] + [mouth_panel(l, jaw) for l in looks]
            render(proj, [(f"{key}-{pose}", fdir, panels, size)], frames, frame_file=cam)
            dirs = [fdir / f"p{i}" for i in range(n)]
            mp4 = OUT / "mouth" / f"_seg-{key}-{pose}.mp4"
            mp4.parent.mkdir(parents=True, exist_ok=True)
            encode([str(d) for d in dirs], scaled_labels(names, dirs), f"boca / mouth: mandíbula {pose}", mp4, args.fps, size[0], size[1])
            segs.append((pose, dirs, mp4))
        segs.sort(key=lambda x: x[0] != "cerrada")
        final = OUT / "mouth" / f"{key}.mp4"
        concat([x[2] for x in segs], final)
        rows = [(f"{nm} · {pose}", d, frames) for pose, dirs, _ in segs for nm, d in zip(names, dirs)]
        sh = sheet(rows, OUT / "mouth" / f"{key}.jpg", (240, 270))
        finish("mouth", key, title, note0 + "Cabeza y cuello en cuadro; primero la mandíbula cerrada, luego abierta.", final, sh, args.evidence)
        for x in segs:
            x[2].unlink()
            cleanup(FRAMES_DIR / f"{key}-{x[0]}", args.keep_frames)
    if not args.only or "boca-inicial" in args.only:
        do_starter_mouth(args, proj, note0)


def do_starter_mouth(args, proj, note0):
    """The recommended first mouth, big: old on the left, new on the right, on the starter, a thick and a thin body."""
    frames = args.fps * 6 if not args.frames else args.frames
    size = (960, 540)
    segs, rows = [], []
    for body in range(3):
        cam = FRAMES_DIR / f"boca-inicial-{body}-camera.json"
        cam.unlink(missing_ok=True)
        for pose, jaw in (("abierta", .6), ("cerrada", 0.0)):
            fdir = FRAMES_DIR / f"boca-inicial-{body}-{pose}"
            panels = [mouth_panel(None, jaw, body, .55 * (1.3 if body == 1 else 1.0)), mouth_panel("starter", jaw, body, .55 * (1.3 if body == 1 else 1.0))]
            render(proj, [(f"boca-inicial-{body}-{pose}", fdir, panels, size)], frames, frame_file=cam)
            dirs = [fdir / "p0", fdir / "p1"]
            mp4 = OUT / "mouth" / f"_seg-boca-inicial-{body}-{pose}.mp4"
            encode([str(d) for d in dirs], ["antes", "inicial (nueva)"], f"boca inicial · {BODY_ES[body]} · mandíbula {pose}",
                   mp4, args.fps, size[0], size[1])
            segs.append((body, pose, dirs, mp4))
    order = sorted(segs, key=lambda x: (x[0], x[1] != "cerrada"))
    final = OUT / "mouth" / "boca-inicial.mp4"
    concat([x[3] for x in order], final)
    for body, pose, dirs, _ in order:
        rows.append((f"antes · {BODY_ES[body]} · {pose}", dirs[0], frames))
        rows.append((f"inicial · {BODY_ES[body]} · {pose}", dirs[1], frames))
    sh = sheet(rows, OUT / "mouth" / "boca-inicial.jpg", (320, 180))
    finish("mouth", "boca-inicial", "Boca recomendada: inicial, antes y después en tres cuerpos",
           note0 + "Antes a la izquierda, nueva a la derecha; cuerpo inicial, grueso y delgado; cada uno cerrada y luego abierta.", final, sh, args.evidence)
    for x in segs:
        x[3].unlink()
        cleanup(FRAMES_DIR / f"boca-inicial-{x[0]}-{x[1]}", args.keep_frames)


# ------------------------------------------------------------------ species

def do_species(args):
    base = Path(args.base)
    if not (base / "godot/project.godot").exists():
        raise SystemExit(f"base worktree missing: {base} (git worktree add --detach {base} claude/v0.1-restore; copy godot/bin and godot/.godot)")
    size = (960, 540)
    frames = args.fps * 10 if not args.frames else args.frames
    for sid in args.only or SPECIES_ORDER:
        name, note = SPECIES[sid]
        framing = FRAMES_DIR / f"framing-{sid}.json"
        segs = []
        radial = sid in ("brujula", "corona")   # no head: the second pass looks down on the centre disc
        for view, label in (("body", "cuerpo entero"), ("head", "centro (sin cabeza)" if radial else "cabeza")):
            fdir = FRAMES_DIR / f"species-{sid}-{view}"
            panel = [{"kind": "species", "id": sid, "view": view, "framing": str(framing)}]
            # AFTER first: it decides the framing, BEFORE reuses it, so both sides have the same camera.
            render(REPO, [(f"species-{sid}-{view}-after", fdir / "after", panel, size)], frames)
            render(base, [(f"species-{sid}-{view}-before", fdir / "before", panel, size)], frames)
            mp4 = OUT / "species" / f"_seg-{sid}-{view}.mp4"
            mp4.parent.mkdir(parents=True, exist_ok=True)
            encode([str(fdir / "before/p0"), str(fdir / "after/p0")], ["ANTES (main)", "DESPUÉS (art/parts-all)"],
                   f"{name}: {label}", mp4, args.fps, size[0], size[1])
            segs.append((view, label, fdir, mp4))
        final = OUT / "species" / f"{sid}.mp4"
        concat([s[3] for s in segs], final)
        rows = []
        for view, label, fdir, _ in segs:
            rows.append((f"antes · {label}", fdir / "before/p0", frames))
            rows.append((f"después · {label}", fdir / "after/p0", frames))
        sh = sheet(rows, OUT / "species" / f"{sid}.jpg", (320, 180))
        finish("species", sid, name, note, final, sh, args.evidence)
        for s in segs:
            s[3].unlink()
            cleanup(s[2], args.keep_frames)


# ------------------------------------------------------------------ species heads with the new mouth

# id in res://game/data, Spanish name, the look the species gets (creature_bio.gd / mouth_looks.gd BY_NAME)
MOUTH_SPECIES = [("starters/e_first", "inicial", "starter", "Inicial (Starter E)"), ("espinodo", "espinodo", "boar", "Espinodo"),
                 ("garfio", "garfio", "wolf", "Garfio"), ("merodeador", "merodeador", "cat", "Merodeador")]


def do_mouthsp(args):
    size = (960, 540)
    frames = args.fps * 4 if not args.frames else args.frames
    for sid, key, look, name in MOUTH_SPECIES:
        if args.only and key not in args.only:
            continue
        framing = FRAMES_DIR / f"framing-mouthsp-{key}.json"
        framing.unlink(missing_ok=True)
        fdir = FRAMES_DIR / f"mouthsp-{key}"
        panels = [{"kind": "species", "id": sid, "view": "head", "framing": str(framing), "new_mouth": False},
                  {"kind": "species", "id": sid, "view": "head", "framing": str(framing), "new_mouth": True}]
        render(REPO, [(f"mouthsp-{key}", fdir, panels, size)], frames)
        mp4 = OUT / "mouthsp" / f"{key}.mp4"
        mp4.parent.mkdir(parents=True, exist_ok=True)
        encode([str(fdir / "p0"), str(fdir / "p1")], ["antes: boca de antes", f"despues: boca nueva ({look})"], f"{name}: cabeza", mp4, args.fps, size[0], size[1])
        sh = sheet([("antes", fdir / "p0", frames), (f"despues ({look})", fdir / "p1", frames)], OUT / "mouthsp" / f"{key}.jpg", (240, 135))
        finish("mouthsp", key, name, f"Cabeza con el interruptor Exemplars.NEW_MOUTH activado; mirada de boca: {look}. Mismo encuadre antes y despues.", mp4, sh, args.evidence)
        cleanup(fdir, args.keep_frames)


# ------------------------------------------------------------------ page

def do_index(_args=None):
    mf = json.loads((OUT / "manifest.json").read_text()) if (OUT / "manifest.json").exists() else {}
    css = ("body{background:#14161a;color:#e6e6e6;font:16px/1.45 system-ui,sans-serif;margin:0 auto;max-width:1960px;padding:20px}"
           "h1{font-size:24px}h2{font-size:20px;border-bottom:1px solid #3a3f47;padding-bottom:6px;margin-top:40px}"
           "h3{font-size:17px;margin:22px 0 6px}video{width:100%;background:#000;display:block}"
           "p{margin:6px 0}.how{background:#1d2026;padding:10px 16px;border-radius:6px}a{color:#8fb8ff}.n{color:#b9bec7}")
    out = ["<!DOCTYPE html><html lang=\"es\"><head><meta charset=\"utf-8\"><title>Primigenia: giratorias de partes y especies</title>",
           f"<style>{css}</style></head><body>", "<h1>Primigenia: partes y especies girando</h1>",
           "<div class=\"how\"><p>1. Cada vídeo da una vuelta completa en bucle; clic para pausar y usa la barra para ir a un fotograma.</p>",
           "<p>2. Partes: antes / A / B / C sobre el cuerpo inicial, misma luz y cámara. Bocas: cerrada y luego abierta. Especies: antes (main) a la izquierda, después a la derecha, cuerpo entero y luego cabeza.</p>",
           "<p>3. Debajo de cada vídeo hay una hoja de 8 fotogramas por fila (enlace «hoja») para verlo de un vistazo.</p></div>"]
    sections = [("mouthsp", "Especies con la boca nueva", [m[1] for m in MOUTH_SPECIES]), ("mouth", "Mouth · Bocas nuevas", ["boca-inicial"] + list(MOUTH_SETS)), ("parts", "Parts · Partes", PART_ORDER), ("species", "Species · Especies", SPECIES_ORDER)]
    count = 0
    for sec, heading, order in sections:
        out.append(f"<h2>{heading}</h2>")
        for key in order:
            e = mf.get(sec, {}).get(key)
            if not e:
                continue
            count += 1
            if (OUT / e["video"]).exists():
                e["mb"] = round(mb(OUT / e["video"]), 2)   # the file may have been re-encoded since the manifest was written
            out.append(f"<h3>{html.escape(e['title'])}</h3>")
            out.append(f"<video controls loop muted autoplay playsinline preload=\"metadata\" src=\"{e['video']}\"></video>")
            out.append(f"<p class=\"n\">{html.escape(e['note'])} <a href=\"{e['sheet']}\">hoja</a> · {e['mb']} MB</p>")
    prop = sorted((OUT / "proporciones").glob("*.jpg")) if (OUT / "proporciones").exists() else []
    if prop:
        out.append("<h2>Proporciones</h2>")
        out.append("<p class=\"n\">Partes de la cabeza dimensionadas desde la propia cabeza (creature/part_proportions.gd). Cada fila: boca de antes antes, boca nueva antes, boca de antes despues, boca nueva despues (mandibula abierta).</p>")
        for f in prop:
            out.append(f"<h3>{html.escape(f.stem)}</h3><img style=\"width:100%\" src=\"proporciones/{f.name}\">")
    out.append("</body></html>")
    (OUT / "index.html").write_text("\n".join(out), encoding="utf-8")
    log("index.html", count, "videos")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=["parts", "mouth", "species", "mouthsp", "index", "all"])
    ap.add_argument("--only", nargs="*", help="part or species ids")
    ap.add_argument("--fps", type=int, default=FPS)
    ap.add_argument("--frames", type=int, default=0, help="override frames per turn (quick tests)")
    ap.add_argument("--base", default=str(REPO.parent / "turn-base"), help="worktree of main for the BEFORE renders")
    ap.add_argument("--skull", default=str(REPO.parent / "parts-mouth-skull"), help="worktree of art/parts-mouth-skull (read only)")
    ap.add_argument("--keep-frames", action="store_true")
    ap.add_argument("--no-evidence", dest="evidence", action="store_false", help="do not copy contact sheets to docs/evidence")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    FRAMES_DIR.mkdir(parents=True, exist_ok=True)
    if args.what in ("parts", "all"):
        do_parts(args)
    if args.what in ("mouth", "all"):
        do_mouth(args)
    if args.what in ("species", "all"):
        do_species(args)
    if args.what in ("mouthsp", "all"):
        do_mouthsp(args)
    do_index()


if __name__ == "__main__":
    sys.exit(main())
