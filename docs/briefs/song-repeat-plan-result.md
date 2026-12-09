# Result: song-repeat plan (Opus, 2026-12-07)

Plan: `docs/plans/song-repeat.md` (branch `plan/song-repeat`). Planning only; no code; nothing merged. Pillar 1.

- **Design:** call and response. The creature's phrase falls in two lanes (do, mi) and sounds at the line; 2 count-in beats; the same notes fall again for you (guide Full, Ghost or Hidden by a ladder); a 2-beat rest. A song is 2 cells of one bar for tier-1 species, taught A, B, A, B … until trust 60, then the whole song; a clean whole song bonds. Windows 70 / 150 ms with the crowding rule; a latency offset is subtracted before the press is stamped. Keys 1-2, pad LB/RB.
- **Stock:** the cycle, judging, trust, walk-off and scare, voice synth and arena already exist on main; `game/song-world` adds the engage ring and per-species motifs. Missing: the call as falling notes, authored songs with rhythm, 2-note voice, bond gate, latency correction, our own lane look.
- **Rules touched:** A192.3 (starter 3 → 2, if the owner agrees), A192.2 (narrowed), loop-lab §4.3 / LT2 / LT4 (random phrase → authored song; bond on a clean whole song); event 39 extended; snapshot 24.
- **Stages:** SONG2-1 … SONG2-8 (call as falling notes; latency and judging; guide ladder; song shape; bond gate and exits; bodies and sound; our lane look; open world). Start after the bite loop.
- **Owner questions:** 5, each with a recommendation, at the end of the plan.
- **Verified vs inferred:** marked inline ([code], [code: song-world], [src], [mem], [inf], [S]). External sources fetched: osu! wiki (osu!mania judgement), Godot docs (sync with audio). StepMania windows and the bird-song facts are from memory.
