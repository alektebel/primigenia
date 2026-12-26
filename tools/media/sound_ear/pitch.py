#!/usr/bin/env python3
"""Checks that the candidate notes sing the pitches the game asks for: the strongest pitch of each file by autocorrelation, against do mi sol do' (341 Hz tonic), and how much of the
sound is that pitch (1 = pure). B sings an octave up, C an octave down."""
import array, math, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SR = 32000
bad = 0
for kind, octave in (("a", 1.0), ("b", 2.0), ("c", 0.5)):
    for k, ratio in enumerate((1.0, 1.25, 1.5, 2.0)):
        path = ROOT / ("build/sound-ear/voices/note-%d.wav" % k if kind == "a" else "godot/audio/sounds/candidates/note-%s-%d.ogg" % (kind, k))
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"], capture_output=True).stdout
        a = array.array("h", raw)[int(.08 * SR):int(.20 * SR)]
        want = 341.4 * octave * ratio
        best, at = -1.0, 0
        for lag in range(int(SR / want * 0.75), int(SR / want * 1.4) + 1):
            x, y = a[:-lag], a[lag:]
            c = sum(p * q for p, q in zip(x, y)) / math.sqrt(max(1, sum(p * p for p in x) * sum(q * q for q in y)))
            if c > best:
                best, at = c, lag
        cents = 1200 * math.log2(SR / at / want)
        step = 1200 * math.log2((at + 1) / at) / 2          # what one sample of lag is worth
        ok = abs(cents) <= 50 + step and best > 0.6
        bad += not ok
        print("%s %d wants %6.1f Hz, has %6.1f (%+4.0f cents, +-%.0f), pitched %.2f %s" % (kind, k, want, SR / at, cents, step, best, "ok" if ok else "BAD"))
raise SystemExit(bad)
