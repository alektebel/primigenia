# Audio plan (WIP 2026-11-25: research notes only, the plan is not written yet)
Resume: write this plan and docs/briefs/voice-lab.md from the notes below. Opened 2026-11-25 unless marked; pages were read through a summarising fetcher, so re-check wording before relying on it.

## Code (read)
- godot/audio: autoload Audio, 16 AudioStreamPlayer3D pool (steals slot 0), buses Music/SFX/Ambience, no limiter, Music empty. cry("idle"/"aggro") and spit() have no game caller; hurt/death only through combat_event (CB events 1,2,3,4,7). Steps: 3 grass samples for every surface, id 0 or within 40 m. ui_click only on toasts.
- ffmpeg ebur128: steps about -25 LUFS, peak -1.1 dBFS; hurt/hit/block/click/rustle peak about -35 dBFS (about 34 dB under the steps); spit -38, dodge -37.8; meadow -31.6 LUFS.
- Stage events 1-31 (world.h:201), CB events 1-10 (combat.h:338), action_event signals, locomotion footfall signal, 12 land biomes (climate.h:68), beat 1.2 s +-0.2 s, sing_notes.js one note per pulse, snout_trumpet/cresta/sac_spitter parts.

## AI music terms
- ElevenLabs music-terms (updated 2026-10-09): user keeps output; all plans through Business exclude film, TV, radio, Studio Games. Indie Game = under $500k revenue since release (plus a developer revenue limit, value not seen); 60 days to upgrade. No artist names in prompts. Merlin/Kobalt deals, basic tier on production music (search extract). No stems clause seen.
- Suno terms (revised 2026-08-10, effective 2026-09-03): paid tiers get assignment of Suno's rights, commercial use only of downloaded output within allowance, no copyright promise. Help 9601665: "film, tv, or video games". GEMA v Suno, Munich 2026-07-31 against Suno, first instance (MBW). UMG and Sony still suing; Koda; class actions.
- Udio: downloads disabled after the UMG deal (2025 press); terms page did not load.
- Stable Audio 3 (model card): AudioSparx 806,284 + Freesound 472,618 (CC0/CC BY/Sampling+), filtered. Community License (2024-07-05): under $1M revenue, user owns outputs; "Powered by Stability AI" when distributing the Materials. LICENSE.md of the model: 401, not opened. Vendor page updated 2026-09-09: games listed as a use, no stems statement.
- AIVA: only Pro (33 EUR/month billed yearly) gives the user copyright; MIDI export. ACE-Step 1.5: MIT, training data not stated on README or abstract; under 4 GB VRAM, stem separation.
- US Copyright Office NewsNet 1060 (2025): prompts alone are not authorship; human arrangement can be protected.
- Steam contentsurvey: pre-generated = any content that ships and is consumed by players; live-generated also needs guardrails described; efficiency tools are not the focus. Store display wording: not seen on that page.

## Bioacoustics (search extracts unless noted)
Charlton & Reby 2016, 72 mammals: log10 F0 vs mass -0.50 +-0.09, log10 dF -0.34 +-0.05 (nature.com did not open; check). Fitch 1997. Morton 1977. Arnal 2015 30-150 Hz. Terrade 2025 chaos alarming. Townsend & Manser 2010 meerkats. Riede 2016 closed-mouth. Weishampel 1981 (48 Hz, secondary). Nestlings silent near predators. Marler 1955 not found.

## Engine and accessibility
AudioStreamGenerator: use GDExtension (docs). AudioStreamPlayback._mix: GDExtension only. AudioStreamInteractive beat/bar transitions; AudioStreamSynchronized up to 32. AudioStreamPlayer3D filter default 5 kHz. XAG 105: separate volumes, mono, pause. ASWG-R001 -24 +-2 LKFS home, -1 dBTP (secondary only).
