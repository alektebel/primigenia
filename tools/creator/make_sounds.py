#!/usr/bin/env python3
"""The creator's three sounds: a part taken, placed, taken off. Made from nothing but the sums below, no recording and no other game's sound.

The timbre is the reed of the game's own five notes (godot/audio/call_notes.gd: a few falling harmonics), here short and dull, plus a puff of
filtered noise for the skin. Same file every time (fixed seed). Encoding as the edited files of godot/audio/sounds/CREDITS.md.
    python3 tools/creator/make_sounds.py            writes godot/audio/sounds/creator-{take,place,remove}.ogg (needs ffmpeg)
"""
import math, pathlib, random, struct, subprocess, tempfile, wave

RATE = 24000
OUT = pathlib.Path(__file__).resolve().parents[2] / "godot/audio/sounds"

# length s, pitch from -> to Hz, how fast it dies, level of the harmonics 1..4, noise level, noise low-pass 0..1 (1: bright). Starting values: the owner's ear decides.
SOUNDS = {
    "take": (.11, 330.0, 494.0, 26.0, (1.0, .35, .12, .05), .10, .35),      # up a fifth: it comes away
    "place": (.20, 196.0, 131.0, 20.0, (1.0, .45, .10, .0), .45, .12),      # down and soft: it lands on skin
    "remove": (.18, 440.0, 220.0, 17.0, (1.0, .20, .18, .06), .28, .25),    # down an octave with breath: it lets go
}

def samples(spec):
    length, f0, f1, die, harm, noise, soft = spec
    rnd = random.Random(260)
    n = int(length * RATE)
    turn = low = 0.0
    out = []
    for i in range(n):
        t = i / RATE
        turn += f0 * (f1 / f0) ** min(1.0, 2.0 * i / n) / RATE
        reed = sum(a * math.sin(2 * math.pi * turn * (k + 1)) for k, a in enumerate(harm))
        low += soft * (rnd.uniform(-1, 1) - low)
        env = min(1.0, t / .004) * math.exp(-die * t) * min(1.0, (n - i) / (.015 * RATE))
        out.append(env * (reed + noise * low * 4.0 * math.exp(-30.0 * t)))
    top = max(map(abs, out))
    return [v / top * .5 for v in out]          # peak -6 dBFS

for name, spec in SOUNDS.items():
    with tempfile.TemporaryDirectory() as d:
        wav = pathlib.Path(d) / "s.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", round(v * 32767)) for v in samples(spec)))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-ac", "1", "-ar", str(RATE), "-c:a", "libvorbis", "-q:a", "2",
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", OUT / f"creator-{name}.ogg"], check=True)
