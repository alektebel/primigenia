#!/usr/bin/env python3
"""Builds the owner's listening page from one recording (record.gd): a clip per moment of the alpha, and today's sound with two others for the bite, the herd's song and the giant's
call (booth.gd plays those). Output: build/parts-review/sonido/ (never committed).

    python3 tools/media/sound_ear/build_page.py <run> <tail run> [moments|candidates|page|heard] ...     (the same name twice when one recording has everything)

`heard` prints what sounds in each clip, from the log: that list is how a moment gets its "silent today" mark.
"""
import html, json, os, subprocess, sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
WORK = ROOT / "build/sound-ear"
OUT = ROOT / "build/parts-review/sonido"
CAND = ROOT / "godot/audio/sounds/candidates"
FPS = 30


class Run:
    def __init__(self, name):
        self.avi, self.log = WORK / (name + ".avi"), WORK / (name + ".jsonl")
        self.rows = [json.loads(l) for l in open(self.log)]
        self.marks = {}
        for r in self.rows:
            if r["k"] == "mark":
                self.marks.setdefault(r["name"].split()[0], r["f"])

    def plays(self, f0, f1):
        return [r for r in self.rows if r["k"] == "play" and f0 <= r["f"] < f1 and r["ok"]]


def moments():
    from clips import MOMENTS
    return MOMENTS


def encode(video, audio, f0, f1, out, a_start):
    n = (f1 - f0) / FPS
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", "%.4f" % (f0 / FPS), "-t", "%.4f" % n, "-i", video, "-ss", "%.4f" % a_start, "-t", "%.4f" % n, "-i", audio,
                    "-map", "0:v:0", "-map", "1:a:0", "-vf", "scale=960:-2,fps=15", "-c:v", "libx264", "-preset", "medium", "-crf", "24", "-pix_fmt", "yuv420p",
                    "-af", "afade=t=in:d=0.04,afade=t=out:st=%.3f:d=0.08" % (n - 0.08), "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", "%.3f" % (n * 0.5), "-i", out, "-frames:v", "1", "-q:v", "4", out.with_suffix(".jpg")], check=True)


def cut_moments(whole, tail):
    for m in moments():
        run = tail if m["tail"] else whole
        f0 = m["at"](run)
        encode(run.avi, run.avi, f0, f0 + round(m["s"] * FPS), OUT / (m["id"] + ".mp4"), f0 / FPS)
        print("clip", m["id"], f0, m["s"], flush=True)


def booth(run, name, job):
    """One replay through the game's mixer; returns the movie and the second its first frame is at."""
    path, avi = WORK / (name + ".json"), WORK / (name + ".avi")
    path.write_text(json.dumps(job))
    r = subprocess.run(["bash", "-c", '. "%s/env.sh"; movie_godot 900 "%s" 64x64 --script "%s/booth.gd" -- job="%s"' % (HERE, avi, HERE, path)], capture_output=True, text=True)
    start = [l for l in r.stdout.splitlines() if l.startswith("booth start")]
    if not start:
        raise SystemExit("booth %s failed:\n%s\n%s" % (name, r.stdout[-1500:], r.stderr[-1500:]))
    return avi, int(start[0].split()[-1]) / FPS


def candidates(run, only=()):
    from clips import ROWS
    for row in ROWS:
        if only and row["id"] not in only:
            continue
        f0 = row["at"](run)
        f1 = f0 + round(row["s"] * FPS)
        for letter in "ABC":
            v = row["versions"][letter]
            swap = {n: {"file": str(CAND / (f + ".ogg")), "gain_db": v.get("gain_db", 0.0)} for n, f in v.get("swap", {}).items()}
            extra = [dict(e, f=f0 + e["after"]) for e in v.get("extra", [])]
            job = {"log": str(run.log), "f0": f0, "f1": f1, "swap": swap, "only": row.get("only", []), "own": row.get("own", []), "extra": extra}
            avi, a0 = booth(run, "booth-%s-%s" % (row["id"], letter), job)
            encode(run.avi, avi, f0, f1, OUT / ("%s-%s.mp4" % (row["id"], letter.lower())), a0)
            print("clip", row["id"], letter, f0, row["s"], flush=True)


MUTE = ('<svg viewBox="0 0 24 24" role="img" aria-label="muda hoy"><path d="M4 9v6h4l5 4V5L8 9z" fill="currentColor"/>'
        '<path d="M16 9l5 6M21 9l-5 6" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>')


def page():
    from clips import ROWS
    def fig(src, name, mark="", cls=""):
        return ('<figure%s><video src="%s.mp4" poster="%s.jpg" controls playsinline preload="none"></video><figcaption>%s%s</figcaption></figure>'
                % (' class="%s"' % cls if cls else "", src, src, html.escape(name), mark))
    body = ['<section class="g">%s</section>' % "".join(fig(m["id"], m["name"], MUTE if m["silent"] else "") for m in moments())]
    for r in ROWS:
        body.append('<h2>%s</h2><section class="g three">%s</section>' % (html.escape(r["name"]), "".join(fig("%s-%s" % (r["id"], l.lower()), l, cls="big") for l in "ABC")))
    (OUT / "index.html").write_text("""<!doctype html>
<html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><link rel="icon" href="data:,">
<title>Sonido de la alfa</title>
<style>
body{margin:0 auto;max-width:1500px;padding:24px;background:#05080B;color:#F4EDE0;font:16px/1.4 system-ui,sans-serif}
h2{font-size:20px;margin:44px 0 12px;color:#E09A5F}
.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%%,330px),1fr));gap:20px 16px}
.three{grid-template-columns:repeat(auto-fit,minmax(min(100%%,300px),1fr))}
figure{margin:0}video{width:100%%;aspect-ratio:16/9;display:block;border:1px solid #223;background:#000}
figcaption{display:flex;align-items:center;gap:8px;padding-top:6px}.big figcaption{font-size:24px;font-weight:600}
svg{width:20px;height:20px;color:#E0533D;flex:none}
</style>
%s
<script>
const v=[...document.querySelectorAll('video')];
v.forEach(x=>x.addEventListener('play',()=>v.forEach(y=>y!==x&&y.pause())));
</script>
</html>
""" % "\n".join(body))
    total = sum(p.stat().st_size for p in OUT.iterdir())
    print("page %s, %d files, %.1f MB" % (OUT / "index.html", len(list(OUT.iterdir())), total / 1e6))


def heard(whole, tail):
    for m in moments():
        run = tail if m["tail"] else whole
        f0 = m["at"](run)
        c = Counter(p["name"].replace("step-0", "step").replace("step-1", "step").replace("step-2", "step") for p in run.plays(f0, f0 + round(m["s"] * FPS)))
        print("%-12s %-34s f %5d %4.1f s  %s %s" % (m["id"], m["name"], f0, m["s"], "SILENT " if m["silent"] else "       ", dict(c)))


def main():
    run, tail = Run(sys.argv[1]), Run(sys.argv[2])
    OUT.mkdir(parents=True, exist_ok=True)
    what = sys.argv[3:] or ["moments", "candidates", "page"]
    if "heard" in what: heard(run, tail)
    if "moments" in what: cut_moments(run, tail)
    if "candidates" in what: candidates(run, [w for w in what if w in ("mordisco", "canto", "gigante")])
    if "page" in what: page()


if __name__ == "__main__":
    main()
