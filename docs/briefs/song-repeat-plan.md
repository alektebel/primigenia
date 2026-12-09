# Brief: design the singing as a repeat-the-song game, starting with two notes (planning only)

Owner, 2026-12-07 (A219): "we will focus first on core loop of fighting only with bites, animation and everything, then only singing, with 2 notes (the beginning). design the singing as a synthesia song to play (creature plays a song, you repeat it with skill)".
Earlier the same day: the attack and befriend mechanics "are being hard to get right"; the method is one beat at a time, rules in grey-box first, look second, 2-3 variants picked live, locked in the register (A215.8).

Deliverable: `docs/plans/song-repeat.md` and `docs/briefs/song-repeat-plan-result.md`, committed to branch `plan/song-repeat` (worktree `/home/diego/Desarrollo/cpore-wt/song-repeat`). No project code. Name the pillar from `docs/VISION.md`.

## Part 1: take stock (facts, short)
What exists for singing and befriending, merged or not, and what the owner has already decided:
- code: `core/src/stage_song.c`, `core/src/stage_social.c`, the song UI in `godot/`, the SONG arena (`godot/devtools/arena/`, the 9 SONG beats in `arena_checks.gd`);
- the unmerged branch `game/song-world` (open-world song duel: note highway, hit flashes, combo, Perfect/Good/Miss, sing/listen/dance/show-off/mirror; read its result note and diff stat with `git show` / `git diff --stat claude/v0.1-restore...game/song-world`; do not check it out);
- plans `docs/plans/befriend-port.md`, `social-organs.md`, `audio.md`, `action-anims.md`;
- rules in force: `docs/decisions/holds/social.md` and `holds/audio.md`; for each rule the new design would change, name it (`python3 tools/decisions/check.py impact <id>`).
Say plainly how far today's song duel already is from "the creature plays a song, you repeat it": what can be reused, what contradicts it.

## Part 2: the design
The core, as the owner put it: the creature plays a song; you repeat it with skill. Design it fully for **two notes** and show how it grows later without redesign.
Decide and justify (give a recommendation each time, plus the alternative you rejected):
1. **The turn structure.** Call and response: the creature's phrase plays (heard and shown as falling notes in two lanes), then the player's turn. In the player's turn, do the notes fall again as a guide (pure timing skill), or is the guide hidden or faded (memory + timing)? Recommend a ladder (guided first, guide fades with trust or with the creature's difficulty) or one fixed answer.
2. **What a song is in data.** Phrase length in beats, tempo, the two pitches (which organ or voice gives them: check social-organs and A210, A214.5), rests, how a species' song differs from another's, how songs are generated or authored, determinism (the C core owns the rule: where the song and the judging live, events, snapshot; next free event id 40, snapshot 24: confirm in `docs/STATUS.md`).
3. **Skill and judging.** Timing windows in ms for Perfect / Good / Miss (cite rhythm-game practice or mark as starting values with the test that checks them), what a wrong note is, what holding a note means if anything, input latency and audio latency (how Godot's audio delay is compensated, a calibration step or not), keys or buttons for two notes on keyboard and pad.
4. **What success does.** How a repeated phrase fills trust, how many phrases make a bond, what a failure costs, when the creature gets bored or leaves, how it ties to recruit (keep the existing trust and bond rules unless you name the rule you replace).
5. **The loop beat by beat**, as cards like the bite: list the beats in build order (for example: approach, the creature notices and opens, its phrase plays, your turn, the judgement, trust fills, bond), and for each what the card states, its live probe, and 2-3 variants. Map them to the 9 existing SONG beats.
6. **Look and sound of the lane** (direction only, no art): where the falling notes sit in the world or on screen, how the creature's own body shows each note (throat, posture), how the player's creature shows a hit or a miss, what the song sounds like with two notes (procedural tones or samples; the audio plan). It must be the game's own look: take the falling-notes idea as a genre mechanic, do not copy any existing game's screen, names or songs.
7. **Growth path** (one page): from 2 notes to more (voices, 5-note voice of A214.5, duets, harder songs), stating what in the two-note design must already allow it.
8. **Grey-box first:** what the first buildable slice is (one creature, one song, two lanes, no art), how the owner tests it in the arena, and the numbers that prove it.

## Part 3: stages and tests
Small stages, each one owner-judgeable; for each: visible change, variants, numbers, tracker test (propose rows SONG2-1 …), who builds (Sonnet or Codex), size. This work starts only after the bite loop (A219.1); say what can be prepared meanwhile without code.

## Rules
`AGENTS.md` applies. Planning only; no Godot runs needed. Every number cites a source or is a starting value with its test. Mark what you verified in code and what you infer. Plain, short language: the owner reads it. End with at most 5 questions only the owner can answer, each with your recommendation.
