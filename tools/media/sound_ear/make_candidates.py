#!/usr/bin/env python3
"""Makes the sound candidates for the owner's ear (docs/briefs/sound-ear.md): B and C of the bite, the herd's song and the giant's call.

Everything is synthesised here, from sines and filtered noise with a fixed seed; no file is downloaded and no recording is used. The result is
godot/audio/sounds/candidates/*.ogg (CC0 like the rest). That folder has a .gdignore: the game neither imports nor ships it.
Notes and giant calls are brought to the loudness of today's sound in the same role (loudness.py measures it), so the owner compares character, not volume. The bite is not:
today's is far too quiet to compare with (BITE_LUFS).

    python3 tools/media/sound_ear/make_candidates.py [name ...]
"""
import array, math, random, subprocess, sys, tempfile, wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOUNDS = ROOT / "godot/audio/sounds"
OUT = SOUNDS / "candidates"
SR = 32000
TAU = 2 * math.pi
DO = 341.0                       # today's tonic: song_voice.tonic_hz(10 kg)
RATIO = [1.0, 1.25, 1.5, 2.0]    # the four notes of call_notes.gd: do mi sol do'


def silence(s):
    return [0.0] * int(s * SR)


def env(t, atk, dur, rel):
    if t < 0 or t > dur:
        return 0.0
    a = 0.5 - 0.5 * math.cos(math.pi * min(1.0, t / atk))
    r = 0.5 - 0.5 * math.cos(math.pi * min(1.0, (dur - t) / rel))
    return a * r


class Res:
    """Two-pole band-pass, centre and width can move."""
    def __init__(self):
        self.y1 = self.y2 = 0.0

    def step(self, x, f, bw):
        r = math.exp(-math.pi * bw / SR)
        y = (1 - r * r) * x + 2 * r * math.cos(TAU * f / SR) * self.y1 - r * r * self.y2
        self.y2, self.y1 = self.y1, y
        return y


def add(dst, src, at, gain=1.0):
    k = int(at * SR)
    if len(dst) < k + len(src):
        dst.extend([0.0] * (k + len(src) - len(dst)))
    for i, v in enumerate(src):
        dst[k + i] += v * gain


# --- the bite ---------------------------------------------------------------------------------------------------------

def crack(rng, f, dur, bright):
    """One dry snap: a tick of noise ringing three bony modes."""
    out = silence(dur)
    modes = [(f, 1.0, 90), (f * 1.83, 0.7, 160), (f * 3.1, 0.45 * bright, 300)]
    rs = [Res() for _ in modes]
    for i in range(len(out)):
        t = i / SR
        x = rng.uniform(-1, 1) * math.exp(-t / 0.0016)
        out[i] = sum(g * r.step(x, m, bw) * 6 for r, (m, g, bw) in zip(rs, modes)) + 0.35 * bright * x
    return out


def bite_b():
    """Teeth and bone: two jaws clack shut and something cracks between them. Dry, short, bright."""
    rng = random.Random(1)
    out = silence(0.26)
    add(out, crack(rng, 950, 0.09, 1.0), 0.0, 1.0)
    add(out, crack(rng, 620, 0.10, 0.7), 0.012, 0.8)
    for k in range(9):           # the crunch: small cracks that thin out
        at = 0.035 + 0.016 * k + rng.uniform(0, 0.008)
        add(out, crack(rng, rng.uniform(700, 2100), 0.05, 0.8), at, 0.6 * 0.82 ** k)
    return out[:int(0.26 * SR)]


def bite_c():
    """Meat and weight: a deep thump of the jaw and a wet tear that closes. Dark, round, longer."""
    rng = random.Random(2)
    n = int(0.42 * SR)
    out = [0.0] * n
    a, b, low, ph, held = Res(), Res(), 0.0, 0.0, 0.0
    for i in range(n):
        t = i / SR
        ph += (62 + 120 * math.exp(-t / 0.03)) / SR
        thump = math.sin(TAU * ph) * math.exp(-t / 0.075) * min(1, t / 0.002)
        if i % 5 == 0:           # coarse noise: wet, not hissing
            held = rng.uniform(-1, 1)
        low += 0.25 * (held - low)
        tear = env(t - 0.02, 0.03, 0.30, 0.22) * (0.55 + 0.45 * math.sin(TAU * (38 - 50 * t) * t))
        wet = a.step(low, 1150 - 2100 * min(t, 0.36), 260) + 0.6 * b.step(low, 420 + 300 * math.exp(-t / 0.05), 160)
        out[i] = 0.9 * math.tanh(1.6 * thump) + 3.2 * wet * tear
    return out


# --- the herd's song --------------------------------------------------------------------------------------------------

def note_b(ratio, wrong=False):
    """A hollow whistle, high and breathy, that scoops up into the note: birds and bone flutes."""
    rng = random.Random(3)
    dur = 0.30 if not wrong else 0.36
    f0 = DO * 2 * ratio
    out = silence(dur)
    r, ph = Res(), 0.0
    for i in range(len(out)):
        t = i / SR
        f = f0 * (1 - 0.16 * math.exp(-t / 0.022)) * (1 + 0.006 * math.sin(TAU * 6.5 * t))
        if wrong:                # it cracks and falls off the note
            f = f0 * (0.94 - 0.55 * max(0, t - 0.08)) * (1 + 0.05 * math.sin(TAU * 31 * t))
        ph += f / SR
        breath = r.step(rng.uniform(-1, 1), f, 180)
        tone = math.sin(TAU * ph) + 0.10 * math.sin(2 * TAU * ph) + 0.05 * math.sin(3 * TAU * ph)
        out[i] = env(t, 0.03, dur, 0.09) * (tone + (0.7 if not wrong else 3.0) * breath * (0.5 + math.exp(-t / 0.04)))
    return out


def note_c(ratio, wrong=False):
    """A lowing: four big throats an octave down, not quite together, opening from 'm' to 'o'."""
    rng = random.Random(4)
    dur = 0.40 if not wrong else 0.46
    f0 = DO * 0.5 * ratio
    out = silence(dur + 0.05)
    for v in range(4):
        cents = [-14, -4, 6, 15][v] if not wrong else [-120, -20, 75, 160][v]
        late, ph, wob = 0.012 * v, 0.0, rng.uniform(0, TAU)
        r1, r2 = Res(), Res()
        for i in range(int(late * SR), len(out)):
            t = i / SR - late
            if t > dur:
                break
            f = f0 * 2 ** (cents / 1200) * (1 - 0.07 * math.exp(-t / 0.05) - (0.10 * t / dur if not wrong else 0.35 * t / dur)
                                            * (t / dur) ** 2) * (1 + 0.007 * math.sin(TAU * 5 * t + wob))
            ph += f / SR
            x = TAU * ph
            src = sum(math.sin(k * x) / k for k in range(1, 9))
            op = min(1.0, t / 0.12)
            y = 0.45 * math.sin(x) + 1.5 * r1.step(src, 300 + 260 * op, 110) + 0.7 * r2.step(src, 800 + 250 * op, 160)
            out[i] += 0.25 * env(t, 0.045, dur, 0.14) * y
    return out


# --- the giant's call -------------------------------------------------------------------------------------------------

def huge_voice(pitch, dur, atk, rel, rng, voices=3, opening=0.45):
    """A body of ten metres: a low tone with a soft edge, a slow vowel from closed to open and back, and a chest that rumbles under it. `pitch(t)` in Hz."""
    n = int(dur * SR)
    out = [0.0] * n
    for v in range(voices):
        ph = rng.random()
        drift, wob = 1 + (v - (voices - 1) / 2) * 0.0035, rng.uniform(0, TAU)
        r1, r2, r3 = Res(), Res(), Res()
        for i in range(n):
            t = i / SR
            f = pitch(t) * drift * (1 + 0.004 * math.sin(TAU * 0.9 * t + wob))
            ph += f / SR
            x = TAU * ph
            src = 0.0
            for k in range(1, 13):
                src += math.sin(k * x) / k ** 1.15
            u = t / dur
            op = math.sin(math.pi * min(1.0, u / (2 * opening) if u < opening else 0.5 + (u - opening) / (2 * (1 - opening))))
            y = 0.9 * math.sin(x) + 0.35 * math.sin(2 * x) + 1.3 * r1.step(src, 210 + 210 * op, 70) + 1.0 * r2.step(src, 520 + 330 * op, 110) + 0.25 * r3.step(src, 1500, 300)
            out[i] += y * env(t, atk, dur, rel) / voices
    low, breath = 0.0, Res()
    for i in range(n):               # air through a throat the size of a door
        t = i / SR
        low += 0.02 * (rng.uniform(-1, 1) - low)
        out[i] += env(t, atk * 1.3, dur, rel) * (0.9 * low + 0.10 * breath.step(rng.uniform(-1, 1), 480, 300))
    return out


def giant_b():
    """One long call, like a whale or a far horn: it rises, holds and sinks."""
    def pitch(t):
        return 74 + 37 * (0.5 - 0.5 * math.cos(math.pi * min(1.0, t / 1.5))) - 30 * max(0.0, (t - 3.0) / 2.2) ** 1.4
    return huge_voice(pitch, 5.0, 0.7, 1.7, random.Random(5))


def giant_c():
    """The herd's own three notes (do mi sol), two octaves down and slow: the giant knows the song."""
    out, rng = [], random.Random(6)
    for k, (at, dur) in enumerate([(0.0, 1.5), (1.25, 1.5), (2.5, 2.9)]):
        f = DO / 4 * RATIO[k]
        add(out, huge_voice(lambda t, f=f: f * (1 - 0.07 * math.exp(-t / 0.12)), dur, 0.22, 0.6 if k < 2 else 1.5, rng, opening=0.35), at)
    return out


BITE_LUFS = -24.0                # loudest 400 ms. Today's punch is -49.5: under the birds, nobody can hear it. This puts a bite about 8 LU over them (STARTING VALUE)
NOTE_LUFS = -14.0                # today's notes are at -10.3; these have less room before they clip, so booth.gd plays them 3.7 dB louder and the three are level
VALLEY = "aecho=0.9:0.75:310|670|1130:0.30|0.20|0.12,lowpass=f=2600"      # the walls of the valley answer; the far air takes the highs
WHAT = {
    "bite-b": (bite_b, BITE_LUFS, "", 0), "bite-c": (bite_c, BITE_LUFS, "", 0),
    "giant-b": (giant_b, "aggro@0.5", VALLEY, 1.6), "giant-c": (giant_c, "aggro@0.5", VALLEY, 1.6),
}
for i, ratio in enumerate(RATIO):
    WHAT["note-b-%d" % i] = (lambda r=ratio: note_b(r), NOTE_LUFS, "", 0)
    WHAT["note-c-%d" % i] = (lambda r=ratio: note_c(r), NOTE_LUFS, "", 0)
WHAT["note-b-wrong"] = (lambda: note_b(1.0, True), NOTE_LUFS, "", 0)
WHAT["note-c-wrong"] = (lambda: note_c(1.0, True), NOTE_LUFS, "", 0)


def write_wav(path, x):
    peak = max(1e-9, max(abs(v) for v in x))
    a = array.array("h", (int(max(-1, min(1, v / peak * 0.7)) * 32767) for v in x))
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(a.tobytes())


def main():
    sys.path.insert(0, str(Path(__file__).parent))
    from loudness import level
    refs = {}
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()
    for name in sys.argv[1:] or WHAT:
        make, ref, fx, pad = WHAT[name]
        if ref not in refs:
            refs[ref] = ref if isinstance(ref, float) else level(ref)["loud"]
        with tempfile.TemporaryDirectory() as tmp:
            raw = Path(tmp) / "raw.wav"
            write_wav(raw, make() + silence(pad))
            cooked = Path(tmp) / "fx.wav"
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-af", fx or "anull", cooked], check=True)
            m = level(str(cooked))
            gain = refs[ref] - m["loud"]
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", cooked, "-af", "volume=%.2fdB,alimiter=limit=0.84:level=false:attack=1:release=30" % gain, "-ac", "1", "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "5",
                            "-map_metadata", "-1", OUT / (name + ".ogg")], check=True)
        got = level(str(OUT / (name + ".ogg")))
        print("%-13s %5.2f s  %6.1f LUFS  peak %5.1f dBTP  (wanted %s: %.1f)" % (name, got["len"], got["loud"], got["peak"], ref, refs[ref]), flush=True)


if __name__ == "__main__":
    main()
