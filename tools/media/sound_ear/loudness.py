#!/usr/bin/env python3
"""Measures sounds with FFmpeg ebur128 (nothing is played). `level(name)` takes a file, a sound of the game ("hit"), a sound at a pitch ("aggro@0.5") or a voice rendered by voices.gd ("note-0").

Two loudness numbers: `integrated` is the programme loudness of the standard; it does not exist for a sound shorter than its 400 ms block, so a short sound is padded with silence to
one second first. `loud` is the loudest 400 ms (maximum momentary), which is what a short effect is compared by.

    python3 tools/media/sound_ear/loudness.py [names...]     no names: the whole table, in Markdown
"""
import re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOUNDS = ROOT / "godot/audio/sounds"
VOICES = ROOT / "build/sound-ear/voices"


def find(name):
    rate = 1.0
    if "@" in name:
        name, r = name.split("@")
        rate = float(r)
    for p in (Path(name), SOUNDS / (name + ".ogg"), VOICES / (name + ".wav"), SOUNDS / "candidates" / (name + ".ogg")):
        if p.is_file():
            return p, rate
    raise SystemExit("no sound called " + name)


def level(name, start=None, dur=None):
    path, rate = find(name)
    cut = (["-ss", str(start)] if start is not None else []) + (["-t", str(dur)] if dur is not None else [])
    pre = "aresample=48000,asetrate=%d,aresample=48000," % round(48000 * rate) if rate != 1.0 else ""
    info = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *cut, "-i", str(path), "-map", "0:a:0", "-af", pre + "apad=whole_dur=1,ebur128=peak=true:framelog=info", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    m = [float(x) for x in re.findall(r"\bM:\s*(-?[\d.]+|-inf|nan)", info) if x not in ("-inf", "nan")]
    tail = info[info.rindex("Summary:"):]
    integ = float(re.search(r"I:\s*(-?[\d.]+)", tail).group(1))
    peak = re.search(r"Peak:\s*(-?[\d.]+|-inf)", tail).group(1)
    length = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)], capture_output=True, text=True).stdout) / rate
    return {"len": length if dur is None else dur, "integrated": integ, "loud": max(m) if m else -120.0, "peak": float(peak.replace("-inf", "-120"))}


def main():
    names = sys.argv[1:] or [p.stem for p in sorted(SOUNDS.glob("*.ogg"))] + [p.stem for p in sorted(VOICES.glob("*.wav"))]
    print("| Sound | Length s | Integrated LUFS | Loudest 400 ms LUFS | True peak dBTP |\n|---|---|---|---|---|")
    for n in names:
        v = level(n)
        print("| `%s` | %.2f | %.1f | %.1f | %.1f |" % (n, v["len"], v["integrated"], v["loud"], v["peak"]))


if __name__ == "__main__":
    main()
