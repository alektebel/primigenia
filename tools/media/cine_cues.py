#!/usr/bin/env python3
"""Mixes what a cinematic plays (docs/briefs/cinematics.md) into one WAV from the game's own sound files, offline, with ffmpeg: no audio device.
Usage: cine_cues.py <log of cine_test.gd> <out dir>. The test prints one line per cinematic: HEARD <id> <seconds> [[time, sound, volume, pitch], ...], footfalls included, so
the sound is where the picture has it. No distance or room is simulated. Prints the peak and the mean of each."""
import json, pathlib, re, subprocess, sys

SOUNDS = pathlib.Path(__file__).resolve().parents[2] / "godot/audio/sounds"

def main(log, out):
    out = pathlib.Path(out)
    for line in open(log, errors="replace"):
        m = re.match(r"HEARD (\w+) ([\d.]+) (.*)", line)
        if not m or not json.loads(m[3]):
            continue
        name, length, cues = m[1], float(m[2]), json.loads(m[3])
        cmd, flt = ["ffmpeg", "-v", "error", "-y"], []
        for i, (t, snd, gain, pitch) in enumerate(cues):
            cmd += ["-i", str(SOUNDS / f"{snd}.ogg")]
            ms = int(t * 1000)
            flt.append(f"[{i}:a]aresample=44100,asetrate={int(44100 * pitch)},aresample=44100,volume={gain},adelay={ms}|{ms}[a{i}]")
        flt.append("".join(f"[a{i}]" for i in range(len(cues))) + f"amix=inputs={len(cues)}:normalize=0,alimiter=limit=0.8:level=false,apad,atrim=0:{length}[m]")
        wav = out / f"{name}.wav"
        subprocess.run(cmd + ["-filter_complex", ";".join(flt), "-map", "[m]", "-ac", "2", str(wav)], check=True)
        r = subprocess.run(["ffmpeg", "-i", str(wav), "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
        print(wav, re.findall(r"(?:max|mean)_volume: [-\d.]+ dB", r))

main(sys.argv[1], sys.argv[2])
