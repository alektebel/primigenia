#!/usr/bin/env python3
"""How the three looped sounds join end to start: the level just before and after the seam against the level of the whole, the jump between the last and the first sample against the
usual step between neighbours, and for a very short loop how often it repeats. Nothing is played."""
import array, math, subprocess
from pathlib import Path

SOUNDS = Path(__file__).resolve().parents[3] / "godot/audio/sounds"
SR = 48000


def db(x):
    return 20 * math.log10(max(x, 1e-6) / 32768)


def rms(a):
    return math.sqrt(sum(v * v for v in a) / max(1, len(a)))


for name in ("meadow", "wind", "grass-rustle"):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SOUNDS / (name + ".ogg"), "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"], capture_output=True).stdout
    a = array.array("h", raw)
    k = min(SR // 5, len(a) // 4)
    steps = sorted(abs(a[i + 1] - a[i]) for i in range(0, len(a) - 1, 7))
    ends, whole = (db(rms(a[-k:])), db(rms(a[:k]))), db(rms(a))
    print("%-13s %6.2f s | whole %6.1f dB | last %d ms %6.1f, first %6.1f | jump at the seam %d (99%% of steps are under %d) | %.1f joins a minute" %
          (name, len(a) / SR, whole, 1000 * k // SR, *ends, abs(a[0] - a[-1]), steps[int(len(steps) * .99)], 60 * SR / len(a)))
