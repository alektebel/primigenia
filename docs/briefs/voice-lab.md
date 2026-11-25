# Brief: creature voice lab (V0 of docs/plans/audio.md; A139)

**Launch gate.** Advances MVP-PLAN checklist item 7. There is no tracker test yet: the coordinator adds one ("voices: the owner's picks in the voice lab") and writes its id here before launch. Owner confirms by marking it Passed.

For a Sonnet agent. Worktree `/home/diego/Desarrollo/cpore-wt/voice-lab`, branch `lab/voice`, from `claude/v0.1-restore`. Read AGENTS.md and the plan's §4, §11 and §13 (defaults apply unless the owner answered). Only the files below. No Godot, no C, no installs, no network, no audio files, no samples, no outside libraries. Browser checks: headless Chromium, SwiftShader, muted (`--mute-audio`); never play on the owner's speakers.

## Deliverables
| File | What |
|---|---|
| `web/gaitlab/voice_core.js` | pure synthesis, no DOM, runs in node: `deriveVoice(body, seed)`, `render(voice, call, opts) -> Float32Array` |
| `web/gaitlab/voice.html` | the lab page, WebAudio playback of the rendered buffers |
| `tools/gaitlab/voice_node_check.cjs` | self-check, below |
| `tools/gaitlab/voice_capture.cjs` | screenshots, JPG into `docs/evidence/audio/voice-lab/` |
| `docs/evidence/audio/voice-lab/numbers.json` | measured numbers |

## Synthesis (`voice_core.js`)
24 kHz mono, deterministic from `(body, seed, call)`: own seeded generator, never `Math.random`.
- **Source:** glottal pulse train (smooth open/close, spectral tilt), phase-accumulated with per-cycle jitter and shimmer; plus breath noise; modes: folds, closed-mouth boom (near sine), stridulation (scrape pulses), hiss, click.
- **Filter:** 5 formants (biquad peaks or resonators) at `(2n-1)*350/(4L)`, shifted by mouth type; gape curve moves F1 over the call; optional crest resonator `350/(2*L_crest)` and nasal zero.
- **Nonlinear:** AM roughness 30-150 Hz, subharmonic, bounded chaos share (0-25 %).
- **Envelope and pitch curve** per call; vibrato; individual ornament 0..7.
- **Over 5 t:** harmonics at 60-150 Hz when F0 is under 60 Hz.
- Output: no NaN, DC removed, peak exactly -3 dBFS, 5 ms fades at both ends.
Numbers come from plan §4.1-4.2. Put them in one table at the top with the tag ([S] etc.) and the test that checks it.

## Bodies
Six, as plain objects `{name, mass, neck, mouth, crestLen, sac, wings, temper, age}`:
1. Hatchling, 30 kg, beak, timid
2. Starter B adult, beak + crest
3. Garfio-like hunter, jaws, aggressive
4. Zanco-like stilt herd animal, blunt snout, long neck, timid
5. Insect-like, no lungs, stridulates
6. Giant, 8 t, trumpet snout, territorial
Use existing canon masses if found in the repo, cite file and line; otherwise mark [S]. Names must match the game's data. Starter B, Garfio and Zanco genomes: `godot/game/data/`; read only.
Plus a **free body**: sliders for mass (0.05 kg-10 t, log), neck, mouth, crest, sac, temper, age, seed.

## Calls
greet, alarm (urgency 0-1), pain (damage 0-1), song (4/6/8 pulses), hunt, sentinel calm, sentinel urgent, roar (0.6/0.1/0.6 s clock), idle, death. Song uses the 1.2 s beat, right and wrong versions.

## Page
Dark lab style of `befriend.html`: no boxes nested in boxes, ease-out at most 250 ms, press scale .97, nothing animates from scale 0, keyboard works, works at 390 px wide. Language: English, short labels.
- **Tab 1, Voices:** grid of bodies × calls. Click a cell to play; wave and spectrogram draw below (canvas). Keys 1-6 body, q..p calls, space replays.
- **Three styles per body:** A natural, B alien colour, C stylised. Same body, same numbers, different source tilt, inharmonicity, ornament. Style names hidden behind a "blind" switch.
- **Tab 2, Free body:** sliders, plays on release; line of derived values (F0, L, formant spacing).
- **Tab 3, Scene:** a listener with three creatures at 5, 25, 80 m, left and right (`StereoPanner` + gain + low-pass), buttons: greeting herd, alarm then silence, hunt, sentinel calm to urgent, duet. Silence = voices stop nearest first, as plan §5.2.
- **Tab 4, Theme:** 6 candidate 8-note motifs from seeded rules (pentatonic-like set with one outside note, range within a ninth, no more than 2 repeated notes, ends off the tonic), each as a plain tone and as sung by 3 bodies; plus a 6-second microphone-free way to enter your own: click 8 notes on a grid. **No microphone, no upload.** Do not use any known melody.
- **Tab 5, Picks.**
- Master volume starts at 30 %, limiter (`DynamicsCompressor`) on the output, stop button, "reduced startle" and "roughness" sliders. No sound before a click.

## What the owner picks, and how
Star (★) on a cell, saved in `localStorage['voiceStars']`, wrapped in try/catch. Picks tab shows and copies one line of JSON:
1. style A/B/C for each of the 6 bodies (or "none")
2. calls to redo: a "redo" flag with a short text box
3. motif 1-6, or own 8 notes
4. roughness maximum and sentinel urgent rate (sliders, final values)
5. the blind size test: 10 random bodies, order by size; score shown
6. the meaning test: 12 random calls, choose among 6 meanings; score shown
The owner pastes the line back; the coordinator records it in DESIGN.md. Stop rule: fewer than 3 of 6 bodies kept means one more round with more breath and noise layers, then the plan's fallback.

## Node check (must pass, prints the numbers)
1. Same input gives byte-equal buffers, two runs and two call orders; different seeds differ.
2. Ten bodies from 0.1 kg to 8 t: F0 and formant spacing strictly fall with mass; measured F0 (autocorrelation, voiced calls) within 3 % of derived.
3. First two formants measured from the spectrum envelope within 8 % of the target (neutral mouth).
4. Each call's length inside its range; no NaN; peak -3 ±0.1 dBFS; DC under 1e-3; first and last sample under 1e-3.
5. Roughness: AM energy 30-150 Hz of alarm at urgency 1 at least 6 dB above greet.
6. Cost: at most 20 ms per second of audio per voice on this machine, `nice -n 10`, single run, report the median of 5 and the load average.
7. Insect body has no formant peaks; body 6 has energy at 60-150 Hz.
8. Motifs obey the rules above.
Page check: opens with no console error, every tab reached by keyboard, 390 px and 1280 px screenshots, picks survive reload, blocked storage does not break the page.

## Report
Numbers of the node check, screenshots, what sounds unproven (you cannot hear it: say so), masses that are [S], deviations from this brief. Commit on `lab/voice` ending with the attribution line of your session; do not merge or push. Merge main before review. Publishing the page for the owner's phone is the coordinator's job.
